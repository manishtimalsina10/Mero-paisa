import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mero_paisa/core/local/guest_store.dart';
import 'package:mero_paisa/core/local/guest_sync_service.dart';
import 'package:mero_paisa/core/local/local_apis.dart';
import 'package:mero_paisa/core/local/money.dart';
import 'package:mero_paisa/core/network/api_exception.dart';
import 'package:mero_paisa/features/accounts/data/accounts_api.dart';
import 'package:mero_paisa/features/accounts/domain/account.dart';
import 'package:mero_paisa/features/auth/data/auth_api.dart';
import 'package:mero_paisa/features/auth/domain/user.dart';
import 'package:mero_paisa/features/categories/data/categories_api.dart';
import 'package:mero_paisa/features/categories/domain/category.dart';
import 'package:mero_paisa/features/transactions/data/transactions_api.dart';
import 'package:mero_paisa/features/transactions/domain/transaction.dart';

void main() {
  late Directory dir;
  late GuestStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('guest_store_test');
    store = GuestStore(directory: () async => dir);
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  Future<String> catId(String name, String kind) async =>
      (await LocalCategoriesApi(store).list(kind: kind)).firstWhere((c) => c.name == name).id;

  group('money', () {
    test('parses and formats paisa', () {
      expect(parsePaisa('300'), 30000);
      expect(parsePaisa('300.5'), 30050);
      expect(parsePaisa('1,250.75'), 125075);
      expect(formatPaisa(125075), '1250.75');
      expect(formatPaisa(-5), '-0.05');
    });

    test('rejects more than 2 decimals and garbage', () {
      expect(() => parsePaisa('0.001'), throwsA(isA<ApiException>()));
      expect(() => parsePaisa('abc'), throwsA(isA<ApiException>()));
    });
  });

  group('guest session', () {
    test('starts offline with a local profile and the 16 default categories', () async {
      expect(await store.activeGuestUser(), isNull);
      final user = await store.startSession();
      expect(user.fullName, 'Guest');
      expect(user.id, startsWith('guest-'));
      expect((await store.activeGuestUser())?.id, user.id);
      expect(await LocalCategoriesApi(store).list(), hasLength(16));
    });

    test('persists across app restarts and resumes the same session', () async {
      final user = await store.startSession();
      await LocalAccountsApi(store).create(name: 'Cash', accountType: 'cash', openingBalance: '100');

      final reopened = GuestStore(directory: () async => dir);
      expect((await reopened.activeGuestUser())?.id, user.id);
      expect((await LocalAccountsApi(reopened).list()).single.currentBalance, '100.00');
      expect((await reopened.startSession()).id, user.id, reason: 'resuming must not reset the guest');
      expect(await LocalCategoriesApi(reopened).list(), hasLength(16), reason: 'no duplicate seeding');
    });

    test('deleteAll removes everything from the device', () async {
      await store.startSession();
      await store.deleteAll();
      expect(await store.activeGuestUser(), isNull);
      expect(File('${dir.path}${Platform.pathSeparator}${GuestStore.fileName}').existsSync(), isFalse);
    });

    test('guest preferences are stored locally', () async {
      await store.startSession();
      final user = await store.updateGuestUser(theme: 'dark', preferredCalendar: 'BS');
      expect(user.theme, 'dark');
      expect((await GuestStore(directory: () async => dir).activeGuestUser())!.preferredCalendar, 'BS');
    });
  });

  group('local accounts, categories and transactions', () {
    late LocalAccountsApi accounts;
    late LocalTransactionsApi transactions;
    late Account cash;

    setUp(() async {
      await store.startSession();
      accounts = LocalAccountsApi(store);
      transactions = LocalTransactionsApi(store);
      cash = await accounts.create(name: 'Cash', accountType: 'cash', openingBalance: '1000');
    });

    test('income and expense update the balance', () async {
      await transactions.create(
        type: 'expense',
        amount: '300',
        accountId: cash.id,
        categoryId: await catId('Food', 'expense'),
        transactionDate: DateTime(2026, 12, 1),
      );
      await transactions.create(
        type: 'income',
        amount: '50.25',
        accountId: cash.id,
        categoryId: await catId('Gift', 'income'),
        transactionDate: DateTime(2026, 12, 2),
      );
      expect((await accounts.get(cash.id)).currentBalance, '750.25');
      final page = await transactions.list();
      expect(page.total, 2);
      expect(page.items.first.type, 'income', reason: 'newest first');
    });

    test('rejects overspending, wrong category kind and bad amounts without saving', () async {
      final food = await catId('Food', 'expense');
      Future<void> expense(String amount, String categoryId) => transactions.create(
            type: 'expense',
            amount: amount,
            accountId: cash.id,
            categoryId: categoryId,
            transactionDate: DateTime(2026, 12, 1),
          );

      await expectLater(expense('5000', food), throwsA(isA<ApiException>()));
      await expectLater(expense('10', await catId('Salary', 'income')), throwsA(isA<ApiException>()));
      await expectLater(() => expense('0.001', food), throwsA(isA<ApiException>()));
      await expectLater(() => expense('0', food), throwsA(isA<ApiException>()));
      expect((await transactions.list()).total, 0);
      expect((await accounts.get(cash.id)).currentBalance, '1000.00');
    });

    test('editing an income that was partly spent uses the net change', () async {
      final income = await transactions.create(
        type: 'income',
        amount: '100',
        accountId: cash.id,
        categoryId: await catId('Salary', 'income'),
        transactionDate: DateTime(2026, 12, 1),
      );
      await transactions.create(
        type: 'expense',
        amount: '1050',
        accountId: cash.id,
        categoryId: await catId('Food', 'expense'),
        transactionDate: DateTime(2026, 12, 1),
      );
      await transactions.update(income.id, amount: '120');
      expect((await accounts.get(cash.id)).currentBalance, '70.00');
      await expectLater(transactions.delete(income.id), throwsA(isA<ApiException>()));
    });

    test('custom categories: create, reject duplicates, cannot archive defaults', () async {
      final categories = LocalCategoriesApi(store);
      await categories.create(name: 'Momo', kind: 'expense');
      await expectLater(categories.create(name: 'momo', kind: 'expense'), throwsA(isA<ApiException>()));
      await expectLater(categories.archive(await catId('Food', 'expense')), throwsA(isA<ApiException>()));
    });

    test('dashboard is computed from local data', () async {
      await transactions.create(
        type: 'expense',
        amount: '200',
        accountId: cash.id,
        categoryId: await catId('Food', 'expense'),
        transactionDate: DateTime(2026, 12, 5),
      );
      await transactions.create(
        type: 'expense',
        amount: '10',
        accountId: cash.id,
        categoryId: await catId('Food', 'expense'),
        transactionDate: DateTime(2026, 11, 30),
      );
      final summary = await LocalDashboardApi(store, today: () => DateTime(2026, 12, 14)).fetch();
      expect(summary.totalBalance, '790.00');
      expect(summary.monthlyExpense, '200.00', reason: 'only this month');
      expect(summary.netSavings, '-200.00');
      expect(summary.categoryBreakdown.single.categoryName, 'Food');
      expect(summary.recentTransactions, hasLength(2));
    });
  });

  group('sign in to sync', () {
    test('uploads everything income-first, maps ids, and resumes after a failure without duplicates', () async {
      await store.startSession();
      final accounts = LocalAccountsApi(store);
      final transactions = LocalTransactionsApi(store);
      final cash = await accounts.create(name: 'Cash', accountType: 'cash', openingBalance: '100');
      final momo = await LocalCategoriesApi(store).create(name: 'Momo', kind: 'expense');
      await transactions.create(
        type: 'income',
        amount: '500',
        accountId: cash.id,
        categoryId: await catId('Salary', 'income'),
        transactionDate: DateTime(2026, 12, 10),
      );
      await transactions.create(
        type: 'expense',
        amount: '550',
        accountId: cash.id,
        categoryId: momo.id,
        transactionDate: DateTime(2026, 12, 1), // dated before the income
      );
      await store.updateGuestUser(theme: 'dark');

      final server = _FakeServer();
      server.failTransactionCreateOnce = 2; // second transaction upload fails
      GuestSyncService sync() => GuestSyncService(
            store: store,
            accounts: server.accounts,
            categories: server.categories,
            transactions: server.transactions,
            auth: server.auth,
          );

      await expectLater(sync().upload(), throwsA(isA<StateError>()));
      expect(server.createdTransactions, hasLength(1));

      await sync().upload(); // retry resumes
      expect(server.createdAccounts, hasLength(1));
      expect(server.createdCategories, ['Momo'], reason: 'defaults map onto server system categories');
      expect(server.createdTransactions.map((t) => t.type), ['income', 'expense']);
      expect(server.balance, 5000, reason: '100 + 500 - 550 rupees, never negative on the way');
      final localIds = (await transactions.list()).items.map((t) => t.id).toSet();
      expect(server.idempotencyKeys.toSet(), localIds);
      expect(server.preferences, {'theme': 'dark'});
    });
  });
}

