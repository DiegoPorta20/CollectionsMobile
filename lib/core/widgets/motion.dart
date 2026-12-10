import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Light staggered entrance (fade + 8 px rise) for list items. [index] delays the start by 40 ms per
/// item (capped). Shows the child as-is when the system asks for reduced motion.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  static const _step = 40;
  static const _maxSteps = 6;

  late final AnimationController _controller;
  late final Animation<double> _t;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final delay = widget.index.clamp(0, _maxSteps) * _step;
    final total = AppMotion.slow.inMilliseconds + delay;
    _controller = AnimationController(vsync: this, duration: Duration(milliseconds: total));
    _t = CurvedAnimation(parent: _controller, curve: Interval(delay / total, 1, curve: AppMotion.curve));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.reduceMotion) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(offset: Offset(0, 8 * (1 - _t.value)), child: child),
      ),
    );
  }
}

/// Shimmering placeholder block for loading states.
class Skeleton extends StatelessWidget {
  const Skeleton({super.key, this.width, this.height = 16, this.radius = 8});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: context.palette.surfaceElevated, borderRadius: BorderRadius.circular(radius)),
    );
  }
}

/// Applies a moving highlight to the [Skeleton]s below it (static when reduced motion is on).
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});
  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final highlight = dark ? const Color(0x22FFFFFF) : const Color(0x99FFFFFF);
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final x = -1.5 + 3 * _controller.value;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(x - 0.6, -0.2),
            end: Alignment(x + 0.6, 0.2),
            colors: [Colors.transparent, highlight, Colors.transparent],
          ).createShader(bounds),
          child: child,
        );
      },
    );
  }
}

/// Loading placeholder shaped like a list of rows.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.rows = 5, this.header = true});

  final int rows;
  final bool header;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Cargando',
      child: Shimmer(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpace.page),
          children: [
            if (header) ...[
              const Skeleton(height: 150, radius: AppRadius.card),
              const SizedBox(height: 16),
            ],
            for (var i = 0; i < rows; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    const Skeleton(width: 44, height: 44, radius: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FractionallySizedBox(widthFactor: 0.6, child: const Skeleton(height: 14)),
                          const SizedBox(height: 8),
                          FractionallySizedBox(widthFactor: 0.4, child: const Skeleton(height: 12)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Skeleton(width: 72, height: 18),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
