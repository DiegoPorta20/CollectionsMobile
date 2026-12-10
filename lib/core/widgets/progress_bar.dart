import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Thick (8 px) rounded progress bar for paid / total. Animates to [value].
class AppProgressBar extends StatelessWidget {
  const AppProgressBar({super.key, required this.value, this.color, this.height = 8, this.semanticsLabel});

  final double value;
  final Color? color;
  final double height;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    return Semantics(
      label: semanticsLabel,
      value: '${(v * 100).round()} %',
      child: ExcludeSemantics(
        child: Container(
          height: height,
          decoration: BoxDecoration(color: p.surfaceElevated, borderRadius: BorderRadius.circular(AppRadius.chip)),
          alignment: Alignment.centerLeft,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: v),
            duration: context.reduceMotion ? Duration.zero : AppMotion.slow,
            curve: AppMotion.curve,
            builder: (context, t, _) => FractionallySizedBox(
              widthFactor: t,
              child: Container(
                decoration: BoxDecoration(color: color ?? p.primary, borderRadius: BorderRadius.circular(AppRadius.chip)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
