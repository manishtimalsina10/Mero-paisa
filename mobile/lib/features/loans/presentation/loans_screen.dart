import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/calendar/bs_date_utils.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/async_state_views.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/loan.dart';
import 'loans_providers.dart';
import '../../../shared/widgets/guest_locked_view.dart';

class LoansScreen extends ConsumerWidget {
  const LoansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Server-only feature: in offline guest mode show the sign-in prompt
    // instead, before any network-backed provider is watched.
    if (ref.watch(isGuestProvider)) return GuestLockedScaffold(title: AppLocalizations.of(context).loansTitle);
    final l10n = AppLocalizations.of(context);
    final loansAsync = ref.watch(loansListProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.loansTitle)),
      floatingActionButton: FloatingActionButton(
        heroTag: 'loans_fab',
        onPressed: () => context.push('/loans/new'),
        child: const Icon(Icons.add),
      ),
      body: loansAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString(), onRetry: () => ref.invalidate(loansListProvider)),
        data: (loans) {
          if (loans.isEmpty) {
            return EmptyView(
              icon: Icons.handshake_outlined,
              message: l10n.noLoansYet,
              action: FilledButton(onPressed: () => context.push('/loans/new'), child: Text(l10n.addALoan)),
            );
          }

          final lent = loans.where((l) => l.direction == 'lent').toList();
          final borrowed = loans.where((l) => l.direction == 'borrowed').toList();

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(loansListProvider),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (lent.isNotEmpty) _SectionHeader(l10n.moneyLent),
                ...lent.map((l) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _LoanCard(loan: l))),
                if (borrowed.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _SectionHeader(l10n.moneyBorrowed),
                ],
                ...borrowed.map((l) => Padding(padding: const EdgeInsets.only(bottom: 10), child: _LoanCard(loan: l))),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

class _LoanCard extends ConsumerWidget {
  final Loan loan;
  const _LoanCard({required this.loan});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final semantic = AppSemanticColors.of(Theme.of(context).brightness);
    final color = loan.direction == 'lent' ? semantic.lent : semantic.borrowed;
    final isSettled = loan.status == 'settled';
    final useBsCalendar = ref.watch(authControllerProvider).user?.preferredCalendar == 'BS';
    final isNepali = Localizations.localeOf(context).languageCode == 'ne';
    final dueDateLabel =
        loan.dueDate != null ? formatDateForDisplay(DateTime.parse(loan.dueDate!), useBsCalendar: useBsCalendar, isNepali: isNepali) : '—';

    return AppCard(
      onTap: () => context.push('/loans/${loan.id}'),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.15),
            child: Icon(loan.direction == 'lent' ? Icons.call_made : Icons.call_received, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(loan.counterpartyName, style: Theme.of(context).textTheme.titleMedium),
                Text(
                  isSettled ? l10n.settled : l10n.dueOn(dueDateLabel),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatCurrency(loan.remainingBalance),
                style: TextStyle(
                  color: isSettled ? Theme.of(context).colorScheme.onSurfaceVariant : color,
                  fontWeight: FontWeight.w600,
                  decoration: isSettled ? TextDecoration.lineThrough : null,
                ),
              ),
              Text(l10n.ofAmount(formatCurrency(loan.principalAmount)), style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
        ],
      ),
    );
  }
}
