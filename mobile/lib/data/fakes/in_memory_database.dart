import 'dart:async';

import '../models/models.dart';
import '../repositories/repository_exception.dart';

/// Shared in-memory state behind the fake repositories, so a transaction
/// added through one repository shows up in accounts and the dashboard.
///
/// For UI development and tests only: nothing is persisted.
class InMemoryDatabase {
  InMemoryDatabase({DateTime Function()? clock, this.latency = Duration.zero}) : clock = clock ?? DateTime.now;

  /// "Now", injectable so tests and seed data are deterministic.
  final DateTime Function() clock;

  /// Artificial delay on every write, to see loading states in the UI.
  final Duration latency;

  /// Accounts are stored with `balancePaisa` = opening balance; the real
  /// balance is computed on read by [withBalance].
  final accounts = <String, Account>{};
  final categories = <String, Category>{};
  final transactions = <String, TxnRecord>{};
  AppSession session = const AppSession.signedOut();

  final _changes = StreamController<void>.broadcast();
  bool _disposed = false;

  /// Call after every write; re-runs every active [watch] query.
  void notifyChanged() {
    if (!_disposed) _changes.add(null);
  }

  /// A stream that emits `query()` immediately on listen and again after
  /// every [notifyChanged].
  Stream<T> watch<T>(T Function() query) {
    late final StreamController<T> controller;
    StreamSubscription<void>? sub;
    controller = StreamController<T>(
      onListen: () {
        controller.add(query());
        sub = _changes.stream.listen((_) {
          if (!controller.isClosed) controller.add(query());
        });
      },
      onCancel: () async {
        await sub?.cancel();
        await controller.close();
      },
    );
    return controller.stream;
  }

  Future<void> simulateLatency() => latency == Duration.zero ? Future.value() : Future.delayed(latency);

  DateTime now() => clock().toUtc();

  // ---- balances ----------------------------------------------------------

  /// Opening balance plus all non-deleted transactions touching [accountId].
  int balanceOf(String accountId) {
    final account = accounts[accountId];
    if (account == null) return 0;
    var balance = account.openingBalancePaisa;
    for (final t in transactions.values) {
      if (t.isDeleted) continue;
      balance += _effectOn(accountId, t);
    }
    return balance;
  }

  static int _effectOn(String accountId, TxnRecord t) {
    var effect = 0;
    if (t.accountId == accountId) {
      effect += t.type == TxnType.income ? t.amountPaisa : -t.amountPaisa;
    }
    if (t.type == TxnType.transfer && t.toAccountId == accountId) effect += t.amountPaisa;
    return effect;
  }

  Account withBalance(Account a) => a.copyWith(balancePaisa: balanceOf(a.id));

  // ---- lookups -----------------------------------------------------------

  Account liveAccount(String id) {
    final a = accounts[id];
    if (a == null || a.isDeleted) throw const RepositoryException(RepositoryErrorCode.notFound, 'Account not found.');
    return a;
  }

  Category liveCategory(String id) {
    final c = categories[id];
    if (c == null || c.isDeleted) throw const RepositoryException(RepositoryErrorCode.notFound, 'Category not found.');
    return c;
  }

  TxnRecord liveTransaction(String id) {
    final t = transactions[id];
    if (t == null || t.isDeleted) {
      throw const RepositoryException(RepositoryErrorCode.notFound, 'Transaction not found.');
    }
    return t;
  }

  /// Newest first by date, then by creation time.
  static int newestFirst(TxnRecord a, TxnRecord b) {
    final byDate = b.date.compareTo(a.date);
    return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
  }

  void dispose() {
    _disposed = true;
    _changes.close();
  }
}
