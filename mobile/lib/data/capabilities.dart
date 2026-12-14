import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models/models.dart';
import 'repository_providers.dart';

/// What the current session is allowed to do. Screens ask this instead of
/// checking guest mode: `if (!ref.watch(capabilitiesProvider).canUseBudgets)`
/// shows the "Sign in to sync" view.
class AppCapabilities {
  /// Data can be uploaded to and downloaded from an account.
  final bool canSync;
  final bool canUseBudgets;
  final bool canUseLoans;
  final bool canUseReports;
  final bool canUploadReceipts;

  /// Voice entry needs the server to parse speech into a transaction.
  final bool canUseVoice;

  /// Transfers between own accounts (stored locally, so guests can too).
  final bool canUseTransfers;

  /// Detecting bank / eSewa / Khalti transactions from notifications.
  final bool canUseNotificationDetection;

  /// Viber / WhatsApp bots.
  final bool canUseMessagingBots;

  const AppCapabilities({
    required this.canSync,
    required this.canUseBudgets,
    required this.canUseLoans,
    required this.canUseReports,
    required this.canUploadReceipts,
    required this.canUseVoice,
    required this.canUseTransfers,
    required this.canUseNotificationDetection,
    required this.canUseMessagingBots,
  });

  /// Nothing is available before choosing guest or signing in.
  const AppCapabilities.signedOut()
      : canSync = false,
        canUseBudgets = false,
        canUseLoans = false,
        canUseReports = false,
        canUploadReceipts = false,
        canUseVoice = false,
        canUseTransfers = false,
        canUseNotificationDetection = false,
        canUseMessagingBots = false;

  /// Offline guest: only what works fully on the device.
  const AppCapabilities.guest()
      : canSync = false,
        canUseBudgets = false,
        canUseLoans = false,
        canUseReports = false,
        canUploadReceipts = false,
        canUseVoice = false,
        canUseTransfers = true,
        canUseNotificationDetection = false,
        canUseMessagingBots = false;

  const AppCapabilities.signedIn()
      : canSync = true,
        canUseBudgets = true,
        canUseLoans = true,
        canUseReports = true,
        canUploadReceipts = true,
        canUseVoice = true,
        canUseTransfers = true,
        canUseNotificationDetection = true,
        canUseMessagingBots = true;

  factory AppCapabilities.forMode(SessionMode mode) => switch (mode) {
        SessionMode.signedOut => const AppCapabilities.signedOut(),
        SessionMode.guest => const AppCapabilities.guest(),
        SessionMode.signedIn => const AppCapabilities.signedIn(),
      };
}

/// Capabilities of the current session; updates when the session changes.
final capabilitiesProvider = Provider<AppCapabilities>((ref) {
  final session = ref.watch(sessionProvider).valueOrNull ?? ref.read(sessionRepositoryProvider).current;
  return AppCapabilities.forMode(session.mode);
});
