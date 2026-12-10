import 'package:dio/dio.dart';

enum ApiErrorKind { offline, unauthorized, validation, notFound, conflict, tooManyRequests, server, unknown }

/// A failed API call with a Spanish, user-facing [message].
class ApiException implements Exception {
  const ApiException(this.kind, this.message, {this.statusCode});

  final ApiErrorKind kind;
  final String message;
  final int? statusCode;

  bool get isOffline => kind == ApiErrorKind.offline;

  factory ApiException.fromDio(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException(ApiErrorKind.offline, 'No se pudo conectar con el servidor.');
      case DioExceptionType.badCertificate:
        return const ApiException(ApiErrorKind.server, 'El certificado del servidor no es válido.');
      case DioExceptionType.cancel:
        return const ApiException(ApiErrorKind.unknown, 'La operación se canceló.');
      default:
        break;
    }
    final response = error.response;
    if (response == null) {
      return const ApiException(ApiErrorKind.offline, 'No se pudo conectar con el servidor.');
    }
    final status = response.statusCode ?? 0;
    final message = _messageOf(response.data);
    switch (status) {
      case 400:
        return ApiException(ApiErrorKind.validation, message ?? 'Datos no válidos.', statusCode: status);
      case 401:
        return ApiException(ApiErrorKind.unauthorized, message ?? 'Tu sesión expiró. Ingresa de nuevo.', statusCode: status);
      case 404:
        return ApiException(ApiErrorKind.notFound, message ?? 'No existe.', statusCode: status);
      case 409:
        return ApiException(ApiErrorKind.conflict, message ?? 'No se puede realizar la operación.', statusCode: status);
      case 429:
        return ApiException(ApiErrorKind.tooManyRequests, 'Demasiados intentos. Espera un minuto.', statusCode: status);
    }
    if (status >= 500) {
      return ApiException(ApiErrorKind.server, 'El servidor tuvo un problema. Intenta más tarde.', statusCode: status);
    }
    return ApiException(ApiErrorKind.unknown, message ?? 'Error inesperado ($status).', statusCode: status);
  }

  static String? _messageOf(Object? data) {
    if (data is Map) {
      final message = data['message'];
      if (message is String) return message;
      if (message is List) return message.join('\n');
    }
    return null;
  }

  @override
  String toString() => message;
}
