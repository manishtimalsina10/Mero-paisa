import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/async_state_views.dart';
import 'transaction_list_tile.dart';
import 'transactions_providers.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_scrollController.position.pixels > _scrollController.position.maxScrollExtent - 200) {
        ref.read(transactionsListProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(transactionsListProvider);

    // A failed "load more" (scrolling to the bottom) doesn't replace the
    // already-visible list with an error screen -- without this, the
    // failure was silently swallowed with no feedback at all.
    ref.listen(transactionsListProvider, (previous, next) {
      if (next.error != null && next.error != previous?.error && next.items.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(next.error!)));
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.transactionsTitle),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                _FilterChip(
                  label: l10n.filterAll,
                  selected: state.filters.type == null,
                  onTap: () => ref.read(transactionsListProvider.notifier).setFilters(
                        state.filters.copyWith(clearType: true),
                      ),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: l10n.income,
                  selected: state.filters.type == 'income',
                  onTap: () => ref.read(transactionsListProvider.notifier).setFilters(
                        state.filters.copyWith(type: 'income'),
                      ),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: l10n.expense,
                  selected: state.filters.type == 'expense',
                  onTap: () => ref.read(transactionsListProvider.notifier).setFilters(
                        state.filters.copyWith(type: 'expense'),
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: _buildBody(context, state),
    );
  }

  Widget _buildBody(BuildContext context, TransactionsListState state) {
    final l10n = AppLocalizations.of(context);
    if (state.isLoading) return const LoadingView();
    if (state.error != null && state.items.isEmpty) {
      return ErrorView(message: state.error!, onRetry: () => ref.read(transactionsListProvider.notifier).load());
    }
    if (state.items.isEmpty) {
      return EmptyView(
        icon: Icons.receipt_long_outlined,
        message: l10n.noTransactionsHistoryEmpty,
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(transactionsListProvider.notifier).load(),
      child: ListView.builder(
        controller: _scrollController,
        itemCount: state.items.length + (state.isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
          }
          final transaction = state.items[index];
          return TransactionListTile(
            transaction: transaction,
            onTap: () => context.push('/transactions/${transaction.id}/edit'),
          );
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(label: Text(label), selected: selected, onSelected: (_) => onTap());
  }
}
