import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/offline_sync_service.dart';
import '../theme/app_theme.dart';
import 'report_sheet.dart';

/// Reusable bottom action row (Love / Mark-as-Read / Report) placed below
/// question or clause content so the title never gets squeezed.
class StudyActionRow extends StatelessWidget {
  final String moduleKey; // e.g. 'clause', 'broad', 'tika', 'comparison', 'mcq', 'previous'
  final String reportType; // e.g. 'clause', 'broad_question', 'tika', 'comparison', 'mcq', 'previous_question'
  final int itemId;
  final String itemTitle;
  final bool? customIsLoved;
  final VoidCallback? onToggleLove;

  const StudyActionRow({
    super.key,
    required this.moduleKey,
    required this.reportType,
    required this.itemId,
    required this.itemTitle,
    this.customIsLoved,
    this.onToggleLove,
  });

  @override
  Widget build(BuildContext context) {
    final sync = Provider.of<OfflineSyncService>(context);
    final isLoved = customIsLoved ?? sync.isLocalFavorite(moduleKey, itemId);
    final isRead = sync.isRead(moduleKey, itemId);

    return Row(
      children: [
        _ActionChip(
          icon: Icons.flag_outlined,
          label: 'রিপোর্ট',
          color: Colors.grey,
          isActive: false,
          onTap: () => ReportSheet.show(
            context,
            moduleType: reportType,
            itemId: itemId,
            itemTitle: itemTitle,
          ),
        ),
        const Spacer(),
        _ActionChip(
          icon: isRead ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded,
          label: isRead ? 'পড়া হয়েছে' : 'পড়া শেষ',
          color: isRead ? const Color(0xFF059669) : Colors.grey,
          isActive: isRead,
          onTap: () => sync.toggleRead(moduleKey, itemId),
        ),
        const SizedBox(width: 8),
        _ActionChip(
          icon: isLoved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          label: '',
          color: isLoved ? Colors.red : Colors.grey,
          isActive: isLoved,
          onTap: () {
            if (onToggleLove != null) {
              onToggleLove!();
            } else {
              sync.toggleLocalFavorite(moduleKey, itemId);
            }
          },
        ),
      ],
    );
  }
}

class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final bool isActive;
  final VoidCallback onTap;

  const _ActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isActive ? color.withValues(alpha: 0.12) : Colors.grey.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive ? color.withValues(alpha: 0.35) : Colors.grey.withValues(alpha: 0.2),
            width: 0.7,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            if (label.isNotEmpty) ...[
              const SizedBox(width: 4),
              Text(
                label,
                style: AppTheme.bnStyle(
                  fontSize: 11.5,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Reusable top filter button to show only Loved/Favorite items in any study module.
class FavoriteFilterButton extends StatelessWidget {
  final bool showFavoritesOnly;
  final VoidCallback onToggle;
  final int? favoriteCount;

  const FavoriteFilterButton({
    super.key,
    required this.showFavoritesOnly,
    required this.onToggle,
    this.favoriteCount,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
          decoration: BoxDecoration(
            gradient: showFavoritesOnly
                ? const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFDC2626)])
                : null,
            color: showFavoritesOnly
                ? null
                : (isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFF1F5F9)),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: showFavoritesOnly
                  ? const Color(0xFFDC2626)
                  : (isDark ? Colors.white.withValues(alpha: 0.18) : Colors.grey.shade300),
              width: 0.9,
            ),
            boxShadow: showFavoritesOnly
                ? [
                    BoxShadow(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.28),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                showFavoritesOnly ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: 14,
                color: showFavoritesOnly ? Colors.white : const Color(0xFFEF4444),
              ),
              const SizedBox(width: 5),
              Text(
                favoriteCount != null ? 'আমার পছন্দ ($favoriteCount)' : 'আমার পছন্দ',
                style: AppTheme.bnStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: showFavoritesOnly ? Colors.white : (isDark ? Colors.white : Colors.black87),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
