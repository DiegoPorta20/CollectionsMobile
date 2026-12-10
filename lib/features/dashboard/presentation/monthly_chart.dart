import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../domain/dashboard.dart';

/// 12-month bars: Cobrado vs Ganancia, with Prestado as a secondary (muted) bar.
/// Rounded bars, no axis lines, faint dashed horizontal grid, legend in pills, dark tooltip.
class MonthlyChart extends StatelessWidget {
  const MonthlyChart({super.key, required this.months});

  final List<MonthlyBucket> months;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final collected = p.primary;
    // Green with ≥ 3:1 contrast against the card in both themes.
    final interest = dark ? p.success : const Color(0xFF16A34A);
    final lent = p.chartMuted;
    final maxCents = months.fold<int>(0, (m, b) => [m, b.collected, b.interestEarned, b.lent].reduce((a, c) => a > c ? a : c));
    final maxY = _niceMax(maxCents / 100);
    final axisStyle = TextStyle(fontSize: 11, color: p.textSecondary, fontFeatures: tabularFigures);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Legend(color: collected, label: 'Cobrado'),
                  _Legend(color: interest, label: 'Ganancia'),
                  _Legend(color: lent, label: 'Prestado'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: Semantics(
                label: 'Gráfico de los últimos 12 meses: cobrado, ganancia y prestado',
                child: BarChart(
                  duration: context.reduceMotion ? Duration.zero : AppMotion.slow,
                  curve: AppMotion.curve,
                  BarChartData(
                    maxY: maxY,
                    alignment: BarChartAlignment.spaceAround,
                    gridData: FlGridData(
                      drawVerticalLine: false,
                      horizontalInterval: maxY / 4,
                      getDrawingHorizontalLine: (_) => FlLine(
                        color: dark ? const Color(0xFF2A3546) : const Color(0xFFE3E8EF),
                        strokeWidth: 1,
                        dashArray: const [3, 4],
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 36,
                          interval: maxY / 4,
                          getTitlesWidget: (value, meta) => Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Text(_compact(value), style: axisStyle, textAlign: TextAlign.right),
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          getTitlesWidget: (value, meta) {
                            final i = value.toInt();
                            if (i < 0 || i >= months.length) return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(formatMonthShort(months[i].month), style: axisStyle),
                            );
                          },
                        ),
                      ),
                    ),
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (_) => dark ? const Color(0xFF2A3546) : const Color(0xFF111827),
                        tooltipBorderRadius: BorderRadius.circular(10),
                        tooltipPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        fitInsideHorizontally: true,
                        fitInsideVertically: true,
                        getTooltipItem: (group, groupIndex, rod, rodIndex) {
                          final m = months[group.x];
                          final label = ['Cobrado', 'Ganancia', 'Prestado'][rodIndex];
                          final cents = [m.collected, m.interestEarned, m.lent][rodIndex];
                          return BarTooltipItem(
                            '${formatMonthLong(m.month)}\n',
                            const TextStyle(color: Color(0xFFB6C2D1), fontSize: 11),
                            children: [
                              TextSpan(
                                text: '$label: ${formatMoney(cents)}',
                                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600, fontFeatures: tabularFigures),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    barGroups: [
                      for (var i = 0; i < months.length; i++)
                        BarChartGroupData(
                          x: i,
                          barsSpace: 2,
                          barRods: [
                            _rod(months[i].collected, collected),
                            _rod(months[i].interestEarned, interest),
                            _rod(months[i].lent, lent),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static BarChartRodData _rod(int cents, Color color) => BarChartRodData(
        toY: cents / 100,
        color: color,
        width: 5,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(3), bottom: Radius.circular(1)),
      );

  /// Rounds the axis maximum up to a readable value (4 equal steps).
  static double _niceMax(double max) {
    if (max <= 0) return 100;
    final raw = max * 1.1 / 4;
    final magnitude = _pow10((raw).floor().toString().length - 1);
    final step = [1, 1.5, 2, 2.5, 3, 4, 5, 6, 8, 10].map((m) => m * magnitude).firstWhere((s) => s >= raw, orElse: () => 10 * magnitude);
    return step * 4;
  }

  static double _pow10(int exp) {
    var v = 1.0;
    for (var i = 0; i < exp; i++) {
      v *= 10;
    }
    return v;
  }

  static String _compact(double value) {
    if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
    if (value >= 1000) {
      final k = value / 1000;
      return '${k == k.roundToDouble() ? k.toStringAsFixed(0) : k.toStringAsFixed(1)}k';
    }
    return value.toStringAsFixed(0);
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: p.surfaceElevated, borderRadius: BorderRadius.circular(AppRadius.chip)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: p.text)),
        ],
      ),
    );
  }
}
