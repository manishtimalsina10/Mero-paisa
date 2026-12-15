import 'dart:async';

import '../../models/models.dart';
import '../../repositories/repositories.dart';
import '../../sources/local/local_data_source.dart';
import '../../sources/local/local_snapshot.dart';
import '../../sources/local/token_store.dart';
import '../../sources/remote/auth_remote.dart';
import '../../sources/remote/remote_errors.dart';
import 'pending_changes_uploader.dart';

/// The one place that knows who is using the app.
///
/// * The session (mode + profile) is stored with the data in
///   [LocalDataSource], so restoring it at start-up never needs the network.
/// * Tokens live only in [TokenStore] (the OS keystore).
/// * The data on the device always belongs to one owner: the guest, or one
///   signed-in account. Switching owner never mixes data:
///   - guest -> sign in: the guest's records are uploaded into the account
///     first (via [PendingChangesUploader]); if that fails, nothing changes.
///   - signed-in -> sign out: unsynced changes are uploaded first, then the
///     device copy is wiped.
///   - session expired: data and profile are kept, so signing back in as the
///     same account loses nothing; a different account starts clean.
class AppSessionRepository implements SessionRepository {
  AppSessionRepository({
    required LocalDataSource local,
    required AuthRemote remote,
    required TokenStore tokens,
    required PendingChangesUploader uploader,
    DateTime Function()? clock,
  })  : _localSource = local,
        _authRemote = remote,
        _tokenStore = tokens,
        _pendingUploader = uploader,
        _clock = clock ?? DateTime.now;

  final LocalDataSource _localSource;
  final AuthRemote _authRemote;
  final TokenStore _tokenStore;
  final PendingChangesUploader _pendingUploader;
  final DateTime Function() _clock;

  AppSession _current = const AppSession.signedOut();
  final _changes = StreamController<AppSession>.broadcast();
  Future<AppSession>? _restoring;

  DateTime _now() => _clock().toUtc();

  @override
  AppSession get current => _current;

  /// Emits once [restore] has finished (so the app can show a splash screen
  /// until then instead of flashing the login screen), then on every change.
  @override
  Stream<AppSession> watchSession() {
    late final StreamController<AppSession> controller;
    StreamSubscription<AppSession>? sub;
    controller = StreamController<AppSession>(
      onListen: () async {
        try {
          await restore();
        } catch (error, stack) {
          if (!controller.isClosed) controller.addError(error, stack);
          return;
        }
        if (controller.isClosed) return;
        controller.add(_current);
        sub = _changes.stream.listen(controller.add);
      },
      onCancel: () async {
        await sub?.cancel();
        await controller.close();
      },
    );
    return controller.stream;
  }

  // ---- start-up ----------------------------------------------------------

  /// Runs once; later calls return the same result.
  @override
  Future<AppSession> restore() => _restoring ??= _restore();

  Future<AppSession> _restore() async {
    final snapshot = await _localSource.read();
    final tokens = await _tokenStore.read();
    switch (snapshot.session.mode) {
      case SessionMode.guest:
        return _set(snapshot.session);
      case SessionMode.signedIn:
        if (tokens == null) return _set(const AppSession.signedOut());
        unawaited(_refreshProfileQuietly());
        return _set(snapshot.session);
      case SessionMode.signedOut:
        // Signed in on an older app version: tokens exist but no profile
        // was stored locally yet. Fetch it once.
        if (tokens != null) return _adoptExistingLogin();
        return _set(const AppSession.signedOut());
    }
  }

  Future<AppSession> _adoptExistingLogin() async {
    try {
      final profile = await _authRemote.me();
      await _localSource.write((d) {
        if (_ownerIsOtherAccount(d, profile.id)) _wipe(d);
        d.ensureDefaultCategories(_now());
        d.session = AppSession.signedIn(profile);
      });
      return _set(AppSession.signedIn(profile));
    } on SessionUnauthorized {
      await _tokenStore.clear();
      return _set(const AppSession.signedOut());
    } on RepositoryException {
      // Offline on the first start after updating: show sign-in for now, keep
      // the tokens, and try again next start.
      return _set(const AppSession.signedOut());
    }
  }