/// Minimal in-memory stand-in for the backend, enforcing its "balance can't
/// go negative" rule.
class _FakeServer {
  final createdAccounts = <String>[];
  final createdCategories = <String>[];
  final createdTransactions = <Transaction>[];
  final idempotencyKeys = <String>[];
  final preferences = <String, String>{};
  int balance = 0; // paisa, single account is enough here
  int failTransactionCreateOnce = 0;
  int _txCalls = 0;
  int _ids = 0;

  final serverCategories = <Category>[
    for (final name in defaultGuestIncomeCategories)
      Category(id: 'srv-income-$name', name: name, kind: 'income', isSystem: true, isArchived: false),
    for (final name in defaultGuestExpenseCategories)
      Category(id: 'srv-expense-$name', name: name, kind: 'expense', isSystem: true, isArchived: false),
  ];

  late final accounts = _FakeAccountsApi(this);
  late final categories = _FakeCategoriesApi(this);
  late final transactions = _FakeTransactionsApi(this);
  late final auth = _FakeAuthApi(this);

  String nextId() => 'srv-${_ids++}';
}

class _FakeAccountsApi implements AccountsApi {
  final _FakeServer s;
  _FakeAccountsApi(this.s);

  @override
  Future<Account> create({required String name, required String accountType, required String openingBalance}) async {
    s.createdAccounts.add(name);
    s.balance += parsePaisa(openingBalance);
    return Account(
      id: s.nextId(),
      name: name,
      accountType: accountType,
      openingBalance: openingBalance,
      currentBalance: openingBalance,
      currency: 'NPR',
      isArchived: false,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCategoriesApi implements CategoriesApi {
  final _FakeServer s;
  _FakeCategoriesApi(this.s);

  @override
  Future<List<Category>> list({String? kind, bool includeArchived = false}) async => s.serverCategories;

  @override
  Future<Category> create({required String name, required String kind}) async {
    s.createdCategories.add(name);
    return Category(id: s.nextId(), name: name, kind: kind, isSystem: false, isArchived: false);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeTransactionsApi implements TransactionsApi {
  final _FakeServer s;
  _FakeTransactionsApi(this.s);

  @override
  Future<Transaction> create({
    required String type,
    required String amount,
    required String accountId,
    required String categoryId,
    String? description,
    String? notes,
    required DateTime transactionDate,
    String? idempotencyKey,
  }) async {
    s._txCalls++;
    if (s._txCalls == s.failTransactionCreateOnce) throw StateError('network dropped');
    final delta = type == 'income' ? parsePaisa(amount) : -parsePaisa(amount);
    if (s.balance + delta < 0) throw StateError('Insufficient balance');
    s.balance += delta;
    s.idempotencyKeys.add(idempotencyKey!);
    final tx = Transaction(
      id: s.nextId(),
      type: type,
      amount: amount,
      accountId: accountId,
      categoryId: categoryId,
      paymentMethodId: null,
      description: description,
      notes: notes,
      transactionDate: transactionDate.toIso8601String().substring(0, 10),
      source: 'manual',
    );
    s.createdTransactions.add(tx);
    return tx;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthApi implements AuthApi {
  final _FakeServer s;
  _FakeAuthApi(this.s);

  @override
  Future<User> updatePreferences({String? theme, String? preferredLanguage, String? preferredCalendar}) async {
    if (theme != null) s.preferences['theme'] = theme;
    if (preferredLanguage != null) s.preferences['preferred_language'] = preferredLanguage;
    if (preferredCalendar != null) s.preferences['preferred_calendar'] = preferredCalendar;
    return const User(
      id: 'u',
      email: 'e@x.app',
      fullName: 'U',
      isEmailVerified: false,
      preferredLanguage: 'en',
      preferredCalendar: 'AD',
      theme: 'dark',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
