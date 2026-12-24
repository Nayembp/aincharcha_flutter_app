import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/utils/url_helper.dart';
import '../../providers/batch_provider.dart';
import '../../providers/shell_navigation_provider.dart';
import '../../providers/theme_provider.dart';
import 'browse_batches_screen.dart';
import 'batch_workspace_screen.dart';

class MyBatchesScreen extends StatefulWidget {
  const MyBatchesScreen({super.key});

  @override
  State<MyBatchesScreen> createState() => _MyBatchesScreenState();
}

class _MyBatchesScreenState extends State<MyBatchesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<BatchProvider>(context, listen: false).fetchMyBatches();
    });
  }

  void _launchZoom(String url) {
    UrlHelper.openLiveClassLink(context, url);
  }

  @override
  Widget build(BuildContext context) {
    final batchProvider = Provider.of<BatchProvider>(context);
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
    final batches = batchProvider.myBatches;

    return RefreshIndicator(
      onRefresh: () => batchProvider.fetchMyBatches(),
      child: (batchProvider.isLoading && batches.isEmpty)
          ? const Center(child: CircularProgressIndicator())
          : batches.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.school_outlined, size: 56, color: Colors.grey.shade400),
                        const SizedBox(height: 14),
                        Text(
                          'আপনি এখনো কোনো ব্যাচে ভর্তি হননি',
                          style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'আপনার পছন্দের শিক্ষকের ব্যাচে ভর্তি হয়ে লাইভ ক্লাস, মডেল টেস্ট ও হ্যান্ড নোটস পান।',
                          textAlign: TextAlign.center,
                          style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
                        ),
                        const SizedBox(height: 18),
                        ElevatedButton.icon(
                          onPressed: () {
                            nav.pushSubPage(const BrowseBatchesScreen(), title: 'নতুন ব্যাচসমূহ ব্রাউজ করুন');
                          },
                          icon: const Icon(Icons.search, size: 18),
                          label: Text(
                            'নতুন ব্যাচসমূহ ব্রাউজ করুন',
                            style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  itemCount: batches.length + 1,
                  itemBuilder: (ctx, idx) {
                    if (idx == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12, top: 2),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.school, size: 18, color: AppColors.primary),
                                const SizedBox(width: 6),
                                Text(
                                  'আমার ব্যাচসমূহ (${BnFormatter.toBn(batches.length)})',
                                  style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            TextButton.icon(
                              onPressed: () {
                                nav.pushSubPage(const BrowseBatchesScreen(), title: 'নতুন ব্যাচসমূহ ব্রাউজ করুন');
                              },
                              icon: const Icon(Icons.add, size: 16),
                              label: Text('নতুন ব্যাচ', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                      );
                    }

                    final b = batches[idx - 1];
                    final teacherName = b.teacherName;
                    final teacherInst = b.academyName;
                    final isPending = b.enrollmentStatus == 'pending_approval';

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: AppColors.glassCardDecoration(
                        isDark: isDark,
                        radius: 12,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Row 1: Academy Name Badge & Status Badge
                            Row(
                              children: [
                                if (teacherInst.isNotEmpty) ...[
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        teacherInst,
                                        style: AppTheme.bnStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.primary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: (isPending ? AppColors.warning : AppColors.success).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    isPending ? 'অপেক্ষমাণ' : 'ভর্তি সক্রিয়',
                                    style: AppTheme.bnStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                      color: isPending ? AppColors.warning : AppColors.success,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '৳ ${BnFormatter.toBn(b.monthlyFee.toInt())}/মাস',
                                  style: AppTheme.bnStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.white70 : Colors.black87,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),

                            // Row 2: Batch Title
                            Text(
                              b.title,
                              style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),

                            // Row 3: Teacher Name & Quick Access Button
                            Row(
                              children: [
                                const Icon(Icons.person_rounded, size: 14, color: Colors.grey),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    'শিক্ষক: $teacherName',
                                    style: AppTheme.bnStyle(
                                      fontSize: 11,
                                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (b.hasLiveZoom && b.liveZoom?['join_url'] != null) ...[
                                  InkWell(
                                    onTap: () => _launchZoom(b.liveZoom!['join_url']),
                                    borderRadius: BorderRadius.circular(6),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      margin: const EdgeInsets.only(right: 6),
                                      decoration: BoxDecoration(
                                        color: Colors.red.shade600,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.videocam_rounded, size: 12, color: Colors.white),
                                          const SizedBox(width: 3),
                                          Text('লাইভ', style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.white)),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                                InkWell(
                                  onTap: () {
                                    nav.pushSubPage(
                                      BatchWorkspaceScreen(
                                        batchId: b.id,
                                        batchTitle: b.title,
                                      ),
                                      title: b.title,
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.door_front_door_rounded, size: 12, color: Colors.white),
                                        const SizedBox(width: 4),
                                        Text(
                                          'ব্যাচে প্রবেশ',
                                          style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
