import 'package:dio/dio.dart';

import '../domain/user.dart';

class AuthApi {
  final Dio _dio;
  AuthApi(this._dio);

  Future<User> register({required String email, required String password, required String fullName}) async {
    final response = await _dio.post(
      '/auth/register',
      data: {'email': email, 'password': password, 'full_name': fullName},
    );
    return User.fromJson(response.data as Map<String, dynamic>);
  }

  /// Returns (accessToken, refreshToken).
  Future<(String, String)> login({required String email, required String password}) async {
    final response = await _dio.post('/auth/login', data: {'email': email, 'password': password});
    final data = response.data as Map<String, dynamic>;
    return (data['access_token'] as String, data['refresh_token'] as String);
  }

  Future<void> logout({required String refreshToken}) async {
    await _dio.post('/auth/logout', data: {'refresh_token': refreshToken});
  }

  Future<User> getMe() async {
    final response = await _dio.get('/users/me');
    return User.fromJson(response.data as Map<String, dynamic>);
  }

  Future<User> updatePreferences({String? theme, String? preferredLanguage, String? preferredCalendar}) async {
    final response = await _dio.patch(
      '/users/me/preferences',
      data: {
        if (theme != null) 'theme': theme,
        if (preferredLanguage != null) 'preferred_language': preferredLanguage,
        if (preferredCalendar != null) 'preferred_calendar': preferredCalendar,
      },
    );
    return User.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> forgotPassword({required String email}) async {
    await _dio.post('/auth/forgot-password', data: {'email': email});
  }

  Future<void> deleteAccount() async {
    await _dio.delete('/auth/account');
  }
}
