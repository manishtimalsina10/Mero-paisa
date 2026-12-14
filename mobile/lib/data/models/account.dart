import 'model_json.dart';
import 'sync_status.dart';

/// Matches the backend's `AccountType` (backend/app/modules/accounts/models.py).
enum AccountType { cash, bank, esewa, khalti, other }

const _unset = Object();

/// A wallet or bank account.
///
/// Money is in **paisa** (1 NPR = 100 paisa) as an `int`, never a double.
/// Use `formatPaisa` / `parsePaisa` from `core/local/money.dart` at the UI edge.
class Account {
  final String id;
  final String name;
  final AccountType type;
  final String currency;
  final int openingBalancePaisa;

  /// Opening balance plus all non-deleted transactions. Computed and kept
  /// up to date by the repository; the UI only reads it.
  final int balancePaisa;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncStatus syncStatus;

  const Account({
    required this.id,
    required this.name,
    required this.type,
    this.currency = 'NPR',
    required this.openingBalancePaisa,
    required this.balancePaisa,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = SyncStatus.pending,
  });

  bool get isDeleted => deletedAt != null;

  Account copyWith({
    String? id,
    String? name,
    AccountType? type,
    String? currency,
    int? openingBalancePaisa,
    int? balancePaisa,
    bool? isArchived,
    DateTime? createdAt,
    DateTime? updatedAt,
    Object? deletedAt = _unset,
    SyncStatus? syncStatus,
  }) =>
      Account(
        id: id ?? this.id,
        name: name ?? this.name,
        type: type ?? this.type,
        currency: currency ?? this.currency,
        openingBalancePaisa: openingBalancePaisa ?? this.openingBalancePaisa,
        balancePaisa: balancePaisa ?? this.balancePaisa,
        isArchived: isArchived ?? this.isArchived,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: identical(deletedAt, _unset) ? this.deletedAt : deletedAt as DateTime?,
        syncStatus: syncStatus ?? this.syncStatus,
      );

  factory Account.fromJson(Map<String, dynamic> json) => Account(
        id: json['id'] as String,
        name: json['name'] as String,
        type: enumByName(AccountType.values, json['type'], AccountType.other),
        currency: json['currency'] as String? ?? 'NPR',
        openingBalancePaisa: json['opening_balance_paisa'] as int,
        balancePaisa: json['balance_paisa'] as int? ?? json['opening_balance_paisa'] as int,
        isArchived: json['is_archived'] as bool? ?? false,
        createdAt: parseUtc(json['created_at']),
        updatedAt: parseUtc(json['updated_at']),
        deletedAt: parseUtcOrNull(json['deleted_at']),
        syncStatus: SyncStatus.fromName(json['sync_status']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'currency': currency,
        'opening_balance_paisa': openingBalancePaisa,
        'balance_paisa': balancePaisa,
        'is_archived': isArchived,
        'created_at': toIsoUtc(createdAt),
        'updated_at': toIsoUtc(updatedAt),
        'deleted_at': deletedAt == null ? null : toIsoUtc(deletedAt!),
        'sync_status': syncStatus.name,
      };
}
