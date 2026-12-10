import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../domain/auth_repository.dart';

/// Keeps tokens in the Android Keystore / iOS Keychain, with an in-memory cache.
class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  static const _access = 'auth.accessToken';
  static const _refresh = 'auth.refreshToken';
  static const _expires = 'auth.expiresIn';

  TokenPair? _cache;
  bool _loaded = false;

  @override
  Future<TokenPair?> read() async {
    if (_loaded) return _cache;
    final access = await _storage.read(key: _access);
    final refresh = await _storage.read(key: _refresh);
    final expires = int.tryParse(await _storage.read(key: _expires) ?? '') ?? 900;
    _cache = access != null && refresh != null ? TokenPair(accessToken: access, refreshToken: refresh, expiresIn: expires) : null;
    _loaded = true;
    return _cache;
  }

  @override
  Future<void> save(TokenPair tokens) async {
    _cache = tokens;
    _loaded = true;
    await _storage.write(key: _access, value: tokens.accessToken);
    await _storage.write(key: _refresh, value: tokens.refreshToken);
    await _storage.write(key: _expires, value: '${tokens.expiresIn}');
  }

  @override
  Future<void> clear() async {
    _cache = null;
    _loaded = true;
    await _storage.delete(key: _access);
    await _storage.delete(key: _refresh);
    await _storage.delete(key: _expires);
  }
}

/// For tests and platforms without secure storage.
class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this._tokens]);
  TokenPair? _tokens;

  @override
  Future<TokenPair?> read() async => _tokens;

  @override
  Future<void> save(TokenPair tokens) async => _tokens = tokens;

  @override
  Future<void> clear() async => _tokens = null;
}
