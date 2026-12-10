import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/money.dart';

/// An amount in the app currency with tabular digits.
class MoneyText extends StatelessWidget {
  const MoneyText(this.cents, {super.key, this.style, this.color, this.textAlign});

  final Cents cents;
  final TextStyle? style;
  final Color? color;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final base = style ?? DefaultTextStyle.of(context).style;
    return Text(
      formatMoney(cents),
      textAlign: textAlign,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: base.copyWith(fontFeatures: tabularFigures, color: color ?? base.color),
    );
  }
}
