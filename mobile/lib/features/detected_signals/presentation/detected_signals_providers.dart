import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/detected_signals_api.dart';
import '../domain/detected_signal.dart';

final detectedSignalsApiProvider = Provider<DetectedSignalsApi>((ref) => DetectedSignalsApi(ref.read(dioProvider)));

class DetectedSignalsListState {
  final List<DetectedSignal> items;
  final bool isLoading;
  final String? error;

  const DetectedSignalsListState({this.items = const [], this.isLoading = true, this.error});

  DetectedSignalsListState copyWith({List<DetectedSignal>? items, bool? isLoading, String? error, bool clearError = false}) {
    return DetectedSignalsListState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final detectedSignalsListProvider = NotifierProvider<DetectedSignalsListController, DetectedSignalsListState>(
  DetectedSignalsListController.new,
);

class DetectedSignalsListController extends Notifier<DetectedSignalsListState> {
  @override
  DetectedSignalsListState build() {
    Future.microtask(load);
    return const DetectedSignalsListState();
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final items = await ref.read(detectedSignalsApiProvider).listPending();
      state = state.copyWith(items: items, isLoading: false);
    } on DioException catch (e) {
      state = state.copyWith(isLoading: false, error: ApiException.fromDioException(e).toString());
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void refresh() => load();
}
