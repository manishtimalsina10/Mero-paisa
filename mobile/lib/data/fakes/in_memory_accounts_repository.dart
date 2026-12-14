import '../models/models.dart';
import '../repositories/repositories.dart';
import 'in_memory_database.dart';

class InMemoryAccountsRepository implements AccountsRepository {
  InMemoryAccountsRepository(this._db);

  final InMemoryDatabase _db;

  @override
  Stream<List<Account>> watchAll({bool includeArchived = false}) => _db.watch(() {
        final list = _db.accounts.values
            .where((a) => !a.isDeleted && (includeArchived || !a.isArchived))
            .map(_db.withBalance)
            .toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return List<Account>.unmodifiable(list);
      });

  @override
  Stream<Account?> watchById(String id) => _db.watch(() {
        final a = _db.accounts[id];
        return a == null || a.isDeleted ? null : _db.withBalance(a);
      });

  @override
  Future<Account> getById(String id) async => _db.withBalance(_db.liveAccount(id));

  @override
  Future<Account> create({
    required String name,
    required AccountType type,
    int openingBalancePaisa = 0,
    String currency = 'NPR',
  }) async {
    await _db.simulateLatency();
    final trimmed = _validName(name);
    if (openingBalancePaisa < 0) {
      throw const RepositoryException(RepositoryErrorCode.validation, 'Opening balance cannot be negative.');
    }
    final now = _db.now();
    final account = Account(
      id: newId(),
      name: trimmed,
      type: type,
      currency: currency,
      openingBalancePaisa: openingBalancePaisa,
      balancePaisa: openingBalancePaisa,
      createdAt: now,
      updatedAt: now,
    );
    _db.accounts[account.id] = account;
    _db.notifyChanged();
    return account;
  }

  @override
  Future<Account> update(String id, {String? name, AccountType? type}) async {
    await _db.simulateLatency();
    final current = _db.liveAccount(id);
    final updated = current.copyWith(
      name: name == null ? null : _validName(name),
      type: type,
      updatedAt: _db.now(),
      syncStatus: SyncStatus.pending,
    );
    _db.accounts[id] = updated;
    _db.notifyChanged();
    return _db.withBalance(updated);
  }

  @override
  Future<Account> setArchived(String id, {required bool archived}) async {
    await _db.simulateLatency();
    final updated = _db.liveAccount(id).copyWith(isArchived: archived, updatedAt: _db.now(), syncStatus: SyncStatus.pending);
    _db.accounts[id] = updated;
    _db.notifyChanged();
    return _db.withBalance(updated);
  }

  @override
  Future<void> delete(String id) async {
    await _db.simulateLatency();
    final current = _db.liveAccount(id);
    final inUse = _db.transactions.values.any((t) => !t.isDeleted && (t.accountId == id || t.toAccountId == id));
    if (inUse) {
      throw const RepositoryException(
        RepositoryErrorCode.notAllowed,
        'This account has transactions. Archive it instead.',
      );
    }
    final now = _db.now();
    _db.accounts[id] = current.copyWith(deletedAt: now, updatedAt: now, syncStatus: SyncStatus.pending);
    _db.notifyChanged();
  }

  String _validName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const RepositoryException(RepositoryErrorCode.validation, 'Account name is required.');
    }
    return trimmed;
  }
}
