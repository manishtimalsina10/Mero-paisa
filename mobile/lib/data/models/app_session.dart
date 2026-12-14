import 'user_profile.dart';

enum SessionMode {
  /// No one is using the app yet: show the login screen.
  signedOut,

  /// Offline guest: all data lives on this device, nothing is sent anywhere.
  guest,

  /// Signed in to an account: data is kept on the device and synced.
  signedIn,
}

/// Who is using the app right now. The single source of truth for the
/// session; screens and the router read it, they never inspect tokens.
class AppSession {
  final SessionMode mode;

  /// Null only when [mode] is [SessionMode.signedOut].
  final UserProfile? user;

  const AppSession.signedOut()
      : mode = SessionMode.signedOut,
        user = null;

  const AppSession.guest(UserProfile this.user) : mode = SessionMode.guest;

  const AppSession.signedIn(UserProfile this.user) : mode = SessionMode.signedIn;

  bool get isSignedOut => mode == SessionMode.signedOut;
  bool get isGuest => mode == SessionMode.guest;
  bool get isSignedIn => mode == SessionMode.signedIn;
}
