import '../models/models.dart';
import '../repositories/repositories.dart';
import 'in_memory_database.dart';

class InMemoryCategoriesRepository implements CategoriesRepository {
  InMemoryCategoriesRepository(this._db);

  final InMemoryDatabase _db;

  @override
  Stream<List<Category>> watchAll({CategoryKind? kind, bool includeArchived = false}) => _db.watch(() {
        final list = _db.categories.values
            .where((c) => !c.isDeleted && (kind == null || c.kind == kind) && (includeArchived || !c.isArchived))
            .toList()
          ..sort((a, b) {
            if (a.isSystem != b.isSystem) return a.isSystem ? -1 : 1;
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
        return List<Category>.unmodifiable(list);
      });

  @override
  Future<Category> getById(String id) async => _db.liveCategory(id);

  @override
  Future<Category> create({required String name, required CategoryKind kind}) async {
    await _db.simulateLatency();
    final trimmed = _validName(name, kind);
    final now = _db.now();
    final category = Category(id: newId(), name: trimmed, kind: kind, createdAt: now, updatedAt: now);
    _db.categories[category.id] = category;
    _db.notifyChanged();
    return category;
  }

  @override
  Future<Category> rename(String id, String name) async {
    await _db.simulateLatency();
    final current = _editable(id);
    final updated = current.copyWith(
      name: _validName(name, current.kind, exceptId: id),
      updatedAt: _db.now(),
      syncStatus: SyncStatus.pending,
    );
    _db.categories[id] = updated;
    _db.notifyChanged();
    return updated;
  }

  @override
  Future<Category> setArchived(String id, {required bool archived}) async {
    await _db.simulateLatency();
    final updated = _editable(id).copyWith(isArchived: archived, updatedAt: _db.now(), syncStatus: SyncStatus.pending);
    _db.categories[id] = updated;
    _db.notifyChanged();
    return updated;
  }

  @override
  Future<void> delete(String id) async {
    await _db.simulateLatency();
    final current = _editable(id);
    if (_db.transactions.values.any((t) => !t.isDeleted && t.categoryId == id)) {
      throw const RepositoryException(
        RepositoryErrorCode.notAllowed,
        'This category is used by transactions. Archive it instead.',
      );
    }
    final now = _db.now();
    _db.categories[id] = current.copyWith(deletedAt: now, updatedAt: now, syncStatus: SyncStatus.pending);
    _db.notifyChanged();
  }

  Category _editable(String id) {
    final c = _db.liveCategory(id);
    if (c.isSystem) {
      throw const RepositoryException(RepositoryErrorCode.notAllowed, 'Built-in categories cannot be changed.');
    }
    return c;
  }

  String _validName(String name, CategoryKind kind, {String? exceptId}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const RepositoryException(RepositoryErrorCode.validation, 'Category name is required.');
    }
    final duplicate = _db.categories.values.any(
      (c) => !c.isDeleted && c.id != exceptId && c.kind == kind && c.name.toLowerCase() == trimmed.toLowerCase(),
    );
    if (duplicate) {
      throw RepositoryException(RepositoryErrorCode.conflict, 'A category named "$trimmed" already exists.');
    }
    return trimmed;
  }
}
