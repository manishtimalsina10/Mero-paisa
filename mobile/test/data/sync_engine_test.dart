import 'package:flutter_test/flutter_test.dart';
import 'package:mero_paisa/data/impl/local/local_accounts_repository.dart';
import 'package:mero_paisa/data/impl/local/local_categories_repository.dart';
import 'package:mero_paisa/data/impl/local/local_transactions_repository.dart';
import 'package:mero_paisa/data/impl/sync/sync_engine.dart';
import 'package:mero_paisa/data/impl/sync/sync_scheduler.dart';
import 'package:mero_paisa/data/models/models.dart';
import 'package:mero_paisa/data/repositories/repositories.dart';
import 'package:mero_paisa/data/sources/local/local_data_source.dart';
import 'package:mero_paisa/data/sources/local/local_snapshot.dart';
import 'package:mero_paisa/data/sources/remote/auth_remote.dart';
import 'package:mero_paisa/data/sources/remote/remote_errors.dart';
import 'package:mero_paisa/data/sources/remote/sync_remote.dart';

import 'repository_conformance.dart' show throwsRepo;

final _now = DateTime.utc(2026, 12, 15, 5);
final _day = DateTime(2026, 12, 15);

const _network = RepositoryException(RepositoryErrorCode.network, 'Could not reach the server.');

/// An in-memory server with the real backend's rules: its own ids, built-in
/// categories with server-only ids, no balance below zero, transfers that
/// can't be edited, and Idempotency-Key replay for transactions/transfers.
class FakeServer implements SyncRemote {
  FakeServer() {
    for (final MapEntry(key: kind, value: names) in kDefaultCategoryNames.entries) {
      for (final name in names) {
        final id = _id();
        categories[id] = Category(
            id: id, name: name, kind: kind, isSystem: true, createdAt: _now, updatedAt: _now, syncStatus: SyncStatus.synced);
      }
    }
  }

  int _seq = 0;
  String _id() => 'srv-${++_seq}';

  final accounts = <String, Account>{};
  final categories = <String, Category>{};
  final txns = <String, TxnRecord>{}; // expenses, incomes and transfers
  final idempotency = <String, TxnRecord>{};
  final calls = <String>[];
  bool offline = false;
  bool revoked = false;

  /// The next create is saved but its response is lost (like a timeout).
  bool loseNextResponse = false;

  void _gate(String call) {
    calls.add(call);
    if (revoked) throw const SessionUnauthorized();
    if (offline) throw _network;
  }

  T _respond<T>(T value) {
    if (loseNextResponse) {
      loseNextResponse = false;
      throw _network;
    }
    return value;
  }

  int balance(String accountId) {
    var b = accounts[accountId]!.openingBalancePaisa;
    for (final t in txns.values) {
      if (t.accountId == accountId) b += t.type == TxnType.income ? t.amountPaisa : -t.amountPaisa;
      if (t.toAccountId == accountId) b += t.amountPaisa;
    }
    return b;
  }

  void _checkBalances() {
    for (final id in accounts.keys) {
      if (balance(id) < 0) {
        throw RepositoryException(
            RepositoryErrorCode.insufficientBalance, "Insufficient balance in account '${accounts[id]!.name}'");
      }
    }
  }

  Account _withBalance(Account a) => a.copyWith(balancePaisa: balance(a.id));

  /// A record added from "another device".
  TxnRecord addElsewhere(TxnRecord t) {
    final id = _id();
    return txns[id] = t.copyWith(id: id, syncStatus: SyncStatus.synced);
  }

  @override
  Future<List<Account>> listAccounts() async {
    _gate('listAccounts');
    return accounts.values.map(_withBalance).toList();
  }

  @override
  Future<Account> createAccount(Account a) async {
    _gate('createAccount');
    final id = _id();
    accounts[id] = a.copyWith(id: id, isArchived: false, syncStatus: SyncStatus.synced);
    return _respond(_withBalance(accounts[id]!));
  }

