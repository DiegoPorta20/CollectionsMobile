import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/sync/sync_controller.dart';
import '../../../core/sync/sync_merge.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/icon_bubble.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/sync_indicator.dart';
import 'rejection_details.dart';

class SyncStatusScreen extends ConsumerWidget {
  const SyncStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(syncControllerProvider);
    final controller = ref.read(syncControllerProvider.notifier);
    final palette = context.palette;
    final label = syncLabel(state);
    final tone = syncChipTone(label.tone);
    return Scaffold(
      appBar: AppBar(title: const Text('Sincronización')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.page, 4, AppSpace.page, 32),
        children: [
          SectionCard(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            child: Column(
              children: [
                state.isSyncing
                    ? SizedBox(
                        width: 64,
                        height: 64,
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: CircularProgressIndicator(strokeWidth: 3, color: palette.primary),
                        ),
                      )
                    : IconBubble(icon: syncIcon(label.tone), tone: tone, size: 64),
                const SizedBox(height: 14),
                Semantics(
                  liveRegion: true,
                  child: Text(label.text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
                ),
                const SizedBox(height: 6),
                Text(
                  'Todo lo que registras se guarda primero en el teléfono y se envía solo cuando hay internet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.textSecondary, fontSize: 13.5, height: 1.45),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: state.isSyncing ? null : controller.sync,
                  icon: const Icon(Icons.sync_rounded),
                  label: const Text('Sincronizar ahora'),
                ),
              ],
            ),
          ),
          if (state.error != null) ...[
            const SizedBox(height: 12),
            Callout(tone: ChipTone.danger, text: state.error!),
          ],
          if (state.rejected.isNotEmpty) ...[
            const SizedBox(height: 16),
            _RejectedSection(rejected: state.rejected),
          ],
          const SectionTitle('Detalle'),
          SectionCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              children: [
                InfoRow(
                  icon: state.online ? Icons.wifi_rounded : Icons.wifi_off_rounded,
                  label: 'Conexión',
                  value: Text(state.online ? 'Con conexión' : 'Sin conexión'),
                ),
                InfoRow(icon: Icons.upload_rounded, label: 'Cambios por enviar', value: Text('${state.pending}')),
                InfoRow(
                  icon: Icons.history_rounded,
                  label: 'Última sincronización',
                  value: Text(state.lastSyncedAt == null ? 'En esta sesión, aún no' : 'Hoy ${formatTime(state.lastSyncedAt!)}'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Rejected changes first and in red: they need the user's decision.
class _RejectedSection extends ConsumerWidget {
  const _RejectedSection({required this.rejected});
  final List<SyncRejection> rejected;

  Future<void> _discard(BuildContext context, WidgetRef ref, SyncRejection r, RejectionDetails details) async {
    final ok = await confirmDialog(
      context,
      title: 'Descartar cambio',
      message: '${details.title}: se borrará del teléfono y se recuperará lo que tenga el servidor. '
          'No se puede deshacer.',
      confirmLabel: 'Descartar',
    );
    if (ok) await ref.read(syncControllerProvider.notifier).discard(r);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final theme = Theme.of(context);
    final data = ref.watch(portfolioDataProvider).value;
    final n = rejected.length;
    return SectionCard(
      borderColor: palette.danger.withValues(alpha: 0.5),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBubble(icon: Icons.error_outline_rounded, tone: ChipTone.danger, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  n == 1 ? '1 cambio rechazado por el servidor' : '$n cambios rechazados por el servidor',
                  style: theme.textTheme.titleMedium?.copyWith(color: palette.danger),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Siguen guardados en el teléfono y no se suman a los saldos. Se reintentan en cada sincronización. '
            'Si el dato estaba mal o repetido, descártalo para quedarte con la versión del servidor.',
            style: TextStyle(color: palette.textSecondary, fontSize: 13.5, height: 1.45),
          ),
          for (final r in rejected) ...[
            const SizedBox(height: 12),
            _RejectedItem(
              details: describeRejection(r, data),
              onDiscard: (details) => _discard(context, ref, r, details),
            ),
          ],
        ],
      ),
    );
  }
}

class _RejectedItem extends StatelessWidget {
  const _RejectedItem({required this.details, required this.onDiscard});
  final RejectionDetails details;
  final void Function(RejectionDetails details) onDiscard;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final loanId = details.loanId;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 4),
      decoration: BoxDecoration(color: palette.dangerBg, borderRadius: BorderRadius.circular(AppRadius.field)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(details.title, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: palette.text, fontFeatures: tabularFigures)),
          if (details.detail != null) ...[
            const SizedBox(height: 2),
            Text(details.detail!, style: TextStyle(color: palette.textSecondary, fontSize: 13)),
          ],
          const SizedBox(height: 6),
          Text('Motivo: ${details.reason}', style: TextStyle(color: palette.danger, fontSize: 13, fontWeight: FontWeight.w500)),
          if (details.hint != null) ...[
            const SizedBox(height: 4),
            Text(details.hint!, style: TextStyle(color: palette.textSecondary, fontSize: 13)),
          ],
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            children: [
              if (loanId != null)
                TextButton.icon(
                  onPressed: () => context.push('/prestamos/$loanId'),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text('Abrir préstamo'),
                ),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: palette.danger),
                onPressed: () => onDiscard(details),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Descartar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
