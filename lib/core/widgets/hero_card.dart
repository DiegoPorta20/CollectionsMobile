import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Brand gradient card with white text (e.g. "Por cobrar hoy", loan preview).
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child, this.padding = const EdgeInsets.all(20)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: p.heroGradient,
          stops: const [0, 0.6, 1],
        ),
        boxShadow: Theme.of(context).brightness == Brightness.light
            ? const [BoxShadow(color: Color(0x290F766E), blurRadius: 24, offset: Offset(0, 10))]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Stack(
          children: [
            // Soft decorative circles; purely visual.
            Positioned(right: -48, top: -56, child: _Glow(size: 180, opacity: 0.10)),
            Positioned(right: 40, bottom: -70, child: _Glow(size: 140, opacity: 0.06)),
            DefaultTextStyle.merge(
              style: TextStyle(color: p.onHero),
              child: IconTheme.merge(data: IconThemeData(color: p.onHero), child: Padding(padding: padding, child: child)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.opacity});
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: opacity)),
      ),
    );
  }
}

/// Translucent dark pill used for small text on the hero gradient (keeps AA contrast on the light end).
class HeroPill extends StatelessWidget {
  const HeroPill({super.key, required this.child, this.icon});

  final Widget child;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: const Color(0x2E000000), borderRadius: BorderRadius.circular(AppRadius.chip)),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600, fontFeatures: tabularFigures),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 14, color: Colors.white), const SizedBox(width: 6)],
            Flexible(child: child),
          ],
        ),
      ),
    );
  }
}
