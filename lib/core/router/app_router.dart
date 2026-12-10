import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/agenda/presentation/agenda_screen.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/auth/presentation/change_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/clients/presentation/client_detail_screen.dart';
import '../../features/clients/presentation/client_form_screen.dart';
import '../../features/clients/presentation/clients_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/finances/presentation/finances_screen.dart';
import '../../features/finances/presentation/month_account_screen.dart';
import '../../features/loans/presentation/loan_detail_screen.dart';
import '../../features/loans/presentation/new_loan_screen.dart';
import '../../features/payments/presentation/payments_history_screen.dart';
import '../../features/settings/presentation/more_screen.dart';
import '../../features/settings/presentation/server_settings_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/sync_status_screen.dart';
import 'app_shell.dart';

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

const _publicPaths = {'/login', '/servidor'};

final routerProvider = Provider<GoRouter>((ref) {
  final authListenable = ValueNotifier<bool>(ref.read(authControllerProvider).authenticated);
  ref.listen(authControllerProvider, (_, next) => authListenable.value = next.authenticated);
  ref.onDispose(authListenable.dispose);

  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/inicio',
    refreshListenable: authListenable,
    redirect: (context, state) {
      final loggedIn = authListenable.value;
      final path = state.uri.path;
      final public = _publicPaths.contains(path);
      if (!loggedIn && !public) return '/login';
      if (loggedIn && path == '/login') return '/inicio';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/servidor', builder: (_, _) => const ServerSettingsScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/inicio', builder: (_, _) => const DashboardScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/cobrar', builder: (_, _) => const AgendaScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/clientes',
              builder: (_, _) => const ClientsScreen(),
              routes: [
                GoRoute(
                  path: 'nuevo',
                  parentNavigatorKey: _rootKey,
                  builder: (_, _) => const ClientFormScreen(),
                ),
                GoRoute(
                  path: ':id',
                  parentNavigatorKey: _rootKey,
                  builder: (_, state) => ClientDetailScreen(clientId: state.pathParameters['id']!),
                  routes: [
                    GoRoute(
                      path: 'editar',
                      parentNavigatorKey: _rootKey,
                      builder: (_, state) => ClientFormScreen(clientId: state.pathParameters['id']),
                    ),
                  ],
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/mas',
              builder: (_, _) => const MoreScreen(),
              routes: [
                GoRoute(path: 'pagos', parentNavigatorKey: _rootKey, builder: (_, _) => const PaymentsHistoryScreen()),
                GoRoute(
                  path: 'cuentas',
                  parentNavigatorKey: _rootKey,
                  builder: (_, _) => const FinancesScreen(),
                  routes: [
                    GoRoute(
                      path: ':month',
                      parentNavigatorKey: _rootKey,
                      builder: (_, state) => MonthAccountScreen(month: state.pathParameters['month']!),
                    ),
                  ],
                ),
                GoRoute(path: 'ajustes', parentNavigatorKey: _rootKey, builder: (_, _) => const SettingsScreen()),
                GoRoute(path: 'sincronizacion', parentNavigatorKey: _rootKey, builder: (_, _) => const SyncStatusScreen()),
                GoRoute(path: 'clave', parentNavigatorKey: _rootKey, builder: (_, _) => const ChangePasswordScreen()),
              ],
            ),
          ]),
        ],
      ),
      GoRoute(
        path: '/prestamos/nuevo',
        parentNavigatorKey: _rootKey,
        builder: (_, state) => NewLoanScreen(clientId: state.uri.queryParameters['cliente']),
      ),
      GoRoute(
        path: '/prestamos/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, state) => LoanDetailScreen(loanId: state.pathParameters['id']!),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
