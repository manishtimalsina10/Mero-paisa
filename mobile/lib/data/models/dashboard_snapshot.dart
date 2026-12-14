import 'txn_record.dart';

/// Spending in one category for the dashboard breakdown.
class CategoryTotal {
  final String categoryId;
  final String categoryName;
  final int totalPaisa;

  const CategoryTotal({required this.categoryId, required this.categoryName, required this.totalPaisa});
}

/// Everything the dashboard shows, computed from accounts and transactions.
/// Derived data: never stored or synced itself.
class DashboardSnapshot {
  /// First day of the month the monthly figures cover.
  final DateTime month;

  /// Sum of balances of all non-archived, non-deleted accounts.
  final int totalBalancePaisa;
  final int monthIncomePaisa;
  final int monthExpensePaisa;

  /// This month's expenses by category, largest first.
  final List<CategoryTotal> expenseByCategory;

  /// The most recent transactions (newest first, at most 5).
  final List<TxnRecord> recentTransactions;

  const DashboardSnapshot({
    required this.month,
    required this.totalBalancePaisa,
    required this.monthIncomePaisa,
    required this.monthExpensePaisa,
    required this.expenseByCategory,
    required this.recentTransactions,
  });

  int get monthNetPaisa => monthIncomePaisa - monthExpensePaisa;
}
