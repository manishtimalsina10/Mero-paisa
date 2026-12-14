import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Thin wrapper around [FlutterSecureStorage] so the rest of the app depends
/// on this interface rather than the plugin directly (keeps token storage
/// swappable/mockable in tests).
class SecureStorage {
  SecureStorage._();
  static final SecureStorage instance = SecureStorage._();

  final _storage = const FlutterSecureStorage();

  static const _accessTokenKey = 'access_token';
  static const _refreshTokenKey = 'refresh_token';
  static const _notificationTrackingEnabledKey = 'notification_tracking_enabled';
  static const _notificationSenderWhitelistKey = 'notification_sender_whitelist';

  Future<void> saveTokens({required String accessToken, required String refreshToken}) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
  }

  Future<String?> readAccessToken() => _storage.read(key: _accessTokenKey);

  Future<String?> readRefreshToken() => _storage.read(key: _refreshTokenKey);

  Future<void> clear() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
  }

  Future<void> writeNotificationTrackingEnabled(bool enabled) =>
      _storage.write(key: _notificationTrackingEnabledKey, value: enabled.toString());

  Future<bool> readNotificationTrackingEnabled() async =>
      (await _storage.read(key: _notificationTrackingEnabledKey)) == 'true';

  /// User-added sender package names/app names, on top of the built-in
  /// defaults (eSewa, Khalti, the default SMS app) -- lets someone extend
  /// coverage to their own bank's app without an app update, since we can't
  /// ship a verified package name for every Nepali bank.
  Future<void> writeCustomNotificationSenders(List<String> senders) =>
      _storage.write(key: _notificationSenderWhitelistKey, value: senders.join(','));

  Future<List<String>> readCustomNotificationSenders() async {
    final raw = await _storage.read(key: _notificationSenderWhitelistKey);
    if (raw == null || raw.isEmpty) return [];
    return raw.split(',');
  }
}
