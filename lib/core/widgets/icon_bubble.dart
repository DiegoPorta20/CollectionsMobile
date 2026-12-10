import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Semantic tone shared by chips, bubbles and stat cards. Color always comes with text.
enum ChipTone { success, warning, danger, neutral, primary }

extension ChipToneColors on ChipTone {
  /// Foreground and soft background of the tone in the active palette.
  (Color fg, Color bg) colors(AppPalette p) => switch (this) {
        ChipTone.success => (p.success, p.successBg),
        ChipTone.warning => (p.warning, p.warningBg),
        ChipTone.danger => (p.danger, p.dangerBg),
        ChipTone.neutral => (p.textSecondary, p.surfaceElevated),
        ChipTone.primary => (p.primary, p.primaryContainer),
      };
}

/// Icon inside a round bubble with the tone's soft background.
class IconBubble extends StatelessWidget {
  const IconBubble({super.key, required this.icon, this.tone = ChipTone.primary, this.size = 40});

  final IconData icon;
  final ChipTone tone;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = tone.colors(context.palette);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Icon(icon, size: size * 0.5, color: fg),
    );
  }
}
