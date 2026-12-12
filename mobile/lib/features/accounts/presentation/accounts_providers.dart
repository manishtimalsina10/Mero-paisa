import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/accounts_api.dart';
import '../domain/account.dart';

final accountsApiProvider = Provider<AccountsApi>((ref) => AccountsApi(ref.read(dioProvider)));

final accountsListProvider = FutureProvider.autoDispose<List<Account>>((ref) {
  return ref.read(accountsApiProvider).list();
});

final accountProvider = FutureProvider.autoDispose.family<Account, String>((ref, id) {
  return ref.read(accountsApiProvider).get(id);
});
