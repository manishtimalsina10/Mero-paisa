import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/guest_locked_view.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../detected_signals/presentation/notification_capture_controller.dart';
import '../../messaging/presentation/messaging_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.logOutTitle),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.logOut)),
        ],
      ),
    );
    if (confirmed == true) await ref.read(authControllerProvider.notifier).logout();
  }

  Future<void> _confirmDeleteAccount(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteYourAccountTitle),
        content: Text(l10n.deleteYourAccountBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.deleteAccountAction),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(authApiProvider).deleteAccount();
    } finally {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  Future<void> _confirmDeleteGuestData(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteGuestDataTitle),
        content: Text(l10n.deleteGuestDataBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.deleteGuestData),
          ),
        ],
      ),
    );
    if (confirmed == true) await ref.read(authControllerProvider.notifier).deleteGuestData();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final user = ref.watch(authControllerProvider).user;
    final isGuest = ref.watch(isGuestProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        children: [
          if (isGuest) const GuestSyncCard(),
          ListTile(
            leading: const Icon(Icons.language_outlined),
            title: Text(l10n.language),
            subtitle: Text(_languageLabel(l10n, user?.preferredLanguage)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showLanguagePicker(context, ref, user?.preferredLanguage),
          ),
          ListTile(
            leading: const Icon(Icons.calendar_month_outlined),
            title: Text(l10n.calendar),
            subtitle: Text(_calendarLabel(l10n, user?.preferredCalendar)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showCalendarPicker(context, ref, user?.preferredCalendar),
          ),
          const Divider(),
          if (user != null)
            ListTile(
              leading: const CircleAvatar(child: Icon(Icons.person)),
              title: Text(user.fullName),
              subtitle: Text(isGuest ? l10n.guestProfileSubtitle : user.email),
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.account_balance_wallet_outlined),
            title: Text(l10n.accountsTitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/accounts'),
          ),
          ListTile(
            leading: const Icon(Icons.label_outline),
            title: Text(l10n.categoriesTitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/categories'),
          ),
          ListTile(
            leading: const Icon(Icons.bar_chart_outlined),
            title: Text(l10n.reportsTitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/reports'),
          ),
          // Server-backed integrations: hidden for an offline guest.
          if (!isGuest) ...[
            ListTile(
              leading: const Icon(Icons.chat_outlined),
              title: Text(l10n.connectMessagingBot),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showConnectMessagingBotDialog(context, ref),
            ),
            ListTile(
              leading: const Icon(Icons.notifications_active_outlined),
              title: Text(l10n.detectTransactionsFromNotifications),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _showNotificationDetectionDialog(context, ref),
            ),
            ListTile(
              leading: const Icon(Icons.fact_check_outlined),
              title: Text(l10n.reviewDetectedTransactionsTitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/detected-signals'),
            ),
          ],
          const Divider(),
          ListTile(
            title: Text(l10n.theme),
            subtitle: Text(_themeLabel(l10n, user?.theme)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showThemePicker(context, ref, user?.theme),
          ),
          const Divider(),
          if (isGuest) ...[
            ListTile(
              leading: const Icon(Icons.cloud_upload_outlined),
              title: Text(l10n.signInToSync),
              onTap: () => context.push('/login'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
              title: Text(l10n.deleteGuestData, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: () => _confirmDeleteGuestData(context, ref),
            ),
          ] else ...[
            ListTile(
              leading: const Icon(Icons.logout),
              title: Text(l10n.logOut),
              onTap: () => _confirmLogout(context, ref),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
              title: Text(l10n.deleteAccountAction, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: () => _confirmDeleteAccount(context, ref),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showConnectMessagingBotDialog(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final linkCodeFuture = ref.read(messagingApiProvider).createLinkCode();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.connectMessagingBotTitle),
        content: FutureBuilder(
          future: linkCodeFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox(height: 80, child: Center(child: CircularProgressIndicator()));
            }
            if (snapshot.hasError) {
              return Text(l10n.couldNotGetLinkCode(snapshot.error.toString()));
            }
            final linkCode = snapshot.data!;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(
                  linkCode.code,
                  style: Theme.of(
                    context,
                  ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold, letterSpacing: 4),
                ),
                const SizedBox(height: 12),
                Text(l10n.connectMessagingBotInstructions(linkCode.expiresInMinutes)),
              ],
            );
          },
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.ok))],
      ),
    );
  }

  Future<void> _showNotificationDetectionDialog(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final addController = TextEditingController();

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setState) {
            final captureState = ref.watch(notificationCaptureControllerProvider);
            return AlertDialog(
              title: Text(l10n.detectTransactionsFromNotifications),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.notificationDetectionExplainer),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.enabled),
                      value: captureState.enabled,
                      onChanged: (value) async {
                        if (value) {
                          final granted = await ref.read(notificationCaptureControllerProvider.notifier).enable();
                          if (!granted && dialogContext.mounted) {
                            ScaffoldMessenger.of(
                              dialogContext,
                            ).showSnackBar(SnackBar(content: Text(l10n.notificationAccessDenied)));
                          }
                        } else {
                          await ref.read(notificationCaptureControllerProvider.notifier).disable();
                        }
                        setState(() {});
                      },
                    ),
                    const Divider(),
                    Text(l10n.detectionSources, style: Theme.of(dialogContext).textTheme.labelLarge),
                    const SizedBox(height: 8),
                    ...defaultNotificationSenders.map((s) => Text('• $s (eSewa/Khalti/SMS)')),
                    ...captureState.customSenders.map(
                      (s) => Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            Expanded(child: Text('• $s')),
                            IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () async {
                                await ref.read(notificationCaptureControllerProvider.notifier).removeCustomSender(s);
                                setState(() {});
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: addController,
                            decoration: InputDecoration(labelText: l10n.addBankAppPackageName, isDense: true),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.add),
                          onPressed: () async {
                            await ref
                                .read(notificationCaptureControllerProvider.notifier)
                                .addCustomSender(addController.text);
                            addController.clear();
                            setState(() {});
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(l10n.ok))],
            );
          },
        );
      },
    );
  }

  String _themeLabel(AppLocalizations l10n, String? theme) {
    switch (theme) {
      case 'light':
        return l10n.themeLight;
      case 'dark':
        return l10n.themeDark;
      default:
        return l10n.themeSystemDefault;
    }
  }

  String _languageLabel(AppLocalizations l10n, String? language) {
    return language == 'ne' ? l10n.languageNepali : l10n.languageEnglish;
  }

  String _calendarLabel(AppLocalizations l10n, String? calendar) {
    return calendar == 'BS' ? l10n.calendarBs : l10n.calendarAd;
  }

  Future<void> _showCalendarPicker(BuildContext context, WidgetRef ref, String? current) async {
    final l10n = AppLocalizations.of(context);
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile(
              value: 'AD',
              groupValue: current,
              title: Text(l10n.calendarAd),
              onChanged: (v) => Navigator.pop(context, v),
            ),
            RadioListTile(
              value: 'BS',
              groupValue: current,
              title: Text(l10n.calendarBs),
              onChanged: (v) => Navigator.pop(context, v),
            ),
          ],
        ),
      ),
    );
    if (selected != null) await ref.read(authControllerProvider.notifier).updateCalendar(selected);
  }

  Future<void> _showThemePicker(BuildContext context, WidgetRef ref, String? current) async {
    final l10n = AppLocalizations.of(context);
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile(
              value: 'system',
              groupValue: current,
              title: Text(l10n.themeSystemDefault),
              onChanged: (v) => Navigator.pop(context, v),
            ),
            RadioListTile(
              value: 'light',
              groupValue: current,
              title: Text(l10n.themeLight),
              onChanged: (v) => Navigator.pop(context, v),
            ),
            RadioListTile(
              value: 'dark',
              groupValue: current,
              title: Text(l10n.themeDark),
              onChanged: (v) => Navigator.pop(context, v),
            ),
          ],
        ),
      ),
    );
    if (selected != null) await ref.read(authControllerProvider.notifier).updateTheme(selected);
  }

  Future<void> _showLanguagePicker(BuildContext context, WidgetRef ref, String? current) async {
    final l10n = AppLocalizations.of(context);
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile(
              value: 'en',
              groupValue: current,
              title: Text(l10n.languageEnglish),
              onChanged: (v) => Navigator.pop(context, v),
            ),
            RadioListTile(
              value: 'ne',
              groupValue: current,
              title: Text(l10n.languageNepali),
              onChanged: (v) => Navigator.pop(context, v),
            ),
          ],
        ),
      ),
    );
    if (selected != null) await ref.read(authControllerProvider.notifier).updateLanguage(selected);
  }
}
