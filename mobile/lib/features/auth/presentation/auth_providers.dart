import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/secure_storage.dart';
import '../data/auth_api.dart';
import 'auth_state.dart';

final secureStorageProvider = Provider<SecureStorage>((ref) => SecureStorage.instance);

final dioClientProvider = Provider<DioClient>((ref) {
  return DioClient(
    storage: ref.read(secureStorageProvider),
    onSessionExpired: () => ref.read(authControllerProvider.notifier).handleSessionExpired(),
  );
});

final dioProvider = Provider<Dio>((ref) => ref.read(dioClientProvider).dio);

final authApiProvider = Provider<AuthApi>((ref) => AuthApi(ref.read(dioProvider)));

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    _bootstrap();
    return const AuthState.unknown();
  }

  Future<void> _bootstrap() async {
    final token = await ref.read(secureStorageProvider).readAccessToken();
    if (token == null) {
      state = const AuthState.unauthenticated();
      return;
    }
    try {
      final user = await ref.read(authApiProvider).getMe();
      state = AuthState.authenticated(user);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        // The interceptor already tried to refresh and the server
        // confirmed the refresh token itself is invalid -- a real,
        // confirmed session expiry (it also already cleared storage).
        state = const AuthState.unauthenticated();
      } else {
        // Network error, timeout, cold-start delay, 5xx, ... -- the stored
        // tokens are presumably still valid. Don't sign the user out over
        // a connectivity hiccup; let them retry instead.
        state = const AuthState.bootstrapFailed();
      }
    } catch (_) {
      state = const AuthState.bootstrapFailed();
    }
  }

  /// Called from the splash screen's retry action after a [bootstrapFailed].
  Future<void> retryBootstrap() async {
    state = const AuthState.unknown();
    await _bootstrap();
  }

  Future<void> login({required String email, required String password}) async {
    try {
      final (access, refresh) = await ref.read(authApiProvider).login(email: email, password: password);
      await ref.read(secureStorageProvider).saveTokens(accessToken: access, refreshToken: refresh);
      final user = await ref.read(authApiProvider).getMe();
      state = AuthState.authenticated(user);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  Future<void> register({required String email, required String password, required String fullName}) async {
    try {
      await ref.read(authApiProvider).register(email: email, password: password, fullName: fullName);
      await login(email: email, password: password);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    }
  }

  /// Creates a real, ordinary backend account behind the scenes with a
  /// generated email/password, so "guest" just means "skipped typing a
  /// name and password" -- every other feature (sync, persistence across
  /// launches, etc.) works exactly like a normal account, because it is one.
  Future<void> continueAsGuest() async {
    final id = const Uuid().v4();
    await register(email: 'guest-$id@meropaisa-guest.app', password: id, fullName: 'Guest');
  }

  Future<void> logout() async {
    final refreshToken = await ref.read(secureStorageProvider).readRefreshToken();
    if (refreshToken != null) {
      try {
        await ref.read(authApiProvider).logout(refreshToken: refreshToken);
      } catch (_) {
        // Best-effort server-side revocation; local logout proceeds regardless.
      }
    }
    await ref.read(secureStorageProvider).clear();
    state = const AuthState.unauthenticated();
  }

  Future<void> updateTheme(String theme) async {
    final user = await ref.read(authApiProvider).updatePreferences(theme: theme);
    state = AuthState.authenticated(user);
  }

  Future<void> updateLanguage(String languageCode) async {
    final user = await ref.read(authApiProvider).updatePreferences(preferredLanguage: languageCode);
    state = AuthState.authenticated(user);
  }

  Future<void> updateCalendar(String calendar) async {
    final user = await ref.read(authApiProvider).updatePreferences(preferredCalendar: calendar);
    state = AuthState.authenticated(user);
  }

  /// Invoked by [DioClient] only when the server has confirmed (via a real
  /// 401 on the refresh call itself) that the session is genuinely invalid
  /// -- not for network errors or timeouts, which leave the session alone.
  Future<void> handleSessionExpired() async {
    if (state.status != AuthStatus.authenticated) return;
    await ref.read(secureStorageProvider).clear();
    state = const AuthState.unauthenticated();
  }
}
