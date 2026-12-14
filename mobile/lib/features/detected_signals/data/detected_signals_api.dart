import 'package:dio/dio.dart';

import '../domain/detected_signal.dart';

class DetectedSignalsApi {
  final Dio _dio;
  DetectedSignalsApi(this._dio);

  Future<DetectedSignal> ingest({
    required String source,
    required String senderIdentifier,
    required String rawText,
    required DateTime detectedAt,
  }) async {
    final response = await _dio.post(
      '/detected-signals',
      data: {
        'source': source,
        'sender_identifier': senderIdentifier,
        'raw_text': rawText,
        'detected_at': detectedAt.toUtc().toIso8601String(),
      },
    );
    return DetectedSignal.fromJson(response.data as Map<String, dynamic>);
  }

  Future<List<DetectedSignal>> listPending() async {
    final response = await _dio.get('/detected-signals');
    return (response.data as List).map((e) => DetectedSignal.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> confirmAsTransaction({
    required String signalId,
    required String accountId,
    required String categoryId,
    String? description,
  }) {
    return _dio.post(
      '/detected-signals/$signalId/confirm-transaction',
      data: {'account_id': accountId, 'category_id': categoryId, if (description != null) 'description': description},
    );
  }

  Future<void> confirmAsTransfer({
    required String signalId,
    required String fromAccountId,
    required String toAccountId,
    String? description,
  }) {
    return _dio.post(
      '/detected-signals/$signalId/confirm-transfer',
      data: {
        'from_account_id': fromAccountId,
        'to_account_id': toAccountId,
        if (description != null) 'description': description,
      },
    );
  }

  Future<void> dismiss(String signalId) {
    return _dio.post('/detected-signals/$signalId/dismiss');
  }
}
