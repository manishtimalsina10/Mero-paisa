import 'package:dio/dio.dart';

import '../domain/budget.dart';

class BudgetsApi {
  final Dio _dio;
  BudgetsApi(this._dio);

  Future<List<BudgetSummaryItem>> summary({required int year, required int month}) async {
    final response = await _dio.get('/budgets/summary', queryParameters: {'year': year, 'month': month});
    return (response.data as List).map((e) => BudgetSummaryItem.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Budget> create({
    required String scope,
    String? categoryId,
    required int periodMonth,
    required int periodYear,
    required String amountLimit,
  }) async {
    final response = await _dio.post(
      '/budgets',
      data: {
        'scope': scope,
        if (categoryId != null) 'category_id': categoryId,
        'period_month': periodMonth,
        'period_year': periodYear,
        'amount_limit': amountLimit,
      },
    );
    return Budget.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> delete(String id) async {
    await _dio.delete('/budgets/$id');
  }
}
