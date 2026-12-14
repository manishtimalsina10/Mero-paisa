import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/chart_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/async_state_views.dart';
import '../domain/report_models.dart';
import 'horizontal_bar_list.dart';
import 'reports_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../../shared/widgets/guest_locked_view.dart';

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  String _monthLabel(BuildContext context, DateTime d) {
    return DateFormat.yMMMM(Localizations.localeOf(context).toString()).format(d);
  }

  List<HorizontalBarItem> _categoryBars(BuildContext context, List<CategoryBreakdownItem> items) {
    final palette = ChartColors.categorical(Theme.of(context).brightness);
    final sorted = [...items]..sort((a, b) => b.totalAsDouble.compareTo(a.totalAsDouble));
    final maxSlots = ChartColors.maxCategoricalSlots;

    final bars = <HorizontalBarItem>[];
    for (var i = 0; i < sorted.length && i < maxSlots; i++) {
      bars.add(HorizontalBarItem(label: sorted[i].categoryName, value: sorted[i].totalAsDouble, color: palette[i]));
    }
    if (sorted.length > maxSlots) {
      final otherTotal = sorted.skip(maxSlots).fold<double>(0, (sum, item) => sum + item.totalAsDouble);
      bars.add(
        HorizontalBarItem(
          label: AppLocalizations.of(context).otherCategory,
          value: otherTotal,
          color: ChartColors.other(Theme.of(context).brightness),
        ),
      );
    }
    return bars;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Server-only feature: in offline guest mode show the sign-in prompt
    // instead, before any network-backed provider is watched.
    if (ref.watch(isGuestProvider)) return GuestLockedScaffold(title: AppLocalizations.of(context).reportsTitle);
    final l10n = AppLocalizations.of(context);
    final anchor = ref.watch(reportAnchorMonthProvider);
    final bundleAsync = ref.watch(reportsBundleProvider);
    final semantic = AppSemanticColors.of(Theme.of(context).brightness);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.reportsTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => ref.read(reportAnchorMonthProvider.notifier).state =
                      DateTime(anchor.year, anchor.month - 1),
                ),
                Text(_monthLabel(context, anchor), style: Theme.of(context).textTheme.titleMedium),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => ref.read(reportAnchorMonthProvider.notifier).state =
                      DateTime(anchor.year, anchor.month + 1),
                ),
              ],
            ),
          ),
          Expanded(
            child: bundleAsync.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(message: e.toString(), onRetry: () => ref.invalidate(reportsBundleProvider)),
              data: (bundle) => RefreshIndicator(
                onRefresh: () async => ref.invalidate(reportsBundleProvider),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _StatTile(
                            label: l10n.income,
                            value: bundle.summary.totalIncome,
                            color: semantic.income,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatTile(
                            label: l10n.expense,
                            value: bundle.summary.totalExpense,
                            color: semantic.expense,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    AppCard(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(l10n.netSavingsThisMonth, style: Theme.of(context).textTheme.bodyMedium),
                          Text(formatCurrency(bundle.summary.netSavings), style: Theme.of(context).textTheme.titleMedium),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(l10n.expenseByCategory, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    if (bundle.categoryBreakdown.isEmpty)
                      Padding(padding: const EdgeInsets.all(8), child: Text(l10n.noDataForPeriod))
                    else
                      AppCard(child: HorizontalBarList(items: _categoryBars(context, bundle.categoryBreakdown))),
                    const SizedBox(height: 24),
                    Text(l10n.accountBalances, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    if (bundle.accountBalances.isEmpty)
                      Padding(padding: const EdgeInsets.all(8), child: Text(l10n.noDataForPeriod))
                    else
                      AppCard(
                        child: HorizontalBarList(
                          items: bundle.accountBalances
                              .map(
                                (a) => HorizontalBarItem(
                                  label: a.accountName,
                                  value: a.balanceAsDouble,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    const SizedBox(height: 24),
                    Text(l10n.savingsTrend6Months, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    AppCard(
                      child: SizedBox(
                        height: 180,
                        child: _SavingsTrendChart(points: bundle.savingsTrend, semantic: semantic),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _LegendDot(color: semantic.income, label: l10n.income),
                          const SizedBox(width: 16),
                          _LegendDot(color: semantic.expense, label: l10n.expense),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(l10n.loansSummaryTitle, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _StatTile(
                            label: l10n.youLent,
                            value: bundle.loansSummary.totalLentOutstanding,
                            color: semantic.lent,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatTile(
                            label: l10n.youBorrowed,
                            value: bundle.loansSummary.totalBorrowedOutstanding,
                            color: semantic.borrowed,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatTile({required this.label, required this.value, required this.color});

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

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _SavingsTrendChart extends StatelessWidget {
  final List<SavingsTrendPoint> points;
  final AppSemanticColors semantic;

  const _SavingsTrendChart({required this.points, required this.semantic});

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return Center(child: Text(AppLocalizations.of(context).noDataForPeriod));
    }

    final maxValue = points
        .expand((p) => [double.tryParse(p.totalIncome) ?? 0, double.tryParse(p.totalExpense) ?? 0])
        .fold<double>(0, (a, b) => a > b ? a : b);
    final gridInterval = maxValue > 0 ? maxValue / 4 : 1.0;

    return BarChart(
      BarChartData(
        maxY: maxValue == 0 ? 1 : maxValue * 1.15,
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: gridInterval,
          getDrawingHorizontalLine: (_) => FlLine(color: Theme.of(context).colorScheme.outlineVariant, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 || index >= points.length) return const SizedBox.shrink();
                final date = DateTime.parse(points[index].periodStart);
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${date.month}/${date.year.toString().substring(2)}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                BarTooltipItem(formatCurrency(rod.toY.toStringAsFixed(2)), Theme.of(context).textTheme.bodySmall!),
          ),
        ),
        barGroups: [
          for (var i = 0; i < points.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: double.tryParse(points[i].totalIncome) ?? 0,
                  color: semantic.income,
                  width: 7,
                  borderRadius: BorderRadius.circular(2),
                ),
                BarChartRodData(
                  toY: double.tryParse(points[i].totalExpense) ?? 0,
                  color: semantic.expense,
                  width: 7,
                  borderRadius: BorderRadius.circular(2),
                ),
              ],
              barsSpace: 2,
            ),
        ],
      ),
    );
  }
}
