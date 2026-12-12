import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/async_state_views.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import '../../transactions/presentation/transaction_list_tile.dart';
import '../domain/account.dart';
import 'account_type_icon.dart';
import 'accounts_providers.dart';

final _accountTransactionsProvider = FutureProvider.autoDispose.family((ref, String accountId) {
  return ref.read(accountsApiProvider).transactions(accountId);
});

class AccountDetailScreen extends ConsumerWidget {
  final String accountId;
  const AccountDetailScreen({super.key, required this.accountId});

  Future<void> _rename(BuildContext context, WidgetRef ref, String currentName) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: currentName);
    final newName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.renameAccount),
        content: TextField(controller: controller, decoration: InputDecoration(labelText: l10n.accountName)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: Text(l10n.save)),
        ],
      ),
    );
    if (newName == null || newName.isEmpty || newName == currentName) return;
    await ref.read(accountsApiProvider).update(accountId, name: newName);
    ref.invalidate(accountProvider(accountId));
    ref.invalidate(accountsListProvider);
  }

  Future<void> _archive(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.archiveAccountTitle),
        content: Text(l10n.archiveAccountBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.archive)),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(accountsApiProvider).archive(accountId);
    ref.invalidate(accountsListProvider);
    ref.invalidate(dashboardProvider);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final accountAsync = ref.watch(accountProvider(accountId));
    final transactionsAsync = ref.watch(_accountTransactionsProvider(accountId));

    final loadedAccount = accountAsync.value;

    return Scaffold(
      appBar: AppBar(
        title: Text(loadedAccount?.name ?? l10n.accountTitleFallback),
        actions: loadedAccount == null
            ? null
            : [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _rename(context, ref, loadedAccount.name),
                ),
                if (!loadedAccount.isArchived)
                  IconButton(icon: const Icon(Icons.archive_outlined), onPressed: () => _archive(context, ref)),
              ],
      ),
      body: accountAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString()),
        data: (account) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                    child: Icon(accountTypeIcon(account.accountType), size: 28, color: Theme.of(context).colorScheme.onPrimaryContainer),
                  ),
                  const SizedBox(height: 12),
                  Text(formatCurrency(account.currentBalance), style: Theme.of(context).textTheme.headlineSmall),
                  Text(
                    l10n.accountTypeAndOpeningBalance(
                      accountTypeLabel(context, account.accountType),
                      formatCurrency(account.openingBalance),
                    ),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: transactionsAsync.when(
                loading: () => const LoadingView(),
                error: (e, _) => ErrorView(message: e.toString()),
                data: (page) => page.items.isEmpty
                    ? EmptyView(message: l10n.noTransactionsForAccountYet)
                    : ListView.builder(
                        itemCount: page.items.length,
                        itemBuilder: (context, index) => TransactionListTile(transaction: page.items[index]),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
