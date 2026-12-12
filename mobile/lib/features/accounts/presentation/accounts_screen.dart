import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/async_state_views.dart';
import '../domain/account.dart';
import 'account_type_icon.dart';
import 'accounts_providers.dart';
import 'add_account_sheet.dart';

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final accountsAsync = ref.watch(accountsListProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.accountsTitle)),
      floatingActionButton: FloatingActionButton(
        heroTag: 'accounts_fab',
        onPressed: () => showAddAccountSheet(context),
        child: const Icon(Icons.add),
      ),
      body: accountsAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString(), onRetry: () => ref.invalidate(accountsListProvider)),
        data: (accounts) {
          if (accounts.isEmpty) {
            return EmptyView(
              icon: Icons.account_balance_wallet_outlined,
              message: l10n.noAccountsYet,
              action: FilledButton(onPressed: () => showAddAccountSheet(context), child: Text(l10n.addAccount)),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(accountsListProvider),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: accounts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final account = accounts[index];
                return AppCard(
                  onTap: () => context.push('/accounts/${account.id}'),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                        child: Icon(accountTypeIcon(account.accountType), color: Theme.of(context).colorScheme.onPrimaryContainer),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(account.name, style: Theme.of(context).textTheme.titleMedium),
                            Text(accountTypeLabel(context, account.accountType), style: Theme.of(context).textTheme.bodyMedium),
                          ],
                        ),
                      ),
                      Text(
                        formatCurrency(account.currentBalance),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
