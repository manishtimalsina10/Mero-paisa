import 'model_json.dart';
import 'sync_status.dart';

enum TxnType { expense, income, transfer }

/// Matches the backend's `TransactionSource`.
enum TxnSource { manual, voice, detected }

const _unset = Object();

/// One money movement: an expense, an income, or a transfer between two of
/// the user's accounts.
///
/// Rules (enforced by every repository, asserted here in debug builds):
/// * `expense` / `income`: [categoryId] is set (of the matching kind) and
///   [toAccountId] is null.
/// * `transfer`: [toAccountId] is set and differs from [accountId];
///   [categoryId] is null.
/// * [amountPaisa] > 0. Money is in paisa (1 NPR = 100 paisa).
class TxnRecord {
  final String id;
  final TxnType type;
  final int amountPaisa;

  /// The account money leaves (expense, transfer) or enters (income).
  final String accountId;

  /// Destination account; transfers only.
  final String? toAccountId;
  final String? categoryId;
  final String? description;
  final String? notes;

  /// The calendar day of the transaction (local, time is midnight).
  final DateTime date;
  final TxnSource source;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncStatus syncStatus;

  TxnRecord({
    required this.id,
    required this.type,
    required this.amountPaisa,
    required this.accountId,
    this.toAccountId,
    this.categoryId,
    this.description,
    this.notes,
    required this.date,
    this.source = TxnSource.manual,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = SyncStatus.pending,
  })  : assert(amountPaisa > 0, 'amountPaisa must be positive'),
        assert(
          type == TxnType.transfer
              ? toAccountId != null && toAccountId != accountId && categoryId == null
              : categoryId != null && toAccountId == null,
          'transfer needs toAccountId and no category; income/expense need a category and no toAccountId',
        );

  bool get isDeleted => deletedAt != null;
  bool get isTransfer => type == TxnType.transfer;

  TxnRecord copyWith({
    String? id,
    TxnType? type,
    int? amountPaisa,
    String? accountId,
    Object? toAccountId = _unset,
    Object? categoryId = _unset,
    Object? description = _unset,
    Object? notes = _unset,
    DateTime? date,
    TxnSource? source,
    DateTime? createdAt,
    DateTime? updatedAt,
    Object? deletedAt = _unset,
    SyncStatus? syncStatus,
  }) =>
      TxnRecord(
        id: id ?? this.id,
        type: type ?? this.type,
        amountPaisa: amountPaisa ?? this.amountPaisa,
        accountId: accountId ?? this.accountId,
        toAccountId: identical(toAccountId, _unset) ? this.toAccountId : toAccountId as String?,
        categoryId: identical(categoryId, _unset) ? this.categoryId : categoryId as String?,
        description: identical(description, _unset) ? this.description : description as String?,
        notes: identical(notes, _unset) ? this.notes : notes as String?,
        date: date ?? this.date,
        source: source ?? this.source,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: identical(deletedAt, _unset) ? this.deletedAt : deletedAt as DateTime?,
        syncStatus: syncStatus ?? this.syncStatus,
      );

  factory TxnRecord.fromJson(Map<String, dynamic> json) => TxnRecord(
        id: json['id'] as String,
        type: enumByName(TxnType.values, json['type'], TxnType.expense),
        amountPaisa: json['amount_paisa'] as int,
        accountId: json['account_id'] as String,
        toAccountId: json['to_account_id'] as String?,
        categoryId: json['category_id'] as String?,
        description: json['description'] as String?,
        notes: json['notes'] as String?,
        date: parseIsoDate(json['date']),
        source: enumByName(TxnSource.values, json['source'], TxnSource.manual),
        createdAt: parseUtc(json['created_at']),
        updatedAt: parseUtc(json['updated_at']),
        deletedAt: parseUtcOrNull(json['deleted_at']),
        syncStatus: SyncStatus.fromName(json['sync_status']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'amount_paisa': amountPaisa,
        'account_id': accountId,
        'to_account_id': toAccountId,
        'category_id': categoryId,
        'description': description,
        'notes': notes,
        'date': toIsoDate(date),
        'source': source.name,
        'created_at': toIsoUtc(createdAt),
        'updated_at': toIsoUtc(updatedAt),
        'deleted_at': deletedAt == null ? null : toIsoUtc(deletedAt!),
        'sync_status': syncStatus.name,
      };
}
