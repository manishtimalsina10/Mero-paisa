import '../../../features/auth/data/auth_api.dart';
import '../../../features/auth/domain/user.dart';
import '../../models/models.dart';
import 'remote_errors.dart';

class AuthTokens {
  final String accessToken;
  final String refreshToken;
  const AuthTokens({required this.accessToken, required this.refreshToken});
}

/// The account endpoints the session repository needs. Every failure is a
/// `RepositoryException`, or `SessionUnauthorized` when an authenticated
/// call finds the session gone.
abstract class AuthRemote {
  /// Wrong credentials -> `RepositoryException(validation)`.
  Future<AuthTokens> login({required String email, required String password});

  /// Email already used -> `RepositoryException(conflict)`.
  Future<void> register({required String fullName, required String email, required String password});

  /// The signed-in user's profile.
  Future<UserProfile> me();

  /// Revokes [refreshToken] on the server.
  Future<void> logout({required String refreshToken});

  Future<UserProfile> updatePreferences({AppLanguage? language, AppCalendar? calendar, ThemePreference? theme});
}

/// [AuthRemote] over the existing Dio-based [AuthApi].
class ApiAuthRemote implements AuthRemote {
  ApiAuthRemote(this._api, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final AuthApi _api;
  final DateTime Function() _clock;

  @override
  Future<AuthTokens> login({required String email, required String password}) async {
    try {
      final (access, refresh) = await _api.login(email: email, password: password);
      return AuthTokens(accessToken: access, refreshToken: refresh);
    } catch (e) {
      throw remoteError(e, unauthorizedIsSession: false);
    }
  }

  @override
  Future<void> register({required String fullName, required String email, required String password}) async {
    try {
      await _api.register(email: email, password: password, fullName: fullName);
    } catch (e) {
      throw remoteError(e, unauthorizedIsSession: false);
    }
  }

  @override
  Future<UserProfile> me() async {
    try {
      return profileFromServer(await _api.getMe(), now: _clock());
    } catch (e) {
      throw remoteError(e);
    }
  }

  @override
  Future<void> logout({required String refreshToken}) async {
    try {
      await _api.logout(refreshToken: refreshToken);
    } catch (e) {
      throw remoteError(e);
    }
  }

  @override
  Future<UserProfile> updatePreferences({AppLanguage? language, AppCalendar? calendar, ThemePreference? theme}) async {
    try {
      final user = await _api.updatePreferences(
        preferredLanguage: language?.name,
        preferredCalendar: calendar?.name.toUpperCase(),
        theme: theme?.name,
      );
      return profileFromServer(user, now: _clock());
    } catch (e) {
      throw remoteError(e);
    }
  }

  /// The server's user (strings like "AD"/"ne") as a [UserProfile].
  static UserProfile profileFromServer(User user, {required DateTime now}) => UserProfile(
        id: user.id,
        fullName: user.fullName,
        email: user.email,
        isGuest: false,
        language: AppLanguage.values.firstWhere((l) => l.name == user.preferredLanguage, orElse: () => AppLanguage.en),
        calendar: AppCalendar.values.firstWhere(
          (c) => c.name == user.preferredCalendar.toLowerCase(),
          orElse: () => AppCalendar.ad,
        ),
        theme: ThemePreference.values.firstWhere((t) => t.name == user.theme, orElse: () => ThemePreference.system),
        createdAt: now.toUtc(),
        updatedAt: now.toUtc(),
        syncStatus: SyncStatus.synced,
      );
}
