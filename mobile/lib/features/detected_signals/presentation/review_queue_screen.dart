import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../../accounts/presentation/accounts_providers.dart';
import '../../categories/presentation/categories_providers.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import '../../transactions/presentation/transactions_providers.dart';
import '../domain/detected_signal.dart';
import 'detected_signals_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../../shared/widgets/guest_locked_view.dart';

/// A detected bank/wallet signal is never saved on its own -- the user
/// always confirms (optionally editing the account/category) or dismisses
/// it here first, same philosophy as the voice-entry preview.
class ReviewQueueScreen extends ConsumerWidget {
  const ReviewQueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Server-only feature: in offline guest mode show the sign-in prompt
    // instead, before any network-backed provider is watched.
    if (ref.watch(isGuestProvider)) return GuestLockedScaffold(title: AppLocalizations.of(context).reviewDetectedTransactionsTitle);
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(detectedSignalsListProvider);

    // A matched pair shows up twice (once per side) -- collapse it into one
    // card so the user reviews one transfer suggestion, not two.
    final seenPairs = <String>{};
    final cards = <Widget>[];
    for (final signal in state.items) {
      if (signal.pairedSignalId != null) {
        final pairKey = ([signal.id, signal.pairedSignalId!]..sort()).join();
        if (seenPairs.contains(pairKey)) continue;
        seenPairs.add(pairKey);
        final pairedMatches = state.items.where((s) => s.id == signal.pairedSignalId);
        final paired = pairedMatches.isEmpty ? null : pairedMatches.first;
        cards.add(_TransferSuggestionCard(debitOrCredit: signal, other: paired));
      } else {
        cards.add(_TransactionSuggestionCard(signal: signal));
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.reviewDetectedTransactionsTitle)),
      body: RefreshIndicator(
        onRefresh: () async => ref.read(detectedSignalsListProvider.notifier).refresh(),
        child: state.isLoading
            ? const Center(child: CircularProgressIndicator())
            : state.error != null
                ? ListView(children: [Padding(padding: const EdgeInsets.all(24), child: Text(state.error!))])
                : cards.isEmpty
                    ? ListView(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(32),
                            child: Text(l10n.noDetectedTransactionsPending, textAlign: TextAlign.center),
                          ),
                        ],
                      )
                    : ListView(padding: const EdgeInsets.all(12), children: cards),
      ),
    );
  }
}

