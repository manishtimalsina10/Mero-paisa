import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/auth_providers.dart';
import '../../features/auth/presentation/auth_state.dart';
import '../../l10n/app_localizations.dart';

/// Shown while [AuthController] is checking for a stored session, and also
/// when that check fails to reach the server (offline, timeout, the
/// backend's free-tier host waking from a cold start) -- in that case a
/// retry button, not a silent drop to the login screen, since the stored
/// session is presumably still valid.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(authControllerProvider.select((s) => s.status));
    final l10n = AppLocalizations.of(context);

    if (status == AuthStatus.bootstrapFailed) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off_outlined, size: 48, color: Theme.of(context).colorScheme.error),
                const SizedBox(height: 16),
                Text(l10n.couldNotConfirmSession, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => ref.read(authControllerProvider.notifier).retryBootstrap(),
                  child: Text(l10n.tryAgain),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
