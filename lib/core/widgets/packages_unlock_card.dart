import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'app_dialog.dart';

/// Reusable premium unlock card shown after free-preview items in study modules.
class PackagesUnlockCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color accentColor;
  final bool isDark;
  final String buttonLabel;
  final VoidCallback? onTap;

  const PackagesUnlockCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.isDark,
    this.buttonLabel = 'প্যাকেজ দেখুন ও আনলক করুন',
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
              : [accentColor.withValues(alpha: 0.06), accentColor.withValues(alpha: 0.14)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withValues(alpha: 0.32)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.lock_rounded, size: 36, color: accentColor),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTheme.bnStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : accentColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppTheme.bnStyle(
              fontSize: 12.5,
              color: isDark ? Colors.white70 : Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: onTap ?? () => AppDialog.showPackagesModal(context),
            icon: const Icon(Icons.workspace_premium_rounded, size: 18),
            label: Text(
              buttonLabel,
              style: AppTheme.bnStyle(fontSize: 13.0, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: accentColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }
}
