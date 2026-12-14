import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/local/guest_store.dart';
import '../../../core/local/guest_sync_service.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/secure_storage.dart';
import '../../accounts/data/accounts_api.dart';
import '../../categories/data/categories_api.dart';
import '../../transactions/data/transactions_api.dart';
import '../data/auth_api.dart';
import 'auth_state.dart';

final secureStorageProvider = Provider<SecureStorage>((ref) => SecureStorage.instance);

/// On-device store backing offline guest mode.
final guestStoreProvider = Provider<GuestStore>((ref) => GuestStore());

/// True while the app runs in offline guest mode. Data providers watch this
/// to swap between the network APIs and their on-device implementations.
final isGuestProvider = Provider<bool>((ref) => ref.watch(authControllerProvider.select((s) => s.isGuest)));

final dioClientProvider = Provider<DioClient>((ref) {
  return DioClient(
    storage: ref.read(secureStorageProvider),
    onSessionExpired: () => ref.read(authControllerProvider.notifier).handleSessionExpired(),
    isNetworkBlocked: () => ref.read(authControllerProvider.notifier).isNetworkBlocked,
  );
});

final dioProvider = Provider<Dio>((ref) => ref.read(dioClientProvider).dio);

final authApiProvider = Provider<AuthApi>((ref) => AuthApi(ref.read(dioProvider)));

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthController extends Notifier<AuthState> {
  /// Set only while a guest is signing in (login/register + uploading their
  /// guest data) -- the one moment a guest session may use the network.
  bool _signingInFromGuest = false;

  /// Read by [DioClient] before every request.
  bool get isNetworkBlocked => state.isGuest && !_signingInFromGuest;

  GuestStore get _guestStore => ref.read(guestStoreProvider);

  @override
  AuthState build() {
    _bootstrap();
    return const AuthState.unknown();
  }

  Future<void> _bootstrap() async {
    // A guest session lives entirely on the device: restore it from local
    // storage alone -- no token, no server round trip, works with no internet.
    try {
      final guestUser = await _guestStore.activeGuestUser();
      if (guestUser != null) {
        state = AuthState.guest(guestUser);
        return;
      }
    } catch (_) {
      // Unreadable guest file: fall through to the normal signed-in check.
    }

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
    final fromGuest = state.isGuest;
    _signingInFromGuest = fromGuest;
    try {
      final (access, refresh) = await ref.read(authApiProvider).login(email: email, password: password);
      await ref.read(secureStorageProvider).saveTokens(accessToken: access, refreshToken: refresh);
      final user = await ref.read(authApiProvider).getMe();
      if (fromGuest) await _syncGuestDataOrRollBack();
      state = AuthState.authenticated(user);
    } on DioException catch (e) {
      if (fromGuest) await ref.read(secureStorageProvider).clear();
      throw ApiException.fromDioException(e);
    } finally {
      _signingInFromGuest = false;
    }
  }

  Future<void> register({required String email, required String password, required String fullName}) async {
    _signingInFromGuest = state.isGuest;
    try {
      await ref.read(authApiProvider).register(email: email, password: password, fullName: fullName);
      await login(email: email, password: password);
    } on DioException catch (e) {
      throw ApiException.fromDioException(e);
    } finally {
      _signingInFromGuest = false;
    }
  }

  /// Uploads the guest's on-device data to the account just signed in to,
  /// then removes the local copy. If anything fails, the sign-in is undone
  /// (tokens cleared) and the app stays in guest mode with every record
  /// still on the device; what did upload is remembered, so retrying picks
  /// up where it stopped.
  Future<void> _syncGuestDataOrRollBack() async {
    final dio = ref.read(dioProvider);
    try {
      await GuestSyncService(
        store: _guestStore,
        accounts: AccountsApi(dio),
        categories: CategoriesApi(dio),
        transactions: TransactionsApi(dio),
        auth: ref.read(authApiProvider),
      ).upload();
    } catch (e) {
      await ref.read(secureStorageProvider).clear();
      final reason = e is DioException ? ApiException.fromDioException(e).message : e.toString();
      throw ApiException(
        "Signed in, but your guest data couldn't be synced ($reason). "
        "It's still saved on this device -- please try again.",
      );
    }
    await _guestStore.deleteAll();
  }

  /// Starts (or resumes) an offline guest session: a local flag and guest
  /// profile in the on-device store. Makes no network calls at all.
  Future<void> continueAsGuest() async {
    final user = await _guestStore.startSession();
    state = AuthState.guest(user);
  }

  /// Permanently removes the guest's on-device data and leaves guest mode.
  Future<void> deleteGuestData() async {
    await _guestStore.deleteAll();
    state = const AuthState.unauthenticated();
  }

  Future<void> logout() async {
    if (state.isGuest) {
      // Guest data stays on the device; "Continue as guest" resumes it.
      state = const AuthState.unauthenticated();
      return;
    }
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

  Future<void> updateTheme(String theme) => _updatePreferences(theme: theme);

  Future<void> updateLanguage(String languageCode) => _updatePreferences(preferredLanguage: languageCode);

  Future<void> updateCalendar(String calendar) => _updatePreferences(preferredCalendar: calendar);

  Future<void> _updatePreferences({String? theme, String? preferredLanguage, String? preferredCalendar}) async {
    if (state.isGuest) {
      final user = await _guestStore.updateGuestUser(
        theme: theme,
        preferredLanguage: preferredLanguage,
        preferredCalendar: preferredCalendar,
      );
      state = AuthState.guest(user);
      return;
    }
    final user = await ref.read(authApiProvider).updatePreferences(
          theme: theme,
          preferredLanguage: preferredLanguage,
          preferredCalendar: preferredCalendar,
        );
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
