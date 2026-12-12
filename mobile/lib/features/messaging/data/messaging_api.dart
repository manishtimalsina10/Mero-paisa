import 'package:dio/dio.dart';

class LinkCode {
  final String code;
  final int expiresInMinutes;

  LinkCode({required this.code, required this.expiresInMinutes});

  factory LinkCode.fromJson(Map<String, dynamic> json) {
    return LinkCode(code: json['code'] as String, expiresInMinutes: json['expires_in_minutes'] as int);
  }
}

class MessagingApi {
  final Dio _dio;
  MessagingApi(this._dio);

  Future<LinkCode> createLinkCode() async {
    final response = await _dio.post('/messaging/link-code');
    return LinkCode.fromJson(response.data as Map<String, dynamic>);
  }
}
