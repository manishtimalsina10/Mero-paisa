import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/local/local_apis.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/categories_api.dart';
import '../domain/category.dart';

/// Network API when signed in; the on-device implementation in offline guest mode.
final categoriesApiProvider = Provider<CategoriesApi>(
  (ref) => ref.watch(isGuestProvider) ? LocalCategoriesApi(ref.read(guestStoreProvider)) : CategoriesApi(ref.read(dioProvider)),
);

final categoriesByKindProvider = FutureProvider.autoDispose.family<List<Category>, String>((ref, kind) {
  return ref.watch(categoriesApiProvider).list(kind: kind);
});

final allCategoriesProvider = FutureProvider.autoDispose<List<Category>>((ref) {
  return ref.watch(categoriesApiProvider).list();
});
