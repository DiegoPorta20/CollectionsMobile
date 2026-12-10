import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/di/providers.dart';
import 'core/router/app_router.dart';
import 'core/sync/sync_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/settings/domain/app_settings.dart';
import 'features/settings/presentation/app_lock_controller.dart';
import 'features/settings/presentation/lock_screen.dart';

class CobranzaApp extends ConsumerStatefulWidget {
  const CobranzaApp({super.key});

  @override
  ConsumerState<CobranzaApp> createState() => _CobranzaAppState();
}

class _CobranzaAppState extends ConsumerState<CobranzaApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Sync whenever a session exists (also offline: the controller waits for connectivity).
    ref.listenManual(
      authControllerProvider,
      (_, next) => ref.read(syncControllerProvider.notifier).setAuthenticated(next.authenticated),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final sync = ref.read(syncControllerProvider.notifier);
    final lock = ref.read(appLockProvider.notifier);
    switch (state) {
      case AppLifecycleState.resumed:
        lock.onResumed();
        sync.setForeground(true);
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        lock.onPaused();
        sync.setForeground(false);
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    return MaterialApp.router(
      title: 'Cobranza',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      darkTheme: buildDarkAppTheme(),
      themeMode: switch (themeMode) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
      },
      locale: const Locale('es'),
      supportedLocales: const [Locale('es'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
      builder: (context, child) => _LockGate(child: child ?? const SizedBox.shrink()),
    );
  }
}

class _LockGate extends ConsumerWidget {
  const _LockGate({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locked = ref.watch(appLockProvider) && ref.watch(authControllerProvider).authenticated;
    return Stack(children: [child, if (locked) const Positioned.fill(child: LockScreen())]);
  }
}
