class Category {
  final String id;
  final String name;
  final String kind; // "income" | "expense"
  final bool isSystem;
  final bool isArchived;

  const Category({
    required this.id,
    required this.name,
    required this.kind,
    required this.isSystem,
    required this.isArchived,
  });

  factory Category.fromJson(Map<String, dynamic> json) => Category(
        id: json['id'] as String,
        name: json['name'] as String,
        kind: json['kind'] as String,
        isSystem: json['is_system'] as bool,
        isArchived: json['is_archived'] as bool,
      );
}
