import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/bn_formatter.dart';

/// Thin, transparent glassmorphic progress bar for study category cards.
class CategoryProgressBar extends StatelessWidget {
  final int readCount;
  final int totalCount;
  final Color accentColor;
  final bool isDark;

  const CategoryProgressBar({
    super.key,
    required this.readCount,
    required this.totalCount,
    required this.accentColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final safeTotal = totalCount > 0 ? totalCount : 1;
    final ratio = (readCount / safeTotal).clamp(0.0, 1.0);
    final pct = (ratio * 100).round();

    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Container(
              height: 4.5,
              decoration: BoxDecoration(
                color: (isDark ? Colors.white : accentColor).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(4),
              ),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: ratio,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [accentColor.withValues(alpha: 0.75), accentColor],
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${BnFormatter.toBnNumber(readCount)}/${BnFormatter.toBnNumber(totalCount)} পড়া হয়েছে',
                style: AppTheme.bnStyle(fontSize: 9.5, color: isDark ? Colors.white60 : Colors.grey.shade600),
              ),
              Text(
                '${BnFormatter.toBnNumber(pct)}%',
                style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: accentColor),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
