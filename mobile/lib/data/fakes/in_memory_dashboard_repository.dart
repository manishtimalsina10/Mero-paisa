import '../models/models.dart';
import '../repositories/repositories.dart';
import 'in_memory_database.dart';

class InMemoryDashboardRepository implements DashboardRepository {
  InMemoryDashboardRepository(this._db);

  final InMemoryDatabase _db;

  @override
  Stream<DashboardSnapshot> watch({DateTime? month}) => _db.watch(() => _compute(month ?? _db.clock()));

  DashboardSnapshot _compute(DateTime anyDayInMonth) {
    final monthStart = DateTime(anyDayInMonth.year, anyDayInMonth.month, 1);
    final nextMonth = DateTime(anyDayInMonth.year, anyDayInMonth.month + 1, 1);

    final total = _db.accounts.values
        .where((a) => !a.isDeleted && !a.isArchived)
        .fold<int>(0, (sum, a) => sum + _db.balanceOf(a.id));

    final live = _db.transactions.values.where((t) => !t.isDeleted).toList()..sort(InMemoryDatabase.newestFirst);
    final inMonth = live.where((t) => !t.date.isBefore(monthStart) && t.date.isBefore(nextMonth));

    var income = 0;
    var expense = 0;
    final byCategory = <String, int>{};
    for (final t in inMonth) {
      switch (t.type) {
        case TxnType.income:
          income += t.amountPaisa;
        case TxnType.expense:
          expense += t.amountPaisa;
          byCategory.update(t.categoryId!, (v) => v + t.amountPaisa, ifAbsent: () => t.amountPaisa);
        case TxnType.transfer:
          break; // moves money between own accounts: not income or expense
      }
    }

    final breakdown = byCategory.entries
        .map((e) => CategoryTotal(
              categoryId: e.key,
              categoryName: _db.categories[e.key]?.name ?? 'Unknown',
              totalPaisa: e.value,
            ))
        .toList()
      ..sort((a, b) => b.totalPaisa.compareTo(a.totalPaisa));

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
