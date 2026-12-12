import 'package:dio/dio.dart';

import '../domain/app_notification.dart';

class NotificationsApi {
  final Dio _dio;
  NotificationsApi(this._dio);

  Future<List<AppNotification>> list({bool unreadOnly = false}) async {
    final response = await _dio.get('/notifications', queryParameters: {'unread_only': unreadOnly});
    return (response.data as List).map((e) => AppNotification.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> markRead(String id) async {
    await _dio.post('/notifications/$id/read');
  }
}
