import 'package:flutter/material.dart';

import '../../app/theme.dart';

class BentoCard extends StatelessWidget {
  const BentoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: MantheonumColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor ?? MantheonumColors.border),
      ),
      child: child,
    );
  }
}
