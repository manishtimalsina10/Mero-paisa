import '../../models/model_json.dart' show dateOnly;
import '../../models/models.dart';
import '../../repositories/repositories.dart';
import '../../sources/local/local_data_source.dart';
import '../../sources/local/local_snapshot.dart';
import 'local_rules.dart';

/// Expenses, incomes and transfers stored on the device.
///
/// Each write runs inside one `LocalDataSource.write`, so validation, the
/// change and the balance check are atomic: if anything throws, nothing is
/// saved.
class LocalTransactionsRepository implements TransactionsRepository {
  LocalTransactionsRepository(this._source, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final LocalDataSource _source;
  final DateTime Function() _clock;

  DateTime _now() => _clock().toUtc();

  @override
  Stream<List<TxnRecord>> watchAll({TxnQuery query = const TxnQuery()}) =>
      _source.watch((s) => List<TxnRecord>.unmodifiable(_query(s, query)));

  @override
  Stream<TxnRecord?> watchById(String id) => _source.watch((s) {
        final t = s.transactions[id];
        return t == null || t.isDeleted ? null : t;
      });

  @override
  Future<TxnRecord> getById(String id) async => LocalRules.liveTransaction(await _source.read(), id);

  @override
  Future<TxnRecord> create({
    required TxnType type,
    required int amountPaisa,
    required String accountId,
    String? toAccountId,
    String? categoryId,
    required DateTime date,
    String? description,
    String? notes,
    TxnSource source = TxnSource.manual,
  }) async {
    final cleanDescription = LocalRules.description(description);
    return _source.write((d) {
      _validate(d, type: type, amountPaisa: amountPaisa, accountId: accountId, toAccountId: toAccountId, categoryId: categoryId);
      final now = _now();
      final record = TxnRecord(
        id: newId(),
        type: type,
        amountPaisa: amountPaisa,
        accountId: accountId,
        toAccountId: type == TxnType.transfer ? toAccountId : null,
        categoryId: type == TxnType.transfer ? null : categoryId,
        description: cleanDescription,
        notes: LocalRules.notes(notes),
        date: dateOnly(date),
        source: source,
        createdAt: now,
        updatedAt: now,
      );
      _apply(d, record, previous: null);
      return record;
    });
  }

  @override
  Future<TxnRecord> update(TxnRecord edited) async {
    final cleanDescription = LocalRules.description(edited.description);
    return _source.write((d) {
      final previous = LocalRules.liveTransaction(d, edited.id);
      _rejectSyncedTransfer(d, previous);
      _validate(
        d,
        type: edited.type,
        amountPaisa: edited.amountPaisa,
        accountId: edited.accountId,
        toAccountId: edited.toAccountId,
        categoryId: edited.categoryId,
      );
      final now = _now();
      if (edited.type != previous.type && d.remoteIds.containsKey(previous.id)) {
        // The server can't change a transaction's type, so a synced one is
        // replaced: the old record is deleted and a new one (new id) added.
        final replacement = edited.copyWith(
          id: newId(),
          createdAt: previous.createdAt,
          source: previous.source,
          date: dateOnly(edited.date),
          description: cleanDescription,
          notes: LocalRules.notes(edited.notes),
          updatedAt: now,
          deletedAt: null,
          syncStatus: SyncStatus.pending,
        );
        _applyAll(
          d,
          [previous.copyWith(deletedAt: now, updatedAt: now, syncStatus: SyncStatus.pending), replacement],
          previous: [previous],
        );
        return replacement;
      }
      final record = edited.copyWith(
        createdAt: previous.createdAt,
        source: previous.source,
        date: dateOnly(edited.date),
        description: cleanDescription,
        notes: LocalRules.notes(edited.notes),
        updatedAt: now,
        deletedAt: null,
        syncStatus: SyncStatus.pending,
      );
      _apply(d, record, previous: previous);
      return record;
    });
  }

  @override
  Future<void> delete(String id) => _source.write((d) {
        final previous = LocalRules.liveTransaction(d, id);
        _rejectSyncedTransfer(d, previous);
        final now = _now();
        _apply(d, previous.copyWith(deletedAt: now, updatedAt: now, syncStatus: SyncStatus.pending), previous: previous);
      });

  /// The server keeps transfers as permanent records (no edit or delete), so
  /// once one is uploaded it is fixed here too.
  static void _rejectSyncedTransfer(LocalSnapshot d, TxnRecord previous) {
    if (previous.type == TxnType.transfer && d.remoteIds.containsKey(previous.id)) {
      throw const RepositoryException(
        RepositoryErrorCode.notAllowed,
        "A synced transfer can't be changed. Add a transfer the other way to undo it.",
      );
    }
  }

  /// Stores [record] in the working copy, then rejects the whole write if an
  /// affected account ends below zero *and* lower than it was. (An account
  /// that was already negative, e.g. from old data, can still be improved.)
  void _apply(LocalSnapshot d, TxnRecord record, {required TxnRecord? previous}) =>
      _applyAll(d, [record], previous: [?previous]);

  void _applyAll(LocalSnapshot d, List<TxnRecord> records, {required List<TxnRecord> previous}) {
    final affected = {
      for (final r in [...records, ...previous]) ...[r.accountId, ?r.toAccountId],
    };
    final before = {for (final id in affected) id: d.balanceOf(id)};
    for (final record in records) {
      d.transactions[record.id] = record;
    }
    for (final id in affected) {
      final after = d.balanceOf(id);
      if (after < 0 && after < before[id]!) {
        final name = d.accounts[id]?.name ?? 'account';
        throw RepositoryException(RepositoryErrorCode.insufficientBalance, "Insufficient balance in '$name'.");
      }
    }
  }

  void _validate(
    LocalSnapshot d, {
    required TxnType type,
    required int amountPaisa,
    required String accountId,
    required String? toAccountId,
    required String? categoryId,
  }) {
    if (amountPaisa <= 0) throw LocalRules.validation('Amount must be greater than zero.');
    _usableAccount(d, accountId);
    if (type == TxnType.transfer) {
      if (toAccountId == null) throw LocalRules.validation('Choose the account to transfer to.');
      if (toAccountId == accountId) throw LocalRules.validation('Choose two different accounts.');
      _usableAccount(d, toAccountId);
      return;
    }
    if (categoryId == null) throw LocalRules.validation('Choose a category.');
    final category = LocalRules.liveCategory(d, categoryId);
    final wanted = type == TxnType.income ? CategoryKind.income : CategoryKind.expense;
    if (category.kind != wanted) {
      throw LocalRules.validation('"${category.name}" is not an ${wanted.name} category.');
    }
    if (category.isArchived) throw LocalRules.validation('"${category.name}" is archived.');
  }

  void _usableAccount(LocalSnapshot d, String id) {
    final account = LocalRules.liveAccount(d, id);
    if (account.isArchived) throw LocalRules.validation('"${account.name}" is archived.');
  }

  static List<TxnRecord> _query(LocalSnapshot s, TxnQuery q) {
    final search = q.search?.trim().toLowerCase();
    final from = q.from == null ? null : dateOnly(q.from!);
    final to = q.to == null ? null : dateOnly(q.to!);
    final list = s.transactions.values.where((t) {
      if (t.isDeleted) return false;
      if (q.accountId != null && t.accountId != q.accountId && t.toAccountId != q.accountId) return false;
      if (q.categoryId != null && t.categoryId != q.categoryId) return false;
      if (q.type != null && t.type != q.type) return false;
      if (from != null && t.date.isBefore(from)) return false;
      if (to != null && t.date.isAfter(to)) return false;
      if (search != null && search.isNotEmpty) {
        final haystack = '${t.description ?? ''} ${t.notes ?? ''}'.toLowerCase();
        if (!haystack.contains(search)) return false;
      }
      return true;
    }).toList()
      ..sort(LocalRules.newestFirst);
    final limit = q.limit;
    return limit != null && list.length > limit ? list.sublist(0, limit) : list;
  }
}
