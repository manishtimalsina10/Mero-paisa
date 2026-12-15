import 'package:flutter_test/flutter_test.dart';
import 'package:mero_paisa/data/models/models.dart';
import 'package:mero_paisa/data/repositories/repositories.dart';

/// One implementation of the data repositories under test.
class RepoSet {
  final AccountsRepository accounts;
  final CategoriesRepository categories;
  final TransactionsRepository transactions;
  final DashboardRepository dashboard;
  final Future<void> Function() dispose;

  RepoSet({
    required this.accounts,
    required this.categories,
    required this.transactions,
    required this.dashboard,
    required this.dispose,
  });
}

/// Builds a fresh, empty set (built-in categories only, no accounts) whose
/// clock is [now].
typedef RepoSetFactory = Future<RepoSet> Function(DateTime Function() now);

Matcher throwsRepo(RepositoryErrorCode code) =>
    throwsA(isA<RepositoryException>().having((e) => e.code, 'code', code));

/// The behaviour every repository implementation must share: the in-memory
/// fakes Track B builds against, and the real local / offline-first ones.
void repositoryConformanceTests(String label, RepoSetFactory create) {
  group('$label conforms to the repository contract', () {
    final today = DateTime(2026, 12, 14, 9, 30);
    late RepoSet r;

    setUp(() async => r = await create(() => today));
    tearDown(() async => r.dispose());

    String cat(String name, [CategoryKind kind = CategoryKind.expense]) => defaultCategoryId(kind, name);

    Future<Account> account(String name, int paisa, {AccountType type = AccountType.cash}) =>
        r.accounts.create(name: name, type: type, openingBalancePaisa: paisa);

    Future<TxnRecord> expense(String accountId, int paisa, {String category = 'Food', DateTime? date, String? note}) =>
        r.transactions.create(
          type: TxnType.expense,
          amountPaisa: paisa,
          accountId: accountId,
          categoryId: cat(category),
          date: date ?? today,
          description: note,
        );

    Future<TxnRecord> income(String accountId, int paisa, {DateTime? date}) => r.transactions.create(
          type: TxnType.income,
          amountPaisa: paisa,
          accountId: accountId,
          categoryId: cat('Salary', CategoryKind.income),
          date: date ?? today,
        );

    Future<int> balance(String id) async => (await r.accounts.getById(id)).balancePaisa;

    group('accounts', () {
      test('create sets client UUID, timestamps and pending status', () async {
        final a = await account('Cash', 50000);
        expect(RegExp(r'^[0-9a-f-]{36}$').hasMatch(a.id), isTrue);
        expect(a.balancePaisa, 50000);
        expect(a.createdAt, a.updatedAt);
        expect(a.syncStatus, SyncStatus.pending);
        expect(a.currency, 'NPR');
      });

      test('watchAll is sorted by name, hides archived unless asked', () async {
        final esewa = await account('eSewa', 0, type: AccountType.esewa);
        await account('Cash', 0);
        await r.accounts.setArchived(esewa.id, archived: true);
        expect((await r.accounts.watchAll().first).map((a) => a.name), ['Cash']);
        expect((await r.accounts.watchAll(includeArchived: true).first).map((a) => a.name), ['Cash', 'eSewa']);
      });

      test('rejects empty names and negative opening balances', () async {
        await expectLater(r.accounts.create(name: '  ', type: AccountType.cash), throwsRepo(RepositoryErrorCode.validation));
        await expectLater(account('Cash', -1), throwsRepo(RepositoryErrorCode.validation));
      });

      test('delete is soft, and refused while transactions exist', () async {
        final cash = await account('Cash', 1000);
        final spare = await account('Spare', 0);
        await expense(cash.id, 100);
        await expectLater(r.accounts.delete(cash.id), throwsRepo(RepositoryErrorCode.notAllowed));
        await r.accounts.delete(spare.id);
        await expectLater(r.accounts.getById(spare.id), throwsRepo(RepositoryErrorCode.notFound));
        expect(await r.accounts.watchById(spare.id).first, isNull);
        expect((await r.accounts.watchAll(includeArchived: true).first).map((a) => a.name), ['Cash']);
      });
    });

    group('categories', () {
      test('16 built-ins with fixed ids, system first', () async {
        final all = await r.categories.watchAll().first;
        expect(all, hasLength(16));
        expect(all.every((c) => c.isSystem), isTrue);
        expect(all.map((c) => c.id), contains(cat('Food')));
        expect(await r.categories.watchAll(kind: CategoryKind.income).first, hasLength(6));
      });

      test('custom: create, duplicates rejected, built-ins protected', () async {
        final momo = await r.categories.create(name: 'Momo', kind: CategoryKind.expense);
        await expectLater(
          r.categories.create(name: 'MOMO', kind: CategoryKind.expense),
          throwsRepo(RepositoryErrorCode.conflict),
        );
        await r.categories.create(name: 'Momo', kind: CategoryKind.income); // other kind is fine
        await r.categories.rename(momo.id, 'Momo & chowmein');
        expect((await r.categories.getById(momo.id)).name, 'Momo & chowmein');
        await expectLater(r.categories.setArchived(cat('Food'), archived: true), throwsRepo(RepositoryErrorCode.notAllowed));
        await expectLater(r.categories.delete(cat('Food')), throwsRepo(RepositoryErrorCode.notAllowed));
        expect((await r.categories.watchAll(kind: CategoryKind.expense).first).last.name, 'Momo & chowmein');
      });
    });

    group('transactions', () {
      test('income, expense and transfer move balances', () async {
        final cash = await account('Cash', 100000);
        final esewa = await account('eSewa', 0, type: AccountType.esewa);
        await income(cash.id, 50000);
        await expense(cash.id, 30000);
        await r.transactions.create(
          type: TxnType.transfer,
          amountPaisa: 20000,
          accountId: cash.id,
          toAccountId: esewa.id,
          date: today,
        );
        expect(await balance(cash.id), 100000);
        expect(await balance(esewa.id), 20000);
      });

      test('invalid input is rejected and nothing is saved', () async {
        final cash = await account('Cash', 1000);
        final other = await account('Other', 0);
        await r.accounts.setArchived(other.id, archived: true);
        Future<TxnRecord> attempt({TxnType type = TxnType.expense, int amount = 100, String? category, String? to}) =>
            r.transactions.create(
              type: type,
              amountPaisa: amount,
              accountId: cash.id,
              toAccountId: to,
              categoryId: category,
              date: today,
            );

        await expectLater(attempt(amount: 0, category: cat('Food')), throwsRepo(RepositoryErrorCode.validation));
        await expectLater(
          attempt(category: cat('Salary', CategoryKind.income)),
          throwsRepo(RepositoryErrorCode.validation),
          reason: 'income category on an expense',
        );
        await expectLater(attempt(), throwsRepo(RepositoryErrorCode.validation), reason: 'no category');
        await expectLater(attempt(type: TxnType.transfer, to: cash.id), throwsRepo(RepositoryErrorCode.validation));
        await expectLater(attempt(type: TxnType.transfer, to: other.id), throwsRepo(RepositoryErrorCode.validation));
        await expectLater(attempt(amount: 1001, category: cat('Food')), throwsRepo(RepositoryErrorCode.insufficientBalance));
        expect(await r.transactions.watchAll().first, isEmpty);
        expect(await balance(cash.id), 1000);
      });

      test('editing a partly-spent income uses the net change', () async {
        final cash = await account('Cash', 0);
        final pay = await income(cash.id, 10000);
        await expense(cash.id, 9000);
        final edited = await r.transactions.update(pay.copyWith(amountPaisa: 12000, description: 'Bonus'));
        expect(edited.createdAt, pay.createdAt);
        expect(edited.description, 'Bonus');
        expect(await balance(cash.id), 3000);
        await expectLater(
          r.transactions.update(pay.copyWith(amountPaisa: 8000)),
          throwsRepo(RepositoryErrorCode.insufficientBalance),
        );
        await expectLater(r.transactions.delete(pay.id), throwsRepo(RepositoryErrorCode.insufficientBalance));
        expect(await balance(cash.id), 3000, reason: 'rejected changes saved nothing');
      });

      test('delete is soft and hides the record everywhere', () async {
        final cash = await account('Cash', 1000);
        final t = await expense(cash.id, 400);
        await r.transactions.delete(t.id);
        expect(await r.transactions.watchAll().first, isEmpty);
        expect(await r.transactions.watchById(t.id).first, isNull);
        await expectLater(r.transactions.getById(t.id), throwsRepo(RepositoryErrorCode.notFound));
        expect(await balance(cash.id), 1000);
      });

      test('watchAll filters, orders newest first, and limits', () async {
        final cash = await account('Cash', 100000);
        final esewa = await account('eSewa', 0);
        await expense(cash.id, 100, date: DateTime(2026, 12, 1), note: 'Pathao ride');
        await expense(cash.id, 200, category: 'Bills', date: DateTime(2026, 12, 10), note: 'NEA bill');
        await income(cash.id, 300, date: DateTime(2026, 11, 30));
        await r.transactions.create(
          type: TxnType.transfer,
          amountPaisa: 400,
          accountId: cash.id,
          toAccountId: esewa.id,
          date: DateTime(2026, 12, 5),
        );

        Future<List<int>> amounts(TxnQuery q) async =>
            (await r.transactions.watchAll(query: q).first).map((t) => t.amountPaisa).toList();

        expect(await amounts(const TxnQuery()), [200, 400, 100, 300]);
        expect(await amounts(TxnQuery(accountId: esewa.id)), [400], reason: 'transfer destination matches');
        expect(await amounts(const TxnQuery(type: TxnType.expense)), [200, 100]);
        expect(await amounts(TxnQuery(categoryId: cat('Bills'))), [200]);
        expect(await amounts(TxnQuery(from: DateTime(2026, 12, 1), to: DateTime(2026, 12, 5))), [400, 100]);
        expect(await amounts(const TxnQuery(search: 'pathao')), [100]);
        expect(await amounts(const TxnQuery(limit: 2)), [200, 400]);
      });

      test('watchAll emits now and after each change, across repositories', () async {
        final cash = await account('Cash', 1000);
        final counts = <int>[];
        final balances = <int>[];
        final s1 = r.transactions.watchAll().listen((l) => counts.add(l.length));
        final s2 = r.accounts.watchById(cash.id).listen((a) => balances.add(a!.balancePaisa));
        await pumpEventQueue();
        final t = await expense(cash.id, 100);
        await r.transactions.update(t.copyWith(amountPaisa: 300));
        await r.transactions.delete(t.id);
        await pumpEventQueue();
        expect(counts, [0, 1, 1, 0]);
        expect(balances, [1000, 900, 700, 1000]);
        await s1.cancel();
        await s2.cancel();
      });

      test('writes bump updatedAt and mark pending', () async {
        final cash = await account('Cash', 1000);
        final t = await expense(cash.id, 100);
        expect(t.syncStatus, SyncStatus.pending);
        final edited = await r.transactions.update(t.copyWith(syncStatus: SyncStatus.synced, notes: 'x'));
        expect(edited.syncStatus, SyncStatus.pending);
        expect(edited.notes, 'x');
        expect(edited.updatedAt.isBefore(t.updatedAt), isFalse);
      });
    });

    group('dashboard', () {
      test('totals for the month; transfers and archived accounts handled', () async {
        final cash = await account('Cash', 100000);
        final bank = await account('Bank', 500000, type: AccountType.bank);
        final old = await account('Old wallet', 7000);
        await r.accounts.setArchived(old.id, archived: true);
        await income(bank.id, 6500000, date: DateTime(2026, 12, 1));
        await expense(bank.id, 1800000, category: 'Rent', date: DateTime(2026, 12, 1));
        await expense(cash.id, 35000, date: DateTime(2026, 12, 13));
        await expense(cash.id, 5000, date: DateTime(2026, 11, 28)); // last month
        await r.transactions.create(
          type: TxnType.transfer,
          amountPaisa: 10000,
          accountId: bank.id,
          toAccountId: cash.id,
          date: DateTime(2026, 12, 2),
        );

        final dash = await r.dashboard.watch().first;
        expect(dash.month, DateTime(2026, 12, 1));
        expect(dash.totalBalancePaisa, 100000 + 500000 + 6500000 - 1800000 - 35000 - 5000);
        expect(dash.monthIncomePaisa, 6500000);
        expect(dash.monthExpensePaisa, 1835000);
        expect(dash.monthNetPaisa, 6500000 - 1835000);
        expect(dash.expenseByCategory.map((c) => c.categoryName), ['Rent', 'Food']);
        expect(dash.recentTransactions, hasLength(5));
        expect(dash.recentTransactions.first.amountPaisa, 35000);

        final november = await r.dashboard.watch(month: DateTime(2026, 11, 15)).first;
        expect(november.monthExpensePaisa, 5000);
      });

      test('updates when a transaction is added', () async {
        final cash = await account('Cash', 1000);
        final expenses = <int>[];
        final sub = r.dashboard.watch().listen((d) => expenses.add(d.monthExpensePaisa));
        await pumpEventQueue();
        await expense(cash.id, 250);
        await pumpEventQueue();
        expect(expenses, [0, 250]);
        await sub.cancel();
      });
    });
  });
}
