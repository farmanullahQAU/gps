import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Professional, colorful ANSI console logger for API errors & backend failures.
/// Active only in debug mode (`kDebugMode`) so release APKs have zero overhead.
class ApiLogger {
  ApiLogger._();

  static const _reset = '\x1B[0m';
  static const _bold = '\x1B[1m';
  static const _red = '\x1B[31m';
  static const _yellow = '\x1B[33m';
  static const _cyan = '\x1B[36m';
  static const _gray = '\x1B[90m';

  static String _ts() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}:'
        '${now.second.toString().padLeft(2, '0')}';
  }

  /// Logs any non-2xx HTTP response in a colorful, structured console box.
  static void logHttpError(
    String method,
    Uri uri,
    http.Response response, {
    String? tag,
  }) {
    if (!kDebugMode) return;
    if (response.statusCode >= 200 && response.statusCode < 300) return;

    final isServerErr = response.statusCode >= 500;
    final color = isServerErr ? _red : _yellow;
    final label = tag != null ? '[$tag] ' : '';
    final bodyPreview = response.body.length > 600
        ? '${response.body.substring(0, 600)}…'
        : response.body;

    debugPrint(
      '$color$_bold╔══════════════════════════════════════════════════════════$_reset\n'
      '$color$_bold║ ❌ API ERROR  $label[$method]  HTTP ${response.statusCode}  $_gray• ${_ts()}$_reset\n'
      '$color║$_reset $_cyan$_bold URL:$_reset $uri\n'
      '$color║$_reset $_bold Response:$_reset $bodyPreview\n'
      '$color$_bold╚══════════════════════════════════════════════════════════$_reset',
    );
  }

  /// Logs any network/exception error during an API call in a colorful console box.
  static void logException(
    String method,
    Uri uri,
    Object error, {
    String? tag,
  }) {
    if (!kDebugMode) return;
    final label = tag != null ? '[$tag] ' : '';
    debugPrint(
      '$_red$_bold╔══════════════════════════════════════════════════════════$_reset\n'
      '$_red$_bold║ 🔥 API EXCEPTION  $label[$method]  $_gray• ${_ts()}$_reset\n'
      '$_red║$_reset $_cyan$_bold URL:$_reset $uri\n'
      '$_red║$_reset $_bold Error:$_reset $error\n'
      '$_red$_bold╚══════════════════════════════════════════════════════════$_reset',
    );
  }
}
