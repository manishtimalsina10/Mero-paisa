import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mero_paisa/data/fakes/in_memory_accounts_repository.dart';
import 'package:mero_paisa/data/fakes/in_memory_categories_repository.dart';
import 'package:mero_paisa/data/fakes/in_memory_dashboard_repository.dart';
import 'package:mero_paisa/data/fakes/in_memory_database.dart';
import 'package:mero_paisa/data/fakes/in_memory_transactions_repository.dart';
import 'package:mero_paisa/data/impl/local/local_accounts_repository.dart';
import 'package:mero_paisa/data/impl/local/local_categories_repository.dart';
import 'package:mero_paisa/data/impl/local/local_dashboard_repository.dart';
import 'package:mero_paisa/data/impl/local/local_transactions_repository.dart';
import 'package:mero_paisa/data/models/models.dart';
import 'package:mero_paisa/data/repositories/repositories.dart';
import 'package:mero_paisa/data/sources/local/local_data_source.dart';
import 'package:mero_paisa/data/sources/local/local_snapshot.dart';

import 'repository_conformance.dart';

RepoSet _local(LocalDataSource source, DateTime Function() now, {Future<void> Function()? cleanup}) => RepoSet(
      accounts: LocalAccountsRepository(source, clock: now),
      categories: LocalCategoriesRepository(source, clock: now),
      transactions: LocalTransactionsRepository(source, clock: now),
      dashboard: LocalDashboardRepository(source, clock: now),
      dispose: () async {
        await source.close();
        await cleanup?.call();
      },
    );

LocalSnapshot _withBuiltIns(DateTime now) => LocalSnapshot.empty()..ensureDefaultCategories(now);

void main() {
  // The fakes Track B builds screens against must behave like the real thing.
  repositoryConformanceTests('In-memory fakes', (now) async {
    final db = InMemoryDatabase(clock: now);
    for (final c in _withBuiltIns(now()).categories.values) {
      db.categories[c.id] = c;
    }
    return RepoSet(
      accounts: InMemoryAccountsRepository(db),
      categories: InMemoryCategoriesRepository(db),
      transactions: InMemoryTransactionsRepository(db),
      dashboard: InMemoryDashboardRepository(db),
      dispose: () async => db.dispose(),
    );
  });

  repositoryConformanceTests('Local repositories (in memory)', (now) async {
    return _local(FileLocalDataSource.inMemory(initialData: _withBuiltIns(now()), clock: now), now);
  });

  repositoryConformanceTests('Local repositories (on disk)', (now) async {
    final dir = await Directory.systemTemp.createTemp('local_repos_test');
    final source = FileLocalDataSource(directory: () async => dir, clock: now);
    await source.write((d) => d.ensureDefaultCategories(now()));
    return _local(source, now, cleanup: () => dir.delete(recursive: true));
  });

  group('local repositories only', () {
    late Directory dir;
    final now = DateTime(2026, 12, 14, 9);

    setUp(() async => dir = await Directory.systemTemp.createTemp('local_repos_only'));
    tearDown(() async => dir.delete(recursive: true));

    test('data survives an app restart', () async {
      final first = FileLocalDataSource(directory: () async => dir, clock: () => now);
      await first.write((d) => d.ensureDefaultCategories(now));
      final cash = await LocalAccountsRepository(first, clock: () => now)
          .create(name: 'Cash', type: AccountType.cash, openingBalancePaisa: 100000);
      await LocalTransactionsRepository(first, clock: () => now).create(
        type: TxnType.expense,
        amountPaisa: 35000,
        accountId: cash.id,
        categoryId: defaultCategoryId(CategoryKind.expense, 'Food'),
        date: now,
        description: 'Momo',
      );
      await first.close();

      final reopened = FileLocalDataSource(directory: () async => dir, clock: () => now);
      expect((await LocalAccountsRepository(reopened).getById(cash.id)).balancePaisa, 65000);
      final txns = await LocalTransactionsRepository(reopened).watchAll().first;
      expect(txns.single.description, 'Momo');
      await reopened.close();
    });

    test('enforces backend limits so guest data can always sync', () async {
      final source = FileLocalDataSource.inMemory(initialData: _withBuiltIns(now), clock: () => now);
      final accounts = LocalAccountsRepository(source, clock: () => now);
      await expectLater(
        accounts.create(name: 'x' * 101, type: AccountType.cash),
        throwsRepo(RepositoryErrorCode.validation),
      );
      await expectLater(
        accounts.create(name: 'Cash', type: AccountType.cash, currency: 'RS'),
        throwsRepo(RepositoryErrorCode.validation),
      );
      final cash = await accounts.create(name: 'Cash', type: AccountType.cash, openingBalancePaisa: 1000);
      await expectLater(
        LocalTransactionsRepository(source, clock: () => now).create(
          type: TxnType.expense,
          amountPaisa: 100,
          accountId: cash.id,
          categoryId: defaultCategoryId(CategoryKind.expense, 'Food'),
          date: now,
          description: 'd' * 256,
        ),
        throwsRepo(RepositoryErrorCode.validation),
      );
    });

    test('an account that is already negative can still be improved', () async {
      final start = _withBuiltIns(now);
      final legacy = Account(
        id: newId(),
        name: 'Old',
        type: AccountType.cash,
        openingBalancePaisa: 0,
        balancePaisa: 0,
        createdAt: now,
        updatedAt: now,
      );
      start.accounts[legacy.id] = legacy;
      final overspent = TxnRecord(
        id: newId(),
        type: TxnType.expense,
        amountPaisa: 500,
        accountId: legacy.id,
        categoryId: defaultCategoryId(CategoryKind.expense, 'Food'),
        date: now,
        createdAt: now,
        updatedAt: now,
      );
      start.transactions[overspent.id] = overspent;
      final source = FileLocalDataSource.inMemory(initialData: start, clock: () => now);
      final txns = LocalTransactionsRepository(source, clock: () => now);

      await txns.update(overspent.copyWith(amountPaisa: 200)); // -500 -> -200: allowed
      expect((await LocalAccountsRepository(source).getById(legacy.id)).balancePaisa, -200);
      await expectLater(
        txns.update(overspent.copyWith(amountPaisa: 900)),
        throwsRepo(RepositoryErrorCode.insufficientBalance),
      );
    });
  });
}
