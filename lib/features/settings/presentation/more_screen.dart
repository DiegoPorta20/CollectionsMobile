import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/sync/sync_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/icon_bubble.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/sync_indicator.dart';
import '../../auth/presentation/auth_controller.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final pending = await ref.read(databaseProvider).pendingCount();
    if (!context.mounted) return;
    if (pending > 0) {
      final choice = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Tienes cambios sin enviar'),
          content: Text(
            'Hay $pending ${pending == 1 ? 'cambio' : 'cambios'} que aún no llegan al servidor. '
            'Se quedarán guardados en este teléfono y se enviarán cuando vuelvas a ingresar.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            TextButton(onPressed: () => Navigator.pop(context, 'sync'), child: const Text('Sincronizar ahora')),
            FilledButton(onPressed: () => Navigator.pop(context, 'logout'), child: const Text('Cerrar sesión')),
          ],
        ),
      );
      if (choice == 'sync') {
        await ref.read(syncControllerProvider.notifier).sync();
        if (context.mounted) {
          final left = await ref.read(databaseProvider).pendingCount();
          if (context.mounted) {
            showMessage(context, left == 0 ? 'Todo sincronizado. Ya puedes cerrar sesión.' : 'Aún quedan $left cambios por enviar.');
          }
        }
        return;
      }
      if (choice != 'logout') return;
    } else {
      final ok = await confirmDialog(context,
          title: 'Cerrar sesión', message: 'Tendrás que ingresar de nuevo con tu correo y contraseña.', confirmLabel: 'Cerrar sesión');
      if (!ok) return;
    }
    await ref.read(authControllerProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncControllerProvider);
    final label = syncLabel(sync);
    final p = context.palette;
    final syncError = label.tone == SyncTone.error;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, 32),
          children: [
            const PageHeader(title: 'Más'),
            SectionCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListRow(
                    leading: const IconBubble(icon: Icons.receipt_long_rounded),
                    title: const Text('Pagos'),
                    subtitle: const Text('Historial por fechas'),
                    showChevron: true,
                    onTap: () => context.push('/mas/pagos'),
                  ),
                  const RowDivider(),
                  ListRow(
                    leading: const IconBubble(icon: Icons.account_balance_wallet_rounded, tone: ChipTone.success),
                    title: const Text('Cuentas'),
                    subtitle: const Text('Ganancia, ingresos y gastos por mes'),
                    showChevron: true,
                    onTap: () => context.push('/mas/cuentas'),
                  ),
                  const RowDivider(),
                  ListRow(
                    leading: IconBubble(icon: syncIcon(label.tone), tone: syncChipTone(label.tone)),
                    title: const Text('Sincronización'),
                    subtitle: Text(
                      syncError && sync.rejected.isNotEmpty ? '${label.text} · Revisar' : label.text,
                      style: syncError ? TextStyle(color: p.danger, fontWeight: FontWeight.w600) : null,
                    ),
                    showChevron: true,
                    onTap: () => context.push('/mas/sincronizacion'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListRow(
                    leading: const IconBubble(icon: Icons.tune_rounded, tone: ChipTone.neutral),
                    title: const Text('Ajustes'),
                    subtitle: const Text('Bloqueo, tema y servidor'),
                    showChevron: true,
                    onTap: () => context.push('/mas/ajustes'),
                  ),
                  const RowDivider(),
                  ListRow(
                    leading: const IconBubble(icon: Icons.lock_reset_rounded, tone: ChipTone.neutral),
                    title: const Text('Cambiar contraseña'),
                    showChevron: true,
                    onTap: () => context.push('/mas/clave'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ListRow(
              card: true,
              leading: const IconBubble(icon: Icons.logout_rounded, tone: ChipTone.danger),
              title: const Text('Cerrar sesión'),
              titleColor: p.danger,
              onTap: () => _logout(context, ref),
            ),
            const SizedBox(height: 24),
            Center(
              child: Text('Cobranza · tus datos se guardan en este teléfono',
                  textAlign: TextAlign.center, style: TextStyle(color: p.textSecondary, fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}
