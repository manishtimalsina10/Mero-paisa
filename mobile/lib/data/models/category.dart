import 'ids.dart';
import 'model_json.dart';
import 'sync_status.dart';

enum CategoryKind { income, expense }

/// The built-in categories every user starts with (same list the backend seeds).
const kDefaultCategoryNames = <CategoryKind, List<String>>{
  CategoryKind.income: ['Salary', 'Business', 'Freelancing', 'Investment', 'Gift', 'Other'],
  CategoryKind.expense: [
    'Food',
    'Transportation',
    'Shopping',
    'Rent',
    'Bills',
    'Health',
    'Education',
    'Entertainment',
    'Travel',
    'Other',
  ],
};

/// The fixed id (UUID v5) of a built-in category, identical on every device,
/// so guest data and server data can refer to the same default category.
String defaultCategoryId(CategoryKind kind, String name) =>
    deterministicId('category/${kind.name}/${name.trim().toLowerCase()}');

const _unset = Object();

class Category {
  final String id;
  final String name;
  final CategoryKind kind;

  /// Built-in category (see [kDefaultCategoryNames]); cannot be renamed,
  /// archived or deleted.
  final bool isSystem;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncStatus syncStatus;

  const Category({
    required this.id,
    required this.name,
    required this.kind,
    this.isSystem = false,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = SyncStatus.pending,
  });

  bool get isDeleted => deletedAt != null;

  Category copyWith({
    String? id,
    String? name,
    CategoryKind? kind,
    bool? isSystem,
    bool? isArchived,
    DateTime? createdAt,
    DateTime? updatedAt,
    Object? deletedAt = _unset,
    SyncStatus? syncStatus,
  }) =>
      Category(
        id: id ?? this.id,
        name: name ?? this.name,
        kind: kind ?? this.kind,
        isSystem: isSystem ?? this.isSystem,
        isArchived: isArchived ?? this.isArchived,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: identical(deletedAt, _unset) ? this.deletedAt : deletedAt as DateTime?,
        syncStatus: syncStatus ?? this.syncStatus,
      );

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json['id'] as String,
        name: json['name'] as String,
        kind: enumByName(CategoryKind.values, json['kind'], CategoryKind.expense),
        isSystem: json['is_system'] as bool? ?? false,
        isArchived: json['is_archived'] as bool? ?? false,
        createdAt: parseUtc(json['created_at']),
        updatedAt: parseUtc(json['updated_at']),
        deletedAt: parseUtcOrNull(json['deleted_at']),
        syncStatus: SyncStatus.fromName(json['sync_status']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'is_system': isSystem,
        'is_archived': isArchived,
        'created_at': toIsoUtc(createdAt),
        'updated_at': toIsoUtc(updatedAt),
        'deleted_at': deletedAt == null ? null : toIsoUtc(deletedAt!),
        'sync_status': syncStatus.name,
      };
}
