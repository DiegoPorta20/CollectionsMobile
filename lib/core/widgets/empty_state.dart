import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'icon_bubble.dart';

/// Empty list: big icon in a bubble, short title, text explaining what to do and an optional action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.title,
    this.actionLabel,
    this.onAction,
    this.tone = ChipTone.primary,
  });

  final IconData icon;
  final String? title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final ChipTone tone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconBubble(icon: icon, tone: tone, size: 72),
            const SizedBox(height: 16),
            if (title != null) ...[
              Text(title!, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 18)),
              const SizedBox(height: 6),
            ],
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: p.textSecondary, fontSize: 14, height: 1.45)),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
