import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mero_paisa/core/local/guest_store.dart';
import 'package:mero_paisa/core/local/local_apis.dart';
import 'package:mero_paisa/data/models/models.dart';
import 'package:mero_paisa/data/sources/local/local_data_source.dart';
import 'package:mero_paisa/data/sources/local/local_snapshot.dart';

void main() {
  late Directory dir;
  final fixedNow = DateTime.utc(2026, 12, 14, 4, 15);

  setUp(() async => dir = await Directory.systemTemp.createTemp('local_data_source_test'));
  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  FileLocalDataSource open() => FileLocalDataSource(directory: () async => dir, clock: () => fixedNow);
  File fileNamed(String name) => File('${dir.path}${Platform.pathSeparator}$name');

  Account cash() => Account(
        id: newId(),
        name: 'Cash',
        type: AccountType.cash,
        openingBalancePaisa: 50000,
        balancePaisa: 50000,
        createdAt: fixedNow,
        updatedAt: fixedNow,
      );

  group('storage', () {
    test('starts empty, saves atomically, and survives a restart', () async {
      final source = open();
      expect((await source.read()).accounts, isEmpty);

      final account = cash();
      await source.write((d) => d.accounts[account.id] = account);
      expect(fileNamed(FileLocalDataSource.fileName).existsSync(), isTrue);
      expect(fileNamed('${FileLocalDataSource.fileName}.tmp').existsSync(), isFalse);

      final reopened = await open().read();
      expect(reopened.accounts[account.id]!.toJson(), account.toJson());
    });

    test('a write that throws saves nothing', () async {
      final source = open();
      await expectLater(
        source.write((d) {
          d.accounts['x'] = cash().copyWith(id: 'x');
          throw StateError('validation failed');
        }),
        throwsStateError,
      );
      expect((await source.read()).accounts, isEmpty);
      expect((await open().read()).accounts, isEmpty);
    });

    test('read returns a private copy', () async {
      final source = open();
      final copy = await source.read();
      copy.accounts['x'] = cash();
      expect((await source.read()).accounts, isEmpty);
    });

    test('watch emits immediately, then after every write and clear', () async {
      final source = open();
      final counts = <int>[];
      final sub = source.watch((s) => s.accounts.length).listen(counts.add);
      await pumpEventQueue();
      await source.write((d) => d.accounts['a'] = cash().copyWith(id: 'a'));
      await source.write((d) => d.accounts['b'] = cash().copyWith(id: 'b'));
      await source.clear();
      await pumpEventQueue();
      expect(counts, [0, 1, 2, 0]);
      await sub.cancel();
      expect(fileNamed(FileLocalDataSource.fileName).existsSync(), isFalse);
    });

    test('watch sees every state, in order, even for back-to-back writes', () async {
      final source = open();
      final counts = <int>[];
      final sub = source.watch((s) => s.accounts.length).listen(counts.add);
      await Future.wait([
        for (final id in ['a', 'b', 'c']) source.write((d) => d.accounts[id] = cash().copyWith(id: id)),
      ]);
      await pumpEventQueue();
      expect(counts, [0, 1, 2, 3]);
      await sub.cancel();
    });

    test('session and remote ids round-trip', () async {
      final source = open();
      final user = UserProfile(
        id: newId(),
        fullName: 'Sita',
        isGuest: true,
        calendar: AppCalendar.bs,
        createdAt: fixedNow,
        updatedAt: fixedNow,
      );
      await source.write((d) {
        d.session = AppSession.guest(user);
        d.remoteIds['local'] = 'server';
      });
      final snap = await open().read();
      expect(snap.session.isGuest, isTrue);
      expect(snap.session.user!.calendar, AppCalendar.bs);
      expect(snap.remoteIds, {'local': 'server'});
    });

    test('an unreadable file is kept aside and the app starts empty', () async {
      fileNamed(FileLocalDataSource.fileName).writeAsStringSync('{not json');
      final source = open();
      expect((await source.read()).accounts, isEmpty);
      expect(source.recoveredBackupPath, isNotNull);
      expect(File(source.recoveredBackupPath!).readAsStringSync(), '{not json');
    });

    test('a file from a newer app version is never overwritten', () async {
      final newer = jsonEncode({'version': LocalSnapshot.formatVersion + 1, 'accounts': []});
      fileNamed(FileLocalDataSource.fileName).writeAsStringSync(newer);
      final source = open();
      await expectLater(source.read(), throwsA(isA<UnsupportedLocalDataVersion>()));
      await expectLater(source.write((d) => d.accounts['x'] = cash()), throwsA(isA<UnsupportedLocalDataVersion>()));
      expect(fileNamed(FileLocalDataSource.fileName).readAsStringSync(), newer);
    });

    test('in-memory mode touches no files', () async {
      final source = FileLocalDataSource.inMemory(clock: () => fixedNow);
      await source.write((d) => d.accounts['a'] = cash().copyWith(id: 'a'));
      expect((await source.read()).accounts, hasLength(1));
      expect(dir.listSync(), isEmpty);
    });
  });

  group('migration from the v1 guest file', () {
    /// Builds a real v1 file with today's guest code, the way testers have it.
    Future<Map<String, String>> writeV1GuestFile() async {
      final store = GuestStore(directory: () async => dir);
      await store.startSession();
      await store.updateGuestUser(preferredCalendar: 'BS', theme: 'dark');
      final accounts = LocalAccountsApi(store);
      final categories = LocalCategoriesApi(store);
      final transactions = LocalTransactionsApi(store);

      final wallet = await accounts.create(name: 'eSewa', accountType: 'esewa', openingBalance: '1000');
      final bank = await accounts.create(name: 'Nabil Bank', accountType: 'bank', openingBalance: '5000.50');
      await accounts.archive(bank.id);
      final momo = await categories.create(name: 'Momo', kind: 'expense');
      final salary = (await categories.list(kind: 'income')).firstWhere((c) => c.name == 'Salary');

      final income = await transactions.create(
        type: 'income',
        amount: '250.75',
        accountId: wallet.id,
        categoryId: salary.id,
        transactionDate: DateTime(2026, 12, 1),
        description: 'Freelance',
      );
      await transactions.create(
        type: 'expense',
        amount: '120',
        accountId: wallet.id,
        categoryId: momo.id,
        transactionDate: DateTime(2026, 12, 2),
      );
      // An interrupted "Sign in to sync" had already uploaded the account.
      await store.recordSynced(wallet.id, 'server-account-1');
      await store.recordSynced('archived:${bank.id}', 'done');

      final v1Balance = (await accounts.get(wallet.id)).currentBalance;
      return {'wallet': wallet.id, 'bank': bank.id, 'momo': momo.id, 'income': income.id, 'v1Balance': v1Balance};
    }

    test('converts everything, keeps ids and balances, and retires the old file', () async {
      final ids = await writeV1GuestFile();
      final source = open();
      final snap = await source.read();

      final report = source.migrationReport!;
      expect(report.skipped, isEmpty);
      expect(report.accounts, 2);
      expect(report.transactions, 2);
      expect(report.categories, 17, reason: '16 built-in + Momo');

      // Session: guest with a plain UUID id and the guest's preferences.
      final user = snap.session.user!;
      expect(snap.session.isGuest, isTrue);
      expect(RegExp(r'^[0-9a-f-]{36}$').hasMatch(user.id), isTrue);
      expect(user.calendar, AppCalendar.bs);
      expect(user.theme, ThemePreference.dark);
      expect(user.email, isNull);

      // Built-in categories now use the shared UUID v5 ids; custom ones keep theirs.
      final salaryId = defaultCategoryId(CategoryKind.income, 'Salary');
      expect(snap.categories[salaryId]!.isSystem, isTrue);
      expect(snap.categories.keys.where((id) => id.startsWith('local-system')), isEmpty);
      expect(snap.categories[ids['momo']]!.syncStatus, SyncStatus.pending);

      // Accounts and transactions keep their ids; money is paisa; balance matches v1.
      final wallet = snap.accounts[ids['wallet']]!;
      expect(wallet.type, AccountType.esewa);
      expect(wallet.openingBalancePaisa, 100000);
      expect(snap.balanceOf(wallet.id), 113075);
      expect(ids['v1Balance'], '1130.75');
      expect(snap.accounts[ids['bank']]!.isArchived, isTrue);
      expect(snap.accounts[ids['bank']]!.openingBalancePaisa, 500050);

      final income = snap.transactions[ids['income']]!;
      expect(income.amountPaisa, 25075);
      expect(income.categoryId, salaryId, reason: 're-pointed to the new built-in id');
      expect(income.date, DateTime(2026, 12, 1));
      expect(income.updatedAt, income.createdAt);

      // Sync progress from the interrupted upload is kept.
      expect(wallet.syncStatus, SyncStatus.synced);
      expect(snap.remoteIds, {ids['wallet']: 'server-account-1'});
      expect(income.syncStatus, SyncStatus.pending);

      // Old file retired, new file written; reopening does not migrate again.
      expect(fileNamed(GuestStore.fileName).existsSync(), isFalse);
      expect(fileNamed('${GuestStore.fileName}.migrated').existsSync(), isTrue);
      final again = open();
      expect((await again.read()).transactions, hasLength(2));
      expect(again.migrationReport, isNull);
    });

    test('an unreadable old file is kept aside and the app starts empty', () async {
      fileNamed(GuestStore.fileName).writeAsStringSync('garbage');
      final source = open();
      expect((await source.read()).session.isSignedOut, isTrue);
      expect(source.recoveredBackupPath, contains('guest_data.json.corrupt-'));
    });

    test('a signed-out v1 file (guest data deleted) converts to an empty session', () async {
      final store = GuestStore(directory: () async => dir);
      await store.startSession();
      // Simulate "logout" in v1: flag off, data kept.
      final raw = jsonDecode(fileNamed(GuestStore.fileName).readAsStringSync()) as Map<String, dynamic>;
      raw['is_guest'] = false;
      fileNamed(GuestStore.fileName).writeAsStringSync(jsonEncode(raw));

      final snap = await open().read();
      expect(snap.session.isSignedOut, isTrue);
      expect(snap.categories, hasLength(16));
    });
  });
}
