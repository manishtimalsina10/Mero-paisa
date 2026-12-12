import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/budgets_api.dart';
import '../domain/budget.dart';

final budgetsApiProvider = Provider<BudgetsApi>((ref) => BudgetsApi(ref.read(dioProvider)));

final currentPeriodProvider = Provider<(int year, int month)>((ref) {
  final now = DateTime.now();
  return (now.year, now.month);
});

final budgetsSummaryProvider = FutureProvider.autoDispose<List<BudgetSummaryItem>>((ref) {
  final (year, month) = ref.watch(currentPeriodProvider);
  return ref.read(budgetsApiProvider).summary(year: year, month: month);
});
