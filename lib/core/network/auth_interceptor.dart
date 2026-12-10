import 'package:dio/dio.dart';

/// What the HTTP layer needs from the session (implemented by the auth feature).
abstract interface class SessionTokens {
  Future<String?> accessToken();

  /// Rotates the token pair. Concurrent callers share one in-flight request.
  /// Returns false when the session is no longer valid (the caller must log in again).
  /// Throws [DioException] on network errors (the session is kept).
  Future<bool> refresh();
}

/// Adds the bearer token and, on 401, refreshes once and retries the request.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._tokens, this._dio);

  final SessionTokens _tokens;
  final Dio _dio;
  static const _retriedKey = 'auth_retried';

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    final token = await _tokens.accessToken();
    if (token != null) options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    if (err.response?.statusCode != 401 || options.extra[_retriedKey] == true) {
      return handler.next(err);
    }
    try {
      final refreshed = await _tokens.refresh();
      if (!refreshed) return handler.next(err);
      final token = await _tokens.accessToken();
      options.extra[_retriedKey] = true;
      options.headers['Authorization'] = 'Bearer $token';
      final response = await _dio.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }
}
