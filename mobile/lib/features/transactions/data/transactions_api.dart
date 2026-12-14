import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../domain/transaction.dart';

class TransactionsApi {
  final Dio _dio;
  TransactionsApi(this._dio);

  Future<TransactionPage> list({
    String? accountId,
    String? categoryId,
    String? type,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? query,
    int page = 1,
    int pageSize = 20,
  }) async {
    final response = await _dio.get(
      '/transactions',
      queryParameters: {
        'page': page,
        'page_size': pageSize,
        if (accountId != null) 'account_id': accountId,
        if (categoryId != null) 'category_id': categoryId,
        if (type != null) 'type': type,
        if (dateFrom != null) 'date_from': _isoDate(dateFrom),
        if (dateTo != null) 'date_to': _isoDate(dateTo),
        if (query != null && query.isNotEmpty) 'q': query,
      },
    );
    return TransactionPage.fromJson(response.data as Map<String, dynamic>);
  }

  Future<Transaction> get(String id) async {
    final response = await _dio.get('/transactions/$id');
    return Transaction.fromJson(response.data as Map<String, dynamic>);
  }

  Future<Transaction> create({
    required String type,
    required String amount,
    required String accountId,
    required String categoryId,
    String? description,
    String? notes,
    required DateTime transactionDate,
    // Lets a caller retry safely (the server replays the first response for
    // a repeated key); guest-data sync passes the local transaction id here.
    String? idempotencyKey,
  }) async {
    final response = await _dio.post(
      '/transactions',
      data: {
        'type': type,
        'amount': amount,
        'account_id': accountId,
        'category_id': categoryId,
        if (description != null && description.isNotEmpty) 'description': description,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
        'transaction_date': _isoDate(transactionDate),
      },
      options: Options(headers: {'Idempotency-Key': idempotencyKey ?? const Uuid().v4()}),
    );
    return Transaction.fromJson(response.data as Map<String, dynamic>);
  }

  Future<Transaction> update(
    String id, {
    String? amount,
    String? accountId,
    String? categoryId,
    String? description,
    String? notes,
    DateTime? transactionDate,
  }) async {
    final response = await _dio.patch(
      '/transactions/$id',
      data: {
        if (amount != null) 'amount': amount,
        if (accountId != null) 'account_id': accountId,
        if (categoryId != null) 'category_id': categoryId,
        if (description != null) 'description': description,
        if (notes != null) 'notes': notes,
        if (transactionDate != null) 'transaction_date': _isoDate(transactionDate),
      },
    );
    return Transaction.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> delete(String id) async {
    await _dio.delete('/transactions/$id');
  }

  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
