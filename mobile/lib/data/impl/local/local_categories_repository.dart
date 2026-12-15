import '../../models/models.dart';
import '../../repositories/repositories.dart';
import '../../sources/local/local_data_source.dart';
import '../../sources/local/local_snapshot.dart';
import 'local_rules.dart';

/// Categories stored on the device.
class LocalCategoriesRepository implements CategoriesRepository {
  LocalCategoriesRepository(this._source, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final LocalDataSource _source;
  final DateTime Function() _clock;

  DateTime _now() => _clock().toUtc();

  @override
  Stream<List<Category>> watchAll({CategoryKind? kind, bool includeArchived = false}) => _source.watch((s) {
        final list = s.categories.values
            .where((c) => !c.isDeleted && (kind == null || c.kind == kind) && (includeArchived || !c.isArchived))
            .toList()
          ..sort((a, b) {
            if (a.isSystem != b.isSystem) return a.isSystem ? -1 : 1;
            return a.name.toLowerCase().compareTo(b.name.toLowerCase());
          });
        return List<Category>.unmodifiable(list);
      });

  @override
  Future<Category> getById(String id) async => LocalRules.liveCategory(await _source.read(), id);

  @override
  Future<Category> create({required String name, required CategoryKind kind}) async {
    final validName = LocalRules.name(name, what: 'Category');
    return _source.write((d) {
      _checkUnique(d, validName, kind);
      final now = _now();
      final category = Category(id: newId(), name: validName, kind: kind, createdAt: now, updatedAt: now);
      d.categories[category.id] = category;
      return category;
    });
  }

  @override
  Future<Category> rename(String id, String name) async {
    final validName = LocalRules.name(name, what: 'Category');
    return _source.write((d) {
      final current = _editable(d, id);
      _checkUnique(d, validName, current.kind, exceptId: id);
      final updated = current.copyWith(name: validName, updatedAt: _now(), syncStatus: SyncStatus.pending);
      d.categories[id] = updated;
      return updated;
    });
  }

  @override
  Future<Category> setArchived(String id, {required bool archived}) => _source.write((d) {
        final updated = _editable(d, id).copyWith(
          isArchived: archived,
          updatedAt: _now(),
          syncStatus: SyncStatus.pending,
        );
        d.categories[id] = updated;
        return updated;
      });

  @override
  Future<void> delete(String id) => _source.write((d) {
        final current = _editable(d, id);
        if (d.transactions.values.any((t) => !t.isDeleted && t.categoryId == id)) {
          throw const RepositoryException(
            RepositoryErrorCode.notAllowed,
            'This category is used by transactions. Archive it instead.',
          );
        }
        final now = _now();
        d.categories[id] = current.copyWith(deletedAt: now, updatedAt: now, syncStatus: SyncStatus.pending);
      });

  Category _editable(LocalSnapshot d, String id) {
    final c = LocalRules.liveCategory(d, id);
    if (c.isSystem) {
      throw const RepositoryException(RepositoryErrorCode.notAllowed, 'Built-in categories cannot be changed.');
    }
    return c;
  }

  void _checkUnique(LocalSnapshot d, String name, CategoryKind kind, {String? exceptId}) {
    final taken = d.categories.values.any(
      (c) => !c.isDeleted && c.id != exceptId && c.kind == kind && c.name.toLowerCase() == name.toLowerCase(),
    );
    if (taken) throw RepositoryException(RepositoryErrorCode.conflict, 'A category named "$name" already exists.');
  }
}
