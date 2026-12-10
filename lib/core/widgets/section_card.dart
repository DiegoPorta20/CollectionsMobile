import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Section heading above a group of cards ("Cartera", "Pagos (2)").
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing, this.count});

  final String text;
  final Widget? trailing;

  /// Optional small counter pill next to the title.
  final int? count;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 12),
      child: Row(
        children: [
          Flexible(child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 17))),
          if (count != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: p.surfaceElevated, borderRadius: BorderRadius.circular(AppRadius.chip)),
              child: Text('$count', style: TextStyle(color: p.textSecondary, fontSize: 12, fontWeight: FontWeight.w600, fontFeatures: tabularFigures)),
            ),
          ],
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// White card grouping related content, with an optional header row.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.child,
    this.title,
    this.trailing,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.borderColor,
  });

  final Widget child;
  final String? title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Card(
      color: color,
      shape: borderColor == null
          ? null
          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card), side: BorderSide(color: borderColor!)),
      child: Padding(
        padding: padding,
        child: title == null
            ? child
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(title!, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: p.text))),
                      ?trailing,
                    ],
                  ),
                  const SizedBox(height: 12),
                  child,
                ],
              ),
      ),
    );
  }
}

/// A label / value line used in detail cards.
class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.value, this.icon});

  final String label;
  final Widget value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, size: 18, color: p.textSecondary), const SizedBox(width: 10)],
          Expanded(child: Text(label, style: TextStyle(color: p.textSecondary, fontSize: 14))),
          const SizedBox(width: 12),
          DefaultTextStyle.merge(
            style: TextStyle(fontWeight: FontWeight.w600, color: p.text, fontSize: 14, fontFeatures: tabularFigures),
            child: value,
          ),
        ],
      ),
    );
  }
}
