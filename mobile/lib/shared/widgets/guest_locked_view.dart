import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../l10n/app_localizations.dart';

/// Shown in place of a server-only feature (budgets, loans, reports,
/// transfers, voice, detected transactions) while in offline guest mode.
/// Screens return this *before* watching any network-backed provider, so
/// nothing is fetched.
class GuestLockedScaffold extends StatelessWidget {
  final String title;
  const GuestLockedScaffold({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(appBar: AppBar(title: Text(title)), body: const GuestLockedView());
  }
}

class GuestLockedView extends StatelessWidget {
  const GuestLockedView({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 56, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Text(l10n.guestFeatureLocked, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => context.push('/login'),
              icon: const Icon(Icons.cloud_upload_outlined),
              label: Text(l10n.signInToSync),
            ),
          ],
        ),
      ),
    );
  }
}

/// Prominent "you're offline, sign in to sync" card for the top of Settings.
class GuestSyncCard extends StatelessWidget {
  const GuestSyncCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.cloud_off_outlined, color: scheme.onPrimaryContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.guestModeTitle,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(color: scheme.onPrimaryContainer),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(l10n.guestModeBody, style: TextStyle(color: scheme.onPrimaryContainer)),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('signInToSyncButton'),
              onPressed: () => context.push('/login'),
              icon: const Icon(Icons.cloud_upload_outlined),
              label: Text(l10n.signInToSync),
            ),
          ],
        ),
      ),
    );
  }
}
