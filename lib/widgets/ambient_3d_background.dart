import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';

/// Ambient3DBackground
/// 
/// A gentle, high-performance ambient 3D depth background.
/// Specially crafted so students' eyes do not get fatigued during extended study sessions.
/// Can be seamlessly toggled on/off to revert to classic solid mode.
class Ambient3DBackground extends StatelessWidget {
  final Widget child;
  final bool isDark;
  final bool isGlass;

  const Ambient3DBackground({
    super.key,
    required this.child,
    required this.isDark,
    this.isGlass = true,
  });

  @override
  Widget build(BuildContext context) {
    if (!isGlass) {
      // Classic Solid Mode
      return Container(
        color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
        child: child,
      );
    }

    // 3D Ambient Depth Mode
    final Color primaryGlow = isDark ? AppColors.primary : AppColors.primaryLight;
    final Color secondaryGlow = isDark ? AppColors.secondary : const Color(0xFF6366F1);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF070A12) : const Color(0xFFF4F6FB),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Top-Left Primary 3D Ambient Sphere
          Positioned(
            top: -120,
            left: -100,
            child: IgnorePointer(
              child: Container(
                width: 380,
                height: 380,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: Alignment.center,
                    radius: 0.65,
                    colors: [
                      primaryGlow.withValues(alpha: isDark ? 0.08 : 0.06),
                      primaryGlow.withValues(alpha: isDark ? 0.02 : 0.015),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.45, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // 2. Bottom-Right Secondary 3D Ambient Sphere
          Positioned(
            bottom: -140,
            right: -100,
            child: IgnorePointer(
              child: Container(
                width: 420,
                height: 420,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: Alignment.center,
                    radius: 0.70,
                    colors: [
                      secondaryGlow.withValues(alpha: isDark ? 0.06 : 0.05),
                      secondaryGlow.withValues(alpha: isDark ? 0.015 : 0.01),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.50, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // 3. Subtle Center 3D Depth Vignette
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.0, -0.1),
                    radius: 1.15,
                    colors: [
                      Colors.transparent,
                      isDark
                          ? Colors.black.withValues(alpha: 0.18)
                          : const Color(0xFFE2E8F0).withValues(alpha: 0.20),
                    ],
                    stops: const [0.65, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // Content Layer
          child,
        ],
      ),
    );
  }
}
