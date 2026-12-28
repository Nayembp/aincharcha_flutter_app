import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../providers/theme_provider.dart';
import '../../providers/shell_navigation_provider.dart';
import '../study/broad_questions_screen.dart';
import '../study/comparisons_screen.dart';
import '../study/practice_mcqs_screen.dart';
import '../study/suchi_screen.dart';
import '../study/tikas_screen.dart';
import '../exams/exams_hub_screen.dart';

class MyProgressScreen extends StatefulWidget {
  const MyProgressScreen({super.key});

  @override
  State<MyProgressScreen> createState() => _MyProgressScreenState();
}

class _MyProgressScreenState extends State<MyProgressScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _report;

  @override
  void initState() {
    super.initState();
    _fetchProgressReport();
  }

  Future<void> _fetchProgressReport() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final res = await ApiClient.dio.get(ApiEndpoints.progressReport);
      if (res.data['success'] == true) {
        setState(() {
          _report = res.data['report'];
        });
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final hasSubPage = Provider.of<ShellNavigationProvider>(context).hasSubPage;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: hasSubPage
          ? null
          : AppBar(
        title: Text(
          'আমার অগ্রগতি ও মূল্যায়ন রিপোর্ট',
          style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: _fetchProgressReport,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _buildReportContent(isDark),
    );
  }

  Widget _buildReportContent(bool isDark) {
    final rep = _report ?? {};
    final readiness = (rep['readiness_score'] ?? 0) as num;
    final readinessStatus = rep['readiness_status'] ?? 'চলতি প্রস্তুতি';
    final recommendation = rep['recommendation'] ?? '';
    final totalExams = rep['total_exams'] ?? 0;
    final passedExams = rep['passed_exams'] ?? 0;
    final passRate = (rep['pass_rate'] ?? 0) as num;
    final accuracy = (rep['accuracy_rate'] ?? 0) as num;
    final avgScore = (rep['average_score'] ?? 0) as num;
    final highScore = (rep['highest_score'] ?? 0) as num;
    final totalQ = rep['total_questions'] ?? 0;
    final correct = rep['total_correct'] ?? 0;
    final incorrect = rep['total_incorrect'] ?? 0;
    final savedClauses = rep['saved_clauses'] ?? 0;
    final savedMcqs = rep['saved_mcqs'] ?? 0;
    final recentTrend = (rep['recent_trend'] as List? ?? []);

    Color scoreColor = const Color(0xFFD97706);
    if (readiness >= 75) {
      scoreColor = const Color(0xFF059669);
    } else if (readiness < 40) {
      scoreColor = const Color(0xFFDC2626);
    }

    final sync = Provider.of<OfflineSyncService>(context);
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 80),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 0. Local Daily & Weekly Study Tracker + Clickable Module Progress
          Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('দৈনিক ও সাপ্তাহিক পড়াশোনার অগ্রগতি (অফলাইন ট্র্যাকার)', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
                        child: Column(
                          children: [
                            Text(BnFormatter.toBnNumber(sync.todayReadCount), style: AppTheme.bnStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.primary)),
                            Text('আজ পড়া হয়েছে', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: const Color(0xFF059669).withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
                        child: Column(
                          children: [
                            Text('${BnFormatter.toBnNumber(sync.avgDailyMinutes.round())} মি.', style: AppTheme.bnStyle(fontSize: 18, fontWeight: FontWeight.bold, color: const Color(0xFF059669))),
                            Text('দৈনিক গড় সময়', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(color: const Color(0xFFD97706).withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
                        child: Column(
                          children: [
                            Text('${BnFormatter.toBnNumber(sync.weeklyTotalMinutes)} মি.', style: AppTheme.bnStyle(fontSize: 18, fontWeight: FontWeight.bold, color: const Color(0xFFD97706))),
                            Text('সাপ্তাহিক সময়', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text('বিষয়ভিত্তিক অগ্রগতি (পড়া শুরু করতে ট্যাপ করুন)', style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.grey)),
                const SizedBox(height: 6),
                for (final mod in [
                  {'title': 'আইনের ধারা (সূচী)', 'read': sync.readClauseIds.length, 'total': sync.clauses.length, 'fav': sync.lovedClauseIds.length, 'color': const Color(0xFF2563EB), 'page': const SuchiScreen()},
                  {'title': 'MCQ অনুশীলন', 'read': sync.readMcqIds.length, 'total': sync.practiceMcqs.length, 'fav': sync.lovedMcqIds.length, 'color': const Color(0xFF059669), 'page': const PracticeMcqsScreen()},
                  {'title': 'রচনামূলক প্রশ্ন', 'read': sync.readBroadIds.length, 'total': sync.broadQuestions.length, 'fav': sync.lovedBroadIds.length, 'color': const Color(0xFF0D9488), 'page': const BroadQuestionsScreen()},
                  {'title': 'টিকা সমূহ', 'read': sync.readTikaIds.length, 'total': sync.tikas.length, 'fav': sync.lovedTikaIds.length, 'color': const Color(0xFFD97706), 'page': const TikasScreen()},
                  {'title': 'পার্থক্য সমূহ', 'read': sync.readCompIds.length, 'total': sync.comparisons.length, 'fav': sync.lovedCompIds.length, 'color': const Color(0xFF7C3AED), 'page': const ComparisonsScreen()},
                ])
                  InkWell(
                    onTap: () => nav.pushSubPage(mod['page'] as Widget, title: mod['title'] as String),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(child: Text(mod['title'] as String, style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                          Text(
                            'পড়া: ${BnFormatter.toBnNumber(mod['read'])}/${BnFormatter.toBnNumber(mod['total'])} • প্রিয়: ${BnFormatter.toBnNumber(mod['fav'])}',
                            style: AppTheme.bnStyle(fontSize: 12, color: mod['color'] as Color, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Colors.grey),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // 1. Executive Readiness Gauge Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                    : [Colors.white, const Color(0xFFF8FAFC)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: scoreColor.withValues(alpha: 0.35),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: scoreColor.withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Text(
                  'আপনার সার্বিক প্রস্তুতি সূচক (Readiness Index)',
                  style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    ClipOval(
                      child: CustomPaint(
                        size: const Size(102, 102),
                        painter: _WaterCirclePainter(
                          progress: (readiness / 100.0).clamp(0.0, 1.0),
                          color: scoreColor,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 110,
                      height: 110,
                      child: CircularProgressIndicator(
                        value: (readiness / 100.0).clamp(0.0, 1.0),
                        strokeWidth: 8,
                        backgroundColor: isDark ? const Color(0xFF334155) : Colors.grey.shade200,
                        color: scoreColor,
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${BnFormatter.toBn(readiness)}%',
                          style: AppTheme.bnStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: scoreColor,
                          ),
                        ),
                        Text(
                          'প্রস্তুতি স্কোর',
                          style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    color: scoreColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: scoreColor.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    readinessStatus,
                    style: AppTheme.bnStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: scoreColor,
                    ),
                  ),
                ),
                if (recommendation.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.tips_and_updates_rounded, size: 18, color: Color(0xFFD97706)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            recommendation,
                            style: AppTheme.bnStyle(fontSize: 11.5, height: 1.35),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Metrics Grid
          Row(
            children: [
              _buildMetricCard('অংশগ্রহণকৃত পরীক্ষা', BnFormatter.toBn(totalExams), Icons.assignment_turned_in_rounded, const Color(0xFF0284C7), isDark),
              const SizedBox(width: 8),
              _buildMetricCard('উত্তীর্ণ পরীক্ষা', BnFormatter.toBn(passedExams), Icons.verified_rounded, const Color(0xFF059669), isDark),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildMetricCard('উত্তীর্ণের হার (Pass)', '${BnFormatter.toBn(passRate)}%', Icons.pie_chart_rounded, const Color(0xFF2563EB), isDark),
              const SizedBox(width: 8),
              _buildMetricCard('গড় স্কোর (Average)', BnFormatter.toBn(avgScore), Icons.analytics_rounded, const Color(0xFF0D9488), isDark),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildMetricCard('নির্ভুলতা (Accuracy)', '${BnFormatter.toBn(accuracy)}%', Icons.gps_fixed_rounded, const Color(0xFF7C3AED), isDark),
              const SizedBox(width: 8),
              _buildMetricCard('সর্বোচ্চ স্কোর', BnFormatter.toBn(highScore), Icons.emoji_events_rounded, const Color(0xFFD97706), isDark),
            ],
          ),
          const SizedBox(height: 14),

          // 3. Question Performance Breakdown
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                width: 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'প্রশ্নোত্তরের সার্বিক অনুপাত',
                  style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatPill('মোট উত্তর দেওয়া', BnFormatter.toBn(totalQ), Colors.grey),
                    _buildStatPill('সঠিক উত্তর', BnFormatter.toBn(correct), const Color(0xFF059669)),
                    _buildStatPill('ভুল উত্তর', BnFormatter.toBn(incorrect), const Color(0xFFDC2626)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 4. Study Resource Engagement
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                width: 0.8,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.favorite_rounded, color: Colors.red, size: 18),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('বুকমার্ক ধারা', style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey)),
                          Text('${BnFormatter.toBn(savedClauses)} টি', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(height: 30, width: 1, color: Colors.grey.withValues(alpha: 0.2)),
                Expanded(
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7).withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.bookmark_added_rounded, color: Color(0xFF0284C7), size: 18),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('বুকমার্ক MCQ', style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey)),
                          Text('${BnFormatter.toBn(savedMcqs)} টি', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // 5. Recent Exams Performance Trend
          if (recentTrend.isNotEmpty) ...[
            Text(
              'সাম্প্রতিক পরীক্ষার ফলাফল ট্রেন্ড',
              style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                  width: 0.8,
                ),
              ),
              child: Column(
                children: recentTrend.map((t) {
                  final score = (t['score'] ?? 0) as num;
                  final total = (t['total'] ?? 0) as num;
                  final date = t['date'] ?? '';
                  final pct = total > 0 ? (score / total).clamp(0.0, 1.0) : 0.0;
                  final isPass = score >= 30;

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 55,
                          child: Text(date, style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey)),
                        ),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: pct.toDouble(),
                              minHeight: 8,
                              backgroundColor: isDark ? const Color(0xFF334155) : Colors.grey.shade200,
                              color: isPass ? const Color(0xFF059669) : const Color(0xFFDC2626),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 45,
                          child: Text(
                            BnFormatter.toBn(score),
                            style: AppTheme.bnStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isPass ? const Color(0xFF059669) : const Color(0xFFDC2626),
                            ),
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Quick Action CTA Button
          ElevatedButton.icon(
            onPressed: () {
              final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
              nav.pushSubPage(
                const ExamsHubScreen(initialTab: 1),
                title: 'মডেল টেস্ট',
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.play_circle_fill_rounded, size: 20, color: Colors.white),
            label: Text(
              'নতুন মডেল টেস্ট শুরু করুন',
              style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard(String label, String value, IconData icon, Color color, bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
            width: 0.8,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: AppTheme.bnStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
                  ),
                  Text(
                    label,
                    style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatPill(String title, String count, Color color) {
    return Column(
      children: [
        Text(
          count,
          style: AppTheme.bnStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
        ),
        const SizedBox(height: 2),
        Text(
          title,
          style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey),
        ),
      ],
    );
  }
}

class _WaterCirclePainter extends CustomPainter {
  final double progress;
  final Color color;

  const _WaterCirclePainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final fillHeight = size.height * progress;
    final topY = size.height - fillHeight;

    final wavePath = Path()..moveTo(0, size.height)..lineTo(0, topY);
    for (double x = 0; x <= size.width; x += 2) {
      final y = topY + math.sin((x / size.width) * math.pi * 2) * 3.5;
      wavePath.lineTo(x, y);
    }
    wavePath..lineTo(size.width, size.height)..close();

    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0.38)],
      ).createShader(Rect.fromLTWH(0, topY, size.width, fillHeight));

    canvas.drawPath(wavePath, paint);
  }

  @override
  bool shouldRepaint(covariant _WaterCirclePainter old) =>
      old.progress != progress || old.color != color;
}