  Future<void> _refreshProfileQuietly() async {
    try {
      final fresh = await _authRemote.me();
      await _localSource.write((d) {
        final mine = d.user;
        if (d.sessionMode != SessionMode.signedIn || mine == null || mine.id != fresh.id) return;
        // Local preference edits not yet uploaded win over the server's copy.
        d.user = mine.syncStatus == SyncStatus.synced ? fresh : mine.copyWith(email: fresh.email);
      });
      final user = (await _localSource.read()).user;
      if (_current.isSignedIn && user != null) _set(AppSession.signedIn(user));
    } on SessionUnauthorized {
      await expireSession();
    } catch (_) {
      // Offline or server trouble: the stored profile is fine for now.
    }
  }

  // ---- guest -------------------------------------------------------------

  @override
  Future<AppSession> startGuestSession() async {
    await restore();
    if (_current.isSignedIn) {
      throw const RepositoryException(RepositoryErrorCode.notAllowed, 'Sign out before continuing as a guest.');
    }
    final now = _now();
    final session = await _localSource.write((d) {
      final previous = d.user;
      if (previous != null && !previous.isGuest) {
        // Data left by an expired account session.
        if (_hasPending(d)) {
          throw const RepositoryException(
            RepositoryErrorCode.notAllowed,
            'You have changes that are not synced yet. Sign in again to keep them.',
          );
        }
        _wipe(d);
      }
      d.ensureDefaultCategories(now);
      final guest = d.user?.isGuest == true
          ? d.user!
          : UserProfile(id: newId(), fullName: 'Guest', isGuest: true, createdAt: now, updatedAt: now);
      d.session = AppSession.guest(guest);
      return d.session;
    });
    return _set(session);
  }

  @override
  Future<void> discardGuestData() async {
    await restore();
    if (!_current.isGuest) {
      throw const RepositoryException(RepositoryErrorCode.notAllowed, 'Only a guest can discard local data.');
    }
    await _localSource.clear();
    _set(const AppSession.signedOut());
  }

  // ---- account -----------------------------------------------------------

  @override
  Future<AppSession> signIn({required String email, required String password}) async {
    await restore();
    final cleanEmail = _validEmail(email);
    if (password.isEmpty) {
      throw const RepositoryException(RepositoryErrorCode.validation, 'Enter your password.');
    }
    final tokens = await _authRemote.login(email: cleanEmail, password: password);
    return _completeSignIn(tokens);
  }

  @override
  Future<AppSession> register({required String fullName, required String email, required String password}) async {
    await restore();
    final name = fullName.trim();
    final cleanEmail = _validEmail(email);
    if (name.isEmpty) throw const RepositoryException(RepositoryErrorCode.validation, 'Full name is required.');
    if (password.length < 8) {
      throw const RepositoryException(RepositoryErrorCode.validation, 'Password must be at least 8 characters.');
    }
    await _authRemote.register(fullName: name, email: cleanEmail, password: password);
    final tokens = await _authRemote.login(email: cleanEmail, password: password);
    return _completeSignIn(tokens);
  }

  /// Saves the tokens, loads the profile, and moves any guest data into the
  /// account. Any failure undoes the sign-in and leaves the device as it was.
  Future<AppSession> _completeSignIn(AuthTokens tokens) async {
    await _tokenStore.save(tokens);
    try {
      final profile = await _authRemote.me();
      final before = await _localSource.read();
      final guestData = before.user?.isGuest == true && _hasUserData(before);
      if (guestData) {
        await _pendingUploader.uploadPending();
      }
      final session = await _localSource.write((d) {
        if (_ownerIsOtherAccount(d, profile.id)) _wipe(d);
        d.ensureDefaultCategories(_now());
        // The account's own profile and preferences replace the guest's.
        d.session = AppSession.signedIn(profile);
        return d.session;
      });
      return _set(session);
    } catch (error) {
      await _tokenStore.clear();
      unawaited(_authRemote.logout(refreshToken: tokens.refreshToken).catchError((_) {}));
      if (error is SessionUnauthorized) {
        throw RepositoryException(RepositoryErrorCode.validation, error.message);
      }
      if (error is RepositoryException) {
        if (error.code == RepositoryErrorCode.network) {
          throw RepositoryException(
            RepositoryErrorCode.network,
            "Signed in, but your data couldn't be synced (${error.message}). "
            "It's still saved on this device. Please try again.",
          );
        }
        rethrow;
      }
      throw RepositoryException(
        RepositoryErrorCode.network,
        "Signed in, but your data couldn't be synced. It's still saved on this device. Please try again.",
      );
    }
  }

