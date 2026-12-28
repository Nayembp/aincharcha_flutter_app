import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/shell_navigation_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../chat/community_chat_screen.dart';
import '../../exams/exams_hub_screen.dart';
import '../../exams/live_exam_merit_list_screen.dart';
import '../../pages/dynamic_page_screen.dart';
import '../../progress/my_progress_screen.dart';
import '../../study/audio_lectures_screen.dart';
import '../../study/broad_questions_screen.dart';
import '../../study/comparisons_screen.dart';
import '../../study/practice_mcqs_screen.dart';
import '../../study/previous_year_questions_screen.dart';
import '../../study/suchi_screen.dart';
import '../../study/tikas_screen.dart';
import '../../study/video_lectures_screen.dart';

/// Home study modules grid + dynamic CMS pages.
/// Reads ThemeProvider.isGlassmorphic once for all cards instead of per-card lookups.
class HomeStudyModulesGrid extends StatelessWidget {
  final bool isDark;
  final bool hasActivePlan;
  final List<dynamic> dynamicPages;
  final VoidCallback onPackagesTap;

  const HomeStudyModulesGrid({
    super.key,
    required this.isDark,
    required this.hasActivePlan,
    required this.dynamicPages,
    required this.onPackagesTap,
  });

  @override
  Widget build(BuildContext context) {
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
    final isGlass = context.select<ThemeProvider, bool>((t) => t.isGlassmorphic);

    final extraCards = <Widget>[
      _SquareModuleCard(
        title: 'কমিউনিটি চ্যাট',
        icon: Icons.forum_rounded,
        color: const Color(0xFF0EA5E9),
        isDark: isDark,
        isGlass: isGlass,
        onTap: () => nav.pushSubPage(const CommunityChatScreen(), title: 'কমিউনিটি চ্যাট'),
      ),
      _SquareModuleCard(
        title: 'মেরিট লিস্ট',
        icon: Icons.military_tech_rounded,
        color: const Color(0xFFD97706),
        isDark: isDark,
        isGlass: isGlass,
        onTap: () => nav.pushSubPage(const LiveExamMeritListScreen(), title: 'লাইভ পরীক্ষার মেধা তালিকা'),
      ),
    ];

    const dynamicColors = [
      Color(0xFFD97706),
      Color(0xFF059669),
      Color(0xFF2563EB),
      Color(0xFF7C3AED),
      Color(0xFFE11D48),
      Color(0xFF0891B2),
    ];

    for (int i = 0; i < dynamicPages.length; i++) {
      final page = dynamicPages[i];
      final title = (page['title'] ?? '').toString();
      final slug = (page['slug'] ?? '').toString().toLowerCase();
      if (title.isEmpty || slug.isEmpty) continue;

      IconData pageIcon = Icons.article_rounded;
      if (slug.contains('shortcut') || title.contains('শর্টকাট')) {
        pageIcon = Icons.bolt_rounded;
      } else if (slug.contains('payment') || title.contains('পেমেন্ট')) {
        pageIcon = Icons.account_balance_wallet_rounded;
      } else if (slug.contains('privacy') || title.contains('প্রাইভেসি')) {
        pageIcon = Icons.security_rounded;
      } else if (slug.contains('term') || title.contains('শর্ত')) {
        pageIcon = Icons.gavel_rounded;
      } else if (slug.contains('help') || title.contains('সহায়তা')) {
        pageIcon = Icons.help_outline_rounded;
      }

      extraCards.add(
        _SquareModuleCard(
          title: title,
          icon: pageIcon,
          color: dynamicColors[i % dynamicColors.length],
          isDark: isDark,
          isGlass: isGlass,
          onTap: () => nav.pushSubPage(DynamicPageScreen(slug: slug, title: title), title: title),
        ),
      );
    }

    final extraRows = <Widget>[];
    for (int i = 0; i < extraCards.length; i += 4) {
      final rowChildren = <Widget>[];
      for (int j = 0; j < 4; j++) {
        if (j > 0) rowChildren.add(const SizedBox(width: 8));
        final itemIndex = i + j;
        rowChildren.add(
          Expanded(
            child: itemIndex < extraCards.length ? extraCards[itemIndex] : const SizedBox.shrink(),
          ),
        );
      }
      if (extraRows.isNotEmpty) extraRows.add(const SizedBox(height: 8));
      extraRows.add(Row(children: rowChildren));
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _SquareModuleCard(
                title: 'আইনের ধারা',
                icon: Icons.gavel_rounded,
                color: const Color(0xFF2563EB),
                isDark: isDark,
                isGlass: isGlass,
                onTap: () => nav.pushSubPage(const SuchiScreen(), title: 'আইনের ধারা ও সূচি'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SquareModuleCard(
                title: 'MCQ অনুশীলন',
                icon: Icons.check_circle_outline_rounded,
                color: const Color(0xFF059669),
                isDark: isDark,
                isGlass: isGlass,
                onTap: () => nav.pushSubPage(const PracticeMcqsScreen(), title: 'MCQ সেলফ প্র্যাকটিস'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SquareModuleCard(
                title: 'রচনামূলক',
                icon: Icons.menu_book_rounded,
                color: const Color(0xFF0D9488),
                isDark: isDark,
                isGlass: isGlass,
                onTap: () => nav.pushSubPage(const BroadQuestionsScreen(), title: 'রচনামূলক প্রশ্নাবলি'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SquareModuleCard(
                title: 'টিকা সমূহ',
                icon: Icons.bookmark_rounded,
                color: const Color(0xFFD97706),
                isDark: isDark,
                isGlass: isGlass,
                onTap: () => nav.pushSubPage(const TikasScreen(), title: 'টিকা সমূহ'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _SquareModuleCard(
                title: 'পার্থক্য সমূহ',
                icon: Icons.compare_arrows_rounded,
                color: const Color(0xFF7C3AED),
                isDark: isDark,
                isGlass: isGlass,
                onTap: () => nav.pushSubPage(const ComparisonsScreen(), title: 'পার্থক্য সমূহ'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SquareModuleCard(
                title: 'মডেল টেস্ট',
                icon: Icons.assignment_rounded,
                color: const Color(0xFFDC2626),
                isDark: isDark,
                isGlass: isGlass,
                onTap: () => nav.switchTab(1),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SquareModuleCard(
                title: 'বিগত প্রশ্ন',
                icon: Icons.history_edu_rounded,
                color: const Color(0xFF4F46E5),
                isDark: isDark,
                isGlass: isGlass,
                onTap: () => nav.pushSubPage(const PreviousYearQuestionsScreen(), title: 'বিগত সালের প্রশ্ন'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SquareModuleCard(
                title: 'অডিও লেকচার',
                icon: Icons.headphones_rounded,
                color: const Color(0xFFEA580C),
                isDark: isDark,
                isGlass: isGlass,
                onTap: () => nav.pushSubPage(const AudioLecturesScreen(), title: 'অডিও লেকচার হাব'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _SquareModuleCard(
                title: 'ভিডিও লেকচার',
                icon: Icons.play_circle_fill_rounded,
                color: const Color(0xFFDC2626),
                isDark: isDark,
                isGlass: isGlass,
                onTap: () => nav.pushSubPage(const VideoLecturesScreen(), title: 'ভিডিও লেকচার হাব'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SquareModuleCard(
                title: hasActivePlan ? 'আমার প্যাকেজ' : 'প্যাকেজ সমূহ',
                icon: Icons.workspace_premium_rounded,
                color: Colors.amber.shade800,
                isDark: isDark,
                isGlass: isGlass,
                onTap: onPackagesTap,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SquareModuleCard(
                title: 'লাইভ রুটিন',
                icon: Icons.calendar_month_rounded,
                color: const Color(0xFF0284C7),
                isDark: isDark,
                isGlass: isGlass,
                onTap: () => nav.pushSubPage(const ExamsHubScreen(initialTab: 2), title: 'পরীক্ষার রুটিন'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _SquareModuleCard(
                title: 'আমার অগ্রগতি',
                icon: Icons.trending_up_rounded,
                color: const Color(0xFF059669),
                isDark: isDark,
                isGlass: isGlass,
                onTap: () => nav.pushSubPage(const MyProgressScreen(), title: 'আমার অগ্রগতি'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Column(mainAxisSize: MainAxisSize.min, children: extraRows),
      ],
    );
  }
}

class _SquareModuleCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final bool isDark;
  final bool isGlass;
  final VoidCallback onTap;

  const _SquareModuleCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.isDark,
    required this.isGlass,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: AppColors.glassCardDecoration(
          isDark: isDark,
          isGlass: isGlass,
          radius: 10,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 5),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTheme.bnStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
