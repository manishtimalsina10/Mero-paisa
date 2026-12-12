import 'package:flutter/foundation.dart';

/// Where the FastAPI backend lives. Android emulators can't reach the host
/// machine's `localhost` directly -- `10.0.2.2` is the documented alias the
/// emulator maps back to the host. iOS simulators share the host's network
/// stack, so plain `localhost` works there. A real device needs the host's
/// LAN IP instead -- override via `--dart-define=API_BASE_URL=...` when
/// running against a physical phone.
class ApiConfig {
  static String get baseUrl {
    const override = String.fromEnvironment('API_BASE_URL');
    if (override.isNotEmpty) return override;

    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8811';
    }
    return 'http://127.0.0.1:8811';
  }
}
