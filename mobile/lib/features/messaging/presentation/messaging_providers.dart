import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/messaging_api.dart';

final messagingApiProvider = Provider<MessagingApi>((ref) => MessagingApi(ref.read(dioProvider)));
