import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/auth_providers.dart';

/// Derives [ThemeMode] from the signed-in user's `theme` preference
/// (persisted server-side via PATCH /users/me/preferences). Falls back to
/// `system` before login/bootstrap completes.
final themeModeProvider = Provider<ThemeMode>((ref) {
  final theme = ref.watch(authControllerProvider).user?.theme;
  switch (theme) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    default:
      return ThemeMode.system;
  }
});
