import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/dashboard_api.dart';
import '../domain/dashboard_summary.dart';

final dashboardApiProvider = Provider<DashboardApi>((ref) => DashboardApi(ref.read(dioProvider)));

final dashboardProvider = FutureProvider.autoDispose<DashboardSummary>((ref) {
  return ref.read(dashboardApiProvider).fetch();
});
