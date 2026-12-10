import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Row for lists: leading (avatar / bubble), bold title, secondary detail and trailing content.
/// [card] draws it as its own rounded card (lists separated by space); otherwise it is a plain row
/// meant to sit inside a [Card] together with others.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.leading,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.card = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    this.titleColor,
    this.showChevron = false,
  });

  final Widget title;
  final Widget? leading;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool card;
  final EdgeInsetsGeometry padding;
  final Color? titleColor;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final content = InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: padding,
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DefaultTextStyle.merge(
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: titleColor ?? p.text, height: 1.3),
                      child: title,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      DefaultTextStyle.merge(
                        style: TextStyle(color: p.textSecondary, fontSize: 13, height: 1.35),
                        child: subtitle!,
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 12), trailing!],
              if (showChevron) ...[
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, color: p.textSecondary, size: 22),
              ],
            ],
          ),
        ),
      ),
    );
    return card ? Card(child: content) : content;
  }
}

/// Inset hairline between [ListRow]s inside one card.
class RowDivider extends StatelessWidget {
  const RowDivider({super.key, this.indent = 68});
  final double indent;

  @override
  Widget build(BuildContext context) => Divider(height: 1, indent: indent, endIndent: 16, color: context.palette.border);
}
