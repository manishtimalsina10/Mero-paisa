import '../../models/models.dart';
import '../../repositories/repository_exception.dart';
import '../../sources/local/local_snapshot.dart';

/// Validation shared by the local repositories. Limits match the backend's
/// request schemas (backend/app/modules/*/schemas.py), so anything saved on
/// the device can later be uploaded without being rejected.
abstract final class LocalRules {
  static const maxNameLength = 100;
  static const maxDescriptionLength = 255;

  static RepositoryException validation(String message) =>
      RepositoryException(RepositoryErrorCode.validation, message);

  static String name(String raw, {required String what}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) throw validation('$what name is required.');
    if (trimmed.length > maxNameLength) {
      throw validation('$what name must be at most $maxNameLength characters.');
    }
    return trimmed;
  }

  static String currency(String raw) {
    final code = raw.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(code)) throw validation('Currency must be a 3-letter code.');
    return code;
  }

  /// Trimmed text, or null if blank. Enforces the description limit.
  static String? description(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    if (trimmed.length > maxDescriptionLength) {
      throw validation('Description must be at most $maxDescriptionLength characters.');
    }
    return trimmed;
  }

  static String? notes(String? raw) {
    final trimmed = raw?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  static Account liveAccount(LocalSnapshot s, String id) {
    final a = s.accounts[id];
    if (a == null || a.isDeleted) throw const RepositoryException(RepositoryErrorCode.notFound, 'Account not found.');
    return a;
  }

  static Category liveCategory(LocalSnapshot s, String id) {
    final c = s.categories[id];
    if (c == null || c.isDeleted) {
      throw const RepositoryException(RepositoryErrorCode.notFound, 'Category not found.');
    }
    return c;
  }

  static TxnRecord liveTransaction(LocalSnapshot s, String id) {
    final t = s.transactions[id];
    if (t == null || t.isDeleted) {
      throw const RepositoryException(RepositoryErrorCode.notFound, 'Transaction not found.');
    }
    return t;
  }

  /// Newest first by date, then by creation time.
  static int newestFirst(TxnRecord a, TxnRecord b) {
    final byDate = b.date.compareTo(a.date);
    return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
  }
}
