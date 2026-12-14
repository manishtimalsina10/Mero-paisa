import '../domain/user.dart';

enum AuthStatus {
  /// Splash/bootstrap state while checking for a stored token; GoRouter's
  /// redirect treats this as "don't redirect yet".
  unknown,
  authenticated,

  /// The user explicitly logged out, or the server confirmed (with a real
  /// 401 on the refresh call itself) that the session is genuinely invalid.
  unauthenticated,

  /// Bootstrap couldn't reach the server (offline, timeout, the backend's
  /// free-tier host waking up from a cold start, a 5xx, ...). The stored
  /// session is presumably still valid -- this is NOT a logout, just a
  /// retryable failure to confirm it, so the UI should offer a retry
  /// instead of silently dropping the user back to the login screen.
  bootstrapFailed,

  /// Offline guest session: everything is read from and written to the
  /// on-device guest store, and the network is never touched. Restored at
  /// startup from local storage alone -- no token, no server check.
  guest,
}

class AuthState {
  final AuthStatus status;
  final User? user;

  const AuthState({required this.status, this.user});

  const AuthState.unknown() : this(status: AuthStatus.unknown);
  const AuthState.unauthenticated() : this(status: AuthStatus.unauthenticated);
  const AuthState.authenticated(User user) : this(status: AuthStatus.authenticated, user: user);
  const AuthState.bootstrapFailed() : this(status: AuthStatus.bootstrapFailed);
  const AuthState.guest(User user) : this(status: AuthStatus.guest, user: user);

  bool get isGuest => status == AuthStatus.guest;
}
