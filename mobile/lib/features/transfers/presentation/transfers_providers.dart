import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/transfers_api.dart';

final transfersApiProvider = Provider<TransfersApi>((ref) => TransfersApi(ref.read(dioProvider)));
