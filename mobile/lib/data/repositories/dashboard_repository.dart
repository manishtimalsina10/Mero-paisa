import '../models/models.dart';

/// Read-only summary for the home screen.
abstract class DashboardRepository {
  /// Emits immediately with the current figures for [month] (default: the
  /// current month), then again whenever an account or transaction changes.
  /// Soft-deleted records (`deletedAt != null`) are never counted.
  Stream<DashboardSnapshot> watch({DateTime? month});
}
