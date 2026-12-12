import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

class TransfersApi {
  final Dio _dio;
  TransfersApi(this._dio);

  Future<void> create({
    required String fromAccountId,
    required String toAccountId,
    required String amount,
    String? description,
    required DateTime transferDate,
  }) async {
    await _dio.post(
      '/transfers',
      data: {
        'from_account_id': fromAccountId,
        'to_account_id': toAccountId,
        'amount': amount,
        if (description != null && description.isNotEmpty) 'description': description,
        'transfer_date':
            '${transferDate.year.toString().padLeft(4, '0')}-${transferDate.month.toString().padLeft(2, '0')}-${transferDate.day.toString().padLeft(2, '0')}',
      },
      options: Options(headers: {'Idempotency-Key': const Uuid().v4()}),
    );
  }
}
