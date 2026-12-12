import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mero_paisa/app.dart';
import 'package:mero_paisa/features/auth/presentation/auth_providers.dart';
import 'package:mero_paisa/features/auth/presentation/auth_state.dart';

void main() {
  testWidgets('shows the login screen when unauthenticated', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authControllerProvider.overrideWith(() => _FakeAuthController())],
        child: const MeroPaisaApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mero Paisa'), findsWidgets);
    expect(find.text('Log in'), findsOneWidget);
  });
}

class _FakeAuthController extends AuthController {
  @override
  AuthState build() => const AuthState.unauthenticated();
}
