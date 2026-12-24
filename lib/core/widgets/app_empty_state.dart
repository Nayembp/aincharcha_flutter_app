import 'package:flutter/material.dart';
import '../api/api_client.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

class AppEmptyState extends StatelessWidget {
  final String defaultMessage;
  final VoidCallback? onRetry;
  final IconData? icon;

  const AppEmptyState({
    super.key,
    required this.defaultMessage,
    this.onRetry,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final isOffline = ApiClient.isOffline;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: (isOffline ? const Color(0xFFD97706) : Colors.grey).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isOffline ? Icons.cloud_off_rounded : (icon ?? Icons.inbox_rounded),
                size: 38,
                color: isOffline ? const Color(0xFFD97706) : Colors.grey,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              isOffline ? 'ইন্টারনেট সংযোগ নেই' : 'কোনো তথ্য নেই',
              style: AppTheme.bnStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
                color: isOffline ? const Color(0xFFD97706) : Colors.grey.shade700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              isOffline
                  ? 'অফলাইনে কোনো সংরক্ষিত ডেটা পাওয়া যায়নি। অনুগ্রহ করে ইন্টারনেট সংযোগ চালু করে রিলোড দিন।'
                  : defaultMessage,
              style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey.shade600, height: 1.35),
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: onRetry,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  side: BorderSide(
                    color: isOffline ? const Color(0xFFD97706) : AppColors.primary,
                  ),
                ),
                icon: Icon(
                  Icons.refresh_rounded,
                  size: 16,
                  color: isOffline ? const Color(0xFFD97706) : AppColors.primary,
                ),
                label: Text(
                  isOffline ? 'সংযোগ পরীক্ষা ও রিলোড' : 'পুনরায় চেষ্টা করুন',
                  style: AppTheme.bnStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isOffline ? const Color(0xFFD97706) : AppColors.primary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
