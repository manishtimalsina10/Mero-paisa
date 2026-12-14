import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'fakes/in_memory_accounts_repository.dart';
import 'fakes/in_memory_categories_repository.dart';
import 'fakes/in_memory_dashboard_repository.dart';
import 'fakes/in_memory_database.dart';
import 'fakes/in_memory_session_repository.dart';
import 'fakes/in_memory_transactions_repository.dart';
import 'fakes/seed_data.dart';
import 'models/models.dart';
import 'repositories/repositories.dart';

/// All repositories the app uses, as one bundle so they always come from the
/// same source (fakes, or the real local/remote implementations).
class Repositories {
  final AccountsRepository accounts;
  final CategoriesRepository categories;
  final TransactionsRepository transactions;
  final DashboardRepository dashboard;
  final SessionRepository session;

  const Repositories({
    required this.accounts,
    required this.categories,
    required this.transactions,
    required this.dashboard,
    required this.session,
  });

  factory Repositories.inMemory(InMemoryDatabase db) => Repositories(
        accounts: InMemoryAccountsRepository(db),
        categories: InMemoryCategoriesRepository(db),
        transactions: InMemoryTransactionsRepository(db),
        dashboard: InMemoryDashboardRepository(db),
        session: InMemorySessionRepository(db),
      );
}

/// The in-memory database behind the fakes, seeded with demo NPR data and a
/// guest session. Override it in tests for a different seed or clock:
/// `inMemoryDatabaseProvider.overrideWithValue(InMemoryDatabase(clock: ...))`.
final inMemoryDatabaseProvider = Provider<InMemoryDatabase>((ref) {
  final db = InMemoryDatabase();
  seedDemoData(db);
  ref.onDispose(db.dispose);
  return db;
});

/// THE single override point for where data comes from.
///
/// Defaults to the in-memory fakes, so screens can be built and tested
/// before the real implementations exist. Track A replaces this body (or
/// overrides it in `main.dart`) with the guest-local / signed-in
/// offline-first repositories. Nothing else needs to change.
final repositoriesProvider = Provider<Repositories>((ref) {
  return Repositories.inMemory(ref.watch(inMemoryDatabaseProvider));
});

final accountsRepositoryProvider = Provider<AccountsRepository>((ref) => ref.watch(repositoriesProvider).accounts);

final categoriesRepositoryProvider = Provider<CategoriesRepository>((ref) => ref.watch(repositoriesProvider).categories);

final transactionsRepositoryProvider =
    Provider<TransactionsRepository>((ref) => ref.watch(repositoriesProvider).transactions);

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) => ref.watch(repositoriesProvider).dashboard);

final sessionRepositoryProvider = Provider<SessionRepository>((ref) => ref.watch(repositoriesProvider).session);

/// The current session (signed out / guest / signed in), live.
final sessionProvider = StreamProvider<AppSession>((ref) => ref.watch(sessionRepositoryProvider).watchSession());
