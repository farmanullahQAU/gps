import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum SubscriptionStatus { active, expiringSoon, gracePeriod, expired }

/// Tamper-resistant, offline-first 6-month school subscription manager.
///
/// - Stores `expiresAt`, `lastVerifiedOnlineAt`, and `maxSeenClockAt` in
///   encrypted `flutter_secure_storage`.
/// - Detects device clock rollbacks using `maxSeenClockAt`.
/// - Syncs `expiresAt` from the cloud backend whenever online.
class SubscriptionService {
  SubscriptionService._();
  static final SubscriptionService instance = SubscriptionService._();

  static const _storage = FlutterSecureStorage();
  static const _kExpiresAtKey = 'sub_expires_at_ms';
  static const _kMaxClockKey = 'sub_max_clock_ms';
  static const _kLastVerifiedKey = 'sub_last_verified_ms';

  static const int _kSixMonthsDays = 180;
  static const int _kReminderWindowDays = 14;
  static const int _kGracePeriodDays = 7;

  int _expiresAtMs = 0;
  int _maxClockMs = 0;

  /// Authoritative monotonic timestamp: never moves backward even if the user
  /// rewinds their phone clock offline.
  int get effectiveNowMs {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now > _maxClockMs) {
      _maxClockMs = now;
      _storage.write(key: _kMaxClockKey, value: _maxClockMs.toString());
    }
    return _maxClockMs;
  }

  DateTime get effectiveNow => DateTime.fromMillisecondsSinceEpoch(effectiveNowMs);

  /// True if the device's clock has been rewound more than 15 minutes behind
  /// the highest verified real timestamp stored in secure storage.
  bool get isClockTampered {
    if (_maxClockMs <= 0) return false;
    final deviceNow = DateTime.now().millisecondsSinceEpoch;
    const toleranceMs = 15 * 60 * 1000; // 15 minutes
    return deviceNow < (_maxClockMs - toleranceMs);
  }

  Future<void> init() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final storedMaxClock = int.tryParse(await _storage.read(key: _kMaxClockKey) ?? '') ?? 0;
    _maxClockMs = now > storedMaxClock ? now : storedMaxClock;
    await _storage.write(key: _kMaxClockKey, value: _maxClockMs.toString());

    final storedExpires = int.tryParse(await _storage.read(key: _kExpiresAtKey) ?? '');
    if (storedExpires != null && storedExpires > 0) {
      _expiresAtMs = storedExpires;
    } else {
      // Initialize default 6-month term on first run
      _expiresAtMs = _maxClockMs + const Duration(days: _kSixMonthsDays).inMilliseconds;
      await _storage.write(key: _kExpiresAtKey, value: _expiresAtMs.toString());
    }
  }

  /// Anchors the device watermark to authoritative Cloudflare server UTC time.
  Future<void> syncServerTime(int serverTimeMs) async {
    if (serverTimeMs <= 0) return;
    _maxClockMs = serverTimeMs;
    await _storage.write(key: _kMaxClockKey, value: _maxClockMs.toString());
  }

  /// Call this whenever login or cloud sync returns the authoritative
  /// `subscription_expires_at` timestamp from the server.
  Future<void> updateFromServer(int expiresAtMs, {int? serverTimeMs}) async {
    final now = serverTimeMs ?? DateTime.now().millisecondsSinceEpoch;
    _expiresAtMs = expiresAtMs;
    if (now > _maxClockMs || serverTimeMs != null) {
      _maxClockMs = now;
    }
    await _storage.write(key: _kExpiresAtKey, value: _expiresAtMs.toString());
    await _storage.write(key: _kLastVerifiedKey, value: _maxClockMs.toString());
    await _storage.write(key: _kMaxClockKey, value: _maxClockMs.toString());
  }

  int get daysRemaining {
    if (_expiresAtMs <= 0) return _kSixMonthsDays;
    final diffMs = _expiresAtMs - effectiveNowMs;
    return (diffMs / Duration.millisecondsPerDay).ceil();
  }

  SubscriptionStatus get status {
    final days = daysRemaining;
    if (days > _kReminderWindowDays) return SubscriptionStatus.active;
    if (days > 0) return SubscriptionStatus.expiringSoon;
    if (days >= -_kGracePeriodDays) return SubscriptionStatus.gracePeriod;
    return SubscriptionStatus.expired;
  }

  DateTime get expiresAtDate => DateTime.fromMillisecondsSinceEpoch(_expiresAtMs);

  // Production secret key injected at build time via:
  // flutter build apk --release --dart-define=SUB_OFFLINE_SECRET=YOUR_SECRET
  static const String _kOfflineSecret = String.fromEnvironment(
    'SUB_OFFLINE_SECRET',
    defaultValue: 'GPS_KPK_SUB_SECRET_2026',
  );

  /// Verifies an offline activation code formatted as `YYYYMMDD-XXXXXXXX`
  /// where `XXXXXXXX` is the first 8 uppercase hex chars of HMAC-SHA256(secret, "$emisCode:$YYYYMMDD").
  Future<bool> activateWithOfflineCode({
    required String emisCode,
    required String code,
  }) async {
    final parts = code.trim().toUpperCase().split('-');
    if (parts.length != 2 || parts[0].length != 8 || parts[1].length != 8) {
      return false;
    }
    final datePart = parts[0];
    final sigPart = parts[1];

    final year = int.tryParse(datePart.substring(0, 4));
    final month = int.tryParse(datePart.substring(4, 6));
    final day = int.tryParse(datePart.substring(6, 8));
    if (year == null || month == null || day == null) return false;

    final hmac = Hmac(sha256, utf8.encode(_kOfflineSecret));
    final digest = hmac.convert(utf8.encode('${emisCode.trim().toUpperCase()}:$datePart'));
    final expectedSig = digest.toString().substring(0, 8).toUpperCase();
    if (sigPart != expectedSig) return false;

    final expiryDt = DateTime(year, month, day, 23, 59, 59);
    await updateFromServer(expiryDt.millisecondsSinceEpoch);
    return true;
  }

  /// True when subscription is fully expired (past grace period) — app should allow
  /// viewing historical records & PDFs, while blocking new writes until renewed.
  bool get isReadOnly => status == SubscriptionStatus.expired;
  bool get canWriteData => !isReadOnly;

  /// Debug-only helper to simulate any subscription lifecycle state for testing UI & banners.
  /// No-op in release builds.
  Future<void> debugSimulateState(SubscriptionStatus target) async {
    if (!kDebugMode) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final int offsetDays;
    switch (target) {
      case SubscriptionStatus.active:
        offsetDays = _kSixMonthsDays;
        break;
      case SubscriptionStatus.expiringSoon:
        offsetDays = 5;
        break;
      case SubscriptionStatus.gracePeriod:
        offsetDays = -3;
        break;
      case SubscriptionStatus.expired:
        offsetDays = -10;
        break;
    }
    _maxClockMs = now;
    _expiresAtMs = now + Duration(days: offsetDays).inMilliseconds;
    await _storage.write(key: _kMaxClockKey, value: _maxClockMs.toString());
    await _storage.write(key: _kExpiresAtKey, value: _expiresAtMs.toString());
  }

  /// Debug-only helper to generate a valid offline HMAC activation code (`YYYYMMDD-XXXXXXXX`)
  /// for testing the manual renewal flow without Play Store billing.
  String debugGenerateOfflineCode({
    required String emisCode,
    int extendDays = _kSixMonthsDays,
  }) {
    if (!kDebugMode) return '';
    final target = DateTime.now().add(Duration(days: extendDays));
    final datePart =
        '${target.year.toString().padLeft(4, '0')}${target.month.toString().padLeft(2, '0')}${target.day.toString().padLeft(2, '0')}';
    final hmac = Hmac(sha256, utf8.encode(_kOfflineSecret));
    final digest = hmac.convert(utf8.encode('${emisCode.trim().toUpperCase()}:$datePart'));
    final sigPart = digest.toString().substring(0, 8).toUpperCase();
    return '$datePart-$sigPart';
  }
}
