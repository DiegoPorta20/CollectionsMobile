import 'package:dio/dio.dart';

import '../sync/sync_engine.dart';
import 'api_exception.dart';

class DioSyncApi implements SyncApi {
  DioSyncApi(this._dio);
  final Dio _dio;

  @override
  Future<Map<String, dynamic>> sync(Map<String, dynamic> body) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>('/sync', data: body);
      final data = response.data;
      if (data == null) throw const ApiException(ApiErrorKind.server, 'Respuesta vacía del servidor.');
      return data;
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}

Dio createDio(String baseUrl) => Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      sendTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      contentType: Headers.jsonContentType,
      responseType: ResponseType.json,
    ));
