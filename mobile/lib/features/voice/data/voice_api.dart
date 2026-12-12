import 'package:dio/dio.dart';

import '../domain/parsed_transaction.dart';

class VoiceApi {
  final Dio _dio;
  VoiceApi(this._dio);

  Future<ParsedTransaction> parse(String text) async {
    final response = await _dio.post('/voice/parse', data: {'text': text});
    return ParsedTransaction.fromJson(response.data as Map<String, dynamic>);
  }
}
