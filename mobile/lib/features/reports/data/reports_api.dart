import 'package:dio/dio.dart';

import '../domain/report_models.dart';

class ReportsApi {
  final Dio _dio;
  ReportsApi(this._dio);

  Future<PeriodSummary> summary({String period = 'monthly', DateTime? date}) async {
    final response = await _dio.get(
      '/reports/summary',
      queryParameters: {'period': period, if (date != null) 'date': _isoDate(date)},
    );
    return PeriodSummary.fromJson(response.data as Map<String, dynamic>);
  }

  Future<List<CategoryBreakdownItem>> byCategory({
    required DateTime from,
    required DateTime to,
    String type = 'expense',
  }) async {
    final response = await _dio.get(
      '/reports/by-category',
      queryParameters: {'from': _isoDate(from), 'to': _isoDate(to), 'type': type},
    );
    return (response.data as List).map((e) => CategoryBreakdownItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<AccountBalanceItem>> byAccount() async {
    final response = await _dio.get('/reports/by-account');
    return (response.data as List).map((e) => AccountBalanceItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<SavingsTrendPoint>> savingsTrend({required DateTime from, required DateTime to}) async {
    final response = await _dio.get(
      '/reports/savings-trend',
      queryParameters: {'from': _isoDate(from), 'to': _isoDate(to)},
    );
    return (response.data as List).map((e) => SavingsTrendPoint.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<LoansSummary> loansSummary() async {
    final response = await _dio.get('/reports/loans-summary');
    return LoansSummary.fromJson(response.data as Map<String, dynamic>);
  }

  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
