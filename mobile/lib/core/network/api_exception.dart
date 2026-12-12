import 'package:dio/dio.dart';

/// Normalizes any failure from the API into one shape the UI layer can
/// render directly, instead of every screen having to unpack [DioException].
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  factory ApiException.fromDioException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionError:
        // TEMPORARY: appending the raw error so testers can screenshot it
        // back to us -- this is an active bug investigation, remove the
        // "(...)" suffix once the real cause is found and fixed.
        return ApiException('Could not reach the server. Check your connection and try again. (${e.error})');
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        // The free hosting tier this app talks to can take up to a minute to
        // wake up after being idle -- a plain "something went wrong" here
        // would be actively misleading, since retrying (rather than giving
        // up) is usually exactly the right move.
        return ApiException('The server is taking longer than usual to respond. Please try again in a moment. (${e.type})');
      default:
        break;
    }

    final response = e.response;
    if (response != null) {
      return ApiException(_messageFromResponseBody(response.data), statusCode: response.statusCode);
    }

    return const ApiException('Something went wrong. Please try again.');
  }

  static String _messageFromResponseBody(dynamic data) {
    if (data is Map && data['detail'] != null) {
      final detail = data['detail'];
      if (detail is String) return detail;
      // FastAPI validation errors (422) send `detail` as a list of
      // {"msg": ..., "loc": [...]} objects rather than a plain string.
      if (detail is List && detail.isNotEmpty) {
        final messages = detail
            .map((e) => e is Map && e['msg'] is String ? e['msg'] as String : null)
            .whereType<String>()
            .toList();
        if (messages.isNotEmpty) return messages.join(' ');
      }
    }
    return 'Something went wrong. Please try again.';
  }

  @override
  String toString() => message;
}
