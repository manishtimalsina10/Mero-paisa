import '../models/models.dart';

/// Accounts and wallets.
///
/// Contract shared by every implementation (in-memory fake, offline guest,
/// signed-in offline-first):
/// * [watchAll] emits **immediately** with the current data, then again after
///   every change, from any screen or source.
/// * Soft-deleted records (`deletedAt != null`) are **never** emitted or
///   returned; [getById] treats them as missing.
/// * Ids are generated on the device (UUID v4) at creation time.
/// * Every write sets `updatedAt` and marks the record `SyncStatus.pending`
///   (the sync layer later flips it to `synced`).
/// * Failures are thrown as `RepositoryException`.
abstract class AccountsRepository {
  /// Accounts sorted by name. Archived accounts are left out unless
  /// [includeArchived] is true.
  Stream<List<Account>> watchAll({bool includeArchived = false});

  /// One account; emits null if it does not exist or was deleted.
  Stream<Account?> watchById(String id);

  /// Throws `notFound` if missing or deleted.
  Future<Account> getById(String id);

  /// Throws `validation` for an empty name or a negative opening balance.
  Future<Account> create({
    required String name,
    required AccountType type,
    int openingBalancePaisa = 0,
    String currency = 'NPR',
  });

  Future<Account> update(String id, {String? name, AccountType? type});

  /// Archived accounts keep their history but are hidden from pickers.
  Future<Account> setArchived(String id, {required bool archived});

  /// Soft delete. Throws `notAllowed` if the account still has transactions
  /// (archive it instead).
  Future<void> delete(String id);
}
