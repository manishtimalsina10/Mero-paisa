import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mero_paisa/app.dart';
import 'package:mero_paisa/core/local/guest_store.dart';
import 'package:mero_paisa/core/storage/secure_storage.dart';
import 'package:mero_paisa/features/auth/presentation/auth_providers.dart';
import 'package:mero_paisa/features/detected_signals/presentation/notification_capture_controller.dart';

/// End-to-end through the real app, router and providers: tapping
/// "Continue as guest" must open the dashboard without a single HTTP request.
void main() {
  testWidgets('Continue as guest opens the dashboard with zero network calls', (tester) async {
    final store = GuestStore.inMemory();
    final requests = <String>[];

    // Any request that reaches this Dio is recorded and failed -- the test
    // asserts there are none.
    final dio = Dio()
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add('${options.method} ${options.path}');
            handler.reject(DioException(requestOptions: options, type: DioExceptionType.connectionError));
          },
        ),
      );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          guestStoreProvider.overrideWithValue(store),
          secureStorageProvider.overrideWithValue(_NoTokenStorage()),
          dioProvider.overrideWithValue(dio),
          notificationCaptureControllerProvider.overrideWith(_IdleCaptureController.new),
        ],
        child: const MeroPaisaApp(),
      ),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 20));
    expect(find.text('Continue as guest'), findsOneWidget);

    await tester.tap(find.text('Continue as guest'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 20));

    expect(find.text('Total balance'), findsOneWidget);
    expect(find.text('Hi, Guest'), findsOneWidget);

    // Settings offers "Sign in to sync" and no server-only integrations.
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 20));
    expect(find.byKey(const Key('signInToSyncButton')), findsOneWidget);
    expect(find.text('Offline guest'), findsOneWidget);
    expect(find.text('Log out'), findsNothing);

    // A server-only tab shows the sign-in prompt instead of loading.
    await tester.tap(find.text('Budgets'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 20));
    expect(find.text('This feature needs an account. Sign in to sync to use it.'), findsOneWidget);

    expect(requests, isEmpty, reason: 'guest mode must not make any network calls');
    expect((await store.activeGuestUser())?.fullName, 'Guest', reason: 'guest session flag + profile stored');
  }, timeout: const Timeout(Duration(minutes: 2)));
}

class _NoTokenStorage implements SecureStorage {
  @override
  Future<String?> readAccessToken() async => null;

  @override
  Future<String?> readRefreshToken() async => null;

  @override
  Future<void> clear() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _IdleCaptureController extends NotificationCaptureController {
  @override
  NotificationCaptureState build() => const NotificationCaptureState();
}
