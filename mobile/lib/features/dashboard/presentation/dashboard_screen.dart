import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/async_state_views.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../notifications/presentation/notifications_providers.dart';
import '../../transactions/presentation/transaction_list_tile.dart';
import 'dashboard_providers.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final dashboardAsync = ref.watch(dashboardProvider);
    final userName = ref.watch(authControllerProvider).user?.fullName.split(' ').first ?? '';
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(userName.isEmpty ? l10n.appTitle : l10n.greetingHi(userName)),
        actions: [
          IconButton(
            onPressed: () => context.push('/notifications'),
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text('$unreadCount'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
        ],
      ),
      body: dashboardAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString(), onRetry: () => ref.invalidate(dashboardProvider)),
        data: (summary) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(dashboardProvider),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.totalBalance, style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 4),
                    Text(formatCurrency(summary.totalBalance), style: Theme.of(context).textTheme.headlineSmall),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      label: l10n.incomeThisMonth,
                      value: summary.monthlyIncome,
                      color: AppSemanticColors.of(Theme.of(context).brightness).income,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatCard(
                      label: l10n.expenseThisMonth,
                      value: summary.monthlyExpense,
                      color: AppSemanticColors.of(Theme.of(context).brightness).expense,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(l10n.netSavingsThisMonth, style: Theme.of(context).textTheme.bodyMedium),
                    Text(
                      formatCurrency(summary.netSavings),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      label: l10n.youLent,
                      value: summary.moneyLentOutstanding,
                      color: AppSemanticColors.of(Theme.of(context).brightness).lent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatCard(
                      label: l10n.youBorrowed,
                      value: summary.moneyBorrowedOutstanding,
                      color: AppSemanticColors.of(Theme.of(context).brightness).borrowed,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.add_circle_outline,
                      label: l10n.addIncome,
                      onTap: () => context.push('/transactions/new?type=income'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.remove_circle_outline,
                      label: l10n.addExpense,
                      onTap: () => context.push('/transactions/new?type=expense'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.swap_horiz,
                      label: l10n.transfer,
                      onTap: () => context.push('/transfers/new'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.mic_none,
                      label: l10n.voiceTransaction,
                      onTap: () => context.push('/voice/new'),
                    ),
                  ),
                ],
              ),
              if (summary.categoryBreakdown.isNotEmpty) ...[
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(l10n.whereYourMoneyWent, style: Theme.of(context).textTheme.titleMedium),
                    TextButton(onPressed: () => context.push('/reports'), child: Text(l10n.seeFullReport)),
                  ],
                ),
                const SizedBox(height: 8),
                AppCard(
                  child: Column(
                    children: summary.categoryBreakdown
                        .take(5)
                        .map(
                          (item) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(item.categoryName),
                                Text(formatCurrency(item.total)),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(l10n.recentTransactions, style: Theme.of(context).textTheme.titleMedium),
                  TextButton(onPressed: () => context.go('/transactions'), child: Text(l10n.seeAll)),
                ],
              ),
              if (summary.recentTransactions.isEmpty)
                Padding(padding: const EdgeInsets.all(16), child: Text(l10n.noTransactionsYet))
              else
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: summary.recentTransactions
                        .map((t) => TransactionListTile(transaction: t))
                        .toList(),
                  ),
                ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatCard({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 4),
          Text(formatCurrency(value), style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 16)),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickAction({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Column(
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 6),
          Text(label, textAlign: TextAlign.center, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}
