import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../providers/shell_navigation_provider.dart';
import '../../providers/theme_provider.dart';

class LiveExamMeritListScreen extends StatefulWidget {
  final int? examId;
  const LiveExamMeritListScreen({super.key, this.examId});

  @override
  State<LiveExamMeritListScreen> createState() => _LiveExamMeritListScreenState();
}

class _LiveExamMeritListScreenState extends State<LiveExamMeritListScreen> {
  bool _isLoading = true;
  String _examTitle = 'লাইভ পরীক্ষা মেধা তালিকা';
  List<dynamic> _leaderboard = [];

  @override
  void initState() {
    super.initState();
    _fetchLeaderboard();
  }

  Future<void> _fetchLeaderboard() async {
    setState(() => _isLoading = true);
    try {
      final query = widget.examId != null ? '?exam_id=${widget.examId}' : '';
      final res = await ApiClient.dio.get('/exams/live/leaderboard$query');
      if (res.data['success'] == true && mounted) {
        setState(() {
          _examTitle = res.data['exam_title'] ?? 'লাইভ পরীক্ষা মেধা তালিকা';
          _leaderboard = res.data['leaderboard'] as List? ?? [];
          _isLoading = false;
        });
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);

    final content = Stack(
      children: [
        RefreshIndicator(
          onRefresh: _fetchLeaderboard,
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
              : _leaderboard.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.emoji_events_outlined, size: 54, color: Colors.grey),
                            const SizedBox(height: 12),
                            Text(
                              'এখনো মেধা তালিকা প্রস্তুত হয়নি',
                              style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'শিক্ষার্থীরা পরীক্ষায় অংশ নিয়ে খাতা জমা দিলে মেধা তালিকা এখানে দৃশ্যমান হবে।',
                              textAlign: TextAlign.center,
                              style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: _fetchLeaderboard,
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: Text('রিফ্রেশ করুন', style: AppTheme.bnStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 1. Header Trophy Card
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFB45309), Color(0xFFD97706), Color(0xFFF59E0B)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.amber.shade900.withValues(alpha: 0.25),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.military_tech_rounded, color: Colors.white, size: 28),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        _examTitle,
                                        style: AppTheme.bnStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    'মোট অংশগ্রহণকারী: ${BnFormatter.toBn(_leaderboard.length)} জন শিক্ষার্থী',
                                    style: AppTheme.bnStyle(
                                      fontSize: 11.5,
                                      color: Colors.white.withValues(alpha: 0.95),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 16),

                          // 2. Top 3 Podium
                          if (_leaderboard.isNotEmpty) ...[
                            _buildPodium(isDark),
                            const SizedBox(height: 18),
                          ],

                          // 3. Complete Merit List Header
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'পূর্ণাঙ্গ মেধা তালিকা',
                                style: AppTheme.bnStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                ),
                              ),
                              Text(
                                'র‍্যাংক অনুযায়ী সাজানো',
                                style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // 4. Merit List Tiles
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _leaderboard.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 6),
                            itemBuilder: (ctx, idx) {
                              final item = _leaderboard[idx];
                              final rank = item['rank'] ?? (idx + 1);
                              final name = item['name'] ?? item['student_name'] ?? 'শিক্ষার্থী';
                              final phone = item['phone'] ?? item['masked_phone'] ?? '';
                              final score = BnFormatter.parseDouble(item['score']);
                              final isTop3 = rank <= 3;

                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: isDark ? AppColors.darkSurface : Colors.white,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isTop3
                                        ? const Color(0xFFD97706).withValues(alpha: 0.4)
                                        : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
                                    width: isTop3 ? 1.2 : 0.7,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    // Rank Badge
                                    Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: isTop3
                                            ? const Color(0xFFD97706).withValues(alpha: 0.15)
                                            : (isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9)),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Center(
                                        child: Text(
                                          rank == 1
                                              ? '🥇'
                                              : (rank == 2 ? '🥈' : (rank == 3 ? '🥉' : BnFormatter.toBn(rank))),
                                          style: AppTheme.bnStyle(
                                            fontSize: isTop3 ? 14 : 12,
                                            fontWeight: FontWeight.bold,
                                            color: isTop3 ? const Color(0xFFD97706) : Colors.grey,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),

                                    // Student Name & Masked Phone
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            name.toString(),
                                            style: AppTheme.bnStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (phone.toString().isNotEmpty)
                                            Text(
                                              phone.toString(),
                                              style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey),
                                            ),
                                        ],
                                      ),
                                    ),

                                    // Score Badge
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF059669).withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'নম্বর: ${BnFormatter.toBn(score)}',
                                        style: AppTheme.bnStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: const Color(0xFF059669),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
        ),
      ],
    );

    if (!nav.hasSubPage) {
      return Scaffold(
        appBar: AppBar(
          title: Text(_examTitle, style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          elevation: 0,
        ),
        body: content,
      );
    }

    return content;
  }

  Widget _buildPodium(bool isDark) {
    if (_leaderboard.isEmpty) return const SizedBox.shrink();

    final first = _leaderboard.isNotEmpty ? _leaderboard[0] : null;
    final second = _leaderboard.length > 1 ? _leaderboard[1] : null;
    final third = _leaderboard.length > 2 ? _leaderboard[2] : null;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFD97706).withValues(alpha: 0.2),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // 2nd Place (Silver)
          if (second != null)
            _buildPodiumPillar(
              medal: '🥈',
              title: '২য় স্থান',
              name: (second['name'] ?? second['student_name'] ?? '').toString(),
              score: BnFormatter.parseDouble(second['score']),
              height: 70,
              color: const Color(0xFF94A3B8),
              isDark: isDark,
            )
          else
            const SizedBox(width: 80),

          // 1st Place (Gold)
          if (first != null)
            _buildPodiumPillar(
              medal: '🥇',
              title: '১ম স্থান',
              name: (first['name'] ?? first['student_name'] ?? '').toString(),
              score: BnFormatter.parseDouble(first['score']),
              height: 95,
              color: const Color(0xFFD97706),
              isDark: isDark,
            ),

          // 3rd Place (Bronze)
          if (third != null)
            _buildPodiumPillar(
              medal: '🥉',
              title: '৩য় স্থান',
              name: (third['name'] ?? third['student_name'] ?? '').toString(),
              score: BnFormatter.parseDouble(third['score']),
              height: 55,
              color: const Color(0xFFB45309),
              isDark: isDark,
            )
          else
            const SizedBox(width: 80),
        ],
      ),
    );
  }

  Widget _buildPodiumPillar({
    required String medal,
    required String title,
    required String name,
    required double score,
    required double height,
    required Color color,
    required bool isDark,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(medal, style: const TextStyle(fontSize: 22)),
        const SizedBox(height: 2),
        SizedBox(
          width: 85,
          child: Text(
            name,
            style: AppTheme.bnStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Text(
          '${BnFormatter.toBn(score)} নম্বর',
          style: AppTheme.bnStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          width: 75,
          height: height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color.withValues(alpha: 0.3), color.withValues(alpha: 0.15)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
            border: Border.all(color: color.withValues(alpha: 0.4), width: 1),
          ),
          child: Center(
            child: Text(
              title,
              style: AppTheme.bnStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ),
      ],
    );
  }
}