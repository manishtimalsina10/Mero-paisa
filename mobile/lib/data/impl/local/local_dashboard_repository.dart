import '../../models/models.dart';
import '../../repositories/repositories.dart';
import '../../sources/local/local_data_source.dart';
import '../../sources/local/local_snapshot.dart';
import 'local_rules.dart';

/// Dashboard figures computed from the data on the device. Works the same
/// offline and signed in.
class LocalDashboardRepository implements DashboardRepository {
  LocalDashboardRepository(this._source, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final LocalDataSource _source;
  final DateTime Function() _clock;

  @override
  Stream<DashboardSnapshot> watch({DateTime? month}) => _source.watch((s) => compute(s, month ?? _clock()));

  /// Pure calculation, exposed for tests.
  static DashboardSnapshot compute(LocalSnapshot s, DateTime anyDayInMonth) {
    final monthStart = DateTime(anyDayInMonth.year, anyDayInMonth.month, 1);
    final nextMonth = DateTime(anyDayInMonth.year, anyDayInMonth.month + 1, 1);

    final total = s.accounts.values
        .where((a) => !a.isDeleted && !a.isArchived)
        .fold<int>(0, (sum, a) => sum + s.balanceOf(a.id));

    final live = s.transactions.values.where((t) => !t.isDeleted).toList()..sort(LocalRules.newestFirst);

    var income = 0;
    var expense = 0;
    final byCategory = <String, int>{};
    for (final t in live) {
      if (t.date.isBefore(monthStart) || !t.date.isBefore(nextMonth)) continue;
      switch (t.type) {
        case TxnType.income:
          income += t.amountPaisa;
        case TxnType.expense:
          expense += t.amountPaisa;
          byCategory.update(t.categoryId!, (v) => v + t.amountPaisa, ifAbsent: () => t.amountPaisa);
        case TxnType.transfer:
          break; // money moving between own accounts is neither
      }
    }

    final breakdown = [
      for (final MapEntry(key: id, value: totalPaisa) in byCategory.entries)
        CategoryTotal(categoryId: id, categoryName: s.categories[id]?.name ?? 'Unknown', totalPaisa: totalPaisa),
    ]..sort((a, b) => b.totalPaisa.compareTo(a.totalPaisa));

    return DashboardSnapshot(
      month: monthStart,
      totalBalancePaisa: total,
      monthIncomePaisa: income,
      monthExpensePaisa: expense,
      expenseByCategory: List.unmodifiable(breakdown),
      recentTransactions: List.unmodifiable(live.take(5)),
    );
  }
}
