import '../models/models.dart';

/// Who is using the app: signed out, offline guest, or signed in.
///
/// The only place that knows about tokens, the guest flag and sync. Screens
/// and the router read [watchSession] (or `capabilitiesProvider`) and never
/// check guest mode or tokens themselves.
abstract class SessionRepository {
  /// Emits immediately with the current session, then on every change.
  Stream<AppSession> watchSession();

  /// The latest session, synchronously.
  AppSession get current;

  /// Called once at app start: resumes a saved guest or signed-in session
  /// from the device. Must work offline.
  Future<AppSession> restore();

  /// Starts (or resumes) an offline guest session. Makes no network calls.
  Future<AppSession> startGuestSession();

  /// Signs in. When called from a guest session, the guest's data is
  /// uploaded to the account; if that fails the guest session and its data
  /// are kept and the error is thrown.
  Future<AppSession> signIn({required String email, required String password});

  /// Creates an account, then behaves like [signIn].
  Future<AppSession> register({required String fullName, required String email, required String password});

  /// Ends a signed-in session. A guest's data stays on the device.
  Future<void> signOut();

  /// Deletes all of a guest's data from this device and signs out.
  /// Throws `notAllowed` when not in guest mode.
  Future<void> discardGuestData();

  /// Language, calendar, theme or name; stored locally for a guest.
  Future<UserProfile> updateProfile({
    String? fullName,
    AppLanguage? language,
    AppCalendar? calendar,
    ThemePreference? theme,
  });
}
