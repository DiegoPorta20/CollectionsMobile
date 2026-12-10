class TokenPair {
  const TokenPair({required this.accessToken, required this.refreshToken, required this.expiresIn});

  final String accessToken;
  final String refreshToken;

  /// Access token lifetime in seconds.
  final int expiresIn;
}

/// Secure persistence of the session tokens.
abstract interface class TokenStore {
  Future<TokenPair?> read();
  Future<void> save(TokenPair tokens);
  Future<void> clear();
}

abstract interface class AuthRepository {
  /// Throws ApiException (e.g. 401 wrong credentials, 429 too many attempts, offline).
  Future<void> login({required String email, required String password});

  /// Best effort revoke on the server; local tokens are always cleared. Local data is kept.
  Future<void> logout();

  Future<void> changePassword({required String currentPassword, required String newPassword});

  Future<bool> hasSession();

  /// Emits when the refresh token is no longer valid (expired, revoked or reused).
  Stream<void> get sessionExpired;
}
