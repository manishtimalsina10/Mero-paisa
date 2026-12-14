import '../models/models.dart';
import '../repositories/repositories.dart';
import 'in_memory_database.dart';

/// Fake session: no real authentication and no network. Any well-formed
/// email with a password of 8+ characters signs in. Passwords are never
/// stored.
class InMemorySessionRepository implements SessionRepository {
  InMemorySessionRepository(this._db);

  final InMemoryDatabase _db;

  @override
  Stream<AppSession> watchSession() => _db.watch(() => _db.session);

  @override
  AppSession get current => _db.session;

  @override
  Future<AppSession> restore() async => _db.session;

  @override
  Future<AppSession> startGuestSession() async {
    if (_db.session.isGuest) return _db.session;
    final now = _db.now();
    return _set(AppSession.guest(UserProfile(
      id: newId(),
      fullName: 'Guest',
      isGuest: true,
      createdAt: now,
      updatedAt: now,
    )));
  }

  @override
  Future<AppSession> signIn({required String email, required String password}) async {
    await _db.simulateLatency();
    final normalized = _validCredentials(email, password);
    return _becomeSignedIn(email: normalized, fullName: normalized.split('@').first);
  }

  @override
  Future<AppSession> register({required String fullName, required String email, required String password}) async {
    await _db.simulateLatency();
    final normalized = _validCredentials(email, password);
    final name = fullName.trim();
    if (name.isEmpty) {
      throw const RepositoryException(RepositoryErrorCode.validation, 'Full name is required.');
    }
    return _becomeSignedIn(email: normalized, fullName: name);
  }

  @override
  Future<void> signOut() async {
    _set(const AppSession.signedOut());
  }

  @override
  Future<void> discardGuestData() async {
    if (!_db.session.isGuest) {
      throw const RepositoryException(RepositoryErrorCode.notAllowed, 'Only a guest can discard local data.');
    }
    _db.accounts.clear();
    _db.transactions.clear();
    _db.categories.removeWhere((_, c) => !c.isSystem);
    _set(const AppSession.signedOut());
  }

  @override
  Future<UserProfile> updateProfile({
    String? fullName,
    AppLanguage? language,
    AppCalendar? calendar,
    ThemePreference? theme,
  }) async {
    final user = _db.session.user;
    if (user == null) {
      throw const RepositoryException(RepositoryErrorCode.notAllowed, 'Not signed in.');
    }
    final updated = user.copyWith(
      fullName: fullName?.trim(),
      language: language,
      calendar: calendar,
      theme: theme,
      updatedAt: _db.now(),
      syncStatus: user.isGuest ? SyncStatus.pending : SyncStatus.synced,
    );
    _set(user.isGuest ? AppSession.guest(updated) : AppSession.signedIn(updated));
    return updated;
  }

  /// Simulates "sign in to sync": guest data is kept and marked synced.
  AppSession _becomeSignedIn({required String email, required String fullName}) {
    final now = _db.now();
    final previous = _db.session.user;
    if (_db.session.isGuest) _markAllSynced();
    return _set(AppSession.signedIn(UserProfile(
      id: deterministicId('fake-user/$email'),
      fullName: fullName,
      email: email,
      isGuest: false,
      language: previous?.language ?? AppLanguage.en,
      calendar: previous?.calendar ?? AppCalendar.ad,
      theme: previous?.theme ?? ThemePreference.system,
      createdAt: now,
      updatedAt: now,
      syncStatus: SyncStatus.synced,
    )));
  }

  void _markAllSynced() {
    _db.accounts.updateAll((_, a) => a.copyWith(syncStatus: SyncStatus.synced));
    _db.categories.updateAll((_, c) => c.copyWith(syncStatus: SyncStatus.synced));
    _db.transactions.updateAll((_, t) => t.copyWith(syncStatus: SyncStatus.synced));
  }

  String _validCredentials(String email, String password) {
    final normalized = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalized)) {
      throw const RepositoryException(RepositoryErrorCode.validation, 'Enter a valid email.');
    }
    if (password.length < 8) {
      throw const RepositoryException(RepositoryErrorCode.validation, 'Password must be at least 8 characters.');
    }
    return normalized;
  }

  AppSession _set(AppSession session) {
    _db.session = session;
    _db.notifyChanged();
    return session;
  }
}
