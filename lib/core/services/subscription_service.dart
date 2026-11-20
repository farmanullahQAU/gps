import 'dart:convert';
import 'package:crypto/crypto.dart';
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
  int _effectiveNowMs = DateTime.now().millisecondsSinceEpoch;

  Future<void> init() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final storedMaxClock = int.tryParse(await _storage.read(key: _kMaxClockKey) ?? '') ?? 0;
    _effectiveNowMs = now > storedMaxClock ? now : storedMaxClock;
    await _storage.write(key: _kMaxClockKey, value: _effectiveNowMs.toString());

    final storedExpires = int.tryParse(await _storage.read(key: _kExpiresAtKey) ?? '');
    if (storedExpires != null && storedExpires > 0) {
      _expiresAtMs = storedExpires;
    } else {
      // Initialize default 6-month term on first run
      _expiresAtMs = _effectiveNowMs + const Duration(days: _kSixMonthsDays).inMilliseconds;
      await _storage.write(key: _kExpiresAtKey, value: _expiresAtMs.toString());
    }
  }

  /// Call this whenever login or cloud sync returns the authoritative
  /// `subscription_expires_at` timestamp from the server.
  Future<void> updateFromServer(int expiresAtMs) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    _expiresAtMs = expiresAtMs;
    _effectiveNowMs = now > _effectiveNowMs ? now : _effectiveNowMs;
    await _storage.write(key: _kExpiresAtKey, value: _expiresAtMs.toString());
    await _storage.write(key: _kLastVerifiedKey, value: _effectiveNowMs.toString());
    await _storage.write(key: _kMaxClockKey, value: _effectiveNowMs.toString());
  }

  int get daysRemaining {
    if (_expiresAtMs <= 0) return _kSixMonthsDays;
    final diffMs = _expiresAtMs - _effectiveNowMs;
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

  // Replace with your production secret key (kept identical to your code-generator script).
  static const String _kOfflineSecret = 'GPS_KPK_SUB_SECRET_2026';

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
}
