import '../models/models.dart';
import '../models/model_json.dart' show dateOnly;
import '../repositories/repositories.dart';
import 'in_memory_database.dart';

class InMemoryTransactionsRepository implements TransactionsRepository {
  InMemoryTransactionsRepository(this._db);

  final InMemoryDatabase _db;

  @override
  Stream<List<TxnRecord>> watchAll({TxnQuery query = const TxnQuery()}) => _db.watch(() {
        final search = query.search?.trim().toLowerCase();
        final from = query.from == null ? null : dateOnly(query.from!);
        final to = query.to == null ? null : dateOnly(query.to!);
        var list = _db.transactions.values.where((t) {
          if (t.isDeleted) return false;
          if (query.accountId != null && t.accountId != query.accountId && t.toAccountId != query.accountId) {
            return false;
          }
          if (query.categoryId != null && t.categoryId != query.categoryId) return false;
          if (query.type != null && t.type != query.type) return false;
          if (from != null && t.date.isBefore(from)) return false;
          if (to != null && t.date.isAfter(to)) return false;
          if (search != null && search.isNotEmpty) {
            final haystack = '${t.description ?? ''} ${t.notes ?? ''}'.toLowerCase();
            if (!haystack.contains(search)) return false;
          }
          return true;
        }).toList()
          ..sort(InMemoryDatabase.newestFirst);
        if (query.limit != null && list.length > query.limit!) list = list.sublist(0, query.limit!);
        return List<TxnRecord>.unmodifiable(list);
      });

  @override
  Stream<TxnRecord?> watchById(String id) => _db.watch(() {
        final t = _db.transactions[id];
        return t == null || t.isDeleted ? null : t;
      });

  @override
  Future<TxnRecord> getById(String id) async => _db.liveTransaction(id);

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
    await _db.simulateLatency();
    _validate(type: type, amountPaisa: amountPaisa, accountId: accountId, toAccountId: toAccountId, categoryId: categoryId);
    final now = _db.now();
    final record = TxnRecord(
      id: newId(),
      type: type,
      amountPaisa: amountPaisa,
      accountId: accountId,
      toAccountId: type == TxnType.transfer ? toAccountId : null,
      categoryId: type == TxnType.transfer ? null : categoryId,
      description: _clean(description),
      notes: _clean(notes),
      date: dateOnly(date),
      source: source,
      createdAt: now,
      updatedAt: now,
    );
    _commit(record, previous: null);
    return record;
  }

  @override
  Future<TxnRecord> update(TxnRecord edited) async {
    await _db.simulateLatency();
    final previous = _db.liveTransaction(edited.id);
    _validate(
      type: edited.type,
      amountPaisa: edited.amountPaisa,
      accountId: edited.accountId,
      toAccountId: edited.toAccountId,
      categoryId: edited.categoryId,
    );
    final record = edited.copyWith(
      createdAt: previous.createdAt,
      source: previous.source,
      date: dateOnly(edited.date),
      description: _clean(edited.description),
      notes: _clean(edited.notes),
      updatedAt: _db.now(),
      deletedAt: null,
      syncStatus: SyncStatus.pending,
    );
    _commit(record, previous: previous);
    return record;
  }

  @override
  Future<void> delete(String id) async {
    await _db.simulateLatency();
    final previous = _db.liveTransaction(id);
    final now = _db.now();
    _commit(previous.copyWith(deletedAt: now, updatedAt: now, syncStatus: SyncStatus.pending), previous: previous);
  }

  /// Writes [record], then rolls back if any affected account went negative.
  void _commit(TxnRecord record, {required TxnRecord? previous}) {
    final affected = {
      record.accountId,
      ?record.toAccountId,
      if (previous != null) previous.accountId,
      if (previous != null) ?previous.toAccountId,
    };
    _db.transactions[record.id] = record;
    for (final accountId in affected) {
      if (_db.balanceOf(accountId) < 0) {
        if (previous == null) {
          _db.transactions.remove(record.id);
        } else {
          _db.transactions[record.id] = previous;
        }
        final name = _db.accounts[accountId]?.name ?? 'account';
        throw RepositoryException(RepositoryErrorCode.insufficientBalance, "Insufficient balance in '$name'.");
      }
    }
    _db.notifyChanged();
  }

  void _validate({
    required TxnType type,
    required int amountPaisa,
    required String accountId,
    required String? toAccountId,
    required String? categoryId,
  }) {
    if (amountPaisa <= 0) {
      throw const RepositoryException(RepositoryErrorCode.validation, 'Amount must be greater than zero.');
    }
    _usableAccount(accountId);
    if (type == TxnType.transfer) {
      if (toAccountId == null) {
        throw const RepositoryException(RepositoryErrorCode.validation, 'Choose the account to transfer to.');
      }
      if (toAccountId == accountId) {
        throw const RepositoryException(RepositoryErrorCode.validation, 'Choose two different accounts.');
      }
      _usableAccount(toAccountId);
      return;
    }
    if (categoryId == null) {
      throw const RepositoryException(RepositoryErrorCode.validation, 'Choose a category.');
    }
    final category = _db.liveCategory(categoryId);
    final wanted = type == TxnType.income ? CategoryKind.income : CategoryKind.expense;
    if (category.kind != wanted) {
      throw RepositoryException(
        RepositoryErrorCode.validation,
        '"${category.name}" is not an ${wanted.name} category.',
      );
    }
    if (category.isArchived) {
      throw RepositoryException(RepositoryErrorCode.validation, '"${category.name}" is archived.');
    }
  }

  void _usableAccount(String id) {
    final account = _db.liveAccount(id);
    if (account.isArchived) {
      throw RepositoryException(RepositoryErrorCode.validation, '"${account.name}" is archived.');
    }
  }

  static String? _clean(String? text) {
    final trimmed = text?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}
