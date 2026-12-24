import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

class ThumbBackButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final VoidCallback? onBack;
  final bool? isDark;
  final String label;

  const ThumbBackButton({
    super.key,
    this.onPressed,
    this.onBack,
    this.isDark,
    this.label = 'পিছনে',
  });

  @override
  Widget build(BuildContext context) {
    final dark = isDark ?? (Theme.of(context).brightness == Brightness.dark);
    final callback = onBack ?? onPressed ?? () => Navigator.of(context).maybePop();
    final textColor = dark ? Colors.white : AppColors.primary;
    final iconColor = dark ? Colors.white : AppColors.primary;

    return Positioned(
      bottom: 20,
      right: 16,
      child: Material(
        color: Colors.transparent,
        elevation: 4,
        borderRadius: BorderRadius.circular(30),
        child: InkWell(
          onTap: callback,
          borderRadius: BorderRadius.circular(30),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: dark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: dark ? Colors.white.withValues(alpha: 0.25) : AppColors.primary.withValues(alpha: 0.3),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.arrow_back_rounded, size: 16, color: iconColor),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: AppTheme.bnStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}