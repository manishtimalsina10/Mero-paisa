import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/attachments_api.dart';

final attachmentsApiProvider = Provider<AttachmentsApi>((ref) => AttachmentsApi(ref.read(dioProvider)));
