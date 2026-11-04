import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class DoubleBezelCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? innerColor;
  final VoidCallback? onTap;

  const DoubleBezelCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.innerColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: AppColors.cardOuterBezel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      padding: const EdgeInsets.all(3.5), // Outer bezel thickness
      child: Container(
        decoration: BoxDecoration(
          color: innerColor ?? AppColors.cardSurface,
          borderRadius: BorderRadius.circular(16.5), // Concentric inner curve
          boxShadow: AppColors.ambientShadow,
        ),
        padding: padding ?? const EdgeInsets.all(16),
        child: child,
      ),
    );

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: content,
      );
    }
    return content;
  }
}
