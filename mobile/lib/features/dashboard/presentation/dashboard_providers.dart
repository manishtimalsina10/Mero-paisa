import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/local/local_apis.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/dashboard_api.dart';
import '../domain/dashboard_summary.dart';

/// Network API when signed in; computed from on-device data in offline guest mode.
final dashboardApiProvider = Provider<DashboardApi>(
  (ref) => ref.watch(isGuestProvider) ? LocalDashboardApi(ref.read(guestStoreProvider)) : DashboardApi(ref.read(dioProvider)),
);

final dashboardProvider = FutureProvider.autoDispose<DashboardSummary>((ref) {
  return ref.watch(dashboardApiProvider).fetch();
});
