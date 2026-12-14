import '../models/models.dart';

/// Income and expense categories.
///
/// Same contract as `AccountsRepository`: [watchAll] emits immediately and on
/// every change, soft-deleted records (`deletedAt != null`) are never
/// emitted, ids are client-generated, writes set `updatedAt` and mark the
/// record pending, errors are `RepositoryException`.
///
/// Built-in categories use the fixed ids from `defaultCategoryId` and cannot
/// be renamed, archived or deleted (`notAllowed`).
abstract class CategoriesRepository {
  /// Built-in categories first, then custom ones, each sorted by name.
  /// Filtered to one [kind] when given; archived left out unless
  /// [includeArchived] is true.
  Stream<List<Category>> watchAll({CategoryKind? kind, bool includeArchived = false});

  /// Throws `notFound` if missing or deleted.
  Future<Category> getById(String id);

  /// Throws `validation` for an empty name and `conflict` if a category of
  /// the same kind already has that name (case-insensitive).
  Future<Category> create({required String name, required CategoryKind kind});

  Future<Category> rename(String id, String name);

  Future<Category> setArchived(String id, {required bool archived});

  /// Soft delete. Throws `notAllowed` for built-in categories and for
  /// categories still used by transactions.
  Future<void> delete(String id);
}
