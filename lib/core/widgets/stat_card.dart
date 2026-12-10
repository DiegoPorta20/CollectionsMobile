import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/money.dart';
import 'icon_bubble.dart';
import 'money_text.dart';

/// KPI: icon bubble, small label, big figure and an optional context line ("3 préstamos").
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.amount,
    this.tone = ChipTone.primary,
    this.caption,
    this.amountColor,
    this.captionColor,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Cents amount;
  final ChipTone tone;
  final String? caption;
  final Color? amountColor;

  /// E.g. danger for "Vencido S/ 50.00".
  final Color? captionColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              IconBubble(icon: icon, tone: tone, size: 36),
              const SizedBox(height: 14),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.textSecondary, fontSize: 13, fontWeight: FontWeight.w500)),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: MoneyText(amount, style: figureStyle(size: 20, weight: FontWeight.w800, color: amountColor ?? p.text)),
              ),
              if (caption != null) ...[
                const SizedBox(height: 4),
                Text(
                  caption!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: captionColor ?? p.textSecondary,
                    fontSize: 12,
                    fontWeight: captionColor == null ? null : FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Two widgets side by side with equal height (KPI grid rows).
class EqualHeightRow extends StatelessWidget {
  const EqualHeightRow({super.key, required this.children, this.spacing = 12});

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(width: spacing),
            Expanded(child: children[i]),
          ],
        ],
      ),
    );
  }
}
