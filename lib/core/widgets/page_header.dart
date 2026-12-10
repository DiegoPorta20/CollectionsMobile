import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Large page header of the tab screens: optional small line above, big title, trailing widget.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.overline, this.subtitle, this.trailing, this.bottom});

  final String title;

  /// Small text above the title (e.g. today's date).
  final String? overline;
  final String? subtitle;
  final Widget? trailing;

  /// Extra content under the title (e.g. the sync pill).
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 0, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (overline != null) ...[
                      Text(overline!, style: TextStyle(color: p.textSecondary, fontSize: 14, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 2),
                    ],
                    Semantics(
                      header: true,
                      child: Text(title, style: theme.textTheme.headlineMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: TextStyle(color: p.textSecondary, fontSize: 14)),
                    ],
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          if (bottom != null) ...[const SizedBox(height: 12), bottom!],
        ],
      ),
    );
  }
}
