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

    // 3D Ambient Depth Mode (Eye-Relaxing Soft Glassmorphic)
    final Color primaryGlow = isDark ? AppColors.primary : AppColors.primaryLight;
    final Color secondaryGlow = isDark ? const Color(0xFF0D9488) : const Color(0xFF6366F1);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF070B14), Color(0xFF0B1120), Color(0xFF080E1A)]
              : const [Color(0xFFF3F7FA), Color(0xFFEEF5F3), Color(0xFFF5F3FA)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Top-Left Primary 3D Ambient Sphere
          Positioned(
            top: -110,
            left: -90,
            child: IgnorePointer(
              child: Container(
                width: 390,
                height: 390,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: Alignment.center,
                    radius: 0.65,
                    colors: [
                      primaryGlow.withValues(alpha: isDark ? 0.13 : 0.11),
                      primaryGlow.withValues(alpha: isDark ? 0.04 : 0.03),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.48, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // 2. Bottom-Right Secondary 3D Ambient Sphere
          Positioned(
            bottom: -130,
            right: -90,
            child: IgnorePointer(
              child: Container(
                width: 430,
                height: 430,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: Alignment.center,
                    radius: 0.70,
                    colors: [
                      secondaryGlow.withValues(alpha: isDark ? 0.11 : 0.09),
                      secondaryGlow.withValues(alpha: isDark ? 0.03 : 0.02),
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
