import '../domain/user.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

/// `unknown` is the splash/bootstrap state while we check for a stored
/// token; GoRouter's redirect treats it as "don't redirect yet".
class AuthState {
  final AuthStatus status;
  final User? user;

  const AuthState({required this.status, this.user});

  const AuthState.unknown() : this(status: AuthStatus.unknown);
  const AuthState.unauthenticated() : this(status: AuthStatus.unauthenticated);
  const AuthState.authenticated(User user) : this(status: AuthStatus.authenticated, user: user);
}