class _TransactionSuggestionCard extends ConsumerWidget {
  final DetectedSignal signal;
  const _TransactionSuggestionCard({required this.signal});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isExpense = signal.parsedDirection == 'debit';

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(signal.senderIdentifier, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(signal.rawText, maxLines: 3, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
            if (signal.canConfirm)
              Text(
                '${isExpense ? '-' : '+'}रु. ${signal.parsedAmount}',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: isExpense ? Theme.of(context).colorScheme.error : Colors.green,
                      fontWeight: FontWeight.bold,
                    ),
              )
            else
              Text(l10n.couldNotParseThisMessage, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () async {
                    await ref.read(detectedSignalsApiProvider).dismiss(signal.id);
                    ref.read(detectedSignalsListProvider.notifier).refresh();
                  },
                  child: Text(l10n.dismiss),
                ),
                const SizedBox(width: 8),
                if (signal.canConfirm)
                  FilledButton(
                    onPressed: () => _showConfirmSheet(context, ref, signal),
                    child: Text(l10n.confirm),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showConfirmSheet(BuildContext context, WidgetRef ref, DetectedSignal signal) async {
    final l10n = AppLocalizations.of(context);
    final type = signal.parsedDirection == 'debit' ? 'expense' : 'income';
    String? accountId;
    String? categoryId;
    String? error;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.confirmDetectedTransaction, style: Theme.of(sheetContext).textTheme.titleMedium),
                  const SizedBox(height: 16),
                  // A Consumer (not the outer StatefulBuilder's captured `ref`) is required here:
                  // a modal bottom sheet is pushed as its own route, outside this card's widget
                  // subtree, so a ref.watch() tied to the card's element never reaches this UI
                  // when the provider resolves -- it would be stuck on the loading spinner forever.
                  Consumer(
                    builder: (context, ref, _) {
                      final accountsAsync = ref.watch(accountsListProvider);
                      return accountsAsync.when(
                        loading: () => const LinearProgressIndicator(),
                        error: (e, _) => Text(e.toString()),
                        data: (accounts) => DropdownButtonFormField<String>(
                          initialValue: accountId,
                          decoration: InputDecoration(labelText: l10n.account),
                          items: accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(),
                          onChanged: (v) => setState(() => accountId = v),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Consumer(
                    builder: (context, ref, _) {
                      final categoriesAsync = ref.watch(categoriesByKindProvider(type));
                      return categoriesAsync.when(
                        loading: () => const LinearProgressIndicator(),
                        error: (e, _) => Text(e.toString()),
                        data: (categories) => DropdownButtonFormField<String>(
                          initialValue: categoryId,
                          decoration: InputDecoration(labelText: l10n.category),
                          items: categories.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                          onChanged: (v) => setState(() => categoryId = v),
                        ),
                      );
                    },
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Text(error!, style: TextStyle(color: Theme.of(sheetContext).colorScheme.error)),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: accountId == null || categoryId == null
                        ? null
                        : () async {
                            try {
                              await ref.read(detectedSignalsApiProvider).confirmAsTransaction(
                                    signalId: signal.id,
                                    accountId: accountId!,
                                    categoryId: categoryId!,
                                  );
                              ref.read(detectedSignalsListProvider.notifier).refresh();
                              ref.invalidate(accountsListProvider);
                              ref.invalidate(dashboardProvider);
                              ref.read(transactionsListProvider.notifier).refresh();
                              if (sheetContext.mounted) Navigator.pop(sheetContext);
                            } on DioException catch (e) {
                              setState(() => error = ApiException.fromDioException(e).toString());
                            } catch (e) {
                              setState(() => error = e.toString());
                            }
                          },
                    child: Text(l10n.save),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _TransferSuggestionCard extends ConsumerWidget {
  final DetectedSignal debitOrCredit;
  final DetectedSignal? other;
  const _TransferSuggestionCard({required this.debitOrCredit, required this.other});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      color: Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.3),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.swap_horiz, size: 18),
                const SizedBox(width: 6),
                Text(l10n.looksLikeATransfer, style: Theme.of(context).textTheme.labelMedium),
              ],
            ),
            const SizedBox(height: 6),
            Text('${debitOrCredit.senderIdentifier}: ${debitOrCredit.rawText}', maxLines: 2, overflow: TextOverflow.ellipsis),
            if (other != null) ...[
              const SizedBox(height: 4),
              Text('${other!.senderIdentifier}: ${other!.rawText}', maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
            const SizedBox(height: 8),
            Text(
              'रु. ${debitOrCredit.parsedAmount}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () async {
                    await ref.read(detectedSignalsApiProvider).dismiss(debitOrCredit.id);
                    ref.read(detectedSignalsListProvider.notifier).refresh();
                  },
                  child: Text(l10n.dismiss),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => _showConfirmTransferSheet(context, ref),
                  child: Text(l10n.confirm),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showConfirmTransferSheet(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    String? fromAccountId;
    String? toAccountId;
    String? error;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.confirmDetectedTransfer, style: Theme.of(sheetContext).textTheme.titleMedium),
                  const SizedBox(height: 16),
                  // See the comment in _showConfirmSheet above -- a Consumer, not the outer
                  // StatefulBuilder's captured `ref`, is required for this modal route to ever
                  // see the provider resolve.
                  Consumer(
                    builder: (context, ref, _) {
                      final accountsAsync = ref.watch(accountsListProvider);
                      return accountsAsync.when(
                        loading: () => const LinearProgressIndicator(),
                        error: (e, _) => Text(e.toString()),
                        data: (accounts) => Column(
                          children: [
                            DropdownButtonFormField<String>(
                              initialValue: fromAccountId,
                              decoration: InputDecoration(labelText: l10n.fromAccount),
                              items: accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(),
                              onChanged: (v) => setState(() => fromAccountId = v),
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: toAccountId,
                              decoration: InputDecoration(labelText: l10n.toAccount),
                              items: accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(),
                              onChanged: (v) => setState(() => toAccountId = v),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Text(error!, style: TextStyle(color: Theme.of(sheetContext).colorScheme.error)),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: fromAccountId == null || toAccountId == null || fromAccountId == toAccountId
                        ? null
                        : () async {
                            try {
                              await ref.read(detectedSignalsApiProvider).confirmAsTransfer(
                                    signalId: debitOrCredit.id,
                                    fromAccountId: fromAccountId!,
                                    toAccountId: toAccountId!,
                                  );
                              ref.read(detectedSignalsListProvider.notifier).refresh();
                              ref.invalidate(accountsListProvider);
                              ref.invalidate(dashboardProvider);
                              if (sheetContext.mounted) Navigator.pop(sheetContext);
                            } on DioException catch (e) {
                              setState(() => error = ApiException.fromDioException(e).toString());
                            } catch (e) {
                              setState(() => error = e.toString());
                            }
                          },
                    child: Text(l10n.save),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
