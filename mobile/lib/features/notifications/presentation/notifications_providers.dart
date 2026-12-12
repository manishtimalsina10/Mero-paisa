import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/notifications_api.dart';
import '../domain/app_notification.dart';

final notificationsApiProvider = Provider<NotificationsApi>((ref) => NotificationsApi(ref.read(dioProvider)));

final notificationsListProvider = FutureProvider.autoDispose<List<AppNotification>>((ref) {
  return ref.read(notificationsApiProvider).list();
});

final unreadNotificationsCountProvider = Provider.autoDispose<int>((ref) {
  final notifications = ref.watch(notificationsListProvider).valueOrNull ?? const [];
  return notifications.where((n) => !n.isRead).length;
});
