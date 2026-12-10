import 'package:flutter/material.dart';

import '../../features/loans/domain/loan.dart';
import '../theme/app_theme.dart';
import 'icon_bubble.dart';

export 'icon_bubble.dart' show ChipTone, ChipToneColors;

/// Colored pill that always carries text (color is never the only signal).
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, required this.tone, this.icon, this.dot = false});

  factory StatusChip.installment(InstallmentStatus status, {Key? key}) => StatusChip(
        key: key,
        label: status.label,
        dot: true,
        tone: switch (status) {
          InstallmentStatus.paid => ChipTone.success,
          InstallmentStatus.partial => ChipTone.warning,
          InstallmentStatus.pending => ChipTone.neutral,
          InstallmentStatus.overdue => ChipTone.danger,
        },
      );

  factory StatusChip.loan(LoanStatus status, {Key? key}) => StatusChip(
        key: key,
        label: status.label,
        dot: true,
        tone: switch (status) {
          LoanStatus.paid => ChipTone.success,
          LoanStatus.active => ChipTone.primary,
          LoanStatus.overdue => ChipTone.danger,
        },
      );

  final String label;
  final ChipTone tone;
  final IconData? icon;

  /// Small leading dot in the tone color.
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = tone.colors(context.palette);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.chip)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 4)],
          if (icon == null && dot) ...[
            Container(width: 6, height: 6, decoration: BoxDecoration(color: fg, shape: BoxShape.circle)),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppFonts.body,
                color: fg,
                fontSize: 12,
                height: 1.25,
                fontWeight: FontWeight.w600,
                fontFeatures: tabularFigures,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
