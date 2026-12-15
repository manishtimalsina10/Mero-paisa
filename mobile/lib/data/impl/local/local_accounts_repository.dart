import '../../models/models.dart';
import '../../repositories/repositories.dart';
import '../../sources/local/local_data_source.dart';
import 'local_rules.dart';

/// Accounts stored on the device. Used as-is for an offline guest, and as
/// the local half of the signed-in offline-first repository.
class LocalAccountsRepository implements AccountsRepository {
  LocalAccountsRepository(this._source, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final LocalDataSource _source;
  final DateTime Function() _clock;

  DateTime _now() => _clock().toUtc();

  @override
  Stream<List<Account>> watchAll({bool includeArchived = false}) => _source.watch((s) {
        final list = s.accounts.values
            .where((a) => !a.isDeleted && (includeArchived || !a.isArchived))
            .map(s.withBalance)
            .toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return List<Account>.unmodifiable(list);
      });

  @override
  Stream<Account?> watchById(String id) => _source.watch((s) {
        final a = s.accounts[id];
        return a == null || a.isDeleted ? null : s.withBalance(a);
      });

  @override
  Future<Account> getById(String id) async {
    final s = await _source.read();
    return s.withBalance(LocalRules.liveAccount(s, id));
  }

  @override
  Future<Account> create({
    required String name,
    required AccountType type,
    int openingBalancePaisa = 0,
    String currency = 'NPR',
  }) async {
    final validName = LocalRules.name(name, what: 'Account');
    final validCurrency = LocalRules.currency(currency);
    if (openingBalancePaisa < 0) throw LocalRules.validation('Opening balance cannot be negative.');
    return _source.write((d) {
      final now = _now();
      final account = Account(
        id: newId(),
        name: validName,
        type: type,
        currency: validCurrency,
        openingBalancePaisa: openingBalancePaisa,
        balancePaisa: openingBalancePaisa,
        createdAt: now,
        updatedAt: now,
      );
      d.accounts[account.id] = account;
      return account;
    });
  }

  @override
  Future<Account> update(String id, {String? name, AccountType? type}) async {
    final validName = name == null ? null : LocalRules.name(name, what: 'Account');
    return _source.write((d) {
      final updated = LocalRules.liveAccount(d, id).copyWith(
        name: validName,
        type: type,
        updatedAt: _now(),
        syncStatus: SyncStatus.pending,
      );
      d.accounts[id] = updated;
      return d.withBalance(updated);
    });
  }

  @override
  Future<Account> setArchived(String id, {required bool archived}) => _source.write((d) {
        final updated = LocalRules.liveAccount(d, id).copyWith(
          isArchived: archived,
          updatedAt: _now(),
          syncStatus: SyncStatus.pending,
        );
        d.accounts[id] = updated;
        return d.withBalance(updated);
      });

  @override
  Future<void> delete(String id) => _source.write((d) {
        final current = LocalRules.liveAccount(d, id);
        final inUse = d.transactions.values.any((t) => !t.isDeleted && (t.accountId == id || t.toAccountId == id));
        if (inUse) {
          throw const RepositoryException(
            RepositoryErrorCode.notAllowed,
            'This account has transactions. Archive it instead.',
          );
        }
        final now = _now();
        d.accounts[id] = current.copyWith(deletedAt: now, updatedAt: now, syncStatus: SyncStatus.pending);
      });
}
