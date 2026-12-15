import '../../../core/storage/secure_storage.dart';
import '../remote/auth_remote.dart';

/// Where the signed-in session's tokens live. Kept apart from the data file
/// on purpose: tokens go in the OS keystore, never in plain JSON.
abstract class TokenStore {
  /// Null unless both tokens are stored.
  Future<AuthTokens?> read();
  Future<void> save(AuthTokens tokens);
  Future<void> clear();
}

/// [TokenStore] over the existing [SecureStorage] (same keys as before, so
/// users signed in on an older version stay signed in).
class SecureTokenStore implements TokenStore {
  SecureTokenStore([SecureStorage? storage]) : _storage = storage ?? SecureStorage.instance;

  final SecureStorage _storage;

  @override
  Future<AuthTokens?> read() async {
    final access = await _storage.readAccessToken();
    final refresh = await _storage.readRefreshToken();
    if (access == null || refresh == null) return null;
    return AuthTokens(accessToken: access, refreshToken: refresh);
  }

  @override
  Future<void> save(AuthTokens tokens) =>
      _storage.saveTokens(accessToken: tokens.accessToken, refreshToken: tokens.refreshToken);

  @override
  Future<void> clear() => _storage.clear();
}
