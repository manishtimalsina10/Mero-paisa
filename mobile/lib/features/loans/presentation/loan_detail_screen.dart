import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/calendar/bs_date_utils.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/async_state_views.dart';
import '../../auth/presentation/auth_providers.dart';
import 'add_repayment_sheet.dart';
import 'loans_providers.dart';

class LoanDetailScreen extends ConsumerWidget {
  final String loanId;
  const LoanDetailScreen({super.key, required this.loanId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final loanAsync = ref.watch(loanProvider(loanId));
    final repaymentsAsync = ref.watch(loanRepaymentsProvider(loanId));
    final useBsCalendar = ref.watch(authControllerProvider).user?.preferredCalendar == 'BS';
    final isNepali = Localizations.localeOf(context).languageCode == 'ne';
    String fmt(String isoDate) => formatDateForDisplay(DateTime.parse(isoDate), useBsCalendar: useBsCalendar, isNepali: isNepali);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.loanDetailsTitle)),
      body: loanAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (loan) {
          final semantic = AppSemanticColors.of(Theme.of(context).brightness);
          final color = loan.direction == 'lent' ? semantic.lent : semantic.borrowed;
          final isSettled = loan.status == 'settled';
          final progress = (double.tryParse(loan.amountRepaid) ?? 0) / (double.tryParse(loan.principalAmount) ?? 1);

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Center(
                child: Column(
                  children: [
                    Text(loan.counterpartyName, style: Theme.of(context).textTheme.titleLarge),
                    Text(
                      loan.direction == 'lent' ? l10n.youLentLabel : l10n.youBorrowedLabel,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(formatCurrency(loan.principalAmount), style: Theme.of(context).textTheme.headlineSmall),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress.clamp(0, 1).toDouble(),
                  minHeight: 10,
                  backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  color: color,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(l10n.repaidAmount(formatCurrency(loan.amountRepaid))),
                  Text(l10n.remainingAmount(formatCurrency(loan.remainingBalance))),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _StatusChip(status: loan.status),
                  const SizedBox(width: 8),
                  if (loan.dueDate != null) Text(l10n.dueOn(fmt(loan.dueDate!)), style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
              if (loan.description?.isNotEmpty == true) ...[
                const SizedBox(height: 12),
                Text(loan.description!, style: Theme.of(context).textTheme.bodyMedium),
              ],
              const SizedBox(height: 20),
              if (!isSettled)
                FilledButton.icon(
                  onPressed: () => showAddRepaymentSheet(context, loan),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.recordRepayment),
                ),
              const SizedBox(height: 24),
              Text(l10n.repaymentHistory, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              repaymentsAsync.when(
                loading: () => const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator()),
                error: (e, _) => Text(l10n.couldNotLoadRepayments(e.toString())),
                data: (repayments) => repayments.isEmpty
                    ? Padding(padding: const EdgeInsets.all(8), child: Text(l10n.noRepaymentsYet))
                    : Column(
                        children: repayments
                            .map(
                              (r) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.receipt_outlined),
                                title: Text(formatCurrency(r.amount)),
                                subtitle: Text(fmt(r.repaymentDate)),
                              ),
                            )
                            .toList(),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = switch (status) {
      'active' => l10n.statusActive,
      'partially_repaid' => l10n.statusPartiallyRepaid,
      _ => l10n.settled,
    };
    return Chip(label: Text(label), visualDensity: VisualDensity.compact);
  }
}
