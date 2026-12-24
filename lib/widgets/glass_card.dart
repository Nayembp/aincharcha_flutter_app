import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_colors.dart';
import '../providers/theme_provider.dart';

/// GlassCard
/// 
/// Premium frosted glass card with translucent surface, fine micro-border,
/// and soft ambient depth shadow. Seamlessly falls back to classic solid
/// card if glassmorphism is disabled in theme settings.
class GlassCard extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Color? fillColor;
  final bool showGlow;
  final double? width;
  final double? height;

  const GlassCard({
    super.key,
    required this.child,
    this.radius = 14,
    this.padding,
    this.margin,
    this.onTap,
    this.borderColor,
    this.fillColor,
    this.showGlow = false,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.isDarkMode;
    final isGlass = themeProvider.isGlassmorphic;

    final decoration = AppColors.glassCardDecoration(
      isDark: isDark,
      isGlass: isGlass,
      radius: radius,
      borderColor: borderColor,
      fillColor: fillColor,
      showGlow: showGlow,
    );

    Widget content = Container(
      width: width,
      height: height,
      padding: padding ?? const EdgeInsets.all(14),
      decoration: decoration,
      child: child,
    );

    if (isGlass) {
      content = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: content,
        ),
      );
    }

    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(radius),
          splashColor: AppColors.primary.withValues(alpha: 0.12),
          highlightColor: AppColors.primary.withValues(alpha: 0.05),
          child: content,
        ),
      );
    }

    if (margin != null) {
      return Padding(
        padding: margin!,
        child: content,
      );
    }

    return content;
  }
}
