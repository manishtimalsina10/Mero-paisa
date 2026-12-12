import 'package:dio/dio.dart';

import '../domain/dashboard_summary.dart';

class DashboardApi {
  final Dio _dio;
  DashboardApi(this._dio);

  Future<DashboardSummary> fetch() async {
    final response = await _dio.get('/dashboard');
    return DashboardSummary.fromJson(response.data as Map<String, dynamic>);
  }
}
