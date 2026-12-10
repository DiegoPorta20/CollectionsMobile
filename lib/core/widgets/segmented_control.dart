import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// One option of a [SegmentedControl].
class Segment<T> {
  const Segment(this.value, this.label);
  final T value;
  final String label;
}

/// Pill segmented control with a sliding thumb (periods, Hoy / Semana, frequency, theme).
class SegmentedControl<T> extends StatelessWidget {
  const SegmentedControl({super.key, required this.segments, required this.selected, required this.onChanged});

  final List<Segment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final index = segments.indexWhere((s) => s.value == selected).clamp(0, segments.length - 1);
    final duration = context.reduceMotion ? Duration.zero : AppMotion.normal;
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadius.chip),
        border: Border.all(color: dark ? p.border : Colors.transparent),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: duration,
            curve: AppMotion.curve,
            alignment: Alignment(segments.length == 1 ? 0 : -1 + 2 * index / (segments.length - 1), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / segments.length,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: dark ? p.border : p.surface,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                  boxShadow: dark ? null : const [BoxShadow(color: Color(0x140F172A), blurRadius: 6, offset: Offset(0, 2))],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final s in segments)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: s.value == selected,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.chip),
                      onTap: () => onChanged(s.value),
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: duration,
                          style: TextStyle(
                            fontFamily: AppFonts.body,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: s.value == selected ? p.text : p.textSecondary,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            // Scales long labels down (four frequencies on a 360 dp screen) instead of cutting them.
                            child: FittedBox(fit: BoxFit.scaleDown, child: Text(s.label, maxLines: 1)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
