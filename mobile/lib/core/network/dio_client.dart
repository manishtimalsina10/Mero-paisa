import 'package:dio/dio.dart';

import 'api_config.dart';
import '../storage/secure_storage.dart';

/// Wraps a configured [Dio] instance with auth-token attachment and
/// refresh-on-401 retry, so every feature's data layer can just inject
/// [DioClient.dio] and call the API without re-implementing token handling.
class DioClient {
  final SecureStorage _storage;
  final void Function() onSessionExpired;
  late final Dio dio;

  /// Plain client with no interceptors, used only to call `/auth/refresh`
  /// itself -- routing that call through [dio] would re-trigger the 401
  /// handler and loop.
  late final Dio _refreshDio;

  Future<String?>? _refreshInFlight;

  DioClient({required SecureStorage storage, required this.onSessionExpired}) : _storage = storage {
    final baseOptions = BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
    );

    _refreshDio = Dio(baseOptions);
    dio = Dio(baseOptions);

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.readAccessToken();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final isUnauthorized = error.response?.statusCode == 401;
          final isAuthEndpoint = error.requestOptions.path.startsWith('/auth/');
          if (!isUnauthorized || isAuthEndpoint) {
            handler.next(error);
            return;
          }

          final newAccessToken = await _refreshAccessToken();
          if (newAccessToken == null) {
            onSessionExpired();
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
    } catch (_) {
      await _storage.clear();
      return null;
    }
  }
}
