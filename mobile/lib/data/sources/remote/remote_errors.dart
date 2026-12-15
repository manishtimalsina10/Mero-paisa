import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import '../../repositories/repository_exception.dart';

/// The server rejected the session itself (401/403 on an authenticated
/// call after the token refresh already failed). The session repository
/// reacts by expiring the session; screens never see this type.
class SessionUnauthorized implements Exception {
  final String message;
  const SessionUnauthorized([this.message = 'Your session has expired. Please sign in again.']);

  @override
  String toString() => 'SessionUnauthorized: $message';
}

/// Converts any failure from a server call into a [RepositoryException].
///
/// [unauthorizedIsSession]: true for calls made with a session (a 401 then
/// means the session is gone -> [SessionUnauthorized]); false for login,
/// where a 401 just means wrong credentials.
Object remoteError(Object error, {bool unauthorizedIsSession = true}) {
  if (error is RepositoryException || error is SessionUnauthorized) return error;
  if (error is! DioException) {
    return RepositoryException(RepositoryErrorCode.network, 'Something went wrong. Please try again.');
  }
  final api = ApiException.fromDioException(error);
  final status = api.statusCode;
  if (status == null || status >= 500) return RepositoryException(RepositoryErrorCode.network, api.message);
  if (status == 401 || status == 403) {
    return unauthorizedIsSession
        ? SessionUnauthorized(api.message)
        : RepositoryException(RepositoryErrorCode.validation, api.message);
  }
  if (status == 404) return RepositoryException(RepositoryErrorCode.notFound, api.message);
  if (status == 409) return RepositoryException(RepositoryErrorCode.conflict, api.message);
  if (api.message.startsWith('Insufficient balance')) {
    return RepositoryException(RepositoryErrorCode.insufficientBalance, api.message);
  }
  return RepositoryException(RepositoryErrorCode.validation, api.message);
}
