import 'package:dio/dio.dart';

import '../domain/loan.dart';

class LoansApi {
  final Dio _dio;
  LoansApi(this._dio);

  Future<List<Loan>> list({String? direction, String? status}) async {
    final response = await _dio.get(
      '/loans',
      queryParameters: {if (direction != null) 'direction': direction, if (status != null) 'status': status},
    );
    return (response.data as List).map((e) => Loan.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Loan> get(String id) async {
    final response = await _dio.get('/loans/$id');
    return Loan.fromJson(response.data as Map<String, dynamic>);
  }

  Future<Loan> create({
    required String direction,
    required String counterpartyName,
    required String principalAmount,
    required DateTime loanDate,
    DateTime? dueDate,
    String? description,
    required String accountId,
  }) async {
    final response = await _dio.post(
      '/loans',
      data: {
        'direction': direction,
        'counterparty_name': counterpartyName,
        'principal_amount': principalAmount,
        'loan_date': _isoDate(loanDate),
        if (dueDate != null) 'due_date': _isoDate(dueDate),
        if (description != null && description.isNotEmpty) 'description': description,
        'account_id': accountId,
      },
    );
    return Loan.fromJson(response.data as Map<String, dynamic>);
  }

  Future<List<LoanRepayment>> repayments(String loanId) async {
    final response = await _dio.get('/loans/$loanId/repayments');
    return (response.data as List).map((e) => LoanRepayment.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<LoanRepayment> addRepayment(
    String loanId, {
    required String amount,
    required DateTime repaymentDate,
    required String accountId,
    String? notes,
  }) async {
    final response = await _dio.post(
      '/loans/$loanId/repayments',
      data: {
        'amount': amount,
        'repayment_date': _isoDate(repaymentDate),
        'account_id': accountId,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      },
    );
    return LoanRepayment.fromJson(response.data as Map<String, dynamic>);
  }

  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
