import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/bn_formatter.dart';
import '../../../providers/shell_navigation_provider.dart';
import '../../../widgets/app_network_image.dart';
import '../../batches/teacher_batches_screen.dart';
import '../../batches/teachers_list_screen.dart';

/// Featured teachers horizontal showcase extracted from HomeScreen.
class HomeTeachersSection extends StatelessWidget {
  final List<dynamic> teachers;
  final bool isDark;
  final VoidCallback onRetry;

  const HomeTeachersSection({
    super.key,
    required this.teachers,
    required this.isDark,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD97706).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.workspace_premium_rounded, size: 18, color: Color(0xFFD97706)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'শীর্ষ শিক্ষক ও মেন্টরবৃন্দ',
                          style: AppTheme.bnStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          ),
                        ),
                        Text(
                          'আইন বিশেষজ্ঞদের তত্ত্বাবধানে পূর্ণাঙ্গ প্রস্তুতি',
                          style: AppTheme.bnStyle(
                            fontSize: 10.5,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () => nav.pushSubPage(const TeachersListScreen(), title: 'শিক্ষকবৃন্দ'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                backgroundColor: AppColors.primary.withValues(alpha: 0.08),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              label: Text(
                'সব দেখুন',
                style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
              ),
              icon: Icon(Icons.arrow_forward_ios_rounded, size: 10, color: AppColors.primary),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (teachers.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                width: 0.8,
              ),
            ),
            child: Center(
              child: Column(
                children: [
                  const Icon(Icons.school_outlined, size: 36, color: Colors.grey),
                  const SizedBox(height: 8),
                  Text('অনলাইনে শিক্ষকের তালিকা লোড হচ্ছে...', style: AppTheme.bnStyle(color: Colors.grey, fontSize: 12)),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: onRetry,
                    child: Text(
                      'পুনরায় লোড করুন',
                      style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.primary),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          SizedBox(
            height: 172,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: teachers.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (ctx, i) {
                final t = teachers[i];
                final name = (t['name'] ?? 'শিক্ষক').toString();
                final academyName = (t['institution_name'] ?? t['institution'] ?? t['academy_name'] ?? '').toString().trim();
                final designation = (t['designation'] ?? '').toString().trim();
                final avatarUrl = (t['avatar_url'] ?? '').toString();
                final batches = (t['batches'] as List?) ?? [];
                final isFeatured = (t['is_featured'] == true) || (t['is_featured'] == 1);
                final batchesCount = (t['batches_count'] as int?) ?? batches.length;
                final firstBatch = batches.isNotEmpty ? batches.first : null;

                return InkWell(
                  onTap: () {
                    nav.pushSubPage(
                      TeacherBatchesScreen(teacher: t),
                      title: '$name - এর ব্যাচসমূহ',
                    );
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    width: 325,
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isFeatured
                            ? const Color(0xFFF59E0B)
                            : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
                        width: isFeatured ? 1.4 : 0.8,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isFeatured
                              ? const Color(0xFFF59E0B).withValues(alpha: 0.12)
                              : Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 118,
                            height: double.infinity,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                AppNetworkImage(
                                  imageUrl: avatarUrl,
                                  fit: BoxFit.cover,
                                  fallbackInitials: name.isNotEmpty ? name[0] : 'শ',
                                  fallbackIcon: Icons.person,
                                ),
                                Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      stops: const [0.55, 1.0],
                                      colors: [
                                        Colors.transparent,
                                        Colors.black.withValues(alpha: 0.75),
                                      ],
                                    ),
                                  ),
                                ),
                                if (isFeatured)
                                  Positioned(
                                    top: 7,
                                    left: 7,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2.5),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFD97706),
                                        borderRadius: BorderRadius.circular(5),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: 0.3),
                                            blurRadius: 4,
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.star_rounded, size: 10, color: Colors.white),
                                          const SizedBox(width: 2.5),
                                          Text(
                                            'প্রিমিয়াম',
                                            style: AppTheme.bnStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  bottom: 6,
                                  left: 6,
                                  right: 6,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.65),
                                      borderRadius: BorderRadius.circular(5),
                                      border: Border.all(color: Colors.white24, width: 0.5),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.school_outlined, size: 10, color: Colors.white70),
                                        const SizedBox(width: 3),
                                        Flexible(
                                          child: Text(
                                            '${BnFormatter.toBn(batchesCount)} টি ব্যাচ',
                                            style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.white),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.account_balance_rounded, size: 11, color: AppColors.primary),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          academyName.isNotEmpty ? academyName : 'আইনচর্চা ল একাডেমি',
                                          style: AppTheme.bnStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.primary,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    name,
                                    style: AppTheme.bnStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5,
                                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    designation.isNotEmpty ? designation : 'আইন শিক্ষক',
                                    style: AppTheme.bnStyle(
                                      fontSize: 10.5,
                                      color: isDark ? Colors.white60 : Colors.black54,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (firstBatch != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                                      decoration: BoxDecoration(
                                        color: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                                          width: 0.6,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              firstBatch['title']?.toString() ?? 'চলমান ব্যাচ',
                                              style: AppTheme.bnStyle(fontSize: 10, fontWeight: FontWeight.w600),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '৳${BnFormatter.toBn(BnFormatter.parseDouble(firstBatch['monthly_fee']))}',
                                            style: AppTheme.bnStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: const Color(0xFF059669),
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  else
                                    Text(
                                      'শীঘ্রই নতুন ব্যাচ শুরু হচ্ছে',
                                      style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey),
                                    ),
                                  SizedBox(
                                    height: 28,
                                    width: double.infinity,
                                    child: ElevatedButton(
                                      onPressed: () {
                                        nav.pushSubPage(
                                          TeacherBatchesScreen(teacher: t),
                                          title: '$name - এর ব্যাচসমূহ',
                                        );
                                      },
                                      style: ElevatedButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                        backgroundColor: isFeatured ? const Color(0xFFD97706) : AppColors.primary,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            'ব্যাচসমূহ দেখুন',
                                            style: AppTheme.bnStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          const Icon(Icons.arrow_forward_rounded, size: 12, color: Colors.white),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
