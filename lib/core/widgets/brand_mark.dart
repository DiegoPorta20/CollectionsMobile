import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// App logo: rounded square with the brand gradient and a wallet icon.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 64, this.icon = Icons.account_balance_wallet_rounded});

  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.3),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: context.palette.heroGradient,
            stops: const [0, 0.6, 1],
          ),
          boxShadow: const [BoxShadow(color: Color(0x330F766E), blurRadius: 20, offset: Offset(0, 8))],
        ),
        child: Icon(icon, color: Colors.white, size: size * 0.48),
      ),
    );
  }
}
