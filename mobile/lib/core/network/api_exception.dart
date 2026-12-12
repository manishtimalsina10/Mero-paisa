import 'package:dio/dio.dart';

/// Normalizes any failure from the API into one shape the UI layer can
/// render directly, instead of every screen having to unpack [DioException].
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  factory ApiException.fromDioException(DioException e) {
    if (e.type == DioExceptionType.connectionError || e.type == DioExceptionType.connectionTimeout) {
      return const ApiException('Could not reach the server. Check your connection and try again.');
    }

    final response = e.response;
    if (response != null) {
      final data = response.data;
      String message = 'Something went wrong. Please try again.';
      if (data is Map && data['detail'] != null) {
        final detail = data['detail'];
        message = detail is String ? detail : detail.toString();
      }
      return ApiException(message, statusCode: response.statusCode);
    }

    return const ApiException('Something went wrong. Please try again.');
  }

  @override
  String toString() => message;
}
