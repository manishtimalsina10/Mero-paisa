import '../models/models.dart';

/// Filters for [TransactionsRepository.watchAll]. All fields are optional and
/// combined with AND.
class TxnQuery {
  /// Matches either side of a transfer.
  final String? accountId;
  final String? categoryId;
  final TxnType? type;

  /// Inclusive calendar-day range.
  final DateTime? from;
  final DateTime? to;

  /// Case-insensitive match on description and notes.
  final String? search;

  /// At most this many results (newest first); null for all.
  final int? limit;

  const TxnQuery({this.accountId, this.categoryId, this.type, this.from, this.to, this.search, this.limit});
}

/// Expenses, incomes and transfers.
///
/// Same contract as `AccountsRepository`: [watchAll] emits immediately and on
/// every change, soft-deleted records (`deletedAt != null`) are never
/// emitted, ids are client-generated, writes set `updatedAt` and mark the
/// record pending, errors are `RepositoryException`.
///
/// Every write keeps account balances consistent and atomic: a change that
/// would take any affected account below zero is rejected with
/// `insufficientBalance` and nothing is saved. Changes here also update
/// `AccountsRepository.watchAll` and `DashboardRepository.watch`.
abstract class TransactionsRepository {
  /// Newest first (by `date`, then `createdAt`).
  Stream<List<TxnRecord>> watchAll({TxnQuery query = const TxnQuery()});

  /// One transaction; emits null if it does not exist or was deleted.
  Stream<TxnRecord?> watchById(String id);

  /// Throws `notFound` if missing or deleted.
  Future<TxnRecord> getById(String id);

  /// Validates the `TxnRecord` rules: amount > 0, accounts exist and are not
  /// archived, a transfer has a different [toAccountId] and no category, an
  /// income/expense has a category of the matching kind (`validation`).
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
  });

  /// Saves an edited copy (`existing.copyWith(...)`). The repository keeps
  /// `id`, `createdAt` and `source`, sets `updatedAt` and `syncStatus`, and
  /// re-validates like [create]. Use the returned record afterwards: when a
  /// transaction already synced to the server changes type, it is replaced
  /// by a new record with a new `id`.
  Future<TxnRecord> update(TxnRecord edited);

  /// Soft delete; rejected with `insufficientBalance` if removing an income
  /// would take its account below zero.
  Future<void> delete(String id);
}
