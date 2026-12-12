import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/auth_providers.dart';

/// Derives the active [Locale] from the signed-in user's `preferred_language`
/// (persisted server-side via PATCH /users/me/preferences, same pattern as
/// [themeModeProvider]). Defaults to English before login/bootstrap completes
/// or if the stored value is ever something unexpected.
final localeProvider = Provider<Locale>((ref) {
  final language = ref.watch(authControllerProvider).user?.preferredLanguage;
  return language == 'ne' ? const Locale('ne') : const Locale('en');
});
