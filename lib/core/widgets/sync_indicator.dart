import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../sync/sync_controller.dart';
import '../theme/app_theme.dart';
import 'icon_bubble.dart';

ChipTone syncChipTone(SyncTone tone) => switch (tone) {
      SyncTone.ok => ChipTone.success,
      SyncTone.working => ChipTone.primary,
      SyncTone.warning => ChipTone.warning,
      SyncTone.error => ChipTone.danger,
    };

IconData syncIcon(SyncTone tone) => switch (tone) {
      SyncTone.ok => Icons.cloud_done_rounded,
      SyncTone.working => Icons.sync_rounded,
      SyncTone.warning => Icons.cloud_off_rounded,
      SyncTone.error => Icons.error_outline_rounded,
    };

/// Sync status pill for page headers. Tapping opens the sync detail.
class SyncIndicator extends ConsumerWidget {
  const SyncIndicator({super.key, this.interactive = true});

  /// False on the sync screen itself (the pill is only informative there).
  final bool interactive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(syncControllerProvider);
    final label = syncLabel(state);
    final (fg, bg) = syncChipTone(label.tone).colors(context.palette);
    final pill = AnimatedContainer(
      duration: context.reduceMotion ? Duration.zero : AppMotion.normal,
      curve: AppMotion.curve,
      constraints: const BoxConstraints(maxWidth: 260),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.chip)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          state.isSyncing
              ? SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
              : Icon(syncIcon(label.tone), size: 16, color: fg),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: AppFonts.body, color: fg, fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (!interactive) return pill;
    return Semantics(
      button: true,
      label: 'Estado de sincronización: ${label.text}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.chip),
        onTap: () => context.push('/mas/sincronizacion'),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Align(alignment: Alignment.centerLeft, widthFactor: 1, child: pill),
        ),
      ),
    );
  }
}
