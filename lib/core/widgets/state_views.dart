import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'empty_state.dart';
import 'icon_bubble.dart';
import 'motion.dart';

export 'empty_state.dart';
export 'section_card.dart' show InfoRow, SectionCard, SectionTitle;

/// Loading placeholder: shimmering skeleton rows.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.header = true});
  final bool header;

  @override
  Widget build(BuildContext context) => SkeletonList(header: header);
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.error_outline_rounded,
      tone: ChipTone.danger,
      message: message,
      actionLabel: onRetry == null ? null : 'Reintentar',
      onAction: onRetry,
    );
  }
}

/// Soft colored note with an icon (warnings, info). Always carries text.
class Callout extends StatelessWidget {
  const Callout({super.key, required this.text, this.tone = ChipTone.warning, this.icon});

  final String text;
  final ChipTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = tone.colors(context.palette);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.field)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon ??
                switch (tone) {
                  ChipTone.danger => Icons.error_outline_rounded,
                  ChipTone.success => Icons.check_circle_outline_rounded,
                  ChipTone.warning => Icons.warning_amber_rounded,
                  _ => Icons.info_outline_rounded,
                },
            size: 20,
            color: fg,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: 13.5, height: 1.4))),
        ],
      ),
    );
  }
}

/// Asks before a destructive action and explains the consequence. Returns true if confirmed.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Eliminar',
  bool destructive = true,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: context.palette.danger, foregroundColor: Theme.of(context).colorScheme.onError)
              : null,
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showMessage(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? context.palette.danger : null,
    ));
}