  @override
  Future<Account> updateAccount(String id, {required String name, required AccountType type}) async {
    _gate('updateAccount');
    final a = accounts[id] ?? (throw const RepositoryException(RepositoryErrorCode.notFound, 'Account not found'));
    return _withBalance(accounts[id] = a.copyWith(name: name, type: type));
  }

  @override
  Future<Account> archiveAccount(String id) async {
    _gate('archiveAccount');
    return _withBalance(accounts[id] = accounts[id]!.copyWith(isArchived: true));
  }

  @override
  Future<List<Category>> listCategories() async {
    _gate('listCategories');
    return categories.values.toList();
  }

  @override
  Future<Category> createCategory(Category c) async {
    _gate('createCategory');
    final id = _id();
    return _respond(categories[id] = c.copyWith(id: id, isArchived: false, syncStatus: SyncStatus.synced));
  }

  @override
  Future<Category> updateCategory(String id, {required String name}) async {
    _gate('updateCategory');
    return categories[id] = categories[id]!.copyWith(name: name);
  }

  @override
  Future<Category> archiveCategory(String id) async {
    _gate('archiveCategory');
    return categories[id] = categories[id]!.copyWith(isArchived: true);
  }

  TxnRecord _create(String call, TxnRecord t, String key) {
    _gate(call);
    final cached = idempotency['$call/$key'];
    if (cached != null) return _respond(cached);
    if (!accounts.containsKey(t.accountId) || (t.toAccountId != null && !accounts.containsKey(t.toAccountId))) {
      throw const RepositoryException(RepositoryErrorCode.notFound, 'Account not found');
    }
    if (t.categoryId != null && !categories.containsKey(t.categoryId)) {
      throw const RepositoryException(RepositoryErrorCode.notFound, 'Category not found');
    }
    final id = _id();
    txns[id] = t.copyWith(id: id, syncStatus: SyncStatus.synced);
    try {
      _checkBalances();
    } catch (_) {
      txns.remove(id);
      rethrow;
    }
    return _respond(idempotency['$call/$key'] = txns[id]!);
  }

  @override
  Future<TxnRecord> createTransaction(TxnRecord t, {required String idempotencyKey}) async =>
      _create('createTransaction', t, idempotencyKey);

  @override
  Future<TxnRecord> createTransfer(TxnRecord t, {required String idempotencyKey}) async =>
      _create('createTransfer', t, idempotencyKey);

  @override
  Future<TxnRecord> updateTransaction(String id, TxnRecord t) async {
    _gate('updateTransaction');
    final old = txns[id];
    if (old == null || old.type == TxnType.transfer) {
      throw const RepositoryException(RepositoryErrorCode.notFound, 'Transaction not found');
    }
    txns[id] = old.copyWith(
        amountPaisa: t.amountPaisa,
        accountId: t.accountId,
        categoryId: t.categoryId,
        description: t.description,
        notes: t.notes,
        date: t.date);
    try {
      _checkBalances();
    } catch (_) {
      txns[id] = old;
      rethrow;
    }
    return txns[id]!;
  }

  @override
  Future<void> deleteTransaction(String id) async {
    _gate('deleteTransaction');
    if (txns[id]?.type == TxnType.transfer) return;
    txns.remove(id);
  }

  @override
  Future<List<TxnRecord>> listTransactions() async {
    _gate('listTransactions');
    return txns.values.where((t) => t.type != TxnType.transfer).toList();
  }

  @override
  Future<List<TxnRecord>> listTransfers() async {
    _gate('listTransfers');
    return txns.values.where((t) => t.type == TxnType.transfer).toList();
  }
}

UserProfile _ram({SyncStatus status = SyncStatus.synced}) => UserProfile(
    id: 'acct-ram', fullName: 'Ram', email: 'ram@example.com', isGuest: false, createdAt: _now, updatedAt: _now, syncStatus: status);

