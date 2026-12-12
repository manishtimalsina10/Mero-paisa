import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/async_state_views.dart';
import '../domain/app_notification.dart';
import 'notifications_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  IconData _iconFor(String type) {
    switch (type) {
      case 'budget_80':
      case 'budget_100':
        return Icons.pie_chart_outline;
      case 'loan_due':
        return Icons.handshake_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  Future<void> _handleTap(BuildContext context, WidgetRef ref, AppNotification notification) async {
    if (!notification.isRead) {
      await ref.read(notificationsApiProvider).markRead(notification.id);
      ref.invalidate(notificationsListProvider);
    }
    if (!context.mounted) return;
    switch (notification.relatedEntityType) {
      case 'budget':
        context.push('/budgets');
      case 'loan':
        if (notification.relatedEntityId != null) context.push('/loans/${notification.relatedEntityId}');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final notificationsAsync = ref.watch(notificationsListProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.notificationsTitle)),
      body: notificationsAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: e.toString(), onRetry: () => ref.invalidate(notificationsListProvider)),
        data: (notifications) {
          if (notifications.isEmpty) {
            return EmptyView(icon: Icons.notifications_none, message: l10n.noNotificationsYet);
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(notificationsListProvider),
            child: ListView.builder(
              itemCount: notifications.length,
              itemBuilder: (context, index) {
                final notification = notifications[index];
                return ListTile(
                  tileColor: notification.isRead ? null : Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
                  leading: Icon(_iconFor(notification.type)),
                  title: Text(
                    notification.title,
                    style: TextStyle(fontWeight: notification.isRead ? FontWeight.normal : FontWeight.w700),
                  ),
                  subtitle: Text(notification.body),
                  onTap: () => _handleTap(context, ref, notification),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
