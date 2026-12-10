import 'dart:async';

import 'package:dio/dio.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/auth_interceptor.dart';
import '../domain/auth_repository.dart';

/// Auth against the REST API (docs/API.md). [_plainDio] must not carry the auth interceptor.
/// Refresh tokens rotate: each refresh invalidates the previous one, so concurrent refreshes are coalesced.
class ApiAuthRepository implements AuthRepository, SessionTokens {
  ApiAuthRepository(this._plainDio, this._store, {this.authorizedDio});

  final Dio _plainDio;
  final TokenStore _store;
  final Dio Function()? authorizedDio;
  final _expired = StreamController<void>.broadcast();
  Completer<bool>? _refreshing;

  @override
  Stream<void> get sessionExpired => _expired.stream;

  @override
  Future<bool> hasSession() async => await _store.read() != null;

  @override
  Future<String?> accessToken() async => (await _store.read())?.accessToken;

  @override
  Future<void> login({required String email, required String password}) async {
    try {
      final response = await _plainDio.post<Map<String, dynamic>>('/auth/login', data: {'email': email.trim(), 'password': password});
      await _store.save(_tokensOf(response.data));
    } on DioException catch (e) {
      final error = ApiException.fromDio(e);
      if (error.kind == ApiErrorKind.unauthorized) {
        throw const ApiException(ApiErrorKind.unauthorized, 'Correo o contraseña incorrectos.', statusCode: 401);
      }
      throw error;
    }
  }

  @override
  Future<bool> refresh() {
    final inFlight = _refreshing;
    if (inFlight != null) return inFlight.future;
    final completer = Completer<bool>();
    _refreshing = completer;
    _doRefresh().then(completer.complete, onError: completer.completeError).whenComplete(() => _refreshing = null);
    return completer.future;
  }

  Future<bool> _doRefresh() async {
    final current = await _store.read();
    if (current == null) return false;
    try {
      final response = await _plainDio.post<Map<String, dynamic>>('/auth/refresh', data: {'refreshToken': current.refreshToken});
      await _store.save(_tokensOf(response.data));
      return true;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 401 || status == 400 || status == 403) {
        await _store.clear();
        _expired.add(null);
        return false;
      }
      rethrow; // offline or server error: keep the session and retry later
    }
  }

  @override
  Future<void> logout() async {
    final current = await _store.read();
    await _store.clear();
    if (current == null) return;
    try {
      await _plainDio.post<void>('/auth/logout', data: {'refreshToken': current.refreshToken});
    } on DioException {
      // Offline: the refresh token expires on its own; nothing else to do.
    }
  }

  @override
  Future<void> changePassword({required String currentPassword, required String newPassword}) async {
    final dio = authorizedDio?.call();
    if (dio == null) throw StateError('authorizedDio not configured');
    try {
      // The server closes every session and returns a new pair for this one.
      final response = await dio.post<Map<String, dynamic>>(
        '/auth/change-password',
        data: {'currentPassword': currentPassword, 'newPassword': newPassword},
      );
      await _store.save(_tokensOf(response.data));
    } on DioException catch (e) {
      final error = ApiException.fromDio(e);
      if (e.response?.statusCode == 400) {
        throw const ApiException(ApiErrorKind.validation, 'La contraseña actual no es correcta.', statusCode: 400);
      }
      throw error;
    }
  }

  static TokenPair _tokensOf(Map<String, dynamic>? json) {
    if (json == null) throw const ApiException(ApiErrorKind.server, 'Respuesta inválida del servidor.');
    return TokenPair(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
      expiresIn: (json['expiresIn'] as num?)?.toInt() ?? 900,
    );
  }

  Future<void> dispose() => _expired.close();
}
