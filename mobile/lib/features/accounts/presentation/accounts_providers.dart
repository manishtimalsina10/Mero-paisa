import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/local/local_apis.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/accounts_api.dart';
import '../domain/account.dart';

/// Network API when signed in; the on-device implementation in offline guest mode.
final accountsApiProvider = Provider<AccountsApi>(
  (ref) => ref.watch(isGuestProvider) ? LocalAccountsApi(ref.read(guestStoreProvider)) : AccountsApi(ref.read(dioProvider)),
);

final accountsListProvider = FutureProvider.autoDispose<List<Account>>((ref) {
  return ref.watch(accountsApiProvider).list();
});

final accountProvider = FutureProvider.autoDispose.family<Account, String>((ref, id) {
  return ref.watch(accountsApiProvider).get(id);
});