void main() {
  late FileLocalDataSource local;
  late FakeServer server;
  late SyncEngine engine;
  late LocalAccountsRepository accounts;
  late LocalCategoriesRepository categories;
  late LocalTransactionsRepository txns;

  Future<void> start({SessionMode mode = SessionMode.signedIn}) async {
    local = FileLocalDataSource.inMemory(clock: () => _now);
    server = FakeServer();
    engine = SyncEngine(local: local, remote: server, clock: () => _now);
    var tick = 0;
    // Each write gets a later time, like real use.
    DateTime clock() => _now.add(Duration(seconds: ++tick));
    accounts = LocalAccountsRepository(local, clock: clock);
    categories = LocalCategoriesRepository(local, clock: clock);
    txns = LocalTransactionsRepository(local, clock: clock);
    await local.write((d) {
      d.ensureDefaultCategories(_now);
      d.session = mode == SessionMode.guest
          ? AppSession.guest(UserProfile(id: 'guest', fullName: 'Guest', isGuest: true, createdAt: _now, updatedAt: _now))
          : AppSession.signedIn(_ram());
    });
  }

  Future<LocalSnapshot> snap() => local.read();
  String food() => defaultCategoryId(CategoryKind.expense, 'Food');
  String salary() => defaultCategoryId(CategoryKind.income, 'Salary');

  tearDown(() => local.close());

  group('upload', () {
    test("a guest's data arrives on the server with the same balances", () async {
      await start(mode: SessionMode.guest);
      final cash = await accounts.create(name: 'Cash', type: AccountType.cash, openingBalancePaisa: 100000);
      final bank = await accounts.create(name: 'Nabil', type: AccountType.bank);
      final pets = await categories.create(name: 'Pets', kind: CategoryKind.expense);
      await txns.create(type: TxnType.income, amountPaisa: 50000, accountId: bank.id, categoryId: salary(), date: _day);
      await txns.create(type: TxnType.expense, amountPaisa: 12550, accountId: cash.id, categoryId: food(), date: _day);
      await txns.create(type: TxnType.expense, amountPaisa: 2000, accountId: cash.id, categoryId: pets.id, date: _day);
      await txns.create(type: TxnType.transfer, amountPaisa: 30000, accountId: bank.id, toAccountId: cash.id, date: _day);

      await engine.uploadPending();

      final s = await snap();
      expect(s.syncErrors, isEmpty);
      expect(
        [...s.accounts.values, ...s.transactions.values].map((r) => r is Account ? r.syncStatus : (r as TxnRecord).syncStatus),
        everyElement(SyncStatus.synced),
      );
      expect(s.categories[pets.id]!.syncStatus, SyncStatus.synced);
      expect(server.txns, hasLength(4));
      // Built-in "Food" went to the server's own Food category.
      final serverFood = server.categories.values.firstWhere((c) => c.isSystem && c.name == 'Food');
      expect(server.txns.values.where((t) => t.categoryId == serverFood.id), hasLength(1));
      expect(server.categories.values.where((c) => !c.isSystem).map((c) => c.name), ['Pets']);
      for (final a in [cash, bank]) {
        expect(server.balance(s.remoteIds[a.id]!), s.balanceOf(a.id), reason: a.name);
      }
    });

    test('a lost response is retried without a duplicate (Idempotency-Key)', () async {
      await start();
      final cash = await accounts.create(name: 'Cash', type: AccountType.cash, openingBalancePaisa: 10000);
      await engine.uploadPending();
      await txns.create(type: TxnType.expense, amountPaisa: 500, accountId: cash.id, categoryId: food(), date: _day);

      server.loseNextResponse = true;
      await expectLater(engine.uploadPending(), throwsRepo(RepositoryErrorCode.network));
      expect(server.txns, hasLength(1), reason: 'the server did save it');
      expect((await snap()).transactions.values.single.syncStatus, SyncStatus.pending);

      await engine.uploadPending();
      expect(server.txns, hasLength(1));
      expect((await snap()).transactions.values.single.syncStatus, SyncStatus.synced);
    });

    test('a lost account response is adopted on retry instead of duplicated', () async {
      await start();
      await accounts.create(name: 'Cash', type: AccountType.cash, openingBalancePaisa: 10000);
      server.loseNextResponse = true;
      await expectLater(engine.uploadPending(), throwsRepo(RepositoryErrorCode.network));
      await engine.uploadPending();
      expect(server.accounts, hasLength(1));
    });

    test('offline: everything stays pending, then goes through later', () async {
      await start();
      await accounts.create(name: 'Cash', type: AccountType.cash, openingBalancePaisa: 10000);
      server.offline = true;
      await expectLater(engine.uploadPending(), throwsRepo(RepositoryErrorCode.network));
      expect((await snap()).accounts.values.single.syncStatus, SyncStatus.pending);
      expect(SyncEngine.hasPendingUploads(await snap()), isTrue);

      server.offline = false;
      await engine.uploadPending();
      expect(SyncEngine.hasPendingUploads(await snap()), isFalse);
    });

    test('a record the server rejects is marked failed with the reason; the rest go through', () async {
      await start();
      final cash = await accounts.create(name: 'Cash', type: AccountType.cash, openingBalancePaisa: 10000);
      await engine.uploadPending();
      // Another device already spent most of it.
      server.addElsewhere(TxnRecord(
          id: 'x', type: TxnType.expense, amountPaisa: 9000, accountId: server.accounts.keys.single,
          categoryId: server.categories.keys.first, date: _day, createdAt: _now, updatedAt: _now));
      final big = await txns.create(type: TxnType.expense, amountPaisa: 5000, accountId: cash.id, categoryId: food(), date: _day);
      final small = await txns.create(type: TxnType.expense, amountPaisa: 500, accountId: cash.id, categoryId: food(), date: _day);

      await engine.uploadPending();
      final s = await snap();
      expect(s.transactions[big.id]!.syncStatus, SyncStatus.failed);
      expect(s.syncErrors[big.id], contains('Insufficient balance'));
      expect(s.transactions[small.id]!.syncStatus, SyncStatus.synced);
      expect(SyncEngine.hasPendingUploads(s), isFalse, reason: 'failed records do not keep the scheduler busy');
    });

    test('a transaction waits for its account if that one failed', () async {
      await start();
      final cash = await accounts.create(name: 'Cash', type: AccountType.cash, openingBalancePaisa: 10000);
      await txns.create(type: TxnType.expense, amountPaisa: 500, accountId: cash.id, categoryId: food(), date: _day);
      // Make the account create fail with a rejection.
      final failing = _RejectAccounts(server);
      engine = SyncEngine(local: local, remote: failing, clock: () => _now);
      await engine.uploadPending();
      var s = await snap();
      expect(s.accounts[cash.id]!.syncStatus, SyncStatus.failed);
      expect(s.syncErrors[s.transactions.keys.single], 'Waiting for its account to sync.');

      engine = SyncEngine(local: local, remote: server, clock: () => _now);
      await engine.uploadPending(); // failed records are retried
      s = await snap();
      expect(s.syncErrors, isEmpty);
      expect(server.txns, hasLength(1));
    });

    test('edits and deletes of synced records reach the server', () async {
      await start();
      final cash = await accounts.create(name: 'Cash', type: AccountType.cash, openingBalancePaisa: 10000);
      final pets = await categories.create(name: 'Pets', kind: CategoryKind.expense);
      final t = await txns.create(type: TxnType.expense, amountPaisa: 500, accountId: cash.id, categoryId: food(), date: _day);
      await engine.uploadPending();

      await accounts.update(cash.id, name: 'Wallet');
      await categories.rename(pets.id, 'Animals');
      await txns.update(t.copyWith(amountPaisa: 700, description: 'Momo'));
      await engine.uploadPending();
      final s = await snap();
      expect(server.accounts[s.remoteIds[cash.id]]!.name, 'Wallet');
      expect(server.categories[s.remoteIds[pets.id]]!.name, 'Animals');
      expect(server.txns[s.remoteIds[t.id]]!.amountPaisa, 700);

      await txns.delete(t.id);
      await categories.setArchived(pets.id, archived: true);
      await engine.uploadPending();
      expect(server.txns, isEmpty);
      expect((await snap()).transactions, isEmpty, reason: 'the tombstone is no longer needed');
      expect(server.categories[s.remoteIds[pets.id]]!.isArchived, isTrue);
    });

    test('changing the type of a synced transaction replaces it on both sides', () async {
      await start();
      final cash = await accounts.create(name: 'Cash', type: AccountType.cash, openingBalancePaisa: 10000);
      final t = await txns.create(type: TxnType.expense, amountPaisa: 500, accountId: cash.id, categoryId: food(), date: _day);
      await engine.uploadPending();

      final replaced = await txns.update(t.copyWith(type: TxnType.income, categoryId: salary()));
      expect(replaced.id, isNot(t.id));
      expect((await txns.watchAll().first).map((x) => x.id), [replaced.id]);
      await engine.uploadPending();
      expect(server.txns.values.single.type, TxnType.income);
      expect(server.balance(server.accounts.keys.single), 10500);
    });

    test('a synced transfer is locked; an unsynced one can still change', () async {
      await start();
      final a = await accounts.create(name: 'A', type: AccountType.cash, openingBalancePaisa: 10000);
      final b = await accounts.create(name: 'B', type: AccountType.bank);
      final t = await txns.create(type: TxnType.transfer, amountPaisa: 500, accountId: a.id, toAccountId: b.id, date: _day);
      await txns.update(t.copyWith(amountPaisa: 600));
      await engine.uploadPending();
      await expectLater(txns.update(t.copyWith(amountPaisa: 700)), throwsRepo(RepositoryErrorCode.notAllowed));
      await expectLater(txns.delete(t.id), throwsRepo(RepositoryErrorCode.notAllowed));
      expect(server.txns.values.single.amountPaisa, 600);
    });

    test('preferences changed offline are uploaded', () async {
      await start();
      final prefs = _PrefsRemote();
      engine = SyncEngine(local: local, remote: server, auth: prefs, clock: () => _now);
      await local.write((d) => d.user = _ram(status: SyncStatus.pending).copyWith(calendar: AppCalendar.bs));
      await engine.uploadPending();
      expect(prefs.sent, AppCalendar.bs);
      expect((await snap()).user!.syncStatus, SyncStatus.synced);
    });
  });

  group('download', () {
    test("records from another device arrive, with this device's edits kept", () async {
      await start();
      final cash = await accounts.create(name: 'Cash', type: AccountType.cash, openingBalancePaisa: 10000);
      final t = await txns.create(type: TxnType.expense, amountPaisa: 500, accountId: cash.id, categoryId: food(), date: _day);
      await engine.syncNow();
      final serverCash = server.accounts.keys.single;
      final serverFood = (await snap()).remoteIds[food()]!;

      // Elsewhere: a new account and an expense; and an edit to ours.
      server.accounts['srv-bank'] = Account(
          id: 'srv-bank', name: 'Bank', type: AccountType.bank, openingBalancePaisa: 5000, balancePaisa: 0,
          createdAt: _now, updatedAt: _now, syncStatus: SyncStatus.synced);
      final remote = server.addElsewhere(TxnRecord(
          id: 'x', type: TxnType.expense, amountPaisa: 100, accountId: serverCash, categoryId: serverFood,
          date: _day, createdAt: _now, updatedAt: _now));
      final ours = (await snap()).remoteIds[t.id]!;
      server.txns[ours] = server.txns[ours]!.copyWith(amountPaisa: 900);
      // Meanwhile here: a local edit not yet uploaded.
      await accounts.update(cash.id, name: 'My cash');

      server.offline = true;
      await expectLater(engine.syncNow(), throwsRepo(RepositoryErrorCode.network));
      server.offline = false;
      await engine.download();

      final s = await snap();
      expect(s.accounts['srv-bank']!.name, 'Bank');
      expect(s.accounts[cash.id]!.name, 'My cash', reason: 'pending local edit wins');
      expect(s.transactions[remote.id]!.accountId, cash.id, reason: 'server ids translated to local ids');
      expect(s.transactions[remote.id]!.categoryId, food());
      expect(s.transactions[t.id]!.amountPaisa, 900);
      expect(s.balanceOf(cash.id), 10000 - 900 - 100);
    });

    test('a transaction deleted on another device disappears here', () async {
      await start();
      final cash = await accounts.create(name: 'Cash', type: AccountType.cash, openingBalancePaisa: 10000);
      final t = await txns.create(type: TxnType.expense, amountPaisa: 500, accountId: cash.id, categoryId: food(), date: _day);
      await engine.syncNow();
      server.txns.clear();
      await engine.syncNow();
      expect((await snap()).transactions.containsKey(t.id), isFalse);
    });

    test('download after sign-out is dropped', () async {
      await start();
      await local.write((d) => d.sessionMode = SessionMode.signedOut);
      server.accounts['srv-a'] = Account(
          id: 'srv-a', name: 'A', type: AccountType.cash, openingBalancePaisa: 0, balancePaisa: 0,
          createdAt: _now, updatedAt: _now);
      await engine.download();
      expect((await snap()).accounts, isEmpty);
    });
  });

  group('scheduler', () {
    test('signing in downloads; a local change is uploaded by itself; offline retries', () async {
      await start(mode: SessionMode.guest);
      server.accounts['srv-a'] = Account(
          id: 'srv-a', name: 'Server cash', type: AccountType.cash, openingBalancePaisa: 0, balancePaisa: 0,
          createdAt: _now, updatedAt: _now);
      var expired = 0;
      final scheduler = SyncScheduler(
        engine: engine,
        local: local,
        onUnauthorized: () async => expired++,
        debounce: const Duration(milliseconds: 20),
        firstRetryDelay: const Duration(milliseconds: 40),
      );
      scheduler.start();
      await local.write((d) => d.session = AppSession.signedIn(_ram()));
      await _until(() async => (await snap()).accounts.containsKey('srv-a'));

      server.offline = true;
      await accounts.create(name: 'Cash', type: AccountType.cash, openingBalancePaisa: 100);
      await _until(() async => scheduler.phase == SyncPhase.offline);
      server.offline = false;
      await _until(() async => server.accounts.length == 2 && scheduler.phase == SyncPhase.idle);

      server.revoked = true;
      await accounts.create(name: 'Bank', type: AccountType.bank);
      await _until(() async => expired == 1);
      await scheduler.stop();
    });
  });

  test('paisa <-> server decimal', () {
    expect(paisaToDecimal(12345), '123.45');
    expect(paisaToDecimal(5), '0.05');
    expect(paisaToDecimal(-250), '-2.50');
    expect(decimalToPaisa('123.45'), 12345);
    expect(decimalToPaisa('0.5'), 50);
    expect(decimalToPaisa('100'), 10000);
    expect(decimalToPaisa(19630.5), 1963050);
    expect(decimalToPaisa('-2.50'), -250);
  });
}

Future<void> _until(Future<bool> Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!await condition()) {
    if (DateTime.now().isAfter(deadline)) fail('condition not met in time');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

/// Wraps [FakeServer], rejecting every account create.
class _RejectAccounts extends FakeServer {
  _RejectAccounts(this.inner);
  final FakeServer inner;

  @override
  Future<List<Account>> listAccounts() => inner.listAccounts();
  @override
  Future<List<Category>> listCategories() => inner.listCategories();
  @override
  Future<Account> createAccount(Account a) async =>
      throw const RepositoryException(RepositoryErrorCode.validation, 'Name not allowed');
}

class _PrefsRemote implements AuthRemote {
  AppCalendar? sent;

  @override
  Future<UserProfile> updatePreferences({AppLanguage? language, AppCalendar? calendar, ThemePreference? theme}) async {
    sent = calendar;
    return _ram();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
