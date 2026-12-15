import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mero_paisa/data/impl/local/local_accounts_repository.dart';
import 'package:mero_paisa/data/impl/session/app_session_repository.dart';
import 'package:mero_paisa/data/impl/session/pending_changes_uploader.dart';
import 'package:mero_paisa/data/models/models.dart';
import 'package:mero_paisa/data/repositories/repositories.dart';
import 'package:mero_paisa/data/sources/local/local_data_source.dart';
import 'package:mero_paisa/data/sources/local/token_store.dart';
import 'package:mero_paisa/data/sources/remote/auth_remote.dart';
import 'package:mero_paisa/data/sources/remote/remote_errors.dart';

import 'repository_conformance.dart' show throwsRepo;

final _now = DateTime.utc(2026, 12, 15, 5);

UserProfile _account(String id, String email) => UserProfile(
      id: id,
      fullName: email.split('@').first,
      email: email,
      isGuest: false,
      calendar: AppCalendar.bs,
      createdAt: _now,
      updatedAt: _now,
      syncStatus: SyncStatus.synced,
    );

/// Stand-in server: two accounts, switchable offline / session-revoked.
class FakeAuthRemote implements AuthRemote {
  final calls = <String>[];
  bool offline = false;
  bool sessionRevoked = false;
  String? signedInEmail;
  final accounts = <String, (String, UserProfile)>{
    'ram@example.com': ('password123', _account('acct-ram', 'ram@example.com')),
    'sita@example.com': ('password456', _account('acct-sita', 'sita@example.com')),
  };

  void _network() {
    if (offline) throw const RepositoryException(RepositoryErrorCode.network, 'Could not reach the server.');
  }

  @override
  Future<AuthTokens> login({required String email, required String password}) async {
    calls.add('login $email');
    _network();
    final entry = accounts[email];
    if (entry == null || entry.$1 != password) {
      throw const RepositoryException(RepositoryErrorCode.validation, 'Incorrect email or password');
    }
    signedInEmail = email;
    sessionRevoked = false;
    return AuthTokens(accessToken: 'access-$email', refreshToken: 'refresh-$email');
  }

  @override
  Future<void> register({required String fullName, required String email, required String password}) async {
    calls.add('register $email');
    _network();
    if (accounts.containsKey(email)) {
      throw const RepositoryException(RepositoryErrorCode.conflict, 'An account with this email already exists');
    }
    accounts[email] = (password, _account('acct-$fullName', email).copyWith(fullName: fullName));
  }

  @override
  Future<UserProfile> me() async {
    calls.add('me');
    _network();
    if (sessionRevoked || signedInEmail == null) throw const SessionUnauthorized();
    return accounts[signedInEmail]!.$2;
  }

  @override
  Future<void> logout({required String refreshToken}) async {
    calls.add('logout');
    _network();
  }

  @override
  Future<UserProfile> updatePreferences({AppLanguage? language, AppCalendar? calendar, ThemePreference? theme}) async {
    calls.add('preferences');
    _network();
    final (pw, profile) = accounts[signedInEmail]!;
    final updated = profile.copyWith(language: language, calendar: calendar, theme: theme);
    accounts[signedInEmail!] = (pw, updated);
    return updated;
  }
}

class FakeTokenStore implements TokenStore {
  AuthTokens? tokens;

  @override
  Future<AuthTokens?> read() async => tokens;

  @override
  Future<void> save(AuthTokens t) async => tokens = t;

  @override
  Future<void> clear() async => tokens = null;
}

/// Marks everything synced, like the real uploader will; can be told to fail.
class FakeUploader implements PendingChangesUploader {
  FakeUploader(this.local);
  final LocalDataSource local;
  int calls = 0;
  bool fail = false;

