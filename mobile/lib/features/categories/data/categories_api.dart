import 'package:dio/dio.dart';

import '../domain/category.dart';

class CategoriesApi {
  final Dio _dio;
  CategoriesApi(this._dio);

  Future<List<Category>> list({String? kind, bool includeArchived = false}) async {
    final response = await _dio.get(
      '/categories',
      queryParameters: {if (kind != null) 'kind': kind, 'include_archived': includeArchived},
    );
    return (response.data as List).map((e) => Category.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Category> create({required String name, required String kind}) async {
    final response = await _dio.post('/categories', data: {'name': name, 'kind': kind});
    return Category.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> archive(String id) async {
    await _dio.post('/categories/$id/archive');
  }
}
