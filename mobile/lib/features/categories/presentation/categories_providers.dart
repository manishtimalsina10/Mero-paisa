import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_providers.dart';
import '../data/categories_api.dart';
import '../domain/category.dart';

final categoriesApiProvider = Provider<CategoriesApi>((ref) => CategoriesApi(ref.read(dioProvider)));

final categoriesByKindProvider = FutureProvider.autoDispose.family<List<Category>, String>((ref, kind) {
  return ref.read(categoriesApiProvider).list(kind: kind);
});

final allCategoriesProvider = FutureProvider.autoDispose<List<Category>>((ref) {
  return ref.read(categoriesApiProvider).list();
});
