import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';
import '../widgets/quick_actions.dart';

/// Bottom navigation: Inicio · Cobrar · Clientes · Más, with a "+" button on the first three tabs.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final showFab = shell.currentIndex != 3;
    return Scaffold(
      body: shell,
      floatingActionButton: AnimatedScale(
        scale: showFab ? 1 : 0,
        duration: context.reduceMotion ? Duration.zero : AppMotion.normal,
        curve: AppMotion.curve,
        child: showFab
            ? QuickAddFab(actions: [
                QuickAction(
                  icon: Icons.person_add_alt_1_rounded,
                  label: 'Nuevo cliente',
                  description: 'Nombre, teléfono y documento',
                  onSelected: () => context.push('/clientes/nuevo'),
                ),
                QuickAction(
                  icon: Icons.request_quote_rounded,
                  label: 'Nuevo préstamo',
                  description: 'Con vista previa de cuotas y fechas',
                  onSelected: () => context.push('/prestamos/nuevo'),
                ),
              ])
            : const SizedBox.shrink(),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: p.border))),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          animationDuration: context.reduceMotion ? Duration.zero : AppMotion.slow,
          onDestinationSelected: (index) => shell.goBranch(index, initialLocation: index == shell.currentIndex),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Inicio'),
            NavigationDestination(icon: Icon(Icons.payments_outlined), selectedIcon: Icon(Icons.payments_rounded), label: 'Cobrar'),
            NavigationDestination(icon: Icon(Icons.people_alt_outlined), selectedIcon: Icon(Icons.people_alt_rounded), label: 'Clientes'),
            NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: 'Más'),
          ],
        ),
      ),
    );
  }
}
