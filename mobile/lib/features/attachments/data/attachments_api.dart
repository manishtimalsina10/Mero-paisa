import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../domain/attachment.dart';

class AttachmentsApi {
  final Dio _dio;
  AttachmentsApi(this._dio);

  Future<List<Attachment>> listForOwner({required String ownerType, required String ownerId}) async {
    final response = await _dio.get(
      '/attachments',
      queryParameters: {'owner_type': ownerType, 'owner_id': ownerId},
    );
    return (response.data as List).map((e) => Attachment.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Attachment> upload({
    required String ownerType,
    required String ownerId,
    required String filename,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    final formData = FormData.fromMap({
      'owner_type': ownerType,
      'owner_id': ownerId,
      'file': MultipartFile.fromBytes(bytes, filename: filename, contentType: DioMediaType.parse(mimeType)),
    });
    final response = await _dio.post('/attachments', data: formData);
    return Attachment.fromJson(response.data as Map<String, dynamic>);
  }

  Future<Uint8List> content(String attachmentId) async {
    final response = await _dio.get<List<int>>(
      '/attachments/$attachmentId/content',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data!);
  }

  Future<void> delete(String attachmentId) async {
    await _dio.delete('/attachments/$attachmentId');
  }
}
