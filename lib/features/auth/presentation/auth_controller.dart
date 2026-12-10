import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';

class AuthState {
  const AuthState({required this.authenticated, this.sessionExpired = false});

  final bool authenticated;

  /// True when the server ended the session (shown on the login screen). Local data is kept.
  final bool sessionExpired;
}

/// Whether a session was stored when the app started (read before runApp; works offline).
final initialSessionProvider = Provider<bool>((ref) => false);

class AuthController extends Notifier<AuthState> {
  StreamSubscription<void>? _expiredSub;

  @override
  AuthState build() {
    ref.listen(authRepositoryProvider, (previous, repo) {
      _expiredSub?.cancel();
      _expiredSub = repo.sessionExpired.listen((_) => state = const AuthState(authenticated: false, sessionExpired: true));
    }, fireImmediately: true);
    ref.onDispose(() => _expiredSub?.cancel());
    return AuthState(authenticated: ref.read(initialSessionProvider));
  }

  Future<void> login(String email, String password) async {
    await ref.read(authRepositoryProvider).login(email: email, password: password);
    state = const AuthState(authenticated: true);
  }

  /// Local unsynced changes stay in the database and are sent after the next login.
  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    state = const AuthState(authenticated: false);
  }

  Future<void> changePassword(String currentPassword, String newPassword) =>
      ref.read(authRepositoryProvider).changePassword(currentPassword: currentPassword, newPassword: newPassword);
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);
