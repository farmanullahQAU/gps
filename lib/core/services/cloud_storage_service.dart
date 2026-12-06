import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/api_logger.dart';

/// Top-level isolate function: resizes photos to max 512px and compresses to JPEG (Q=80)
/// so rural 2G/3G uploads finish in <1s (~40–70 KB) without freezing the UI thread.
Uint8List _compressImageForUpload(Uint8List rawBytes) {
  try {
    // Skip if already small (< 90 KB)
    if (rawBytes.lengthInBytes <= 90 * 1024) return rawBytes;
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return rawBytes;
    final resized = (decoded.width > 512 || decoded.height > 512)
        ? img.copyResize(
            decoded,
            width: decoded.width >= decoded.height ? 512 : null,
            height: decoded.height > decoded.width ? 512 : null,
            interpolation: img.Interpolation.linear,
          )
        : decoded;
    final encoded = Uint8List.fromList(img.encodeJpg(resized, quality: 80));
    return encoded.lengthInBytes < rawBytes.lengthInBytes ? encoded : rawBytes;
  } catch (_) {
    return rawBytes;
  }
}

/// Industry-Standard Local-First + Cloudflare R2 Photo Storage & Caching Service
///
/// Architecture:
/// 1. Permanent Local Storage: Copies temporary camera/gallery files from OS `/cache`
///    into `<appDocumentsDir>/gps_media/{category}/{entityId}_{hash}.jpg` so OS cache
///    eviction never breaks local offline avatars.
/// 2. Cloud R2 Upload: Uploads photos to the authenticated Cloudflare Worker R2 endpoint
///    (`POST /api/v1/media/upload`) when online, returning a permanent HTTPS URL.
/// 3. Offline Sync Support: When created offline, stores the permanent local file path
///    locally; when connectivity returns, `SyncRepository` uploads local files to R2
///    before pushing records to Cloudflare D1 so D1 always stores real HTTPS URLs.
/// 4. Disk Caching for Remote R2 Photos: Downloads remote R2 URLs once and caches
///    them on disk so avatars work 100% offline even on secondary synced devices.
class CloudStorageService {
  CloudStorageService._();
  static final CloudStorageService instance = CloudStorageService._();

