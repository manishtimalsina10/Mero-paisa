import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/voice_api.dart';

final voiceApiProvider = Provider<VoiceApi>((ref) => VoiceApi(ref.read(dioProvider)));
