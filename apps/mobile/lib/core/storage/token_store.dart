import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Tokens live only in the OS keystore. Never SharedPreferences, never logs.
class TokenStore {
  TokenStore([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';
  static const _localeKey = 'locale_code';
  static const _themeKey = 'theme_mode';
  static const _analyticsKey = 'analytics_consent';

  Future<String?> get accessToken => _storage.read(key: _accessKey);
  Future<String?> get refreshToken => _storage.read(key: _refreshKey);

  Future<void> save({required String accessToken, required String refreshToken}) async {
    await _storage.write(key: _accessKey, value: accessToken);
    await _storage.write(key: _refreshKey, value: refreshToken);
  }

  Future<void> clear() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }

  Future<String?> readLocale() => _storage.read(key: _localeKey);

  Future<void> saveLocale(String code) => _storage.write(key: _localeKey, value: code);

  Future<String?> readThemeMode() => _storage.read(key: _themeKey);

  Future<void> saveThemeMode(String mode) => _storage.write(key: _themeKey, value: mode);

  /// Session Replay consent (docs/11 R14). Absent means the user has not
  /// agreed yet, and recording stays off.
  Future<bool?> readAnalyticsConsent() async {
    final value = await _storage.read(key: _analyticsKey);
    if (value == null) return null;
    return value == 'granted';
  }

  Future<void> saveAnalyticsConsent(bool granted) =>
      _storage.write(key: _analyticsKey, value: granted ? 'granted' : 'denied');
}
