import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/async_state_views.dart';
import '../../categories/presentation/categories_providers.dart';
import '../domain/budget.dart';
import 'budgets_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../../shared/widgets/guest_locked_view.dart';

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Server-only feature: in offline guest mode show the sign-in prompt
    // instead, before any network-backed provider is watched.
    if (ref.watch(isGuestProvider)) return GuestLockedScaffold(title: AppLocalizations.of(context).budgetsTitle);
    final l10n = AppLocalizations.of(context);
    final summaryAsync = ref.watch(budgetsSummaryProvider);
    final categories = ref.watch(allCategoriesProvider).valueOrNull ?? const [];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.budgetsTitle)),
      floatingActionButton: FloatingActionButton(
        heroTag: 'budgets_fab',
        onPressed: () => context.push('/budgets/new'),
        child: const Icon(Icons.add),
      ),
      body: summaryAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString(), onRetry: () => ref.invalidate(budgetsSummaryProvider)),
        data: (items) {
          if (items.isEmpty) {
            return EmptyView(
              icon: Icons.pie_chart_outline,
              message: l10n.noBudgetsYet,
              action: FilledButton(onPressed: () => context.push('/budgets/new'), child: Text(l10n.createABudget)),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(budgetsSummaryProvider),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) =>
                  _BudgetCard(item: items[index], categoryName: _categoryName(l10n, items[index].budget, categories)),
            ),
          );
        },
      ),
    );
  }

  String _categoryName(AppLocalizations l10n, Budget budget, List categories) {
    if (budget.scope == 'overall') return l10n.overallBudget;
    final match = categories.where((c) => c.id == budget.categoryId);
    return match.isNotEmpty ? match.first.name as String : l10n.categoryFallback;
  }
}

class _BudgetCard extends StatelessWidget {
  final BudgetSummaryItem item;
  final String categoryName;

  const _BudgetCard({required this.item, required this.categoryName});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final semantic = AppSemanticColors.of(Theme.of(context).brightness);
    final fraction = item.utilizationFraction;
    final isOver = fraction >= 1.0;
    final isNearLimit = fraction >= 0.8;
    final barColor = isOver ? semantic.expense : (isNearLimit ? Colors.orange : Theme.of(context).colorScheme.primary);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(categoryName, style: Theme.of(context).textTheme.titleMedium),
              Text('${item.utilizationPct}%', style: TextStyle(color: barColor, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: fraction.clamp(0, 1).toDouble(),
              minHeight: 8,
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              color: barColor,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(l10n.spentAmount(formatCurrency(item.spent)), style: Theme.of(context).textTheme.bodyMedium),
              Text(
                isOver
                    ? l10n.overByAmount(formatCurrency(item.remaining.replaceFirst('-', '')))
                    : l10n.remainingAmount(formatCurrency(item.remaining)),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
