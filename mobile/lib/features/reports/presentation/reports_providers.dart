import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/reports_api.dart';
import '../domain/report_models.dart';

final reportsApiProvider = Provider<ReportsApi>((ref) => ReportsApi(ref.read(dioProvider)));

/// The month the report screen is currently showing (defaults to this month).
final reportAnchorMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month);
});

class ReportsBundle {
  final PeriodSummary summary;
  final List<CategoryBreakdownItem> categoryBreakdown;
  final List<AccountBalanceItem> accountBalances;
  final List<SavingsTrendPoint> savingsTrend;
  final LoansSummary loansSummary;

  const ReportsBundle({
    required this.summary,
    required this.categoryBreakdown,
    required this.accountBalances,
    required this.savingsTrend,
    required this.loansSummary,
  });
}

final reportsBundleProvider = FutureProvider.autoDispose<ReportsBundle>((ref) async {
  final api = ref.read(reportsApiProvider);
  final anchor = ref.watch(reportAnchorMonthProvider);
  final monthEnd = DateTime(anchor.year, anchor.month + 1, 0);

  // Savings trend covers the 6 months ending with the anchor month.
  final trendStart = DateTime(anchor.year, anchor.month - 5, 1);

  final results = await Future.wait([
    api.summary(period: 'monthly', date: anchor),
    api.byCategory(from: anchor, to: monthEnd, type: 'expense'),
    api.byAccount(),
    api.savingsTrend(from: trendStart, to: monthEnd),
    api.loansSummary(),
  ]);

  return ReportsBundle(
    summary: results[0] as PeriodSummary,
    categoryBreakdown: results[1] as List<CategoryBreakdownItem>,
    accountBalances: results[2] as List<AccountBalanceItem>,
    savingsTrend: results[3] as List<SavingsTrendPoint>,
    loansSummary: results[4] as LoansSummary,
  );
});
