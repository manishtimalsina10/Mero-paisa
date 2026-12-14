import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/local/local_apis.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/transactions_api.dart';
import '../domain/transaction.dart';

/// Network API when signed in; the on-device implementation in offline guest mode.
final transactionsApiProvider = Provider<TransactionsApi>(
  (ref) => ref.watch(isGuestProvider)
      ? LocalTransactionsApi(ref.read(guestStoreProvider))
      : TransactionsApi(ref.read(dioProvider)),
);

class TransactionFilters {
  final String? accountId;
  final String? categoryId;
  final String? type;
  final String? query;

  const TransactionFilters({this.accountId, this.categoryId, this.type, this.query});

  TransactionFilters copyWith({
    String? accountId,
    bool clearAccountId = false,
    String? type,
    bool clearType = false,
    String? query,
  }) {
    return TransactionFilters(
      accountId: clearAccountId ? null : (accountId ?? this.accountId),
      categoryId: categoryId,
      type: clearType ? null : (type ?? this.type),
      query: query ?? this.query,
    );
  }
}

class TransactionsListState {
  final List<Transaction> items;
  final int total;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final TransactionFilters filters;
  final int page;

  const TransactionsListState({
    this.items = const [],
    this.total = 0,
    this.isLoading = true,
    this.isLoadingMore = false,
    this.error,
    this.filters = const TransactionFilters(),
    this.page = 1,
  });

  bool get hasMore => items.length < total;

  TransactionsListState copyWith({
    List<Transaction>? items,
    int? total,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    bool clearError = false,
    TransactionFilters? filters,
    int? page,
  }) {
    return TransactionsListState(
      items: items ?? this.items,
      total: total ?? this.total,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
      filters: filters ?? this.filters,
      page: page ?? this.page,
    );
  }
}

final transactionsListProvider = NotifierProvider<TransactionsListController, TransactionsListState>(
  TransactionsListController.new,
);

class TransactionsListController extends Notifier<TransactionsListState> {
  static const _pageSize = 20;

  @override
  TransactionsListState build() {
    // Rebuild (and reload) when switching between guest and signed-in data.
    ref.watch(transactionsApiProvider);
    Future.microtask(load);
    return const TransactionsListState();
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true, clearError: true, page: 1);
    try {
      final result = await ref.read(transactionsApiProvider).list(
            accountId: state.filters.accountId,
            categoryId: state.filters.categoryId,
            type: state.filters.type,
            query: state.filters.query,
            page: 1,
            pageSize: _pageSize,
          );
      state = state.copyWith(items: result.items, total: result.total, isLoading: false, page: 1);
    } on DioException catch (e) {
      state = state.copyWith(isLoading: false, error: ApiException.fromDioException(e).toString());
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore) return;
    state = state.copyWith(isLoadingMore: true);
    final nextPage = state.page + 1;
    try {
      final result = await ref.read(transactionsApiProvider).list(
            accountId: state.filters.accountId,
            categoryId: state.filters.categoryId,
            type: state.filters.type,
            query: state.filters.query,
            page: nextPage,
            pageSize: _pageSize,
          );
      state = state.copyWith(
        items: [...state.items, ...result.items],
        total: result.total,
        isLoadingMore: false,
        page: nextPage,
      );
    } on DioException catch (e) {
      state = state.copyWith(isLoadingMore: false, error: ApiException.fromDioException(e).toString());
    } catch (e) {
      state = state.copyWith(isLoadingMore: false, error: e.toString());
    }
  }

  void setFilters(TransactionFilters filters) {
    state = state.copyWith(filters: filters);
    load();
  }

  /// Call after any create/update/delete so the list reflects the change.
  void refresh() => load();
}
