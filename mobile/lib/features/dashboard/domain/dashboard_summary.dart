import '../../transactions/domain/transaction.dart';

class CategoryBreakdownItem {
  final String categoryId;
  final String categoryName;
  final String total;

  const CategoryBreakdownItem({required this.categoryId, required this.categoryName, required this.total});

  factory CategoryBreakdownItem.fromJson(Map<String, dynamic> json) => CategoryBreakdownItem(
        categoryId: json['category_id'] as String,
        categoryName: json['category_name'] as String,
        total: json['total'].toString(),
      );
}

class DashboardSummary {
  final String totalBalance;
  final String monthlyIncome;
  final String monthlyExpense;
  final String netSavings;
  final String moneyLentOutstanding;
  final String moneyBorrowedOutstanding;
  final List<CategoryBreakdownItem> categoryBreakdown;
  final List<Transaction> recentTransactions;

  const DashboardSummary({
    required this.totalBalance,
    required this.monthlyIncome,
    required this.monthlyExpense,
    required this.netSavings,
    required this.moneyLentOutstanding,
    required this.moneyBorrowedOutstanding,
    required this.categoryBreakdown,
    required this.recentTransactions,
  });

  factory DashboardSummary.fromJson(Map<String, dynamic> json) => DashboardSummary(
        totalBalance: json['total_balance'].toString(),
        monthlyIncome: json['monthly_income'].toString(),
        monthlyExpense: json['monthly_expense'].toString(),
        netSavings: json['net_savings'].toString(),
        moneyLentOutstanding: json['money_lent_outstanding'].toString(),
        moneyBorrowedOutstanding: json['money_borrowed_outstanding'].toString(),
        categoryBreakdown: (json['category_breakdown'] as List)
            .map((e) => CategoryBreakdownItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        recentTransactions:
            (json['recent_transactions'] as List).map((e) => Transaction.fromJson(e as Map<String, dynamic>)).toList(),
      );
}
