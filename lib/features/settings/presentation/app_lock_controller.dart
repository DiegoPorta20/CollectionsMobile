import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/di/providers.dart';
import '../../auth/presentation/auth_controller.dart';

/// Optional lock with biometrics / device PIN: on app start and on resume after [AppConfig.lockAfter].
class AppLockController extends Notifier<bool> {
  DateTime? _pausedAt;
  bool _authenticating = false;

  @override
  bool build() => ref.read(initialSettingsProvider).appLockEnabled && ref.read(initialSessionProvider);

  bool get _enabled => ref.read(settingsProvider).appLockEnabled;

  void onPaused() {
    if (_authenticating) return; // The system prompt itself pauses the app.
    _pausedAt ??= DateTime.now();
  }

  void onResumed() {
    final pausedAt = _pausedAt;
    _pausedAt = null;
    if (_authenticating || !_enabled || pausedAt == null) return;
    if (DateTime.now().difference(pausedAt) >= AppConfig.lockAfter) state = true;
  }

  Future<bool> unlock() async {
    if (_authenticating) return false;
    _authenticating = true;
    try {
      final ok = await ref.read(deviceAuthProvider).authenticate('Desbloquea para ver tu cobranza');
      if (ok) state = false;
      return ok;
    } finally {
      _authenticating = false;
      _pausedAt = null;
    }
  }

  /// Returns an error message, or null when the setting was changed.
  Future<String?> setEnabled(bool enabled) async {
    final auth = ref.read(deviceAuthProvider);
    if (enabled) {
      if (!await auth.isAvailable()) return 'Este teléfono no tiene huella ni PIN configurado.';
      _authenticating = true;
      try {
        if (!await auth.authenticate('Confirma para activar el bloqueo')) return 'No se pudo confirmar tu identidad.';
      } finally {
        _authenticating = false;
        _pausedAt = null;
      }
    }
    final settings = ref.read(settingsProvider);
    await ref.read(settingsProvider.notifier).update(settings.copyWith(appLockEnabled: enabled));
    if (!enabled) state = false;
    return null;
  }
}

final appLockProvider = NotifierProvider<AppLockController, bool>(AppLockController.new);
