import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../di/providers.dart';
import '../network/api_exception.dart';
import 'sync_merge.dart';

enum SyncPhase { idle, syncing }

class SyncState {
  const SyncState({
    this.phase = SyncPhase.idle,
    this.online = true,
    this.pending = 0,
    this.rejected = const [],
    this.lastSyncedAt,
    this.error,
  });

  final SyncPhase phase;
  final bool online;
  final int pending;
  final List<SyncRejection> rejected;
  final DateTime? lastSyncedAt;
  final String? error;

  bool get isSyncing => phase == SyncPhase.syncing;

  SyncState copyWith({
    SyncPhase? phase,
    bool? online,
    int? pending,
    List<SyncRejection>? rejected,
    DateTime? lastSyncedAt,
    String? Function()? error,
  }) =>
      SyncState(
        phase: phase ?? this.phase,
        online: online ?? this.online,
        pending: pending ?? this.pending,
        rejected: rejected ?? this.rejected,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
        error: error != null ? error() : this.error,
      );
}

enum SyncTone { ok, working, warning, error }

/// Short Spanish label for the sync indicator (docs/DISENO.md: "Sin conexión · 3 cambios por enviar").
({String text, SyncTone tone}) syncLabel(SyncState s) {
  String changes(int n) => n == 1 ? '1 cambio por enviar' : '$n cambios por enviar';
  if (s.isSyncing) return (text: 'Sincronizando…', tone: SyncTone.working);
  if (!s.online) {
    return (text: s.pending > 0 ? 'Sin conexión · ${changes(s.pending)}' : 'Sin conexión', tone: SyncTone.warning);
  }
  if (s.rejected.isNotEmpty) {
    final n = s.rejected.length;
    if (s.rejected.every((r) => r.entity == SyncEntity.payment)) {
      return (text: n == 1 ? '1 pago rechazado' : '$n pagos rechazados', tone: SyncTone.error);
    }
    return (text: n == 1 ? '1 cambio rechazado' : '$n cambios rechazados', tone: SyncTone.error);
  }
  if (s.error != null) {
    return (text: s.pending > 0 ? 'Error al sincronizar · ${changes(s.pending)}' : 'Error al sincronizar', tone: SyncTone.error);
  }
  if (s.pending > 0) return (text: changes(s.pending), tone: SyncTone.warning);
  return (text: 'Sincronizado', tone: SyncTone.ok);
}

/// Decides when to sync: app start / login, connectivity back, shortly after local writes (debounced),
/// pull-to-refresh, and periodically while in foreground.
class SyncController extends Notifier<SyncState> {
  Timer? _debounce;
  Timer? _periodic;
  Future<void>? _running;
  bool _again = false;
  bool _authenticated = false;
  bool _foreground = true;

  @override
  SyncState build() {
    final subscriptions = <StreamSubscription<Object?>>[
      ref.read(localChangesProvider).stream.listen((_) => _schedule(AppConfig.syncDebounce)),
      ref.read(databaseProvider).watchPendingCount().listen((n) => state = state.copyWith(pending: n)),
      ref.read(connectivityProvider).onlineChanges.listen(_onConnectivity),
    ];
    _periodic = Timer.periodic(AppConfig.periodicSync, (_) {
      if (_foreground) sync();
    });
    ref.onDispose(() {
      for (final s in subscriptions) {
        s.cancel();
      }
      _debounce?.cancel();
      _periodic?.cancel();
    });
    Future.microtask(_loadRejected);
    return const SyncState();
  }

  /// Called by the app root when the session starts or ends.
  void setAuthenticated(bool value) {
    final started = value && !_authenticated;
    _authenticated = value;
    if (started) sync();
  }

  void setForeground(bool value) {
    final resumed = value && !_foreground;
    _foreground = value;
    if (resumed) sync();
  }

  void _onConnectivity(bool online) {
    if (online) {
      state = state.copyWith(online: true);
      sync();
    } else {
      state = state.copyWith(online: false);
    }
  }

  void _schedule(Duration delay) {
    _debounce?.cancel();
    _debounce = Timer(delay, sync);
  }

  /// Runs a sync now (or right after the one in progress). Never throws.
  Future<void> sync() {
    if (!_authenticated) return Future.value();
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    final future = _run().whenComplete(() {
      _running = null;
      if (_again) {
        _again = false;
        _schedule(Duration.zero);
      }
    });
    _running = future;
    return future;
  }

  Future<void> _run() async {
    if (!await ref.read(connectivityProvider).isOnline()) {
      state = state.copyWith(online: false);
      return;
    }
    state = state.copyWith(phase: SyncPhase.syncing);
    try {
      await ref.read(syncEngineProvider).run();
      state = state.copyWith(phase: SyncPhase.idle, online: true, lastSyncedAt: DateTime.now(), error: () => null);
    } on ApiException catch (e) {
      state = e.isOffline
          ? state.copyWith(phase: SyncPhase.idle, online: false, error: () => null)
          : state.copyWith(phase: SyncPhase.idle, online: true, error: () => e.message);
    } catch (e) {
      state = state.copyWith(phase: SyncPhase.idle, error: () => 'No se pudo sincronizar: $e');
    }
    await _loadRejected();
  }

  Future<void> _loadRejected() async {
    try {
      final rejected = await ref.read(syncEngineProvider).rejectedRecords();
      state = state.copyWith(rejected: rejected);
    } catch (_) {
      // Database closed (tests / shutdown).
    }
  }

  Future<void> discard(SyncRejection rejection) async {
    await ref.read(syncEngineProvider).discardRejected(rejection.entity, rejection.id);
    await _loadRejected();
    await sync();
  }
}

final syncControllerProvider = NotifierProvider<SyncController, SyncState>(SyncController.new);
