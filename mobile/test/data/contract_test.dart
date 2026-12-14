import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mero_paisa/data/capabilities.dart';
import 'package:mero_paisa/data/fakes/in_memory_database.dart';
import 'package:mero_paisa/data/fakes/seed_data.dart';
import 'package:mero_paisa/data/models/models.dart';
import 'package:mero_paisa/data/repositories/repositories.dart';
import 'package:mero_paisa/data/repository_providers.dart';

void main() {
  final fixedNow = DateTime(2026, 12, 14, 10);

  ProviderContainer container() {
    final db = InMemoryDatabase(clock: () => fixedNow);
    seedDemoData(db);
    final c = ProviderContainer(overrides: [inMemoryDatabaseProvider.overrideWithValue(db)]);
    addTearDown(c.dispose);
    return c;
  }

  test('models round-trip through JSON', () {
    final t = TxnRecord(
      id: newId(),
      type: TxnType.transfer,
      amountPaisa: 12345,
      accountId: 'a',
      toAccountId: 'b',
      date: DateTime(2026, 12, 1),
      createdAt: fixedNow.toUtc(),
      updatedAt: fixedNow.toUtc(),
    );
    final back = TxnRecord.fromJson(t.toJson());
    expect(back.toJson(), t.toJson());
    expect(back.copyWith(description: 'x').copyWith(description: null).description, isNull);
    expect(defaultCategoryId(CategoryKind.expense, 'Food'), defaultCategoryId(CategoryKind.expense, ' food '));
    expect(RegExp(r'^[0-9a-f-]{36}$').hasMatch(defaultCategoryId(CategoryKind.expense, 'Food')), isTrue);
  });

  test('seed data: balances, categories, dashboard, guest capabilities', () async {
    final c = container();
    final accounts = await c.read(accountsRepositoryProvider).watchAll().first;
    expect({for (final a in accounts) a.name: a.balancePaisa}, {
      'Cash': 387000,
      'eSewa': 1963050,
      'Khalti': 105000,
      'Nabil Bank': 12380000,
    });
    expect(await c.read(categoriesRepositoryProvider).watchAll().first, hasLength(16));
    final dash = await c.read(dashboardRepositoryProvider).watch().first;
    expect(dash.totalBalancePaisa, 387000 + 1963050 + 105000 + 12380000);
    expect(dash.recentTransactions, hasLength(5));
    expect(dash.recentTransactions.first.description, 'Momo at Newa Lahana');

    await c.read(sessionProvider.future);
    expect(c.read(capabilitiesProvider).canUseTransfers, isTrue);
    expect(c.read(capabilitiesProvider).canSync, isFalse);
  });

  test('watchAll emits on change, hides soft-deleted, rejects overspend', () async {
    final c = container();
    final txns = c.read(transactionsRepositoryProvider);
    final emitted = <int>[];
    final sub = txns.watchAll().listen((l) => emitted.add(l.length));
    await pumpEventQueue();
    expect(emitted, [10], reason: 'emits immediately');

    final created = await txns.create(
      type: TxnType.expense,
      amountPaisa: 5000,
      accountId: SeedIds.cash,
      categoryId: defaultCategoryId(CategoryKind.expense, 'Food'),
      date: fixedNow,
    );
    expect(created.syncStatus, SyncStatus.pending);
    await txns.delete(created.id);
    await pumpEventQueue();
    expect(emitted, [10, 11, 10]);
    await expectLater(txns.getById(created.id), throwsA(isA<RepositoryException>()));

    await expectLater(
      txns.create(
        type: TxnType.transfer,
        amountPaisa: 99999999,
        accountId: SeedIds.khalti,
        toAccountId: SeedIds.cash,
        date: fixedNow,
      ),
      throwsA(isA<RepositoryException>().having((e) => e.code, 'code', RepositoryErrorCode.insufficientBalance)),
    );
    await pumpEventQueue();
    expect(emitted.last, 10, reason: 'rejected write saved nothing');
    await sub.cancel();
  });

  test('sign in from guest marks data synced and flips capabilities', () async {
    final c = container();
    final sessions = <SessionMode>[];
    final sub = c.listen(sessionProvider, (_, next) => next.whenData((s) => sessions.add(s.mode)), fireImmediately: true);
    await pumpEventQueue();
    await c.read(sessionRepositoryProvider).signIn(email: 'ram@example.com', password: 'password123');
    await pumpEventQueue();
    expect(sessions, [SessionMode.guest, SessionMode.signedIn]);
    expect(c.read(capabilitiesProvider).canUseBudgets, isTrue);
    final all = await c.read(transactionsRepositoryProvider).watchAll().first;
    expect(all.every((t) => t.syncStatus == SyncStatus.synced), isTrue);
    sub.close();
  });
}
