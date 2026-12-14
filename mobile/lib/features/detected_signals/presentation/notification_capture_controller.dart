import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:notification_listener_service/notification_listener_service.dart';

import '../../../core/storage/secure_storage.dart';
import 'detected_signals_providers.dart';

/// Known package names for apps whose notifications are worth reading as
/// candidate bank/wallet signals. Verified against each provider's own
/// listing (eSewa's own developer docs, Khalti's Play Store id, Google's
/// default Messages app) rather than guessed -- an unconfirmed package name
/// risks reading the wrong app's notifications, not just missing data. A
/// user can add their own bank's app from Settings since we can't ship a
/// verified package name for every bank in Nepal.
const defaultNotificationSenders = [
  'com.f1soft.esewa',
  'com.khalti',
  'com.google.android.apps.messaging',
];

/// Note: this only captures notifications while the app's Flutter engine is
/// alive (foreground or recently backgrounded) -- the underlying plugin
/// does not support a background isolate, so a notification that arrives
/// after Android has fully killed the app won't be seen.
class NotificationCaptureState {
  final bool permissionGranted;
  final bool enabled;
  final List<String> customSenders;

  const NotificationCaptureState({
    this.permissionGranted = false,
    this.enabled = false,
    this.customSenders = const [],
  });

  List<String> get allSenders => [...defaultNotificationSenders, ...customSenders];

  NotificationCaptureState copyWith({bool? permissionGranted, bool? enabled, List<String>? customSenders}) {
    return NotificationCaptureState(
      permissionGranted: permissionGranted ?? this.permissionGranted,
      enabled: enabled ?? this.enabled,
      customSenders: customSenders ?? this.customSenders,
    );
  }
}

final notificationCaptureControllerProvider =
    NotifierProvider<NotificationCaptureController, NotificationCaptureState>(NotificationCaptureController.new);

class NotificationCaptureController extends Notifier<NotificationCaptureState> {
  StreamSubscription? _subscription;

  @override
  NotificationCaptureState build() {
    Future.microtask(_bootstrap);
    ref.onDispose(() => _subscription?.cancel());
    return const NotificationCaptureState();
  }

  Future<void> _bootstrap() async {
    final granted = await NotificationListenerService.isPermissionGranted();
    final wasEnabled = await SecureStorage.instance.readNotificationTrackingEnabled();
    final customSenders = await SecureStorage.instance.readCustomNotificationSenders();
    state = state.copyWith(permissionGranted: granted, customSenders: customSenders);
    if (wasEnabled && granted) _startListening();
  }

  Future<bool> enable() async {
    var granted = state.permissionGranted;
    if (!granted) {
      granted = await NotificationListenerService.requestPermission();
    }
    if (!granted) return false;
    state = state.copyWith(permissionGranted: true, enabled: true);
    await SecureStorage.instance.writeNotificationTrackingEnabled(true);
    _startListening();
    return true;
  }

  Future<void> disable() async {
    await _subscription?.cancel();
    _subscription = null;
    state = state.copyWith(enabled: false);
    await SecureStorage.instance.writeNotificationTrackingEnabled(false);
  }

  Future<void> addCustomSender(String packageName) async {
    final trimmed = packageName.trim();
    if (trimmed.isEmpty || state.customSenders.contains(trimmed)) return;
    final updated = [...state.customSenders, trimmed];
    state = state.copyWith(customSenders: updated);
    await SecureStorage.instance.writeCustomNotificationSenders(updated);
  }

  Future<void> removeCustomSender(String packageName) async {
    final updated = state.customSenders.where((s) => s != packageName).toList();
    state = state.copyWith(customSenders: updated);
    await SecureStorage.instance.writeCustomNotificationSenders(updated);
  }

  void _startListening() {
    _subscription?.cancel();
    _subscription = NotificationListenerService.notificationsStream.listen((event) {
      final packageName = event.packageName;
      final content = event.content;
      if (content.isEmpty) return;
      if (!state.allSenders.contains(packageName)) return;

      final rawText = [event.title, content].where((s) => s.isNotEmpty).join(' ');
      ref
          .read(detectedSignalsApiProvider)
          .ingest(source: 'notification', senderIdentifier: packageName, rawText: rawText, detectedAt: DateTime.now())
          .then((_) => ref.read(detectedSignalsListProvider.notifier).refresh())
          .catchError((_) {
            // Best-effort capture -- a dropped notification just means this
            // one signal never reached the review queue, nothing else
            // depends on it reaching the backend.
          });
    });
  }
}