  static const String baseUrl = 'https://api.maktabflow.com';
  static const String _prefTokenKey = 'auth_jwt_token';
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: true),
  );

  Directory? _mediaRootDir;

  Future<Directory> _getMediaDir(String category) async {
    if (_mediaRootDir == null) {
      try {
        final docs = await getApplicationDocumentsDirectory();
        _mediaRootDir = Directory(p.join(docs.path, 'gps_media'));
      } catch (_) {
        // Fallback for unit test environments where path_provider might not be mocked
        _mediaRootDir = Directory(p.join(Directory.systemTemp.path, 'gps_media'));
      }
    }
    final dir = Directory(p.join(_mediaRootDir!.path, category));
    if (!dir.existsSync()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Returns true when [rawPath] points to a local device file (not a preset or remote R2/HTTP URL).
  static bool isLocalFilePath(String? rawPath) {
    if (rawPath == null || rawPath.trim().isEmpty) return false;
    final clean = rawPath.trim();
    if (clean.startsWith('preset_') ||
        clean.startsWith('http://') ||
        clean.startsWith('https://') ||
        clean.startsWith('/api/v1/media/') ||
        clean.startsWith('/api/v1/avatars/') ||
        clean.startsWith('/r2/')) {
      return false;
    }
    return true;
  }

  /// Resolves a raw photo path or R2 relative path into a full URL or local file path.
  static String resolveUrlOrPath(String? rawPath) {
    if (rawPath == null || rawPath.trim().isEmpty) return '';
    final clean = rawPath.trim();
    if (clean.startsWith('preset_')) return clean;
    if (clean.startsWith('/r2/') ||
        clean.startsWith('/api/v1/media/') ||
        clean.startsWith('/api/v1/avatars/')) {
      return '$baseUrl$clean';
    }
    if (clean.startsWith('file://')) {
      return clean.replaceFirst('file://', '');
    }
    return clean;
  }

  /// Resolves the active JWT auth token for authenticated R2 uploads.
  Future<String?> _resolveAuthToken(String? explicitToken) async {
    if (explicitToken != null && explicitToken.trim().isNotEmpty) {
      return explicitToken.trim();
    }
    try {
      final secureToken = await _secureStorage.read(key: _prefTokenKey);
      if (secureToken != null && secureToken.isNotEmpty) {
        return secureToken;
      }
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      final legacyToken = prefs.getString(_prefTokenKey);
      if (legacyToken != null && legacyToken.isNotEmpty) {
        return legacyToken;
      }
    } catch (_) {}
    return null;
  }

  /// Checks if we have a locally cached disk copy of a remote R2 URL.
  Future<File?> getCachedFileForRemoteUrl(String remoteUrl) async {
    try {
      final hash = md5.convert(utf8.encode(remoteUrl)).toString();
      final ext = p.extension(Uri.parse(remoteUrl).path).isNotEmpty
          ? p.extension(Uri.parse(remoteUrl).path)
          : '.jpg';
      final dir = await _getMediaDir('r2_cache');
      final cachedFile = File(p.join(dir.path, 'r2_$hash$ext'));
      if (cachedFile.existsSync() && cachedFile.lengthSync() > 0) {
        return cachedFile;
      }

      // Download in background and cache to disk
      final res = await http.get(Uri.parse(remoteUrl)).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        await cachedFile.writeAsBytes(res.bodyBytes, flush: true);
        return cachedFile;
      }
    } catch (_) {}
    return null;
  }

  /// Persists a picked image from temporary cache to permanent app storage immediately (0ms network wait).
  ///
  /// True Offline-First Architecture:
  /// Never blocks the user interface waiting on a slow 2G/3G network upload during enrollment or profile edit.
  /// Always saves the permanent local file path immediately, and `SyncRepository` uploads the file to
  /// Cloudflare R2 in the background before pushing the record to Cloudflare D1.
  Future<String?> persistAndUploadPhoto({
    required String category,
    required String entityId,
    required String? sourcePath,
    String? authToken,
  }) async {
    if (sourcePath == null || sourcePath.trim().isEmpty) return null;
    final cleanSource = sourcePath.trim();

    // Presets or already-uploaded cloud URLs do not need re-copying
    if (!isLocalFilePath(cleanSource)) {
      return cleanSource.startsWith('/api/v1/') || cleanSource.startsWith('/r2/')
          ? resolveUrlOrPath(cleanSource)
          : cleanSource;
    }

    final filePath = cleanSource.startsWith('file://')
        ? cleanSource.replaceFirst('file://', '')
        : cleanSource;
    final srcFile = File(filePath);
    if (!srcFile.existsSync()) {
      return null;
    }

    // Copy from volatile OS cache into permanent app media directory immediately
    String permanentLocalPath = srcFile.path;
    try {
      final dir = await _getMediaDir(category);
      final bytes = await srcFile.readAsBytes();
      final contentHash = sha1.convert(bytes).toString().substring(0, 10);
      final ext = p.extension(srcFile.path).isNotEmpty ? p.extension(srcFile.path) : '.jpg';
      final destFile = File(p.join(dir.path, '${entityId}_$contentHash$ext'));

      if (srcFile.path != destFile.path) {
        await destFile.writeAsBytes(bytes, flush: true);
      }
      permanentLocalPath = destFile.path;
    } catch (e) {
      debugPrint('CloudStorageService persist error: $e');
    }

    return permanentLocalPath;
  }

  /// Uploads an existing local file (saved while offline) to Cloudflare R2 during sync.
  /// Returns the permanent HTTPS R2 URL on success, or null if still offline/failed.
  Future<String?> uploadLocalFileToR2({
    required String category,
    required String entityId,
    required String localPath,
    String? authToken,
  }) async {
    if (!isLocalFilePath(localPath)) {
      return resolveUrlOrPath(localPath);
    }

    final filePath = localPath.trim().startsWith('file://')
        ? localPath.trim().replaceFirst('file://', '')
        : localPath.trim();
    final file = File(filePath);
    if (!file.existsSync()) {
      return null;
    }

    final resolvedToken = await _resolveAuthToken(authToken);
    if (resolvedToken == null || resolvedToken.startsWith('offline_token_')) {
      return null;
    }

    try {
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      final ext = p.extension(file.path).isNotEmpty ? p.extension(file.path) : '.jpg';
      final r2Url = await _uploadBytesToCloudflareR2(
        category: category,
        entityId: entityId,
        fileName: p.basename(file.path),
        bytes: bytes,
        authToken: resolvedToken,
      );
      if (r2Url != null && r2Url.isNotEmpty) {
        final fullUrl = resolveUrlOrPath(r2Url);
        await _preCacheRemoteUrl(fullUrl, bytes, ext);
        return fullUrl;
      }
    } catch (e) {
      debugPrint('CloudStorageService sync upload error: $e');
    }
    return null;
  }

  Future<void> _preCacheRemoteUrl(String fullUrl, Uint8List bytes, String ext) async {
    try {
      final hash = md5.convert(utf8.encode(fullUrl)).toString();
      final cacheDir = await _getMediaDir('r2_cache');
      final cacheFile = File(p.join(cacheDir.path, 'r2_$hash$ext'));
      if (!cacheFile.existsSync()) {
        await cacheFile.writeAsBytes(bytes, flush: true);
      }
    } catch (_) {}
  }

  /// Uploads binary image payload to Cloudflare R2 Worker endpoint (`POST /api/v1/media/upload`)
  Future<String?> _uploadBytesToCloudflareR2({
    required String category,
    required String entityId,
    required String fileName,
    required Uint8List bytes,
    required String authToken,
  }) async {
    try {
      final compressedBytes = await compute(_compressImageForUpload, bytes);
      final uri = Uri.parse('$baseUrl/api/v1/media/upload');
      final request = http.MultipartRequest('POST', uri);
      request.headers['Authorization'] = 'Bearer $authToken';
      request.fields['category'] = category;
      request.fields['entityId'] = entityId;
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          compressedBytes,
          filename: fileName,
        ),
      );

      final streamed = await request.send().timeout(const Duration(seconds: 15));
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final url = (data['url'] ?? data['avatarUrl'] ?? data['r2Url'] ?? data['path'] ?? '')
            .toString()
            .trim();
        if (url.isNotEmpty) {
          return url;
        }
      } else {
        ApiLogger.logHttpError('POST', uri, response, tag: 'R2 UPLOAD');
      }
    } catch (e) {
      ApiLogger.logException('POST', Uri.parse('$baseUrl/api/v1/media/upload'), e, tag: 'R2 UPLOAD');
    }
    return null;
  }
}
