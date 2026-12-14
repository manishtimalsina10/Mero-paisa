import 'package:dio/dio.dart';
import 'package:dio/io.dart';

import 'api_config.dart';
import 'api_exception.dart';
import '../storage/secure_storage.dart';

/// Wraps a configured [Dio] instance with auth-token attachment and
/// refresh-on-401 retry, so every feature's data layer can just inject
/// [DioClient.dio] and call the API without re-implementing token handling.
class DioClient {
  final SecureStorage _storage;
  final void Function() onSessionExpired;

  /// Returns true while the app is in offline guest mode. Every request is
  /// then rejected before it is sent -- a hard guarantee that guest mode
  /// makes zero network calls, even from a screen that forgot to check.
  final bool Function() isNetworkBlocked;
  late final Dio dio;

  /// Plain client with no interceptors, used only to call `/auth/refresh`
  /// itself -- routing that call through [dio] would re-trigger the 401
  /// handler and loop.
  late final Dio _refreshDio;

  Future<String?>? _refreshInFlight;

  DioClient({required SecureStorage storage, required this.onSessionExpired, bool Function()? isNetworkBlocked})
      : _storage = storage,
        isNetworkBlocked = isNetworkBlocked ?? (() => false) {
    final baseOptions = BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      // The free hosting tier this talks to can take 30-60s to wake up after
      // being idle -- a short timeout here would turn that into a hard
      // failure instead of just a slow-but-successful first request.
      connectTimeout: const Duration(seconds: 60),
      receiveTimeout: const Duration(seconds: 60),
    );

    _refreshDio = Dio(baseOptions);
    dio = Dio(baseOptions);

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (this.isNetworkBlocked()) {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.cancel,
                error: const GuestModeNetworkBlocked(),
              ),
            );
            return;
          }
          final token = await _storage.readAccessToken();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          // The free hosting tier's instance can be asleep: measured directly
          // against this backend, a single request during wake-up can itself
          // take up to ~30s before either succeeding or failing outright (not
          // a clean timeout every time -- Dio can report this as a flat-out
          // connectionError just as often as a connection/receive timeout,
          // depending on exactly where in Render's boot cycle the request
          // lands), and the whole wake window can run close to a minute.
          // Retrying with backoff across *either* failure mode rides out
          // that window instead of surfacing a hard failure for what's
          // really just the server still booting -- this is what testers on
          // real devices were hitting on register/login after the app sat
          // idle for a while.
          final isRetriableConnectivityIssue =
              error.type == DioExceptionType.connectionError ||
              error.type == DioExceptionType.connectionTimeout ||
              error.type == DioExceptionType.receiveTimeout;
          if (isRetriableConnectivityIssue) {
            final retryCount = (error.requestOptions.extra['retryCount'] as int?) ?? 0;
            const maxRetries = 5;
            if (retryCount < maxRetries) {
              await Future.delayed(Duration(seconds: 5 * (retryCount + 1)));
              // Force a brand-new underlying HttpClient (fresh sockets, fresh
              // DNS lookups) instead of retrying on the same one. Dio/dart:io
              // can get a connection stuck in a bad state after a failure and
              // keep reusing it from its pool on a plain retry.
              dio.httpClientAdapter = IOHttpClientAdapter();
              final retryOptions = error.requestOptions;
              retryOptions.extra['retryCount'] = retryCount + 1;
              try {
                final response = await dio.fetch(retryOptions);
                handler.resolve(response);
                return;
              } catch (_) {
                // Fall through to the normal error handling below (which
                // will itself recurse into this same retry logic until
                // maxRetries is reached).
              }
            }
          }

          final isUnauthorized = error.response?.statusCode == 401;
          final isAuthEndpoint = error.requestOptions.path.startsWith('/auth/');
          if (!isUnauthorized || isAuthEndpoint) {
            handler.next(error);
            return;
          }

          final newAccessToken = await _refreshAccessToken();
          if (newAccessToken == null) {
            // _doRefresh has already decided whether this was a genuinely
            // expired/invalid session (and signed the user out) or just a
            // transient failure (left the stored session alone) -- either
            // way this one request still fails; its own caller surfaces that.
            handler.next(error);
            return;
          }

          try {
            final retryOptions = error.requestOptions;
            retryOptions.headers['Authorization'] = 'Bearer $newAccessToken';
            final response = await dio.fetch(retryOptions);
            handler.resolve(response);
          } catch (_) {
            handler.next(error);
          }
        },
      ),
    );
  }

  Future<String?> _refreshAccessToken() {
    // Coalesce concurrent 401s into a single refresh call instead of each
    // request racing to rotate the same refresh token.
    return _refreshInFlight ??= _doRefresh().whenComplete(() => _refreshInFlight = null);
  }

  Future<String?> _doRefresh() async {
    final refreshToken = await _storage.readRefreshToken();
    if (refreshToken == null) return null;

    try {
      final response = await _refreshDio.post('/auth/refresh', data: {'refresh_token': refreshToken});
      final newAccess = response.data['access_token'] as String;
      final newRefresh = response.data['refresh_token'] as String;
      await _storage.saveTokens(accessToken: newAccess, refreshToken: newRefresh);
      return newAccess;
    } on DioException catch (e) {
      // The backend explicitly rejected the refresh token itself (expired,
      // revoked, or already rotated out) -- this is a real, confirmed
      // session expiry, so sign out for real.
      if (e.response?.statusCode == 401) {
        await _storage.clear();
        onSessionExpired();
      }
      // Anything else -- timeout, no connection, the server waking up from
      // Render's free-tier cold start, a 5xx -- is transient. The stored
      // refresh token is presumably still good, so it must survive this:
      // clearing it here would silently and permanently sign the user out
      // over what's often just a slow network, which is exactly the "stay
      // logged in until I log out" behavior this app should not break.
      return null;
    }
  }
}
