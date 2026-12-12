class Budget {
  final String id;
  final String scope; // "overall" | "category"
  final String? categoryId;
  final int periodMonth;
  final int periodYear;
  final String amountLimit;

  const Budget({
    required this.id,
    required this.scope,
    required this.categoryId,
    required this.periodMonth,
    required this.periodYear,
    required this.amountLimit,
  });

  factory Budget.fromJson(Map<String, dynamic> json) => Budget(
        id: json['id'] as String,
        scope: json['scope'] as String,
        categoryId: json['category_id'] as String?,
        periodMonth: json['period_month'] as int,
        periodYear: json['period_year'] as int,
        amountLimit: json['amount_limit'].toString(),
      );
}

class BudgetSummaryItem {
  final Budget budget;
  final String spent;
  final String remaining;
  final String utilizationPct;

  const BudgetSummaryItem({
    required this.budget,
    required this.spent,
    required this.remaining,
    required this.utilizationPct,
  });

  factory BudgetSummaryItem.fromJson(Map<String, dynamic> json) => BudgetSummaryItem(
        budget: Budget.fromJson(json['budget'] as Map<String, dynamic>),
        spent: json['spent'].toString(),
        remaining: json['remaining'].toString(),
        utilizationPct: json['utilization_pct'].toString(),
      );

  double get utilizationFraction {
    final value = double.tryParse(utilizationPct) ?? 0;
    return (value / 100).clamp(0, 1.5);
  }
}
