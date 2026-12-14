enum RepositoryErrorCode {
  /// No record with that id (soft-deleted records count as missing).
  notFound,

  /// Input is invalid: bad amount, wrong category kind, empty name, ...
  validation,

  /// The change would take an account below zero.
  insufficientBalance,

  /// Clashes with existing data, e.g. a duplicate category name.
  conflict,

  /// Not allowed for this record or session, e.g. archiving a built-in
  /// category or a server-only action in guest mode.
  notAllowed,

  /// The server could not be reached or failed (signed-in only).
  network,
}

/// The one error type repositories throw. Screens show [message] to the user
/// and may branch on [code]; they never see Dio or storage errors.
class RepositoryException implements Exception {
  final RepositoryErrorCode code;
  final String message;

  const RepositoryException(this.code, this.message);

  @override
  String toString() => 'RepositoryException(${code.name}): $message';
}