  @override
  Future<void> signOut() async {
    await restore();
    if (_current.isGuest) {
      // A guest's data stays; continuing as guest later resumes it.
      await _localSource.write((d) => d.sessionMode = SessionMode.signedOut);
      _set(const AppSession.signedOut());
      return;
    }
    if (!_current.isSignedIn) return;

    if (_hasPending(await _localSource.read())) {
      try {
        await _pendingUploader.uploadPending();
      } on SessionUnauthorized {
        await expireSession();
        rethrow;
      } catch (_) {
        throw const RepositoryException(
          RepositoryErrorCode.network,
          "Some changes aren't synced yet. Connect to the internet and try again, so they aren't lost.",
        );
      }
    }
    final tokens = await _tokenStore.read();
    if (tokens != null) {
      try {
        await _authRemote.logout(refreshToken: tokens.refreshToken);
      } catch (_) {
        // The token is cleared locally either way; the server copy expires.
      }
    }
    await _tokenStore.clear();
    await _localSource.clear();
    _set(const AppSession.signedOut());
  }

  /// Called when the server rejects the session and refreshing failed. The
  /// tokens go, but the data and profile stay so nothing unsynced is lost.
  Future<void> expireSession() async {
    await _tokenStore.clear();
    await _localSource.write((d) {
      if (d.sessionMode == SessionMode.signedIn) d.sessionMode = SessionMode.signedOut;
    });
    _set(const AppSession.signedOut());
  }

  @override
  Future<UserProfile> updateProfile({
    String? fullName,
    AppLanguage? language,
    AppCalendar? calendar,
    ThemePreference? theme,
  }) async {
    await restore();
    final name = fullName?.trim();
    if (name != null && name.isEmpty) {
      throw const RepositoryException(RepositoryErrorCode.validation, 'Full name is required.');
    }
    final updated = await _localSource.write((d) {
      final user = d.user;
      if (user == null || d.sessionMode == SessionMode.signedOut) {
        throw const RepositoryException(RepositoryErrorCode.notAllowed, 'No one is signed in.');
      }
      final next = user.copyWith(
        fullName: name,
        language: language,
        calendar: calendar,
        theme: theme,
        updatedAt: _now(),
        syncStatus: SyncStatus.pending,
      );
      d.user = next;
      return next;
    });
    _set(updated.isGuest ? AppSession.guest(updated) : AppSession.signedIn(updated));

    // Signed in: push preferences now if possible; offline they stay pending
    // and are uploaded with the next sync. (The API has no name endpoint, so
    // a changed name also stays pending.)
    if (!updated.isGuest && (language != null || calendar != null || theme != null)) {
      try {
        await _authRemote.updatePreferences(language: language, calendar: calendar, theme: theme);
        if (name == null) {
          final synced = await _localSource.write((d) {
            final user = d.user;
            if (user == null || user.updatedAt != updated.updatedAt) return user;
            return d.user = user.copyWith(syncStatus: SyncStatus.synced);
          });
          if (synced != null) {
            _set(AppSession.signedIn(synced));
            return synced;
          }
        }
      } on SessionUnauthorized {
        await expireSession();
      } catch (_) {
        // Stays pending.
      }
    }
    return updated;
  }

  // ---- helpers -----------------------------------------------------------

  AppSession _set(AppSession session) {
    _current = session;
    if (!_changes.isClosed) _changes.add(session);
    return session;
  }

  static String _validEmail(String email) {
    final clean = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(clean)) {
      throw const RepositoryException(RepositoryErrorCode.validation, 'Enter a valid email.');
    }
    return clean;
  }

  /// Accounts, transactions or custom categories exist on the device.
  static bool _hasUserData(LocalSnapshot s) =>
      s.accounts.isNotEmpty || s.transactions.isNotEmpty || s.categories.values.any((c) => !c.isSystem);

  static bool _hasPending(LocalSnapshot s) =>
      s.accounts.values.any((a) => a.syncStatus != SyncStatus.synced) ||
      s.transactions.values.any((t) => t.syncStatus != SyncStatus.synced) ||
      s.categories.values.any((c) => !c.isSystem && c.syncStatus != SyncStatus.synced);

  static bool _ownerIsOtherAccount(LocalSnapshot s, String accountId) {
    final owner = s.user;
    return owner != null && !owner.isGuest && owner.id != accountId;
  }

  /// Removes all records (the session is set by the caller).
  static void _wipe(LocalSnapshot d) {
    d.accounts.clear();
    d.transactions.clear();
    d.categories.clear();
    d.remoteIds.clear();
    d.syncErrors.clear();
    d.user = null;
    d.sessionMode = SessionMode.signedOut;
  }
}
