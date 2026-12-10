import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/icon_bubble.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/segmented_control.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/app_settings.dart';
import 'app_lock_controller.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;

  Future<void> _toggleLock(bool value) async {
    setState(() => _busy = true);
    final error = await ref.read(appLockProvider.notifier).setEnabled(value);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) showMessage(context, error, error: true);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.page, 4, AppSpace.page, 32),
        children: [
          const SectionTitle('Seguridad'),
          SectionCard(
            padding: EdgeInsets.zero,
            child: MergeSemantics(
              child: ListRow(
                leading: const IconBubble(icon: Icons.fingerprint_rounded),
                title: const Text('Bloqueo con huella o PIN'),
                subtitle: const Text('Pide desbloquear al abrir la app y al volver después de unos minutos'),
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                trailing: Switch(value: settings.appLockEnabled, onChanged: _busy ? null : _toggleLock),
                onTap: _busy ? null : () => _toggleLock(!settings.appLockEnabled),
              ),
            ),
          ),
          const SectionTitle('Apariencia'),
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const IconBubble(icon: Icons.palette_rounded, tone: ChipTone.neutral),
                    const SizedBox(width: 12),
                    Text('Tema', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: context.palette.text)),
                  ],
                ),
                const SizedBox(height: 14),
                SegmentedControl<AppThemeMode>(
                  segments: [for (final mode in AppThemeMode.values) Segment(mode, mode.label)],
                  selected: settings.themeMode,
                  onChanged: (mode) => ref.read(settingsProvider.notifier).update(settings.copyWith(themeMode: mode)),
                ),
              ],
            ),
          ),
          const SectionTitle('Avanzado'),
          SectionCard(
            padding: EdgeInsets.zero,
            child: ListRow(
              leading: const IconBubble(icon: Icons.dns_rounded, tone: ChipTone.neutral),
              title: const Text('Dirección del servidor'),
              subtitle: Text(settings.serverUrl, maxLines: 1, overflow: TextOverflow.ellipsis),
              showChevron: true,
              onTap: () => context.push('/servidor'),
            ),
          ),
        ],
      ),
    );
  }
}
