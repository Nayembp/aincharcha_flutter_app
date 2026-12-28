import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/widgets/app_dialog.dart';
import '../../providers/auth_provider.dart';
import '../../providers/exam_provider.dart';
import '../../providers/theme_provider.dart';
import 'answer_sheet_screen.dart';
import 'mcq_exam_screen.dart';

class ExamsHubScreen extends StatefulWidget {
  final int initialTab;
  const ExamsHubScreen({super.key, this.initialTab = 0});

  @override
  State<ExamsHubScreen> createState() => _ExamsHubScreenState();
}

class _ExamsHubScreenState extends State<ExamsHubScreen> {
  int _selectedTab = 0; // 0: Model Test, 1: Live Exam
  int _modelTestSubTab = 0; // 0: New Model Test, 1: My Model Test Results
  int _liveSubTab = 0; // 0: Live & Upcoming, 1: Live Routine (Upcoming), 2: Past Live Exams
  int? _selectedTopicId;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab > 1 ? 1 : widget.initialTab;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final examProv = Provider.of<ExamProvider>(context, listen: false);
      examProv.fetchGlobalLiveExams();
      examProv.fetchExamRoutine();
      examProv.fetchModelTestResults();
      examProv.fetchExamArchives();
    });
  }

  @override
  Widget build(BuildContext context) {
    final examProvider = Provider.of<ExamProvider>(context);
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final hasLiveExam = examProvider.centralLiveExams.isNotEmpty;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      body: Stack(
        children: [
          Column(
            children: [
              // Full-Width Pulsating Live Exam Banner at Top (if active)
              if (hasLiveExam)
                _buildTopLiveBlinkingBanner(examProvider.centralLiveExams.first, isDark),

              // 2-Button Executive Navigation Bar: মডেল টেস্ট ও লাইভ পরীক্ষা
              Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  border: Border(
                    bottom: BorderSide(
                      color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                      width: 0.8,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    _buildHubNavButton(0, 'মডেল টেস্ট', Icons.fact_check_rounded, const Color(0xFF0284C7), isDark),
                    const SizedBox(width: 8),
                    _buildHubNavButton(1, 'লাইভ পরীক্ষা', Icons.sensors_rounded, const Color(0xFFDC2626), isDark, hasBadge: hasLiveExam),
                  ],
                ),
              ),

              // Dynamic Tab View Body (0ms instant render on Model Test & cached tabs)
              Expanded(
                child: (examProvider.isLoading &&
                        _selectedTab != 0 &&
                        examProvider.centralLiveExams.isEmpty &&
                        examProvider.centralRoutine.isEmpty &&
                        examProvider.centralArchives.isEmpty)
                    ? const Center(child: CircularProgressIndicator())
                    : _buildTabContent(examProvider, isDark),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHubNavButton(int index, String title, IconData icon, Color color, bool isDark, {bool hasBadge = false}) {
    final isSelected = _selectedTab == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedTab = index),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(
                    colors: [color, color.withValues(alpha: 0.85)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isSelected ? null : (isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9)),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? color : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
              width: isSelected ? 1.2 : 0.8,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.3),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(icon, size: 18, color: isSelected ? Colors.white : color),
                  if (hasBadge)
                    Positioned(
                      top: -2,
                      right: -3,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                title,
                textAlign: TextAlign.center,
                style: AppTheme.bnStyle(
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                  color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabContent(ExamProvider provider, bool isDark) {
    switch (_selectedTab) {
      case 0:
        return _buildModelTestTab(provider, isDark);
      case 1:
      default:
        return _buildLiveExamsTab(provider, isDark);
    }
  }

  // Full-width blinking Live Exam Card
  Widget _buildTopLiveBlinkingBanner(dynamic liveExam, bool isDark) {
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 8, 10, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFDC2626), Color(0xFF991B1B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.red.withValues(alpha: 0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.sensors_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'LIVE NOW',
                        style: AppTheme.bnStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.red.shade700),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        liveExam.name ?? 'লাইভ কেন্দ্রীয় পরীক্ষা',
                        style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'পূর্ণমান: ${BnFormatter.toBn(liveExam.totalMarks)} | সময়: ${BnFormatter.toBn(liveExam.timeMinutes)} মিনিট',
                  style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.white.withValues(alpha: 0.9)),
                ),
              ],
            ),
          ),
          if (liveExam.hasSubmitted == true)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.check_circle_rounded, color: Color(0xFF059669), size: 14),
                  const SizedBox(width: 4),
                  Text(
                    'অংশগ্রহণ সম্পন্ন',
                    style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                  ),
                ],
              ),
            )
          else
            ElevatedButton(
              onPressed: () => _startExam(context, liveExam),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.red.shade700,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              child: Text(
                'অংশ নিন',
                style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }

  // TAB 1: Live Exam (Sub-tabs: লাইভ পরীক্ষা | লাইভ রুটিন | পূর্বের পরীক্ষা)
  Widget _buildLiveExamsTab(ExamProvider provider, bool isDark) {
    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              _buildSubPill(
                label: 'লাইভ পরীক্ষা',
                isSelected: _liveSubTab == 0,
                activeColor: const Color(0xFFDC2626),
                isDark: isDark,
                onTap: () => setState(() => _liveSubTab = 0),
              ),
              _buildSubPill(
                label: 'লাইভ রুটিন',
                isSelected: _liveSubTab == 1,
                activeColor: const Color(0xFF7C3AED),
                isDark: isDark,
                onTap: () => setState(() => _liveSubTab = 1),
              ),
              _buildSubPill(
                label: 'পূর্বের পরীক্ষা',
                isSelected: _liveSubTab == 2,
                activeColor: const Color(0xFF059669),
                isDark: isDark,
                onTap: () => setState(() => _liveSubTab = 2),
              ),
            ],
          ),
        ),
        Expanded(
          child: _liveSubTab == 0
              ? _buildLiveAndUpcomingList(provider, isDark)
              : (_liveSubTab == 1
                  ? _buildRoutineTab(provider, isDark)
                  : _buildPastLiveExamsView(provider, isDark)),
        ),
      ],
    );
  }

  Widget _buildSubPill({
    required String label,
    required bool isSelected,
    required Color activeColor,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected ? (isDark ? AppColors.darkSurface : Colors.white) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: isSelected
                ? [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 4)]
                : null,
          ),
          child: Center(
            child: Text(
              label,
              style: AppTheme.bnStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? activeColor : (isDark ? Colors.white60 : Colors.black54),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLiveAndUpcomingList(ExamProvider provider, bool isDark) {
    final live = provider.centralLiveExams;
    final upcoming = provider.centralUpcomingExams;

    if (live.isEmpty && upcoming.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.assignment_turned_in_outlined, size: 48, color: Colors.grey),
              const SizedBox(height: 10),
              Text(
                'বর্তমানে কোনো লাইভ পরীক্ষা চলমান নেই',
                style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'পরবর্তী পরীক্ষার সময়সূচী দেখতে "লাইভ রুটিন" অথবা পূর্বের প্রশ্ন দেখতে "পূর্বের পরীক্ষা" দেখুন।',
                style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => setState(() => _liveSubTab = 1),
                    icon: const Icon(Icons.calendar_month_rounded, size: 16),
                    label: const Text('লাইভ রুটিন'),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF7C3AED), foregroundColor: Colors.white),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _liveSubTab = 2),
                    icon: const Icon(Icons.history_edu_rounded, size: 16),
                    label: const Text('পূর্বের পরীক্ষা'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF059669),
                      side: const BorderSide(color: Color(0xFF059669)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
      children: [
        if (live.isNotEmpty) ...[
          Text('চলমান লাইভ পরীক্ষা', style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.red)),
          const SizedBox(height: 6),
          ...live.map((e) => _buildExamCard(e, isDark, isLive: true)),
          const SizedBox(height: 12),
        ],
        if (upcoming.isNotEmpty) ...[
          Text('আসন্ন কেন্দ্রীয় পরীক্ষা সমূহ', style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 6),
          ...upcoming.map((e) => _buildExamCard(e, isDark, isLive: false)),
        ],
      ],
    );
  }

  Widget _buildExamCard(dynamic exam, bool isDark, {required bool isLive}) {
    final now = DateTime.now();
    DateTime? startTime = exam.startTime != null ? DateTime.tryParse(exam.startTime!) : null;
    DateTime? endTime = exam.endTime != null ? DateTime.tryParse(exam.endTime!) : null;

    final isCurrentlyLive = isLive ||
        (startTime != null && now.isAfter(startTime) && (endTime == null || now.isBefore(endTime)));

    final isEnded = exam.isEnded || (endTime != null && now.isAfter(endTime));

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isCurrentlyLive
              ? Colors.red.shade400
              : (isEnded
                  ? Colors.grey.shade400
                  : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder)),
          width: isCurrentlyLive ? 1.3 : 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  exam.name ?? 'পরীক্ষা',
                  style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                decoration: BoxDecoration(
                  color: isCurrentlyLive
                      ? Colors.red.withValues(alpha: 0.12)
                      : (isEnded
                          ? Colors.grey.withValues(alpha: 0.15)
                          : AppColors.primary.withValues(alpha: 0.12)),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isCurrentlyLive) ...[
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                    Text(
                      isCurrentlyLive
                          ? 'লাইভ চলমান'
                          : (isEnded ? 'সমাপ্ত' : 'আসন্ন'),
                      style: AppTheme.bnStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: isCurrentlyLive
                            ? Colors.red
                            : (isEnded ? Colors.grey.shade600 : AppColors.primary),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.timer_outlined, size: 14, color: Colors.grey),
              const SizedBox(width: 4),
              Text('${BnFormatter.toBn(exam.timeMinutes)} মিনিট', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
              const SizedBox(width: 12),
              const Icon(Icons.star_outline_rounded, size: 14, color: Colors.grey),
              const SizedBox(width: 4),
              Text('পূর্ণমান: ${BnFormatter.toBn(exam.totalMarks)}', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
          if (exam.startTime != null && exam.startTime.toString().trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: (isCurrentlyLive ? Colors.red : AppColors.primary).withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: (isCurrentlyLive ? Colors.red : AppColors.primary).withValues(alpha: 0.15),
                  width: 0.7,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isCurrentlyLive ? Icons.sensors_rounded : Icons.event_available_rounded,
                    size: 13,
                    color: isCurrentlyLive ? Colors.red : AppColors.primary,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      isCurrentlyLive
                          ? 'লাইভ পরীক্ষা শুরু হয়েছে (${BnFormatter.formatDateTime(exam.startTime)})'
                          : 'পরীক্ষা শুরুর সময়: ${BnFormatter.formatDateTime(exam.startTime)}',
                      style: AppTheme.bnStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: isCurrentlyLive
                            ? Colors.red.shade700
                            : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: isCurrentlyLive
                ? (exam.hasSubmitted == true
                    ? Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF059669).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF059669).withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.check_circle_rounded, color: Color(0xFF059669), size: 16),
                            const SizedBox(width: 6),
                            Text(
                              'অংশগ্রহণ সম্পন্ন (Submitted)',
                              style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                            ),
                          ],
                        ),
                      )
                    : ElevatedButton.icon(
                        onPressed: () => _startExam(context, exam),
                        icon: const Icon(Icons.play_circle_fill_rounded, size: 16),
                        label: Text(
                          'পরীক্ষায় অংশ নিন',
                          style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 1,
                        ),
                      ))
                : (isEnded
                    ? ElevatedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AnswerSheetScreen(examId: exam.id, isArchive: true),
                            ),
                          );
                        },
                        icon: const Icon(Icons.assignment_outlined, size: 15),
                        label: Text(
                          'উত্তরপত্র ও সমাধান দেখুন',
                          style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      )
                    : ElevatedButton.icon(
                        onPressed: null,
                        icon: const Icon(Icons.schedule_rounded, size: 15),
                        label: Text(
                          'পরীক্ষা শুরু হয়নি (আসন্ন)',
                          style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white70),
                        ),
                        style: ElevatedButton.styleFrom(
                          disabledBackgroundColor: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      )),
          ),
        ],
      ),
    );
  }

  // TAB 0: Custom Model Test & My Results
  Widget _buildModelTestTab(ExamProvider provider, bool isDark) {
    final history = provider.modelTestHistory;

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              _buildSubPill(
                label: 'নতুন মডেল টেস্ট',
                isSelected: _modelTestSubTab == 0,
                activeColor: AppColors.primary,
                isDark: isDark,
                onTap: () => setState(() => _modelTestSubTab = 0),
              ),
              _buildSubPill(
                label: 'আমার ফলাফল (${BnFormatter.toBn(history.length)})',
                isSelected: _modelTestSubTab == 1,
                activeColor: const Color(0xFF059669),
                isDark: isDark,
                onTap: () => setState(() => _modelTestSubTab = 1),
              ),
            ],
          ),
        ),
        Expanded(
          child: _modelTestSubTab == 0
              ? _buildModelTestGeneratorView(provider, isDark)
              : _buildModelTestResultsView(provider, isDark),
        ),
      ],
    );
  }

  Widget _buildModelTestGeneratorView(ExamProvider provider, bool isDark) {
    final syncService = Provider.of<OfflineSyncService>(context);
    final subjects = syncService.subjects;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 80),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isDark
                    ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
                    : [const Color(0xFFEFF6FF), Colors.white],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.quiz_rounded, color: AppColors.primary, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'স্বয়ংক্রিয় সেলফ মডেল টেস্ট',
                        style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'আপনার পছন্দের বিষয় ও প্রশ্নের সংখ্যা সিলেক্ট করে এখনই পরীক্ষা দিন।',
                        style: AppTheme.bnStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                width: 0.8,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Column(
                  children: [
                    Text('মোট প্রশ্ন', style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.grey)),
                    const SizedBox(height: 2),
                    Text('৫০ টি', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primary)),
                  ],
                ),
                Container(width: 1, height: 24, color: Colors.grey.withValues(alpha: 0.3)),
                Column(
                  children: [
                    Text('মোট সময়', style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.grey)),
                    const SizedBox(height: 2),
                    Text('৩০ মিনিট', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold, color: const Color(0xFF059669))),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          Text('বিষয় সিলেক্ট করুন (ঐচ্ছিক):', style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                width: 0.8,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int?>(
                value: _selectedTopicId,
                isExpanded: true,
                dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 22),
                hint: Text(
                  'সকল বিষয় থেকে মিলিয়ে প্রশ্ন (কম্বাইন্ড)',
                  style: AppTheme.bnStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.black87),
                  overflow: TextOverflow.ellipsis,
                ),
                items: [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(
                      'সকল বিষয় থেকে মিলিয়ে প্রশ্ন (কম্বাইন্ড)',
                      style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ...subjects.map((s) => DropdownMenuItem<int?>(
                        value: s['id'] as int?,
                        child: Text(
                          s['name'] ?? '',
                          style: AppTheme.bnStyle(
                            fontSize: 12,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      )),
                ],
                onChanged: (v) => setState(() => _selectedTopicId = v),
              ),
            ),
          ),
          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton.icon(
              onPressed: () => _generateAndStartModelTest(provider),
              icon: const Icon(Icons.play_arrow_rounded, color: Colors.white),
              label: Text('মডেল টেস্ট শুরু করুন', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: OutlinedButton.icon(
              onPressed: () => setState(() => _modelTestSubTab = 1),
              icon: Icon(Icons.history_edu_rounded, size: 18, color: AppColors.primaryFor(isDark)),
              label: Text(
                'পূর্বের মডেল টেস্ট ফলাফল দেখুন',
                style: AppTheme.bnStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryFor(isDark),
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: AppColors.primary.withValues(alpha: 0.45)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Live Routine: only upcoming & live exams (completed live exams go to পূর্বের পরীক্ষা)
  Widget _buildRoutineTab(ExamProvider provider, bool isDark) {
    final routines = provider.centralRoutine
        .where((r) => (r['status'] ?? 'upcoming') != 'completed')
        .toList();

    if (routines.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.calendar_month_outlined, size: 44, color: Colors.grey),
            const SizedBox(height: 8),
            Text('আসন্ন কোনো পরীক্ষার রুটিন পাওয়া যায়নি', style: AppTheme.bnStyle(fontSize: 13, color: Colors.grey)),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => provider.fetchExamRoutine(),
              child: const Text('রিলোড করুন'),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
      itemCount: routines.length,
      itemBuilder: (ctx, i) {
        final r = routines[i];
        final title = r['title'] ?? r['name'] ?? 'পরীক্ষা';
        final startTime = r['start_time'] ?? '';
        final status = r['status'] ?? 'upcoming';
        final duration = r['duration'] ?? r['time_minutes'] ?? 30;

        return InkWell(
          onTap: () {
            if (status == 'live') {
              setState(() => _liveSubTab = 0);
            }
          },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: status == 'live' ? Colors.red.shade300 : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
                width: status == 'live' ? 1.2 : 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(title, style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: (status == 'live' ? Colors.red : AppColors.primary).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        status == 'live' ? 'চলমান লাইভ' : 'আসন্ন',
                        style: AppTheme.bnStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                          color: status == 'live' ? Colors.red : AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.access_time_rounded, size: 13, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text('তারিখ/সময়: ${r['start_time_formatted'] ?? startTime}', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                    const SizedBox(width: 12),
                    const Icon(Icons.timer_outlined, size: 13, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text('${BnFormatter.toBn(duration)} মিনিট', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Model Test Sub-Tab 1: My Model Test Results
  Widget _buildModelTestResultsView(ExamProvider provider, bool isDark) {
    final history = provider.modelTestHistory;

    if (history.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.history_edu_rounded, size: 44, color: Colors.grey),
            const SizedBox(height: 8),
            Text('পূর্বে কোনো মডেল টেস্ট দেওয়া হয়নি', style: AppTheme.bnStyle(fontSize: 12.5, color: Colors.grey)),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () => setState(() => _modelTestSubTab = 0),
              child: const Text('একটি মডেল টেস্ট দিন'),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 80),
      itemCount: history.length,
      itemBuilder: (ctx, i) {
        final r = history[i];
        final id = r['id'] as int? ?? 0;
        final score = BnFormatter.parseDouble(r['score']);
        final isPassed = score >= 30.0;
        final totalQ = r['total_questions'] ?? 0;
        final correct = r['correct_answers'] ?? 0;
        final wrong = r['incorrect_answers'] ?? 0;
        final date = r['created_at'] != null ? r['created_at'].toString().split('T').first : '';

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isPassed ? const Color(0xFF059669).withValues(alpha: 0.4) : const Color(0xFFDC2626).withValues(alpha: 0.4),
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: (isPassed ? const Color(0xFF059669) : const Color(0xFFDC2626)).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    BnFormatter.toBn(score),
                    style: AppTheme.bnStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isPassed ? const Color(0xFF059669) : const Color(0xFFDC2626),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: (isPassed ? const Color(0xFF059669) : const Color(0xFFDC2626)).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            isPassed ? 'উত্তীর্ণ (Pass)' : 'অনুত্তীর্ণ (Fail)',
                            style: AppTheme.bnStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              color: isPassed ? const Color(0xFF059669) : const Color(0xFFDC2626),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(date, style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'মোট: ${BnFormatter.toBn(totalQ)} | সঠিক: ${BnFormatter.toBn(correct)} | ভুল: ${BnFormatter.toBn(wrong)}',
                      style: AppTheme.bnStyle(fontSize: 11, color: isDark ? Colors.white70 : Colors.black87),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AnswerSheetScreen(resultId: id),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: Text('উত্তরপত্র দেখুন', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );
      },
    );
  }

  // Live Exam Sub-Tab 2: Past Live Exams (পূর্বের পরীক্ষা)
  Widget _buildPastLiveExamsView(ExamProvider provider, bool isDark) {
    final Map<int, Map<String, dynamic>> merged = {};
    for (final a in provider.centralArchives) {
      final id = BnFormatter.parseInt(a['id']);
      if (id > 0) merged[id] = Map<String, dynamic>.from(a);
    }
    for (final r in provider.centralRoutine) {
      if ((r['status'] ?? '') == 'completed') {
        final id = BnFormatter.parseInt(r['id']);
        if (id > 0 && !merged.containsKey(id)) {
          merged[id] = Map<String, dynamic>.from(r);
        }
      }
    }
    final pastExams = merged.values.toList();

    if (pastExams.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.history_edu_outlined, size: 44, color: Colors.grey),
            const SizedBox(height: 8),
            Text('এখনও কোনো পূর্বের লাইভ পরীক্ষা নেই', style: AppTheme.bnStyle(fontSize: 12.5, color: Colors.grey)),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                provider.fetchExamArchives();
                provider.fetchExamRoutine();
              },
              child: const Text('রিলোড করুন'),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
      itemCount: pastExams.length,
      itemBuilder: (ctx, i) {
        final a = pastExams[i];
        final examId = BnFormatter.parseInt(a['id']);
        final title = (a['title'] ?? a['name'] ?? 'পূর্বের লাইভ পরীক্ষা').toString();
        final dateStr = (a['start_time_formatted'] ?? a['year'] ?? a['session'] ?? '').toString();
        final marks = a['total_marks'] ?? 100;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 3),
                    Text(
                      dateStr.isNotEmpty
                          ? '$dateStr | পূর্ণমান: ${BnFormatter.toBn(marks)}'
                          : 'পূর্ণমান: ${BnFormatter.toBn(marks)}',
                      style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AnswerSheetScreen(
                        examId: examId,
                        examTitle: title,
                        isArchive: true,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.assignment_outlined, size: 15),
                label: Text('উত্তরপত্র', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _startExam(BuildContext context, dynamic exam) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => McqExamScreen(
          examId: exam.id is int ? exam.id : 0,
          isModelTest: false,
        ),
      ),
    );
  }

  Future<void> _generateAndStartModelTest(ExamProvider provider) async {
    final authUser = Provider.of<AuthProvider>(context, listen: false).user;
    final bool isPremiumEnforced = authUser?.appPremiumEnforced ?? true;
    final bool hasActivePlan = authUser?.hasActivePlan == true;

    // Client-side strict limit check for free users
    if (isPremiumEnforced && !hasActivePlan) {
      final localCount = StorageService.getModelTestCount();
      if (localCount >= 3) {
        AppDialog.showPremiumAlert(
          context: context,
          title: 'প্যাকেজ প্রয়োজন',
          message: 'ফ্রি প্রিভিউ হিসেবে আপনি ইতিমধ্যে সর্বোচ্চ ৩টি সেলফ মডেল টেস্ট সম্পন্ন করেছেন। আনলিমিটেড মডেল টেস্ট দিতে প্যাকেজ কিনুন।',
        );
        return;
      }
    }

    final syncService = Provider.of<OfflineSyncService>(context, listen: false);

    try {
      final success = await provider.startModelTestSession(
        topicId: _selectedTopicId,
        questionCount: 50,
        offlinePool: syncService.cachedMcqs,
      );
      if (!mounted) return;
      if (success) {
        // Increment test count for free preview limit tracking
        if (isPremiumEnforced && !hasActivePlan) {
          await StorageService.incrementModelTestCount();
          if (!mounted) return;
        }

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const McqExamScreen(
              isModelTest: true,
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('মডেল টেস্ট শুরু করতে অফলাইনে পর্যাপ্ত প্রশ্ন পাওয়া যায়নি। অফলাইন সিঙ্ক সম্পন্ন করুন।')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      if (e.toString().contains('PREMIUM_REQUIRED')) {
        final msg = e.toString().split(':')[1];
        AppDialog.showPremiumAlert(
          context: context,
          title: 'প্যাকেজ প্রয়োজন',
          message: msg,
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('একটি ত্রুটি হয়েছে, আবার চেষ্টা করুন।')),
        );
      }
    }
  }
}