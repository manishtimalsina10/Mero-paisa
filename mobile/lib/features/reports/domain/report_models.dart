class PeriodSummary {
  final String periodStart;
  final String periodEnd;
  final String totalIncome;
  final String totalExpense;
  final String netSavings;

  const PeriodSummary({
    required this.periodStart,
    required this.periodEnd,
    required this.totalIncome,
    required this.totalExpense,
    required this.netSavings,
  });

  factory PeriodSummary.fromJson(Map<String, dynamic> json) => PeriodSummary(
        periodStart: json['period_start'] as String,
        periodEnd: json['period_end'] as String,
        totalIncome: json['total_income'].toString(),
        totalExpense: json['total_expense'].toString(),
        netSavings: json['net_savings'].toString(),
      );
}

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

  double get totalAsDouble => double.tryParse(total) ?? 0;
}

class AccountBalanceItem {
  final String accountId;
  final String accountName;
  final String currentBalance;

  const AccountBalanceItem({required this.accountId, required this.accountName, required this.currentBalance});

  factory AccountBalanceItem.fromJson(Map<String, dynamic> json) => AccountBalanceItem(
        accountId: json['account_id'] as String,
        accountName: json['account_name'] as String,
        currentBalance: json['current_balance'].toString(),
      );

  double get balanceAsDouble => double.tryParse(currentBalance) ?? 0;
}

class SavingsTrendPoint {
  final String periodStart;
  final String totalIncome;
  final String totalExpense;
  final String netSavings;

  const SavingsTrendPoint({
    required this.periodStart,
    required this.totalIncome,
    required this.totalExpense,
    required this.netSavings,
  });

  factory SavingsTrendPoint.fromJson(Map<String, dynamic> json) => SavingsTrendPoint(
        periodStart: json['period_start'] as String,
        totalIncome: json['total_income'].toString(),
        totalExpense: json['total_expense'].toString(),
        netSavings: json['net_savings'].toString(),
      );

  double get netSavingsAsDouble => double.tryParse(netSavings) ?? 0;
}

class LoansSummary {
  final String totalLentOutstanding;
  final String totalBorrowedOutstanding;

  const LoansSummary({required this.totalLentOutstanding, required this.totalBorrowedOutstanding});

  factory LoansSummary.fromJson(Map<String, dynamic> json) => LoansSummary(
        totalLentOutstanding: json['total_lent_outstanding'].toString(),
        totalBorrowedOutstanding: json['total_borrowed_outstanding'].toString(),
      );
}