  @override
  Future<void> uploadPending() async {
    calls++;
    if (fail) throw const RepositoryException(RepositoryErrorCode.network, 'Could not reach the server.');
    await local.write((d) {
      d.accounts.updateAll((_, a) => a.copyWith(syncStatus: SyncStatus.synced));
      d.transactions.updateAll((_, t) => t.copyWith(syncStatus: SyncStatus.synced));
      d.categories.updateAll((_, c) => c.copyWith(syncStatus: SyncStatus.synced));
    });
  }
}

void main() {
  late Directory dir;
  late FakeAuthRemote remote;
  late FakeTokenStore tokens;
  late FileLocalDataSource local;
  late FakeUploader uploader;

  AppSessionRepository build() => AppSessionRepository(
        local: local,
        remote: remote,
        tokens: tokens,
        uploader: uploader,
        clock: () => _now,
      );

  /// Simulates killing and reopening the app: new data source and repository
  /// over the same files and keystore.
  AppSessionRepository restart() {
    local = FileLocalDataSource(directory: () async => dir, clock: () => _now);
    uploader = FakeUploader(local);
    return build();
  }

  Future<Account> addAccount(String name, int paisa) =>
      LocalAccountsRepository(local, clock: () => _now).create(name: name, type: AccountType.cash, openingBalancePaisa: paisa);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('session_repo_test');
    remote = FakeAuthRemote();
    tokens = FakeTokenStore();
  });

  tearDown(() async {
    await local.close();
    await dir.delete(recursive: true);
  });

  group('start-up', () {
    test('a fresh install restores to signed out, after restore finishes', () async {
      final repo = restart();
      final emitted = <SessionMode>[];
      final sub = repo.watchSession().listen((s) => emitted.add(s.mode));
      await pumpEventQueue();
      expect(emitted, [SessionMode.signedOut]);
      expect(remote.calls, isEmpty);
      await sub.cancel();
    });

    test('a guest session comes back after a restart with no network calls', () async {
      final guest = await restart().startGuestSession();
      await addAccount('Cash', 50000);
      remote.offline = true;

      final restored = await restart().restore();
      expect(restored.isGuest, isTrue);
      expect(restored.user!.id, guest.user!.id);
      expect((await local.read()).accounts, hasLength(1));
      expect(remote.calls, isEmpty);
    });

    test('a signed-in session comes back offline from the stored profile', () async {
      await restart().signIn(email: 'ram@example.com', password: 'password123');
      remote.offline = true;
      final restored = await restart().restore();
      expect(restored.isSignedIn, isTrue);
      expect(restored.user!.email, 'ram@example.com');
    });

    test('a user signed in on the old app version is adopted via /users/me', () async {
      tokens.tokens = const AuthTokens(accessToken: 'a', refreshToken: 'r');
      remote.signedInEmail = 'sita@example.com';
      final restored = await restart().restore();
      expect(restored.isSignedIn, isTrue);
      expect(restored.user!.id, 'acct-sita');
      expect((await local.read()).categories, hasLength(16));
    });

    test('old-version user offline on first start: sign-in shown, tokens kept for next time', () async {
      tokens.tokens = const AuthTokens(accessToken: 'a', refreshToken: 'r');
      remote.offline = true;
      expect((await restart().restore()).isSignedOut, isTrue);
      expect(tokens.tokens, isNotNull);
    });

    test('a revoked session found at start-up expires but keeps the data', () async {
      await restart().signIn(email: 'ram@example.com', password: 'password123');
      await addAccount('Cash', 100);
      remote.sessionRevoked = true;
      final repo = restart();
      expect((await repo.restore()).isSignedIn, isTrue, reason: 'stored profile first');
      // The background profile refresh finds the 401 and expires the session.
      await repo.watchSession().firstWhere((s) => s.isSignedOut).timeout(const Duration(seconds: 5));
      expect(tokens.tokens, isNull);
      expect((await local.read()).accounts, hasLength(1));
    });
  });

  group('guest', () {
    test('starting is offline and seeds the built-in categories', () async {
      remote.offline = true;
      final session = await restart().startGuestSession();
      expect(session.isGuest, isTrue);
      expect(session.user!.fullName, 'Guest');
      expect((await local.read()).categories, hasLength(16));
      expect(remote.calls, isEmpty);
    });

    test('sign out keeps the data; continuing as guest resumes it', () async {
      final repo = restart();
      final first = await repo.startGuestSession();
      await addAccount('Cash', 100);
      await repo.signOut();
      expect(repo.current.isSignedOut, isTrue);
      final again = await repo.startGuestSession();
      expect(again.user!.id, first.user!.id);
      expect((await local.read()).accounts, hasLength(1));
    });

    test('discard deletes everything and is guest-only', () async {
      final repo = restart();
      await expectLater(repo.discardGuestData(), throwsRepo(RepositoryErrorCode.notAllowed));
      await repo.startGuestSession();
      await addAccount('Cash', 100);
      await repo.discardGuestData();
      expect(repo.current.isSignedOut, isTrue);
      final snap = await local.read();
      expect(snap.accounts, isEmpty);
      expect(snap.user, isNull);
    });

    test('preferences are saved on the device', () async {
      final repo = restart();
      await repo.startGuestSession();
      await repo.updateProfile(calendar: AppCalendar.bs, language: AppLanguage.ne);
      expect(remote.calls, isEmpty);
      final restored = await restart().restore();
      expect(restored.user!.calendar, AppCalendar.bs);
      expect(restored.user!.language, AppLanguage.ne);
    });
  });

  group('sign in to sync', () {
    test('uploads guest data, then switches to the account keeping the data', () async {
      final repo = restart();
      await repo.startGuestSession();
      final cash = await addAccount('Cash', 100);
      final session = await repo.signIn(email: ' Ram@Example.com ', password: 'password123');

      expect(uploader.calls, 1);
      expect(session.isSignedIn, isTrue);
      expect(session.user!.id, 'acct-ram');
      expect(tokens.tokens!.accessToken, 'access-ram@example.com');
      final snap = await local.read();
      expect(snap.accounts[cash.id]!.syncStatus, SyncStatus.synced);
      expect(snap.session.isSignedIn, isTrue);
    });

    test('if the upload fails, nothing changes and the guest keeps their data', () async {
      final repo = restart();
      final guest = await repo.startGuestSession();
      await addAccount('Cash', 100);
      uploader.fail = true;

      await expectLater(
        repo.signIn(email: 'ram@example.com', password: 'password123'),
        throwsA(isA<RepositoryException>()
            .having((e) => e.code, 'code', RepositoryErrorCode.network)
            .having((e) => e.message, 'message', contains('still saved on this device'))),
      );
      expect(repo.current.isGuest, isTrue);
      expect(repo.current.user!.id, guest.user!.id);
      expect(tokens.tokens, isNull);
      expect((await local.read()).accounts, hasLength(1));
      expect(remote.calls, contains('logout'), reason: 'the half-made server session is revoked');
    });

    test('wrong password: guest unchanged, no upload', () async {
      final repo = restart();
      await repo.startGuestSession();
      await expectLater(
        repo.signIn(email: 'ram@example.com', password: 'nope'),
        throwsRepo(RepositoryErrorCode.validation),
      );
      expect(repo.current.isGuest, isTrue);
      expect(uploader.calls, 0);
      expect(tokens.tokens, isNull);
    });

    test('a guest with no data signs in without an upload', () async {
      final repo = restart();
      await repo.startGuestSession();
      await repo.signIn(email: 'ram@example.com', password: 'password123');
      expect(uploader.calls, 0);
    });

    test('register checks input locally, then creates and signs in', () async {
      final repo = restart();
      await expectLater(
        repo.register(fullName: 'Hari', email: 'hari@example.com', password: 'short'),
        throwsRepo(RepositoryErrorCode.validation),
      );
      expect(remote.calls, isEmpty);
      await expectLater(
        repo.register(fullName: 'Ram', email: 'ram@example.com', password: 'password123'),
        throwsRepo(RepositoryErrorCode.conflict),
      );
      final session = await repo.register(fullName: 'Hari', email: 'hari@example.com', password: 'password789');
      expect(session.user!.email, 'hari@example.com');
    });
  });

  group('signed in', () {
    test('sign out uploads unsynced changes first, then wipes the device', () async {
      final repo = restart();
      await repo.signIn(email: 'ram@example.com', password: 'password123');
      await addAccount('Cash', 100); // pending
      await repo.signOut();
      expect(uploader.calls, 1);
      expect(remote.calls, contains('logout'));
      expect(tokens.tokens, isNull);
      expect((await local.read()).accounts, isEmpty);
      expect(repo.current.isSignedOut, isTrue);
    });

    test('sign out is refused while unsynced changes cannot be uploaded', () async {
      final repo = restart();
      await repo.signIn(email: 'ram@example.com', password: 'password123');
      await addAccount('Cash', 100);
      uploader.fail = true;
      await expectLater(repo.signOut(), throwsRepo(RepositoryErrorCode.network));
      expect(repo.current.isSignedIn, isTrue);
      expect(tokens.tokens, isNotNull);
      expect((await local.read()).accounts, hasLength(1));
    });

    test('after expiry, the same account gets its data back; another starts clean', () async {
      final repo = restart();
      await repo.signIn(email: 'ram@example.com', password: 'password123');
      final cash = await addAccount('Cash', 100);
      await repo.expireSession();
      expect(repo.current.isSignedOut, isTrue);
      expect(tokens.tokens, isNull);

      await repo.signIn(email: 'ram@example.com', password: 'password123');
      expect((await local.read()).accounts.keys, [cash.id]);

      await repo.expireSession();
      await repo.signIn(email: 'sita@example.com', password: 'password456');
      final snap = await local.read();
      expect(snap.accounts, isEmpty);
      expect(snap.categories, hasLength(16));
      expect(snap.user!.id, 'acct-sita');
    });

    test('guest mode is refused while signed in', () async {
      final repo = restart();
      await repo.signIn(email: 'ram@example.com', password: 'password123');
      await expectLater(repo.startGuestSession(), throwsRepo(RepositoryErrorCode.notAllowed));
    });

    test('an expired account with unsynced changes blocks guest mode', () async {
      final repo = restart();
      await repo.signIn(email: 'ram@example.com', password: 'password123');
      await addAccount('Cash', 100);
      await repo.expireSession();
      await expectLater(repo.startGuestSession(), throwsRepo(RepositoryErrorCode.notAllowed));
    });

    test('preferences sync now when online, stay pending offline', () async {
      final repo = restart();
      await repo.signIn(email: 'ram@example.com', password: 'password123');
      final online = await repo.updateProfile(theme: ThemePreference.dark);
      expect(online.syncStatus, SyncStatus.synced);
      expect(remote.accounts['ram@example.com']!.$2.theme, ThemePreference.dark);

      remote.offline = true;
      final offline = await repo.updateProfile(language: AppLanguage.ne);
      expect(offline.syncStatus, SyncStatus.pending);
      expect(offline.language, AppLanguage.ne);
      expect(repo.current.user!.language, AppLanguage.ne);
    });

    test('watchSession follows every change', () async {
      final repo = restart();
      final modes = <SessionMode>[];
      final sub = repo.watchSession().listen((s) => modes.add(s.mode));
      await pumpEventQueue();
      await repo.startGuestSession();
      await repo.signIn(email: 'ram@example.com', password: 'password123');
      await repo.signOut();
      await pumpEventQueue();
      expect(modes, [SessionMode.signedOut, SessionMode.guest, SessionMode.signedIn, SessionMode.signedOut]);
      await sub.cancel();
    });
  });
}
