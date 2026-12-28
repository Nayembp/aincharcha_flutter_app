import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/utils/url_helper.dart';
import '../../core/widgets/app_dialog.dart';
import '../../providers/download_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/shell_navigation_provider.dart';
import '../exams/written_exam_result_screen.dart';
import '../../widgets/app_top_bar.dart';
import '../exams/answer_sheet_screen.dart';
import '../exams/mcq_exam_screen.dart';
import '../exams/written_exam_screen.dart';
import '../wallet/wallet_screen.dart';

class BatchWorkspaceScreen extends StatefulWidget {
  final int batchId;
  final String batchTitle;

  const BatchWorkspaceScreen({
    super.key,
    required this.batchId,
    required this.batchTitle,
  });

  @override
  State<BatchWorkspaceScreen> createState() => _BatchWorkspaceScreenState();
}

class _BatchWorkspaceScreenState extends State<BatchWorkspaceScreen> {
  bool _isLoading = true;
  bool _isOfflineMode = false;
  String? _errorMessage;
  Map<String, dynamic>? _workspaceData;

  // Selected quick navigation: 0 = Exams, 1 = Merit List, 2 = Hand Notes, 3 = Recorded Classes, 4 = Payment History
  int _activeNavIndex = 0;

  // Hand notes filter: 0 = All Notes, 1 = Offline Saved
  int _handNotesFilterIndex = 0;

  // Exams tab filter: 0 = Ongoing (চলমান), 1 = Previous (পূর্বের)
  int _examFilterIndex = 0;

  // Selected class topic filter ('all' for all topics)
  String _selectedClassTopic = 'all';

  bool _isLoadingPayments = false;
  Map<String, dynamic>? _paymentData;

  @override
  void initState() {
    super.initState();
    _loadCachedWorkspaceFirst();
    _fetchWorkspace();
  }

  void _loadCachedWorkspaceFirst() {
    final cached = StorageService.getBatchWorkspace(widget.batchId);
    if (cached != null) {
      setState(() {
        _workspaceData = cached;
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchWorkspace() async {
    if (_workspaceData == null) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    try {
      final res = await ApiClient.dio.get('/batches/${widget.batchId}/workspace');
      if (res.data['success'] == true && mounted) {
        final ws = res.data['workspace'] as Map<String, dynamic>;
        setState(() {
          _workspaceData = ws;
          _isLoading = false;
          _errorMessage = null;
          _isOfflineMode = false;
        });
        await StorageService.saveBatchWorkspace(widget.batchId, ws);
      } else {
        if (_workspaceData == null && mounted) {
          setState(() {
            _errorMessage = res.data['message'] ?? 'তথ্য লোড করা যায়নি।';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        if (_workspaceData != null) {
          // Seamless offline fallback with existing cached workspace data
          setState(() {
            _isLoading = false;
            _isOfflineMode = true;
          });
        } else {
          setState(() {
            _errorMessage = 'নেটওয়ার্ক এরর! অনুগ্রহ করে আবার চেষ্টা করুন।';
            _isLoading = false;
          });
        }
      }
    }
  }

  Future<void> _fetchPayments() async {
    setState(() => _isLoadingPayments = true);
    try {
      final res = await ApiClient.dio.get('/batches/${widget.batchId}/payments');
      if (res.data['success'] == true && mounted) {
        setState(() {
          _paymentData = res.data;
          _isLoadingPayments = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingPayments = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: Provider.of<ShellNavigationProvider>(context).hasSubPage ? null : AppTopBar(title: widget.batchTitle, showBackButton: true),
      body: Stack(
        children: [
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _errorMessage != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error),
                            const SizedBox(height: 12),
                            Text(_errorMessage!, style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: _fetchWorkspace,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('পুনরায় চেষ্টা করুন'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _buildDashboardContent(isDark),
        ],
      ),
    );
  }

  Widget _buildDashboardContent(bool isDark) {
    final batch = _workspaceData?['batch'] ?? {};
    final teacher = batch['teacher'] ?? {};
    final liveZoom = _workspaceData?['live_zoom'];
    final exams = (_workspaceData?['exams'] as List<dynamic>?) ?? [];
    final handNotes = (_workspaceData?['hand_notes'] as List<dynamic>?) ?? [];
    final recordedClasses = (_workspaceData?['recorded_classes'] as List<dynamic>?) ?? [];
    final recordedClassesByTopic = (_workspaceData?['recorded_classes_by_topic'] as List<dynamic>?) ?? [];
    final meritList = (_workspaceData?['merit_list'] as List<dynamic>?) ?? [];
    final enrollment = _workspaceData?['enrollment'] ?? {};
    final billing = (_workspaceData?['billing'] as Map<String, dynamic>?) ?? {};
    final isLocked = billing['is_locked'] == true;
    final isCancelled = enrollment['status'] == 'cancelled';
    final isRejected = enrollment['status'] == 'rejected' ||
        billing['is_rejected'] == true ||
        billing['status'] == 'rejected';
    final isPendingApproval = enrollment['status'] == 'pending_approval' ||
        billing['is_pending_approval'] == true ||
        billing['status'] == 'pending_approval';

    // If enrollment is cancelled by student or teacher
    if (isCancelled && _activeNavIndex != 4) {
      return _buildCancelledAdmissionScreen(isDark, batch, teacher, billing, enrollment);
    }

    // If enrollment is rejected by teacher
    if (isRejected && _activeNavIndex != 4) {
      return _buildRejectedApprovalScreen(isDark, batch, teacher, billing);
    }

    // If enrollment is pending teacher approval
    if (isPendingApproval && _activeNavIndex != 4) {
      return _buildPendingApprovalScreen(isDark, batch, teacher, billing);
    }

    // If batch is locked due to overdue fee and user isn't viewing payment tab
    if (isLocked && _activeNavIndex != 4) {
      return _buildLockedBatchScreen(isDark, batch, teacher, billing);
    }

    // Check if there is an active ongoing live exam in this batch
    final liveBatchExam = exams.firstWhere(
      (e) => e['is_live'] == true && e['has_submitted'] != true,
      orElse: () => null,
    );

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 80),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Offline cached mode banner
          if (_isOfflineMode) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.4), width: 1),
              ),
              child: Row(
                children: [
                  const Icon(Icons.cloud_off_rounded, color: Color(0xFF0284C7), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'অফলাইন মোড: পূর্বে সংরক্ষিত ব্যাচ তথ্য প্রদর্শিত হচ্ছে।',
                      style: AppTheme.bnStyle(fontSize: 11.5, color: const Color(0xFF0369A1), fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh_rounded, size: 18, color: Color(0xFF0284C7)),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: _fetchWorkspace,
                    tooltip: 'পুনরায় চেষ্টা করুন',
                  ),
                ],
              ),
            ),
          ],

          // 0. Grace Period Warning Banner (If in grace period)
          if (billing['in_grace_period'] == true) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF59E0B), width: 1),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706), size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'চলতি (${billing['current_month'] ?? ''}) মাসের ফি বাকি রয়েছে!',
                          style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF92400E)),
                        ),
                        Text(
                          'শেষ তারিখ: ${billing['grace_deadline'] ?? 'শিঘ্রই'}। এরপর ব্যাচটি সাময়িকভাবে লক হয়ে যাবে।',
                          style: AppTheme.bnStyle(fontSize: 10.5, color: const Color(0xFFB45309)),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      _showMonthlyFeePaymentDialog(
                        context,
                        targetMonth: (billing['next_payable_month'] ?? billing['current_month'] ?? '').toString(),
                        fee: BnFormatter.parseDouble(batch['monthly_fee']),
                        billing: billing,
                        batch: batch,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: const Size(0, 30),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      elevation: 0,
                    ),
                    child: Text('ফি দিন', style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white)),
                  ),
                ],
              ),
            ),
          ],

          // 1. Teacher Profile Header Card
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                  child: Text(
                    (teacher['name'] ?? 'শ').toString().isNotEmpty ? (teacher['name'] ?? 'শ')[0] : 'শ',
                    style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primary),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        teacher['name'] ?? 'শিক্ষক',
                        style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                      ),
                      Text(
                        teacher['designation'] != null && teacher['designation'].toString().isNotEmpty
                            ? teacher['designation']
                            : 'আইনজীবী ও ইন্সট্রাক্টর',
                        style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: enrollment['status'] == 'cancelled'
                            ? AppColors.error.withValues(alpha: 0.12)
                            : (enrollment['is_active'] == true
                                ? const Color(0xFF059669).withValues(alpha: 0.12)
                                : Colors.orange.withValues(alpha: 0.12)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        enrollment['status'] == 'cancelled'
                            ? 'ভর্তি বাতিল'
                            : (enrollment['is_active'] == true ? 'ভর্তি অ্যাক্টিভ' : 'ভর্তি সক্রিয়'),
                        style: AppTheme.bnStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: enrollment['status'] == 'cancelled'
                              ? AppColors.error
                              : (enrollment['is_active'] == true ? const Color(0xFF059669) : Colors.orange),
                        ),
                      ),
                    ),
                    if (enrollment['status'] != 'cancelled') ...[
                      const SizedBox(height: 4),
                      InkWell(
                        onTap: () => _showCancelAdmissionDialog(context),
                        borderRadius: BorderRadius.circular(4),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.person_remove_rounded, size: 12, color: AppColors.error),
                              const SizedBox(width: 3),
                              Text(
                                'ভর্তি বাতিল',
                                style: AppTheme.bnStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.error,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 2. Full-Width Active Live Exam Banner (If an exam is live in this batch)
          if (liveBatchExam != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFDC2626), Color(0xFF991B1B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(color: Colors.red.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 3)),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
                    child: const Icon(Icons.sensors_rounded, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('🔴 ব্যাচে লাইভ পরীক্ষা চলছে!', style: AppTheme.bnStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                        Text(
                          liveBatchExam['name'] ?? 'পরীক্ষা',
                          style: AppTheme.bnStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 11.5),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (liveBatchExam['has_submitted'] == true) ...[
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
                            style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 11, color: const Color(0xFF059669)),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.red.shade900,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () {
                        if (_isOfflineMode) {
                          AppDialog.showError(
                            context: context,
                            title: 'ইন্টারনেট প্রয়োজন',
                            message: 'লাইভ পরীক্ষায় অংশ নিতে এবং প্রশ্নপত্র লোড করতে সক্রিয় ইন্টারনেট সংযোগ প্রয়োজন।',
                          );
                          return;
                        }
                        final isMcq = liveBatchExam['exam_type'] == 'mcq';
                        if (isMcq) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => McqExamScreen(
                                batchId: widget.batchId,
                                examId: liveBatchExam['id'] as int,
                                isModelTest: false,
                              ),
                            ),
                          );
                        } else {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => WrittenExamScreen(
                                batchId: widget.batchId,
                                examId: liveBatchExam['id'] as int,
                              ),
                            ),
                          );
                        }
                      },
                      child: Text('শুরু করুন', style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.red.shade900)),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],

          // 3. Wide Live Zoom Class Card (If Live Zoom is Active)
          if (liveZoom != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(color: Colors.blue.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 3)),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
                    child: const Icon(Icons.videocam_rounded, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('🔴 জুম লাইভ ক্লাস চলছে!', style: AppTheme.bnStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                        Text(
                          liveZoom['topic'] ?? 'আজকের লাইভ ক্লাস',
                          style: AppTheme.bnStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 11.5),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.blue.shade900,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () {
                      if (_isOfflineMode) {
                        AppDialog.showError(
                          context: context,
                          title: 'ইন্টারনেট প্রয়োজন',
                          message: 'লাইভ জুম ক্লাসে যুক্ত হতে সক্রিয় ইন্টারনেট সংযোগ প্রয়োজন।',
                        );
                        return;
                      }
                      final url = liveZoom['join_url'];
                      UrlHelper.openLiveClassLink(context, url);
                    },
                    child: Text('যুক্ত হোন', style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: Colors.blue.shade900)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],

          // 4. Quick Action Tabs in Single Row (Exams, Merit List, Hand Notes, Recorded Classes, Payment History)
          Row(
            children: [
              _buildNavCard(0, Icons.assignment_rounded, 'পরীক্ষা', '${exams.length}', AppColors.primary, isDark),
              const SizedBox(width: 5),
              _buildNavCard(1, Icons.emoji_events_rounded, 'মেরিট লিস্ট', '${meritList.length}', const Color(0xFFF59E0B), isDark),
              const SizedBox(width: 5),
              _buildNavCard(2, Icons.picture_as_pdf_rounded, 'হ্যান্ড নোটস', '${handNotes.length}', const Color(0xFFDC2626), isDark),
              const SizedBox(width: 5),
              _buildNavCard(3, Icons.play_circle_fill_rounded, 'রেকর্ড ক্লাস', '${recordedClasses.length}', const Color(0xFF059669), isDark),
              const SizedBox(width: 5),
              _buildNavCard(4, Icons.receipt_long_rounded, 'পেমেন্ট', 'ফি', const Color(0xFF0F766E), isDark),
            ],
          ),
          const SizedBox(height: 14),

          // 5. Dynamic Content Area (NO DUPLICATE LISTINGS! Renders ONLY the selected card's content)
          _buildActiveSectionContent(isDark, exams, meritList, handNotes, recordedClasses, recordedClassesByTopic, batch, enrollment),
        ],
      ),
    );
  }

  Widget _buildNavCard(int index, IconData icon, String title, String badge, Color color, bool isDark) {
    final isSelected = _activeNavIndex == index;
    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() => _activeNavIndex = index);
          if (index == 4) {
            _fetchPayments();
          }
        },
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          decoration: BoxDecoration(
            color: isSelected ? color.withValues(alpha: 0.15) : (isDark ? AppColors.darkSurface : Colors.white),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? color : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
              width: isSelected ? 1.5 : 0.8,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: isSelected ? color : (isDark ? Colors.white70 : Colors.black87)),
              const SizedBox(height: 3),
              Text(
                title,
                style: AppTheme.bnStyle(
                  fontSize: 10,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                  color: isSelected ? color : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badge,
                  style: AppTheme.bnStyle(fontSize: 8.5, fontWeight: FontWeight.bold, color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveSectionContent(
    bool isDark,
    List<dynamic> exams,
    List<dynamic> meritList,
    List<dynamic> handNotes,
    List<dynamic> recordedClasses,
    List<dynamic> recordedClassesByTopic,
    Map<String, dynamic> batch,
    Map<String, dynamic> enrollment,
  ) {
    switch (_activeNavIndex) {
      case 0:
        return _buildExamsSection(exams, isDark);
      case 1:
        return _buildMeritListSection(meritList, isDark);
      case 2:
        return _buildHandNotesSection(handNotes, isDark);
      case 3:
        return _buildRecordedClassesSection(recordedClasses, recordedClassesByTopic, isDark);
      case 4:
        return _buildPaymentHistorySection(batch, enrollment, isDark);
      default:
        return const SizedBox.shrink();
    }
  }

  // --- 1. EXAMS SECTION (Ongoing & Previous) ---
  Widget _buildExamsSection(List<dynamic> exams, bool isDark) {
    final ongoing = exams.where((e) => e['is_live'] == true || e['is_upcoming'] == true).toList();
    final previous = exams.where((e) => e['is_live'] != true && e['is_upcoming'] != true).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Pill filter for Ongoing vs Previous
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _examFilterIndex = 0),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: _examFilterIndex == 0 ? AppColors.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _examFilterIndex == 0 ? AppColors.primary : Colors.grey.shade300, width: 0.8),
                  ),
                  child: Center(
                    child: Text(
                      'চলমান পরীক্ষা (${BnFormatter.toBn(ongoing.length)})',
                      style: AppTheme.bnStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: _examFilterIndex == 0 ? Colors.white : Colors.grey,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _examFilterIndex = 1),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: _examFilterIndex == 1 ? AppColors.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _examFilterIndex == 1 ? AppColors.primary : Colors.grey.shade300, width: 0.8),
                  ),
                  child: Center(
                    child: Text(
                      'পূর্বের পরীক্ষা (${BnFormatter.toBn(previous.length)})',
                      style: AppTheme.bnStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: _examFilterIndex == 1 ? Colors.white : Colors.grey,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (_examFilterIndex == 0)
          ongoing.isEmpty
              ? _buildEmptyPlaceholder('বর্তমানে কোনো চলমান পরীক্ষা নেই')
              : Column(children: ongoing.map((e) => _buildExamCard(e, isDark, true)).toList())
        else
          previous.isEmpty
              ? _buildEmptyPlaceholder('পূর্বে কোনো পরীক্ষা অনুষ্ঠিত হয়নি')
              : Column(children: previous.map((e) => _buildExamCard(e, isDark, false)).toList()),
      ],
    );
  }

  Widget _buildExamCard(dynamic e, bool isDark, bool isOngoing) {
    final id = e['id'] as int? ?? 0;
    final name = (e['name'] ?? 'পরীক্ষা').toString();
    final isMcq = e['exam_type'] == 'mcq';
    final hasSubmitted = e['has_submitted'] == true;
    final isLive = e['is_live'] == true;
    final resultId = e['result_id'] as int? ?? 0;
    final obtainedMarks = e['obtained_marks'] != null ? BnFormatter.parseDouble(e['obtained_marks']) : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isLive ? Colors.red.shade300 : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
          width: isLive ? 1.2 : 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isMcq ? const Color(0xFF059669).withValues(alpha: 0.1) : const Color(0xFF7C3AED).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  isMcq ? 'MCQ পরীক্ষা' : 'লিখিত পরীক্ষা',
                  style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: isMcq ? const Color(0xFF059669) : const Color(0xFF7C3AED)),
                ),
              ),
              const Spacer(),
              if (hasSubmitted) ...[
                if (obtainedMarks != null) ...[
                  Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'নম্বর: ${BnFormatter.toBn(obtainedMarks)}',
                      style: AppTheme.bnStyle(fontSize: 9.5, color: AppColors.primary, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF059669).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text('অংশগ্রহণ সম্পন্ন', style: AppTheme.bnStyle(fontSize: 9.5, color: const Color(0xFF059669), fontWeight: FontWeight.bold)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(name, style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(
            'পূর্ণমান: ${BnFormatter.toBn(e['total_marks'] ?? 50)} | সময়: ${BnFormatter.toBn(e['time_minutes'] ?? 30)} মিনিট',
            style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey),
          ),
          const SizedBox(height: 8),

          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              // 1. Merit List button: available if submitted OR if exam is finished
              if (hasSubmitted || !isOngoing) ...[
                OutlinedButton.icon(
                  onPressed: () => _showExamMeritListModal(id, name),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    side: const BorderSide(color: Color(0xFFD97706), width: 1),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  ),
                  icon: const Icon(Icons.emoji_events_rounded, size: 14, color: Color(0xFFD97706)),
                  label: Text('মেধা তালিকা', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFFD97706))),
                ),
                const SizedBox(width: 6),
              ],

              // 2. Result / Answer Sheet or Attend Exam
              if (hasSubmitted) ...[
                if (isMcq)
                  ElevatedButton.icon(
                    onPressed: () {
                      if (_isOfflineMode) {
                        AppDialog.showError(
                          context: context,
                          title: 'ইন্টারনেট প্রয়োজন',
                          message: 'বিস্তারিত উত্তরপত্র লোড করতে সক্রিয় ইন্টারনেট সংযোগ প্রয়োজন।',
                        );
                        return;
                      }
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AnswerSheetScreen(resultId: resultId > 0 ? resultId : id, examTitle: name),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                    icon: const Icon(Icons.description_rounded, size: 14),
                    label: Text('উত্তরপত্র দেখুন', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                  )
                else
                  ElevatedButton.icon(
                    onPressed: () {
                      if (_isOfflineMode) {
                        AppDialog.showError(
                          context: context,
                          title: 'ইন্টারনেট প্রয়োজন',
                          message: 'লিখিত পরীক্ষার ফলাফল দেখতে সক্রিয় ইন্টারনেট সংযোগ প্রয়োজন।',
                        );
                        return;
                      }
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => WrittenExamResultScreen(
                            batchId: widget.batchId,
                            examId: id,
                            examTitle: name,
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AED),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                    icon: const Icon(Icons.rate_review_rounded, size: 14),
                    label: Text('লিখিত ফলাফল ও উত্তরপত্র', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                  ),
              ] else if (isOngoing) ...[
                ElevatedButton(
                  onPressed: () {
                    if (_isOfflineMode) {
                      AppDialog.showError(
                        context: context,
                        title: 'ইন্টারনেট প্রয়োজন',
                        message: 'পরীক্ষায় অংশগ্রহণ করতে সক্রিয় ইন্টারনেট সংযোগ প্রয়োজন।',
                      );
                      return;
                    }
                    if (isMcq) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => McqExamScreen(batchId: widget.batchId, examId: id, isModelTest: false),
                        ),
                      ).then((_) => _fetchWorkspace());
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => WrittenExamScreen(batchId: widget.batchId, examId: id),
                        ),
                      ).then((_) => _fetchWorkspace());
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isLive ? Colors.red : AppColors.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  ),
                  child: Text('পরীক্ষা দিন', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white)),
                ),
              ] else ...[
                // Finished exam: Question paper & solutions for review
                if (isMcq)
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AnswerSheetScreen(examId: id, isArchive: true, examTitle: name),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey.shade700,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                    icon: const Icon(Icons.assignment_outlined, size: 14),
                    label: Text('প্রশ্ন ও সমাধান', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                  )
                else
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => WrittenExamResultScreen(
                            batchId: widget.batchId,
                            examId: id,
                            examTitle: name,
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey.shade700,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                    icon: const Icon(Icons.description_outlined, size: 14),
                    label: Text('প্রশ্নপত্র দেখুন', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                  ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  /// Specific Batch Exam Merit List Modal
  void _showExamMeritListModal(int examId, String examTitle) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Provider.of<ThemeProvider>(context, listen: false).isDarkMode;
        return Container(
          height: MediaQuery.of(context).size.height * 0.75,
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkBackground : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 8, bottom: 4),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.emoji_events_rounded, color: Color(0xFFD97706), size: 24),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('পরীক্ষার মেধা তালিকা', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                          Text(examTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: FutureBuilder<dynamic>(
                  future: ApiClient.dio.get(ApiEndpoints.batchExamMeritList(widget.batchId, examId)),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
                    }
                    if (snapshot.hasError || !snapshot.hasData || snapshot.data?.data['success'] != true) {
                      return Center(
                        child: Text(
                          'মেধা তালিকা লোড করা যায়নি বা এখনো প্রকাশিত হয়নি।',
                          style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
                        ),
                      );
                    }
                    final list = (snapshot.data.data['merit_list'] as List?) ?? [];
                    if (list.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.emoji_events_outlined, size: 48, color: Colors.grey),
                              const SizedBox(height: 8),
                              Text('এখনো মেধা তালিকা তৈরি হয়নি', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text('পরীক্ষায় শিক্ষার্থীরা অংশ নিলে ও শিক্ষকের খাতা মূল্যায়নের পর এখানে র‍্যাংক দেখা যাবে।',
                                  textAlign: TextAlign.center, style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                            ],
                          ),
                        ),
                      );
                    }
                    return ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: list.length,
                      itemBuilder: (context, index) {
                        final item = list[index];
                        final rank = item['rank'] ?? (index + 1);
                        final name = item['student_name'] ?? 'শিক্ষার্থী';
                        final score = item['score'] ?? 0;
                        final isTop3 = rank <= 3;
                        Color badgeColor = isDark ? AppColors.darkSurface : Colors.grey.shade100;
                        Color badgeBorder = isDark ? AppColors.darkCardBorder : Colors.grey.shade200;
                        String trophy = '🏅';
                        if (rank == 1) {
                          badgeColor = isDark ? const Color(0xFF451A03) : const Color(0xFFFEF3C7);
                          badgeBorder = isDark ? const Color(0xFFB45309) : const Color(0xFFF59E0B);
                          trophy = '🥇';
                        } else if (rank == 2) {
                          badgeColor = isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);
                          badgeBorder = isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1);
                          trophy = '🥈';
                        } else if (rank == 3) {
                          badgeColor = isDark ? const Color(0xFF3B1A10) : const Color(0xFFFFEDD5);
                          badgeBorder = isDark ? const Color(0xFF9A3412) : const Color(0xFFFB923C);
                          trophy = '🥉';
                        }

                        final submissionId = item['submission_id'];
                        final isWritten = submissionId != null || (item['file_urls'] != null && (item['file_urls'] as List).isNotEmpty);

                        return InkWell(
                          onTap: isWritten
                              ? () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => WrittenExamResultScreen(
                                        batchId: widget.batchId,
                                        examId: examId,
                                        examTitle: examTitle,
                                        submissionId: submissionId is int ? submissionId : int.tryParse(submissionId.toString()),
                                        studentName: name,
                                      ),
                                    ),
                                  );
                                }
                              : null,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: isTop3 ? badgeColor : (isDark ? AppColors.darkSurface : Colors.grey.shade50),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: badgeBorder),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 32,
                                  child: Text(isTop3 ? trophy : '#${BnFormatter.toBn(rank)}',
                                      style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(name, style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                      if (isWritten) ...[
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            Icon(Icons.visibility_outlined, size: 12, color: AppColors.primary),
                                            const SizedBox(width: 4),
                                            Text(
                                              'খাতা ও মূল্যায়ন দেখুন',
                                              style: AppTheme.bnStyle(fontSize: 10, color: AppColors.primary, fontWeight: FontWeight.w600),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text('প্রাপ্ত নম্বর: ${BnFormatter.toBn(score)}',
                                      style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary)),
                                ),
                                if (isWritten) ...[
                                  const SizedBox(width: 4),
                                  const Icon(Icons.chevron_right_rounded, size: 16, color: Colors.grey),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- 2. MERIT LIST SECTION ---
  Widget _buildMeritListSection(List<dynamic> meritList, bool isDark) {
    if (meritList.isEmpty) {
      return _buildEmptyPlaceholder('এই ব্যাচে এখনো কোনো মেরিট লিস্ট প্রকাশিত হয়নি');
    }

    return Column(
      children: meritList.asMap().entries.map((entry) {
        final rank = entry.key + 1;
        final m = entry.value;
        final name = (m['name'] ?? m['student_name'] ?? 'শিক্ষার্থী').toString();
        final score = BnFormatter.parseDouble(m['score']);

        return Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: rank == 1
                      ? Colors.amber
                      : (rank == 2 ? Colors.grey.shade400 : (rank == 3 ? Colors.brown.shade300 : AppColors.primary.withValues(alpha: 0.1))),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    BnFormatter.toBn(rank),
                    style: AppTheme.bnStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: rank <= 3 ? Colors.white : AppColors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(name, style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
              ),
              Text(
                '${BnFormatter.toBn(score)} নম্বর',
                style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // --- 3. HAND NOTES SECTION ---
  Widget _buildHandNotesSection(List<dynamic> handNotes, bool isDark) {
    if (handNotes.isEmpty) {
      return _buildEmptyPlaceholder('এই ব্যাচে কোনো হ্যান্ড নোটস আপলোড করা হয়নি');
    }

    final downloadProvider = Provider.of<DownloadProvider>(context);

    // Compute offline saved count
    final savedNotes = handNotes.where((note) {
      final title = (note['title'] ?? 'হ্যান্ড নোট').toString();
      final fileUrl = (note['file_url'] ?? note['file'] ?? '').toString();
      final downloadUrl = (note['drive_download_url'] ?? fileUrl).toString();
      final target = downloadUrl.isNotEmpty ? downloadUrl : fileUrl;
      return downloadProvider.isDownloaded(url: target, title: title, batchId: widget.batchId);
    }).toList();

    final displayedNotes = _handNotesFilterIndex == 1 ? savedNotes : handNotes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Pill filter for All vs Offline Saved
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _handNotesFilterIndex = 0),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: _handNotesFilterIndex == 0 ? AppColors.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _handNotesFilterIndex == 0 ? AppColors.primary : Colors.grey.shade300, width: 0.8),
                  ),
                  child: Center(
                    child: Text(
                      'সকল হ্যান্ডনোট (${BnFormatter.toBn(handNotes.length)})',
                      style: AppTheme.bnStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: _handNotesFilterIndex == 0 ? Colors.white : Colors.grey,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _handNotesFilterIndex = 1),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: _handNotesFilterIndex == 1 ? const Color(0xFF059669) : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _handNotesFilterIndex == 1 ? const Color(0xFF059669) : Colors.grey.shade300, width: 0.8),
                  ),
                  child: Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.offline_pin_rounded,
                          size: 14,
                          color: _handNotesFilterIndex == 1 ? Colors.white : const Color(0xFF059669),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'অফলাইন প্রস্তুত (${BnFormatter.toBn(savedNotes.length)})',
                          style: AppTheme.bnStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: _handNotesFilterIndex == 1 ? Colors.white : const Color(0xFF059669),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (displayedNotes.isEmpty)
          _buildEmptyPlaceholder(
            _handNotesFilterIndex == 1
                ? 'এখনো কোনো হ্যান্ডনোট অফলাইনে সংরক্ষণ করা হয়নি। "ডাউনলোড" এ ট্যাপ করে অফলাইন পড়ার জন্য সেভ করুন।'
                : 'এই ব্যাচে কোনো হ্যান্ড নোটস আপলোড করা হয়নি',
          )
        else
          Column(
            children: displayedNotes.map((note) {
              final title = (note['title'] ?? 'হ্যান্ড নোট').toString();
              final fileUrl = (note['file_url'] ?? note['file'] ?? '').toString();
              final isDrive = note['is_drive'] == true || fileUrl.contains('drive.google.com');
              final previewUrl = (note['drive_preview_url'] ?? fileUrl).toString();
              final downloadUrl = (note['drive_download_url'] ?? fileUrl).toString();
              final target = downloadUrl.isNotEmpty ? downloadUrl : fileUrl;

              final matchingDownload = downloadProvider.findDownload(url: target, title: title, batchId: widget.batchId);
              final bool isSaved = matchingDownload != null && File(matchingDownload.localPath).existsSync();
              final bool isDownloadingThis = downloadProvider.isDownloading && downloadProvider.currentDownloadingTitle == title;

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSaved
                        ? const Color(0xFF059669).withValues(alpha: 0.4)
                        : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
                    width: isSaved ? 1.2 : 0.8,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isSaved
                                ? const Color(0xFF059669).withValues(alpha: 0.12)
                                : (isDrive ? const Color(0xFF2563EB).withValues(alpha: 0.12) : const Color(0xFFDC2626).withValues(alpha: 0.12)),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            isSaved
                                ? Icons.check_circle_rounded
                                : (isDrive ? Icons.add_to_drive_rounded : Icons.picture_as_pdf_rounded),
                            color: isSaved
                                ? const Color(0xFF059669)
                                : (isDrive ? const Color(0xFF2563EB) : const Color(0xFFDC2626)),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Row(
                                children: [
                                  Text(
                                    isSaved
                                        ? 'অফলাইনে প্রস্তুত (${(matchingDownload.fileSize / (1024 * 1024)).toStringAsFixed(1)} MB)'
                                        : (isDrive ? 'Google Drive নোট' : 'PDF ডকুমেন্ট'),
                                    style: AppTheme.bnStyle(
                                      fontSize: 10.5,
                                      fontWeight: isSaved ? FontWeight.bold : FontWeight.normal,
                                      color: isSaved ? const Color(0xFF059669) : Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    if (isDownloadingThis) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LinearProgressIndicator(
                              value: downloadProvider.downloadProgress > 0 ? downloadProvider.downloadProgress : null,
                              backgroundColor: Colors.grey.shade200,
                              color: const Color(0xFF059669),
                              minHeight: 4,
                              borderRadius: BorderRadius.circular(2),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'ডাউনলোড হচ্ছে ${(downloadProvider.downloadProgress * 100).toInt()}%...',
                              style: AppTheme.bnStyle(fontSize: 10.5, color: const Color(0xFF059669), fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (isSaved) ...[
                            // Delete button
                            IconButton(
                              onPressed: () async {
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: Text('হ্যান্ডনোট মুছবেন?', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                                    content: Text('অফলাইন মেমোরি থেকে এই হ্যান্ডনোটটি মুছে ফেলা হবে।', style: AppTheme.bnStyle(fontSize: 12)),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('বাতিল')),
                                      ElevatedButton(
                                        onPressed: () => Navigator.pop(ctx, true),
                                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                                        child: const Text('মুছুন', style: TextStyle(color: Colors.white)),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirm == true) {
                                  await downloadProvider.deleteItem(matchingDownload);
                                  if (mounted) setState(() {});
                                }
                              },
                              icon: const Icon(Icons.delete_outline_rounded, color: Colors.grey, size: 18),
                              tooltip: 'মুছুন',
                              visualDensity: VisualDensity.compact,
                            ),
                            const SizedBox(width: 4),
                            // Open Offline (0ms instant!)
                            ElevatedButton.icon(
                              onPressed: () => downloadProvider.openFile(matchingDownload),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                              ),
                              icon: const Icon(Icons.menu_book_rounded, size: 14, color: Colors.white),
                              label: Text('অফলাইনে পড়ুন', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                            ),
                            if (previewUrl.isNotEmpty && !_isOfflineMode) ...[
                              const SizedBox(width: 6),
                              OutlinedButton.icon(
                                onPressed: () => launchUrl(Uri.parse(previewUrl), mode: LaunchMode.inAppBrowserView),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                ),
                                icon: const Icon(Icons.open_in_browser_rounded, size: 12),
                                label: Text('ওয়েব লিংক', style: AppTheme.bnStyle(fontSize: 10)),
                              ),
                            ],
                          ] else ...[
                            // View / Preview online
                            if (!_isOfflineMode && (previewUrl.isNotEmpty || fileUrl.isNotEmpty)) ...[
                              OutlinedButton.icon(
                                onPressed: () {
                                  final targetUrl = previewUrl.isNotEmpty ? previewUrl : fileUrl;
                                  launchUrl(Uri.parse(targetUrl), mode: LaunchMode.inAppBrowserView);
                                },
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.primary,
                                  side: BorderSide(color: AppColors.primary.withValues(alpha: 0.5)),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                ),
                                icon: const Icon(Icons.visibility_rounded, size: 14),
                                label: Text('দেখুন', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                              ),
                              const SizedBox(width: 8),
                            ],
                            // Download button
                            ElevatedButton.icon(
                              onPressed: () async {
                                if (_isOfflineMode) {
                                  AppDialog.showError(
                                    context: context,
                                    title: 'ইন্টারনেট প্রয়োজন',
                                    message: 'হ্যান্ডনোট ডাউনলোড করতে ইন্টারনেট সংযোগ প্রয়োজন।',
                                  );
                                  return;
                                }
                                if (target.isNotEmpty) {
                                  final ok = await downloadProvider.startDownload(
                                    url: target,
                                    title: title,
                                    fileType: isDrive ? 'pdf' : 'pdf',
                                    batchId: widget.batchId,
                                  );
                                  if (!ok && mounted) {
                                    launchUrl(Uri.parse(target), mode: LaunchMode.externalApplication);
                                  } else if (mounted) {
                                    setState(() {});
                                  }
                                } else {
                                  AppDialog.showError(context: context, title: 'ফাইল পাওয়া যায়নি', message: 'ডাউনলোড লিংক প্রস্তুত করা সম্ভব হয়নি।');
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                              ),
                              icon: const Icon(Icons.download_rounded, size: 14, color: Colors.white),
                              label: Text('ডাউনলোড', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  // --- 4. RECORDED CLASSES SECTION (TOPIC LIST FIRST, THEN SERIAL LINKS) ---
  Widget _buildRecordedClassesSection(
    List<dynamic> classes,
    List<dynamic> topicGroups,
    bool isDark,
  ) {
    if (classes.isEmpty && topicGroups.isEmpty) {
      return _buildEmptyPlaceholder('এই ব্যাচে এখনো কোনো রেকর্ড ক্লাস বা ড্রাইভ লিংক যুক্ত করা হয়নি');
    }

    final downloadProvider = Provider.of<DownloadProvider>(context);

    // Resolve topic groups (fallback dynamically if topicGroups is empty)
    List<Map<String, dynamic>> resolvedGroups = [];
    if (topicGroups.isNotEmpty) {
      for (final g in topicGroups) {
        resolvedGroups.add({
          'topic': g['topic'] ?? 'অন্যান্য টপিক',
          'classes_count': g['classes_count'] ?? (g['classes'] as List?)?.length ?? 0,
          'classes': (g['classes'] as List<dynamic>?) ?? [],
        });
      }
    } else {
      final Map<String, List<dynamic>> groupedMap = {};
      for (final c in classes) {
        final t = (c['topic'] != null && c['topic'].toString().trim().isNotEmpty)
            ? c['topic'].toString().trim()
            : 'অন্যান্য টপিক';
        groupedMap.putIfAbsent(t, () => []).add(c);
      }
      groupedMap.forEach((topic, list) {
        resolvedGroups.add({
          'topic': topic,
          'classes_count': list.length,
          'classes': list,
        });
      });
    }

    // Filter by selected topic
    final filteredGroups = _selectedClassTopic == 'all'
        ? resolvedGroups
        : resolvedGroups.where((g) => g['topic'] == _selectedClassTopic).toList();

    final totalClassesCount = resolvedGroups.fold<int>(0, (sum, g) => sum + ((g['classes'] as List).length));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. TOPIC LIST FILTER AT TOP ("প্রথমে টপিক লিস্ট")
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                // "সকল টপিক" chip
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    selected: _selectedClassTopic == 'all',
                    label: Text(
                      '📂 সকল টপিক (${BnFormatter.toBn(totalClassesCount)})',
                      style: AppTheme.bnStyle(
                        fontSize: 11,
                        fontWeight: _selectedClassTopic == 'all' ? FontWeight.bold : FontWeight.normal,
                        color: _selectedClassTopic == 'all' ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                      ),
                    ),
                    selectedColor: AppColors.primary,
                    backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide(
                        color: _selectedClassTopic == 'all'
                            ? AppColors.primary
                            : (isDark ? AppColors.darkCardBorder : Colors.grey.shade300),
                        width: 0.8,
                      ),
                    ),
                    onSelected: (_) => setState(() => _selectedClassTopic = 'all'),
                  ),
                ),
                // Individual Topic chips
                ...resolvedGroups.map((g) {
                  final topicName = g['topic'].toString();
                  final count = (g['classes'] as List).length;
                  final isSelected = _selectedClassTopic == topicName;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      selected: isSelected,
                      label: Text(
                        '📁 $topicName (${BnFormatter.toBn(count)})',
                        style: AppTheme.bnStyle(
                          fontSize: 11,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                        ),
                      ),
                      selectedColor: const Color(0xFF059669),
                      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(
                          color: isSelected
                              ? const Color(0xFF059669)
                              : (isDark ? AppColors.darkCardBorder : Colors.grey.shade300),
                          width: 0.8,
                        ),
                      ),
                      onSelected: (_) => setState(() => _selectedClassTopic = topicName),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),

        // 2. GROUPED CLASS LIST UNDER TOPICS ("তারপর ঐ ব্যাচের লিংক")
        if (filteredGroups.isEmpty)
          _buildEmptyPlaceholder('এই টপিকে কোনো ক্লাস পাওয়া যায়নি')
        else
          ...filteredGroups.map((group) {
            final topicTitle = group['topic'].toString();
            final groupClasses = (group['classes'] as List<dynamic>);

            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                  width: 0.8,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Topic Group Header
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.grey.shade900.withValues(alpha: 0.5)
                          : const Color(0xFF059669).withValues(alpha: 0.06),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(12),
                        topRight: Radius.circular(12),
                      ),
                      border: Border(
                        bottom: BorderSide(
                          color: isDark ? AppColors.darkCardBorder : Colors.grey.shade200,
                          width: 0.8,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.folder_open_rounded, size: 18, color: Color(0xFF059669)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            topicTitle,
                            style: AppTheme.bnStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : const Color(0xFF065F46),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF059669).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${BnFormatter.toBn(groupClasses.length)} টি ক্লাস',
                            style: AppTheme.bnStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF059669),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Class List in Topic
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(10),
                    itemCount: groupClasses.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 14,
                      thickness: 0.6,
                      color: isDark ? AppColors.darkCardBorder : Colors.grey.shade200,
                    ),
                    itemBuilder: (ctx, idx) {
                      final c = groupClasses[idx];
                      final title = (c['title'] ?? 'ক্লাস').toString();
                      final link = (c['link'] ?? c['video_url'] ?? '').toString();
                      final type = (c['type'] ?? 'drive_link').toString();
                      final isDrive = c['is_drive'] == true || link.contains('drive.google.com');
                      final isAudio = type == 'audio' || c['type_icon'] == 'audio';
                      final isVideo = type == 'video' || c['type_icon'] == 'video';
                      final previewUrl = (c['drive_preview_url'] ?? link).toString();
                      final downloadUrl = (c['drive_download_url'] ?? (isDrive ? previewUrl : link)).toString();
                      final chapterName = (c['chapter_name'] ?? '').toString();
                      final sortOrder = c['sort_order'] ?? (idx + 1);
                      final description = (c['description'] ?? '').toString();

                      // Download state check
                      final targetDownload = downloadUrl.isNotEmpty ? downloadUrl : link;
                      final matchingDownload = targetDownload.isNotEmpty
                          ? downloadProvider.findDownload(url: targetDownload, title: title, batchId: widget.batchId)
                          : null;
                      final bool isSaved = matchingDownload != null && File(matchingDownload.localPath).existsSync();
                      final bool isDownloadingThis = downloadProvider.isDownloading && downloadProvider.currentDownloadingTitle == title;

                      // Type theme styling
                      Color typeColor = const Color(0xFF059669);
                      IconData typeIcon = Icons.add_to_drive_rounded;
                      String typeBadgeText = 'গুগল ড্রাইভ লিংক';

                      if (isAudio) {
                        typeColor = const Color(0xFF7C3AED); // Purple
                        typeIcon = Icons.audiotrack_rounded;
                        typeBadgeText = 'অডিও লেকচার';
                      } else if (isVideo && !isDrive) {
                        typeColor = const Color(0xFF2563EB); // Blue
                        typeIcon = Icons.play_circle_fill_rounded;
                        typeBadgeText = 'ভিডিও ক্লাস';
                      } else if (isDrive) {
                        typeColor = const Color(0xFF059669); // Emerald
                        typeIcon = Icons.cloud_download_rounded;
                        typeBadgeText = 'গুগল ড্রাইভ';
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Serial badge
                              Container(
                                width: 26,
                                height: 26,
                                margin: const EdgeInsets.only(top: 2),
                                decoration: BoxDecoration(
                                  color: typeColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Center(
                                  child: Text(
                                    '#${BnFormatter.toBn(sortOrder)}',
                                    style: AppTheme.bnStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: typeColor,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),

                              // Title, Badges, Details
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style: AppTheme.bnStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: isDark ? Colors.white : Colors.black87,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Wrap(
                                      spacing: 4,
                                      runSpacing: 4,
                                      children: [
                                        // Type badge
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: typeColor.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(typeIcon, size: 11, color: typeColor),
                                              const SizedBox(width: 3),
                                              Text(
                                                typeBadgeText,
                                                style: AppTheme.bnStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: typeColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        // Chapter badge
                                        if (chapterName.isNotEmpty)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Colors.grey.withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              '📖 $chapterName',
                                              style: AppTheme.bnStyle(
                                                fontSize: 9.5,
                                                color: isDark ? Colors.white70 : Colors.grey.shade700,
                                              ),
                                            ),
                                          ),
                                        // Saved offline badge
                                        if (isSaved)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF059669).withValues(alpha: 0.15),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              '✓ অফলাইনে সেভ করা',
                                              style: AppTheme.bnStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.bold,
                                                color: const Color(0xFF059669),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    if (description.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        description,
                                        style: AppTheme.bnStyle(
                                          fontSize: 10.5,
                                          color: isDark ? Colors.white60 : Colors.grey.shade600,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Action Buttons (Play / Stream & Drive Download)
                          if (isDownloadingThis) ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  LinearProgressIndicator(
                                    value: downloadProvider.downloadProgress > 0 ? downloadProvider.downloadProgress : null,
                                    backgroundColor: Colors.grey.shade200,
                                    color: const Color(0xFF059669),
                                    minHeight: 4,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'ডাউনলোড হচ্ছে ${(downloadProvider.downloadProgress * 100).toInt()}%...',
                                    style: AppTheme.bnStyle(fontSize: 10, color: const Color(0xFF059669), fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ] else ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (isSaved) ...[
                                  ElevatedButton.icon(
                                    onPressed: () => downloadProvider.openFile(matchingDownload),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF059669),
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      minimumSize: const Size(0, 30),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                    ),
                                    icon: const Icon(Icons.play_arrow_rounded, size: 14, color: Colors.white),
                                    label: Text('অফলাইনে চালান', style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white)),
                                  ),
                                  const SizedBox(width: 4),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.grey, size: 16),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    onPressed: () => downloadProvider.deleteItem(matchingDownload),
                                    tooltip: 'মুছুন',
                                  ),
                                ] else ...[
                                  // Download button (Direct Google Drive or File Download)
                                  if (downloadUrl.isNotEmpty || isDrive) ...[
                                    OutlinedButton.icon(
                                      onPressed: () async {
                                        if (_isOfflineMode) {
                                          AppDialog.showError(
                                            context: context,
                                            title: 'ইন্টারনেট প্রয়োজন',
                                            message: 'ক্লাস ফাইল বা ড্রাইভ ডাউনলোড করতে সক্রিয় ইন্টারনেট সংযোগ প্রয়োজন।',
                                          );
                                          return;
                                        }
                                        final target = downloadUrl.isNotEmpty ? downloadUrl : previewUrl;
                                        if (isDrive && (target.contains('drive.google.com') && !target.contains('export=download'))) {
                                          launchUrl(Uri.parse(target), mode: LaunchMode.externalApplication);
                                        } else if (target.isNotEmpty) {
                                          final ok = await downloadProvider.startDownload(
                                            url: target,
                                            title: title,
                                            fileType: isAudio ? 'mp3' : 'mp4',
                                            batchId: widget.batchId,
                                          );
                                          if (!ok && mounted) {
                                            launchUrl(Uri.parse(target), mode: LaunchMode.externalApplication);
                                          }
                                        }
                                      },
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: const Color(0xFF059669),
                                        side: const BorderSide(color: Color(0xFF059669), width: 0.8),
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        minimumSize: const Size(0, 30),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                      ),
                                      icon: const Icon(Icons.download_rounded, size: 13),
                                      label: Text('ডাউনলোড', style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                                    ),
                                    const SizedBox(width: 6),
                                  ],

                                  // Play / Open Online Button
                                  ElevatedButton.icon(
                                    onPressed: () {
                                      if (_isOfflineMode) {
                                        AppDialog.showError(
                                          context: context,
                                          title: 'ইন্টারনেট প্রয়োজন',
                                          message: 'অনলাইনে ক্লাস শুনতে বা দেখতে সক্রিয় ইন্টারনেট সংযোগ প্রয়োজন।',
                                        );
                                        return;
                                      }
                                      final target = previewUrl.isNotEmpty ? previewUrl : link;
                                      if (target.isNotEmpty) {
                                        launchUrl(Uri.parse(target), mode: LaunchMode.externalApplication);
                                      } else {
                                        AppDialog.showError(context: context, title: 'লিংক নেই', message: 'এই ক্লাসের লিংক পাওয়া যায়নি।');
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: typeColor,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      minimumSize: const Size(0, 30),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                      elevation: 0,
                                    ),
                                    icon: Icon(
                                      isAudio ? Icons.headphones_rounded : (isDrive ? Icons.open_in_browser_rounded : Icons.play_arrow_rounded),
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                    label: Text(
                                      isAudio ? 'শুনুন' : (isDrive ? 'ড্রাইভ ওপেন' : 'প্লে করুন'),
                                      style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  // --- 5. PAYMENT HISTORY & MONTHLY BILLING SECTION ---
  Widget _buildPaymentHistorySection(Map<String, dynamic> batch, Map<String, dynamic> enrollment, bool isDark) {
    if (_isLoadingPayments && _paymentData == null) {
      return const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()));
    }

    final billing = _paymentData?['billing'] ?? _workspaceData?['billing'] ?? {};
    final payments = (_paymentData?['payments'] as List<dynamic>?) ?? [];
    final fee = BnFormatter.parseDouble(batch['monthly_fee']);
    final isPaid = billing['is_paid_current_month'] == true;
    final inGrace = billing['in_grace_period'] == true;
    final targetMonth = (billing['next_payable_month'] ?? billing['current_month'] ?? 'চলতি মাস').toString();

    Color statusColor;
    String statusTitle;
    String statusSubtitle;
    IconData statusIcon;

    if (isPaid) {
      statusColor = const Color(0xFF059669);
      statusTitle = 'চলতি মাসের ফি পরিশোধিত (সক্রিয়)';
      statusSubtitle = 'পরিশোধের মেয়াদ: ${billing['paid_until'] ?? 'মাস শেষ পর্যন্ত'}';
      statusIcon = Icons.check_circle_rounded;
    } else if (inGrace) {
      statusColor = const Color(0xFFD97706);
      statusTitle = 'গ্রেস পিরিয়ড চলছে (বকেয়া)';
      statusSubtitle = 'শেষ তারিখ: ${billing['grace_deadline']} (${billing['grace_days_remaining'] ?? 0} দিন বাকি)';
      statusIcon = Icons.timelapse_rounded;
    } else {
      statusColor = AppColors.error;
      statusTitle = 'ব্যাচ অ্যাক্সেস স্থগিত / লকড';
      statusSubtitle = billing['lock_reason'] ?? 'বকেয়া থাকায় লক করা হয়েছে';
      statusIcon = Icons.lock_clock_rounded;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Status Overview Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: statusColor.withValues(alpha: 0.5), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(statusIcon, color: statusColor, size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(statusTitle, style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: statusColor)),
                        Text(statusSubtitle, style: AppTheme.bnStyle(fontSize: 11, color: isDark ? Colors.white70 : Colors.black54)),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('মাসিক টিউশন ফি:', style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
                  Text('৳ ${BnFormatter.toBn(fee)}', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.primary)),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('পরবর্তী দেয় মাস:', style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
                  Text(targetMonth, style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: const Color(0xFF059669))),
                ],
              ),
              const SizedBox(height: 12),

              // Action button to pay/advance
              ElevatedButton.icon(
                onPressed: () {
                  if (_isOfflineMode) {
                    AppDialog.showError(
                      context: context,
                      title: 'ইন্টারনেট প্রয়োজন',
                      message: 'টিউশন ফি পরিশোধ করতে সক্রিয় ইন্টারনেট সংযোগ প্রয়োজন।',
                    );
                    return;
                  }
                  _showMonthlyFeePaymentDialog(
                    context,
                    targetMonth: targetMonth,
                    fee: fee,
                    billing: billing,
                    batch: batch,
                  );
                },
                icon: Icon(isPaid ? Icons.event_repeat_rounded : Icons.payment_rounded, size: 16),
                label: Text(
                  isPaid ? 'আগামী মাসের ($targetMonth) ফি অগ্রিম পরিশোধ করুন' : 'চলতি মাসের ($targetMonth) ফি পরিশোধ করুন',
                  style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isPaid ? const Color(0xFF0F766E) : AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 38),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2. Month-by-Month Receipts List
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('মাসভিত্তিক পরিশোধ বিবরণী (${payments.length}টি)', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold)),
            IconButton(
              icon: const Icon(Icons.refresh_rounded, size: 18),
              onPressed: _fetchPayments,
              tooltip: 'রিফ্রেশ',
            ),
          ],
        ),
        const SizedBox(height: 6),

        if (payments.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
            ),
            child: Center(
              child: Text('এই ব্যাচের কোন পূর্ববর্তী পেমেন্ট রেকর্ড নেই।', style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: payments.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (ctx, idx) {
              final p = payments[idx];
              final pMonth = p['payment_month'] ?? 'মাসিক ফি';
              final pAmount = BnFormatter.parseDouble(p['amount']);
              final pMethod = (p['payment_method'] ?? 'বিকাশ').toString();
              final pTrx = (p['transaction_id'] ?? '').toString();
              final pStatus = p['status'] ?? 'approved';
              final pDate = p['created_at'] ?? '';

              final isApproved = pStatus == 'approved';

              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isApproved ? const Color(0xFF10B981).withValues(alpha: 0.15) : Colors.orange.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isApproved ? Icons.receipt_rounded : Icons.hourglass_top_rounded,
                        color: isApproved ? const Color(0xFF059669) : Colors.orange,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(pMonth, style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                              Text('৳ ${BnFormatter.toBn(pAmount)}', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary)),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('মাধ্যম: ${pMethod == 'wallet' ? 'ওয়ালেট' : pMethod.toUpperCase()} | Trx: $pTrx', style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey)),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: isApproved ? const Color(0xFF10B981).withValues(alpha: 0.15) : Colors.orange.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  isApproved ? 'পরিশোধিত' : 'অপেক্ষমান',
                                  style: AppTheme.bnStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    color: isApproved ? const Color(0xFF059669) : Colors.orange,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (pDate.isNotEmpty)
                            Text('তারিখ: $pDate', style: AppTheme.bnStyle(fontSize: 9.5, color: Colors.grey.shade500)),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildRejectedApprovalScreen(bool isDark, Map<String, dynamic> batch, Map<String, dynamic> teacher, Map<String, dynamic> billing) {
    final fee = BnFormatter.parseDouble(batch['monthly_fee']);
    final teacherPhone = (teacher['phone'] ?? '').toString();

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.highlight_off_rounded, size: 54, color: Color(0xFFDC2626)),
            ),
            const SizedBox(height: 16),
            Text(
              'ভর্তির আবেদন বাতিল করা হয়েছে',
              style: AppTheme.bnStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
              ),
              child: Text(
                'শিক্ষক যাচাই শেষে আপনার পূর্বের ভর্তির আবেদনটি বাতিল করেছেন। আপনি যদি ওয়ালেট দিয়ে আবেদন করে থাকেন, তবে লক থাকা টাকা পুনরায় আপনার মূল ওয়ালেট ব্যালেন্সে ফেরত দেওয়া হয়েছে। আপনি সঠিক তথ্য নিশ্চিত করে নিচে "পুনরায় আবেদন করুন" বাটনে ক্লিক করে নতুন আবেদন জমা দিতে পারেন।',
                style: AppTheme.bnStyle(fontSize: 12, height: 1.45, color: isDark ? Colors.white70 : const Color(0xFF991B1B)),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      _showReapplyEnrollmentDialog(
                        context,
                        fee: fee,
                        billing: billing,
                        batch: batch,
                      );
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('পুনরায় আবেদন করুন'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                if (teacherPhone.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final clean = teacherPhone.replaceAll(RegExp(r'[^0-9]'), '');
                        final uri = Uri.parse('tel:$clean');
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri);
                        }
                      },
                      icon: const Icon(Icons.phone_rounded, size: 18),
                      label: const Text('শিক্ষককে কল'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- CANCELLED ADMISSION SCREEN & DIALOG ---
  Widget _buildCancelledAdmissionScreen(
    bool isDark,
    Map<String, dynamic> batch,
    Map<String, dynamic> teacher,
    Map<String, dynamic> billing,
    Map<String, dynamic> enrollment,
  ) {
    final fee = BnFormatter.parseDouble(batch['monthly_fee']);
    final teacherPhone = (teacher['phone'] ?? '').toString();
    final cancelReason = (enrollment['cancellation_reason'] ?? 'শিক্ষার্থী কর্তৃক স্বেচ্ছায় ভর্তি বাতিল করা হয়েছে।').toString();
    final cancelledAt = (enrollment['cancelled_at'] ?? '').toString();

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.person_off_rounded, size: 54, color: AppColors.error),
            ),
            const SizedBox(height: 16),
            Text(
              'এই ব্যাচে আপনার ভর্তি বাতিল রয়েছে',
              style: AppTheme.bnStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
              textAlign: TextAlign.center,
            ),
            if (cancelledAt.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'বাতিলের সময়: $cancelledAt',
                style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
              ),
              child: Column(
                children: [
                  Text(
                    'বাতিলের কারণ:',
                    style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF991B1B)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    cancelReason,
                    style: AppTheme.bnStyle(fontSize: 12, height: 1.4, color: isDark ? Colors.white70 : const Color(0xFF7F1D1D)),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('মাসিক টিউশন ফি:', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                      Text(
                        '৳ ${BnFormatter.toBn(fee)}',
                        style: AppTheme.bnStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.primary),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'ভর্তি বাতিল',
                      style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.error),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      _showReapplyEnrollmentDialog(
                        context,
                        fee: fee,
                        billing: billing,
                        batch: batch,
                      );
                    },
                    icon: const Icon(Icons.how_to_reg_rounded, size: 18),
                    label: const Text('পুনরায় ভর্তি আবেদন'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                if (teacherPhone.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final clean = teacherPhone.replaceAll(RegExp(r'[^0-9]'), '');
                        final uri = Uri.parse('tel:$clean');
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri);
                        }
                      },
                      icon: const Icon(Icons.phone_rounded, size: 18),
                      label: const Text('শিক্ষককে কল'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () {
                setState(() => _activeNavIndex = 4);
                _fetchPayments();
              },
              icon: const Icon(Icons.history_rounded, size: 16),
              label: Text(
                'পূর্বের পেমেন্ট রেকর্ড দেখুন',
                style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCancelAdmissionDialog(BuildContext context) async {
    final reasons = [
      'পড়াশোনায় পর্যাপ্ত সময় দিতে পারছি না',
      'অন্য কোর্সে বা ব্যাচে ভর্তি হতে চাই',
      'পরীক্ষার প্রস্তুতি সম্পন্ন হয়েছে',
      'ব্যক্তিগত ও কর্মব্যস্ততার কারণে',
      'অন্যান্য কারণ',
    ];
    String selectedReason = reasons.first;
    final otherReasonController = TextEditingController();
    bool isSubmitting = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
          return AlertDialog(
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.1), shape: BoxShape.circle),
                  child: const Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 22),
                ),
                const SizedBox(width: 8),
                Text('ভর্তি বাতিল করতে চান?', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'আপনি কি নিশ্চিতভাবে "${widget.batchTitle}" ব্যাচ থেকে আপনার ভর্তি বাতিল করতে চান? ভর্তি বাতিল করলে আপনি আর এই ব্যাচের ক্লাস, পরীক্ষা এবং হ্যান্ডনোটসে প্রবেশ করতে পারবেন না।',
                    style: AppTheme.bnStyle(fontSize: 12, height: 1.4, color: isDark ? Colors.white70 : Colors.black87),
                  ),
                  const SizedBox(height: 14),
                  Text('বাতিলের কারণ নির্বাচন করুন:', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: selectedReason,
                        isExpanded: true,
                        style: AppTheme.bnStyle(fontSize: 12, color: isDark ? Colors.white : Colors.black87),
                        dropdownColor: isDark ? AppColors.darkSurface : Colors.white,
                        items: reasons.map((r) => DropdownMenuItem(value: r, child: Text(r, style: AppTheme.bnStyle(fontSize: 12)))).toList(),
                        onChanged: (val) {
                          if (val != null) setDialogState(() => selectedReason = val);
                        },
                      ),
                    ),
                  ),
                  if (selectedReason == 'অন্যান্য কারণ') ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: otherReasonController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: 'কারণ লিখুন (ঐচ্ছিক)...',
                        hintStyle: AppTheme.bnStyle(fontSize: 11, color: Colors.grey),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        contentPadding: const EdgeInsets.all(8),
                      ),
                      style: AppTheme.bnStyle(fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                child: Text('ফিরে যান', style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
              ),
              ElevatedButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        setDialogState(() => isSubmitting = true);
                        try {
                          final reasonText = selectedReason == 'অন্যান্য কারণ' && otherReasonController.text.trim().isNotEmpty
                              ? otherReasonController.text.trim()
                              : selectedReason;

                          final res = await ApiClient.dio.post(
                            '/batches/${widget.batchId}/cancel-enrollment',
                            data: {'reason': reasonText},
                          );

                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                          }
                          if (!context.mounted) return;

                          if (res.data['success'] == true) {
                            AppDialog.showSuccess(
                              context: context,
                              title: 'ভর্তি বাতিল সম্পন্ন',
                              message: res.data['message'] ?? 'আপনার ভর্তি বাতিল করা হয়েছে।',
                            );
                            _fetchWorkspace();
                          } else {
                            AppDialog.showError(
                              context: context,
                              title: 'ব্যর্থ হয়েছে',
                              message: res.data['message'] ?? 'ভর্তি বাতিল করা যায়নি।',
                            );
                          }
                        } catch (err) {
                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                          }
                          if (!context.mounted) return;
                          AppDialog.showError(
                            context: context,
                            title: 'এরর',
                            message: 'ভর্তি বাতিল করতে সমস্যা হয়েছে। নেটওয়ার্ক চেক করে আবার চেষ্টা করুন।',
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
                child: isSubmitting
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text('ভর্তি বাতিল নিশ্চিত করুন', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPendingApprovalScreen(bool isDark, Map<String, dynamic> batch, Map<String, dynamic> teacher, Map<String, dynamic> billing) {
    final fee = BnFormatter.parseDouble(batch['monthly_fee']);
    final teacherPhone = (teacher['phone'] ?? '').toString();

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.hourglass_top_rounded, size: 54, color: Color(0xFFD97706)),
            ),
            const SizedBox(height: 16),
            Text(
              'ভর্তির আবেদন অপেক্ষমাণ রয়েছে',
              style: AppTheme.bnStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
              ),
              child: Text(
                'আপনি ভর্তি ও চলতি মাসের কোর্স ফি জমা দিয়েছেন। আলাদা কোনো ভর্তি ফি নেই। শিক্ষক আপনার পেমেন্ট ট্রানজেকশন যাচাই করে অনুমোদন করলেই সকল ক্লাস, লাইব্রেরি ও পরীক্ষা স্বয়ংক্রিয়ভাবে সক্রিয় হয়ে যাবে। অনুগ্রহ করে অপেক্ষা করুন।',
                style: AppTheme.bnStyle(fontSize: 12, height: 1.45, color: isDark ? Colors.white70 : const Color(0xFF92400E)),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('পরিশোধিত ফি (১ম মাস):', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                      Text(
                        '৳ ${BnFormatter.toBn(fee)}',
                        style: AppTheme.bnStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.primary),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'যাচাই চলছে',
                      style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFFD97706)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _fetchWorkspace,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('স্ট্যাটাস রিফ্রেশ'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                if (teacherPhone.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        final clean = teacherPhone.replaceAll(RegExp(r'[^0-9]'), '');
                        final uri = Uri.parse('tel:$clean');
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri);
                        }
                      },
                      icon: const Icon(Icons.phone_rounded, size: 18),
                      label: const Text('শিক্ষককে কল'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLockedBatchScreen(bool isDark, Map<String, dynamic> batch, Map<String, dynamic> teacher, Map<String, dynamic> billing) {
    final isPlatformFeeDue = billing['is_platform_fee_due'] == true;
    final platformFee = BnFormatter.parseDouble(billing['platform_fee_amount'] ?? 50);
    final fee = isPlatformFeeDue ? platformFee : BnFormatter.parseDouble(batch['monthly_fee']);
    final lockReason = billing['lock_reason'] ?? (isPlatformFeeDue ? 'আপনার এই ব্যাচের মাসিক প্ল্যাটফর্ম সার্ভিস ফি বকেয়া থাকায় ক্লাসরুম স্থগিত রয়েছে।' : 'আপনার মাসিক ফি বকেয়া থাকায় ব্যাচটি সাময়িকভাবে লক রয়েছে।');
    final targetMonth = (billing['next_payable_month'] ?? billing['current_month'] ?? 'চলতি মাস').toString();

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: isPlatformFeeDue ? Colors.amber.withValues(alpha: 0.15) : Colors.red.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isPlatformFeeDue ? Icons.verified_user_rounded : Icons.lock_person_rounded,
                size: 54,
                color: isPlatformFeeDue ? const Color(0xFFD97706) : AppColors.error,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isPlatformFeeDue ? 'প্ল্যাটফর্ম সার্ভিস ফি বকেয়া' : 'ব্যাচটি সাময়িকভাবে লক রয়েছে',
              style: AppTheme.bnStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : (isPlatformFeeDue ? const Color(0xFFFFFBEB) : const Color(0xFFFEF2F2)),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: (isPlatformFeeDue ? const Color(0xFFF59E0B) : AppColors.error).withValues(alpha: 0.3)),
              ),
              child: Text(
                lockReason,
                style: AppTheme.bnStyle(fontSize: 12, color: isDark ? Colors.white70 : (isPlatformFeeDue ? const Color(0xFFB45309) : const Color(0xFF991B1B))),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(isPlatformFeeDue ? 'প্ল্যাটফর্ম সার্ভিস ফি:' : 'মাসিক টিউশন ফি:', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                      Text(
                        '৳ ${BnFormatter.toBn(fee)}',
                        style: AppTheme.bnStyle(fontSize: 17, fontWeight: FontWeight.bold, color: isPlatformFeeDue ? const Color(0xFFD97706) : AppColors.primary),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(isPlatformFeeDue ? 'ফি ক্যাটাগরি:' : 'পরিশোধের মাস:', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                      Text(
                        isPlatformFeeDue ? 'প্ল্যাটফর্ম সার্ভিস চার্জ' : targetMonth,
                        style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Pay with Wallet Button (Instant Unlock)
            ElevatedButton.icon(
              onPressed: () {
                if (_isOfflineMode) {
                  AppDialog.showError(
                    context: context,
                    title: 'ইন্টারনেট প্রয়োজন',
                    message: 'ফি পরিশোধ করতে সক্রিয় ইন্টারনেট সংযোগ প্রয়োজন।',
                  );
                  return;
                }
                if (isPlatformFeeDue) {
                  _payPlatformCharge(fee);
                } else {
                  _showMonthlyFeePaymentDialog(
                    context,
                    targetMonth: targetMonth,
                    fee: fee,
                    billing: billing,
                    batch: batch,
                  );
                }
              },
              icon: Icon(isPlatformFeeDue ? Icons.bolt_rounded : Icons.flash_on_rounded, size: 18),
              label: Text(
                isPlatformFeeDue
                    ? 'ওয়ালেট দিয়ে ফি পরিশোধ করুন (৳ ${BnFormatter.toBn(fee)})'
                    : 'ফি পরিশোধ করে সাথে সাথে আনলক করুন',
                style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: isPlatformFeeDue ? Colors.black87 : Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: isPlatformFeeDue ? const Color(0xFFF59E0B) : AppColors.primary,
                foregroundColor: isPlatformFeeDue ? Colors.black87 : Colors.white,
                minimumSize: const Size(double.infinity, 46),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 10),

            // View Payment History link
            TextButton.icon(
              onPressed: () {
                setState(() => _activeNavIndex = 4);
                _fetchPayments();
              },
              icon: const Icon(Icons.history_rounded, size: 16),
              label: Text(
                'পূর্বের পরিশোধিত মাসের তালিকা দেখুন',
                style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _payPlatformCharge(double amount) async {
    final isDark = Provider.of<ThemeProvider>(context, listen: false).isDarkMode;
    final authUser = Provider.of<AuthProvider>(context, listen: false).user;
    final walletBalance = authUser?.walletBalance ?? BnFormatter.parseDouble(_workspaceData?['billing']?['wallet_balance']);

    if (walletBalance < amount) {
      AppDialog.showError(
        context: context,
        title: 'পর্যাপ্ত ব্যালেন্স নেই',
        message: 'আপনার ওয়ালেটে বর্তমানে ৳${BnFormatter.toBn(walletBalance)} রয়েছে। প্ল্যাটফর্ম সার্ভিস ফি ৳${BnFormatter.toBn(amount)} পরিশোধের জন্য দয়া করে ওয়ালেট রিচার্জ করুন।',
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
        title: Text('প্ল্যাটফর্ম সার্ভিস ফি', style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        content: Text(
          'আপনার ওয়ালেট ব্যালেন্স থেকে ৳${BnFormatter.toBn(amount)} মাসিক প্ল্যাটফর্ম সার্ভিস ফি বাবদ কর্তন করা হবে। আপনি কি নিশ্চিত?',
          style: AppTheme.bnStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('বাতিল', style: AppTheme.bnStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF59E0B),
              foregroundColor: Colors.black,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('ফি পরিশোধ করুন', style: AppTheme.bnStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      AppDialog.showLoading(context: context, message: 'ফি প্রসেসিং হচ্ছে...');
      final res = await ApiClient.dio.post('/batches/${widget.batchId}/pay-platform-charge');
      if (!mounted) return;
      Navigator.pop(context); // Dismiss loading

      if (res.data['success'] == true) {
        AppDialog.showTopNotification(
          context: context,
          title: 'সফল',
          message: res.data['message'] ?? 'প্ল্যাটফর্ম সার্ভিস ফি সফলভাবে পরিশোধ হয়েছে!',
          isSuccess: true,
        );
        _fetchWorkspace();
      } else {
        AppDialog.showError(
          context: context,
          title: 'ব্যর্থ হয়েছে',
          message: res.data['message'] ?? 'ফি পরিশোধ সম্পন্ন করা যায়নি।',
        );
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // Dismiss loading
      AppDialog.showError(
        context: context,
        title: 'ত্রুটি',
        message: 'প্ল্যাটফর্ম সার্ভিস ফি পরিশোধে সমস্যা হয়েছে। আবার চেষ্টা করুন।',
      );
    }
  }

  void _showReapplyEnrollmentDialog(
    BuildContext context, {
    required double fee,
    required Map<String, dynamic> billing,
    required Map<String, dynamic> batch,
  }) {
    final isDark = Provider.of<ThemeProvider>(context, listen: false).isDarkMode;
    final authUser = Provider.of<AuthProvider>(context, listen: false).user;
    final walletBalance = authUser?.walletBalance ?? BnFormatter.parseDouble(billing['wallet_balance']);
    final rawPay = billing['teacher_payment_methods'];
    final List<dynamic> payMethods = rawPay is List ? List<dynamic>.from(rawPay) : [];
    if (rawPay is Map && payMethods.isEmpty) {
      rawPay.forEach((k, v) {
        if (v != null && v.toString().trim().isNotEmpty && !['bank_name', 'bank_account', 'bank_branch'].contains(k)) {
          payMethods.add({'provider': k, 'number': v.toString(), 'type': k == 'bank' ? 'Bank' : 'Personal'});
        }
      });
    }
    final currentMonth = (billing['current_month'] ?? billing['next_payable_month'] ?? '').toString();
    final feeBreakdown = billing['fee_breakdown'] as Map<String, dynamic>?;
    final double baseFee = feeBreakdown != null ? BnFormatter.parseDouble(feeBreakdown['base_fee'] ?? fee) : fee;
    final double platformCharge = feeBreakdown != null ? BnFormatter.parseDouble(feeBreakdown['platform_fee'] ?? 0) : 0;
    final double totalPayable = feeBreakdown != null && feeBreakdown['total_student_payable'] != null 
        ? BnFormatter.parseDouble(feeBreakdown['total_student_payable']) 
        : BnFormatter.parseDouble(billing['total_payable'] ?? fee);
    final bool hasCommission = platformCharge > 0;

    final teacher = (batch['teacher'] is Map) ? batch['teacher'] as Map<String, dynamic> : <String, dynamic>{};
    final profile = (teacher['teacher_profile'] is Map) ? teacher['teacher_profile'] as Map<String, dynamic> : null;
    final preferredMode = (teacher['preferred_payment_mode'] ?? billing['preferred_payment_mode'] ?? profile?['preferred_payment_mode'] ?? 'app_wallet').toString();
    final bool isDirectTeacherPay = preferredMode == 'manual_account';

    String bkash = (teacher['bkash'] ?? profile?['bkash_number'] ?? '').toString();
    String nagad = (teacher['nagad'] ?? profile?['nagad_number'] ?? '').toString();
    String rocket = (teacher['rocket'] ?? '').toString();
    String bank = (teacher['bank'] ?? '').toString();

    for (var m in payMethods) {
      if (m is Map) {
        final prov = (m['provider'] ?? m['method'] ?? '').toString().toLowerCase();
        final num = (m['number'] ?? '').toString();
        if (num.isNotEmpty) {
          if (prov.contains('bkash') || prov.contains('বিকাশ')) bkash = num;
          if (prov.contains('nagad') || prov.contains('নগদ')) nagad = num;
          if (prov.contains('rocket') || prov.contains('রকেট')) rocket = num;
          if (prov.contains('bank') || prov.contains('ব্যাংক')) bank = num;
        }
      }
    }

    String selectedMethod = isDirectTeacherPay
        ? (bkash.isNotEmpty ? 'bkash' : (nagad.isNotEmpty ? 'nagad' : (rocket.isNotEmpty ? 'rocket' : 'bkash')))
        : 'wallet';
    final trxController = TextEditingController();
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 18,
                right: 18,
                top: 18,
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.refresh_rounded, color: Color(0xFFDC2626), size: 22),
                          const SizedBox(width: 8),
                          Text('পুনরায় ভর্তির আবেদন জমা দিন', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      IconButton(icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => Navigator.pop(modalCtx)),
                    ],
                  ),
                  const Divider(height: 12),

                  // Batch Title & Instructor Info Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (batch['title'] ?? 'ব্যাচ').toString(),
                          style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'ভর্তি ফি: ৳ ${BnFormatter.toBn(baseFee)} /মাস',
                              style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFFDC2626)),
                            ),
                            Text(
                              'মাস: $currentMonth',
                              style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey),
                            ),
                          ],
                        ),
                        if (!isDirectTeacherPay && hasCommission) ...[
                          const SizedBox(height: 4),
                          Builder(builder: (_) {
                            final cType = (feeBreakdown?['type'] ?? 'percent').toString();
                            final cRate = feeBreakdown?['rate'] != null ? feeBreakdown!['rate'].toString() : '5';
                            final label = cType == 'fixed' ? 'নির্ধারিত' : '$cRate%';
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('প্ল্যাটফর্ম প্রসেসিং চার্জ ($label):', style: AppTheme.bnStyle(fontSize: 11, color: Colors.orange.shade800)),
                                Text('+ ৳ ${BnFormatter.toBn(platformCharge)}', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.orange.shade800)),
                              ],
                            );
                          }),
                          const Divider(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('সর্বমোট প্রদেয় (ওয়ালেট):', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                              Text('৳ ${BnFormatter.toBn(totalPayable)}', style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: const Color(0xFFDC2626))),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (isDirectTeacherPay) ...[
                    // Direct Teacher Payment Info Card
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.amber.withValues(alpha: 0.35), width: 0.8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.info_outline_rounded, color: Colors.amber, size: 18),
                              const SizedBox(width: 6),
                              Text(
                                'ব্যক্তিগত অ্যাকাউন্ট (ম্যানুয়াল TrxID এপ্রুভাল)',
                                style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.amber.shade900),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'এই শিক্ষক নিজস্ব বিকাশ/নগদে ফি গ্রহণ করেন। নিচের নম্বরে ৳${BnFormatter.toBn(baseFee)} পাঠিয়ে Transaction ID (TrxID) নিচে সাবমিট করুন। শিক্ষক যাচাই করে দ্রুত অনুমোদন করবেন।',
                            style: AppTheme.bnStyle(fontSize: 11.5, height: 1.35),
                          ),
                          const SizedBox(height: 10),
                          if (payMethods.isNotEmpty)
                            ...payMethods.map((m) => _buildTeacherPaymentTile(m, modalCtx, isDark))
                          else ...[
                            if (bkash.isNotEmpty) _buildTeacherPaymentTile({'provider': 'বিকাশ', 'number': bkash, 'type': 'Personal'}, modalCtx, isDark),
                            if (nagad.isNotEmpty) _buildTeacherPaymentTile({'provider': 'নগদ', 'number': nagad, 'type': 'Personal'}, modalCtx, isDark),
                            if (rocket.isNotEmpty) _buildTeacherPaymentTile({'provider': 'রকেট', 'number': rocket, 'type': 'Personal'}, modalCtx, isDark),
                            if (bank.isNotEmpty) _buildTeacherPaymentTile({'provider': 'ব্যাংক', 'number': bank, 'type': 'Bank'}, modalCtx, isDark),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    Text('পেমেন্ট মাধ্যম বেছে নিন:', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (bkash.isNotEmpty || (nagad.isEmpty && rocket.isEmpty && bank.isEmpty))
                          ChoiceChip(
                            label: const Text('বিকাশ'),
                            selected: selectedMethod == 'bkash',
                            onSelected: (val) => setModalState(() => selectedMethod = 'bkash'),
                          ),
                        if (nagad.isNotEmpty)
                          ChoiceChip(
                            label: const Text('নগদ'),
                            selected: selectedMethod == 'nagad',
                            onSelected: (val) => setModalState(() => selectedMethod = 'nagad'),
                          ),
                        if (rocket.isNotEmpty)
                          ChoiceChip(
                            label: const Text('রকেট'),
                            selected: selectedMethod == 'rocket',
                            onSelected: (val) => setModalState(() => selectedMethod = 'rocket'),
                          ),
                        if (bank.isNotEmpty)
                          ChoiceChip(
                            label: const Text('ব্যাংক'),
                            selected: selectedMethod == 'bank',
                            onSelected: (val) => setModalState(() => selectedMethod = 'bank'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: trxController,
                      decoration: const InputDecoration(
                        labelText: 'Transaction ID (TrxID) *',
                        hintText: 'উদা: BL89X12...',
                        prefixIcon: Icon(Icons.receipt_rounded, size: 18),
                        isDense: true,
                      ),
                    ),
                  ] else ...[
                    // App Wallet Mode
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3), width: 1),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.account_balance_wallet_rounded, color: AppColors.primary, size: 24),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('অ্যাপ ওয়ালেট থেকে তাৎক্ষণিক ফি পরিশোধ', style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                                Text('বর্তমান ব্যালেন্স: ৳ ${BnFormatter.toBn(walletBalance)}', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),
                  if (!isDirectTeacherPay && walletBalance < (hasCommission ? totalPayable : fee)) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFF59E0B)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706), size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'পর্যাপ্ত ব্যালেন্স নেই। প্রয়োজনীয়: ৳${BnFormatter.toBn(hasCommission ? totalPayable : fee)}',
                              style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF92400E)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(modalCtx);
                        Provider.of<ShellNavigationProvider>(context, listen: false).pushSubPage(const WalletScreen(), title: 'ওয়ালেট ও রিচার্জ');
                      },
                      icon: const Icon(Icons.account_balance_wallet_rounded, size: 16),
                      label: Text('ওয়ালেট রিচার্জ করুন', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD97706),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ] else ...[
                    ElevatedButton(
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              final requiredWalletAmount = hasCommission ? totalPayable : fee;
                              if (!isDirectTeacherPay && walletBalance < requiredWalletAmount) {
                                if (modalCtx.mounted) Navigator.pop(modalCtx);
                                AppDialog.showError(
                                  context: context,
                                  title: 'পর্যাপ্ত ব্যালেন্স নেই',
                                  message: 'আপনার ওয়ালেটে বর্তমানে ৳${BnFormatter.toBn(walletBalance)} রয়েছে। ভর্তি ফি ৳${BnFormatter.toBn(requiredWalletAmount)} পরিশোধের জন্য রিচার্জ করুন।',
                                );
                                return;
                              }

                              if (isDirectTeacherPay && trxController.text.trim().isEmpty) {
                                AppDialog.showTopNotification(
                                  context: context,
                                  title: 'TrxID আবশ্যক',
                                  message: 'অনুগ্রহ করে ম্যানুয়াল পেমেন্টের প্রাপ্ত Transaction ID (TrxID) প্রদান করুন।',
                                  isWarning: true,
                                );
                                return;
                              }

                              final navigator = Navigator.of(modalCtx);
                              setModalState(() => isSubmitting = true);

                              try {
                                final res = await ApiClient.dio.post(
                                  '/batches/${widget.batchId}/enroll',
                                  data: {
                                    'payment_method': isDirectTeacherPay ? selectedMethod : 'wallet',
                                    'payment_month': currentMonth,
                                    'transaction_id': isDirectTeacherPay ? trxController.text.trim() : 'WALLET_${DateTime.now().millisecondsSinceEpoch}',
                                  },
                                );

                                if (!context.mounted) return;

                                if (res.data['success'] == true) {
                                  if (modalCtx.mounted) {
                                    navigator.pop();
                                  }
                                  AppDialog.showTopNotification(
                                    context: context,
                                    title: 'আবেদন জমা সম্পন্ন',
                                    message: res.data['message'] ?? 'পুনরায় ভর্তির আবেদন সফলভাবে জমা হয়েছে!',
                                    isSuccess: true,
                                  );
                                  await _fetchWorkspace();
                                } else {
                                  AppDialog.showTopNotification(
                                    context: context,
                                    title: 'আবেদন প্রক্রিয়াকরণ ব্যর্থ',
                                    message: res.data['message'] ?? 'আবেদন জমা দেওয়া সম্ভব হয়নি। আবার চেষ্টা করুন।',
                                    isError: true,
                                  );
                                }
                              } catch (e) {
                                if (!context.mounted) return;
                                String errMsg = 'আবেদন প্রক্রিয়াকরণে সমস্যা হয়েছে।';
                                if (e is DioException && e.response?.data is Map) {
                                  errMsg = (e.response?.data['message'] ?? errMsg).toString();
                                }
                                AppDialog.showTopNotification(
                                  context: context,
                                  title: 'আবেদন প্রক্রিয়াকরণ ব্যর্থ',
                                  message: errMsg,
                                  isError: true,
                                );
                              } finally {
                                if (modalCtx.mounted) {
                                  setModalState(() => isSubmitting = false);
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFDC2626),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: isSubmitting
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : Text('🚀 নতুন ভর্তির আবেদন জমা দিন', style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showMonthlyFeePaymentDialog(
    BuildContext context, {
    required String targetMonth,
    required double fee,
    required Map<String, dynamic> billing,
    required Map<String, dynamic> batch,
  }) {
    final isDark = Provider.of<ThemeProvider>(context, listen: false).isDarkMode;
    final authUser = Provider.of<AuthProvider>(context, listen: false).user;
    final walletBalance = authUser?.walletBalance ?? BnFormatter.parseDouble(billing['wallet_balance']);
    final rawPay2 = billing['teacher_payment_methods'];
    final List<dynamic> payMethods = rawPay2 is List ? List<dynamic>.from(rawPay2) : [];
    if (rawPay2 is Map && payMethods.isEmpty) {
      rawPay2.forEach((k, v) {
        if (v != null && v.toString().trim().isNotEmpty && !['bank_name', 'bank_account', 'bank_branch'].contains(k)) {
          payMethods.add({'provider': k, 'number': v.toString(), 'type': k == 'bank' ? 'Bank' : 'Personal'});
        }
      });
    }

    final feeBreakdown = billing['fee_breakdown'] as Map<String, dynamic>?;
    final double baseFee = feeBreakdown != null ? BnFormatter.parseDouble(feeBreakdown['base_fee'] ?? fee) : fee;
    final double platformCharge = feeBreakdown != null ? BnFormatter.parseDouble(feeBreakdown['platform_fee'] ?? 0) : 0;
    final double totalPayable = feeBreakdown != null && feeBreakdown['total_student_payable'] != null 
        ? BnFormatter.parseDouble(feeBreakdown['total_student_payable']) 
        : BnFormatter.parseDouble(billing['total_payable'] ?? fee);
    final bool hasCommission = platformCharge > 0;

    String selectedMethod = (walletBalance >= (hasCommission ? totalPayable : fee)) ? 'wallet' : 'bkash';
    final teacher = (batch['teacher'] is Map) ? batch['teacher'] as Map<String, dynamic> : <String, dynamic>{};
    final profile = (teacher['teacher_profile'] is Map) ? teacher['teacher_profile'] as Map<String, dynamic> : null;
    final preferredMode = (teacher['preferred_payment_mode'] ?? billing['preferred_payment_mode'] ?? profile?['preferred_payment_mode'] ?? 'app_wallet').toString();
    final bool isDirectTeacherPay = preferredMode == 'manual_account';

    String bkash = (teacher['bkash'] ?? profile?['bkash_number'] ?? '').toString();
    String nagad = (teacher['nagad'] ?? profile?['nagad_number'] ?? '').toString();
    String rocket = (teacher['rocket'] ?? '').toString();
    String bank = (teacher['bank'] ?? '').toString();

    for (var m in payMethods) {
      if (m is Map) {
        final prov = (m['provider'] ?? m['method'] ?? '').toString().toLowerCase();
        final num = (m['number'] ?? '').toString();
        if (num.isNotEmpty) {
          if (prov.contains('bkash') || prov.contains('বিকাশ')) bkash = num;
          if (prov.contains('nagad') || prov.contains('নগদ')) nagad = num;
          if (prov.contains('rocket') || prov.contains('রকেট')) rocket = num;
          if (prov.contains('bank') || prov.contains('ব্যাংক')) bank = num;
        }
      }
    }

    if (isDirectTeacherPay) {
      selectedMethod = bkash.isNotEmpty ? 'bkash' : (nagad.isNotEmpty ? 'nagad' : (rocket.isNotEmpty ? 'rocket' : 'bkash'));
    } else {
      selectedMethod = 'wallet';
    }

    final trxController = TextEditingController();
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('মাসিক ফি পরিশোধ ($targetMonth)', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      IconButton(icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => Navigator.pop(modalCtx)),
                    ],
                  ),
                  const Divider(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('মূল কোর্স ফি:', style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
                            Text('৳ ${BnFormatter.toBn(baseFee)}', style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        if (!isDirectTeacherPay && hasCommission) ...[
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('প্ল্যাটফর্ম চার্জ (${feeBreakdown?['rate'] ?? 5}%):', style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.orange.shade800)),
                              Text('+ ৳ ${BnFormatter.toBn(platformCharge)}', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.orange.shade800)),
                            ],
                          ),
                          const Divider(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('সর্বমোট প্রদেয় (ওয়ালেট):', style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                              Text('৳ ${BnFormatter.toBn(totalPayable)}', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.primary)),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (isDirectTeacherPay) ...[
                    // Direct Teacher Payment Info Card
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.amber.withValues(alpha: 0.35), width: 0.8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.info_outline_rounded, color: Colors.amber, size: 18),
                              const SizedBox(width: 6),
                              Text(
                                'ব্যক্তিগত অ্যাকাউন্ট (ম্যানুয়াল TrxID এপ্রুভাল)',
                                style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.amber.shade900),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'এই শিক্ষক নিজস্ব বিকাশ/নগদে ফি গ্রহণ করেন। নিচের নম্বরে ৳${BnFormatter.toBn(baseFee)} পাঠিয়ে Transaction ID (TrxID) নিচে সাবমিট করুন। শিক্ষক যাচাই করে দ্রুত অনুমোদন করবেন।',
                            style: AppTheme.bnStyle(fontSize: 11.5, height: 1.35),
                          ),
                          const SizedBox(height: 10),
                          if (payMethods.isNotEmpty)
                            ...payMethods.map((m) => _buildTeacherPaymentTile(m, modalCtx, isDark))
                          else ...[
                            if (bkash.isNotEmpty) _buildTeacherPaymentTile({'provider': 'বিকাশ', 'number': bkash, 'type': 'Personal'}, modalCtx, isDark),
                            if (nagad.isNotEmpty) _buildTeacherPaymentTile({'provider': 'নগদ', 'number': nagad, 'type': 'Personal'}, modalCtx, isDark),
                            if (rocket.isNotEmpty) _buildTeacherPaymentTile({'provider': 'রকেট', 'number': rocket, 'type': 'Personal'}, modalCtx, isDark),
                            if (bank.isNotEmpty) _buildTeacherPaymentTile({'provider': 'ব্যাংক', 'number': bank, 'type': 'Bank'}, modalCtx, isDark),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    Text('পেমেন্ট মাধ্যম বেছে নিন:', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (bkash.isNotEmpty || (nagad.isEmpty && rocket.isEmpty && bank.isEmpty))
                          ChoiceChip(
                            label: const Text('বিকাশ'),
                            selected: selectedMethod == 'bkash',
                            onSelected: (val) => setModalState(() => selectedMethod = 'bkash'),
                          ),
                        if (nagad.isNotEmpty)
                          ChoiceChip(
                            label: const Text('নগদ'),
                            selected: selectedMethod == 'nagad',
                            onSelected: (val) => setModalState(() => selectedMethod = 'nagad'),
                          ),
                        if (rocket.isNotEmpty)
                          ChoiceChip(
                            label: const Text('রকেট'),
                            selected: selectedMethod == 'rocket',
                            onSelected: (val) => setModalState(() => selectedMethod = 'rocket'),
                          ),
                        if (bank.isNotEmpty)
                          ChoiceChip(
                            label: const Text('ব্যাংক'),
                            selected: selectedMethod == 'bank',
                            onSelected: (val) => setModalState(() => selectedMethod = 'bank'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: trxController,
                      decoration: const InputDecoration(
                        labelText: 'Transaction ID (TrxID) *',
                        hintText: 'উদা: BL89X12...',
                        prefixIcon: Icon(Icons.receipt_rounded, size: 18),
                        isDense: true,
                      ),
                    ),
                  ] else ...[
                    // App Wallet Mode
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3), width: 1),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.account_balance_wallet_rounded, color: AppColors.primary, size: 24),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('অ্যাপ ওয়ালেট থেকে তাৎক্ষণিক ফি পরিশোধ', style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                                Text('বর্তমান ব্যালেন্স: ৳ ${BnFormatter.toBn(walletBalance)}', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),
                  if (!isDirectTeacherPay && walletBalance < (hasCommission ? totalPayable : fee)) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFF59E0B)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706), size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'পর্যাপ্ত ব্যালেন্স নেই। প্রয়োজনীয়: ৳${BnFormatter.toBn(hasCommission ? totalPayable : fee)}',
                              style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF92400E)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(modalCtx);
                        Provider.of<ShellNavigationProvider>(context, listen: false).pushSubPage(const WalletScreen(), title: 'ওয়ালেট ও রিচার্জ');
                      },
                      icon: const Icon(Icons.account_balance_wallet_rounded, size: 16),
                      label: Text('ওয়ালেট রিচার্জ করুন', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD97706),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ] else ...[
                    ElevatedButton(
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              final requiredAmount = hasCommission ? totalPayable : fee;
                              if (!isDirectTeacherPay && walletBalance < requiredAmount) {
                                if (modalCtx.mounted) Navigator.pop(modalCtx);
                                AppDialog.showError(
                                  context: context,
                                  title: 'পর্যাপ্ত ব্যালেন্স নেই',
                                  message: 'আপনার ওয়ালেটে বর্তমানে ৳${BnFormatter.toBn(walletBalance)} রয়েছে। মোট প্রয়োজনীয় ফি ৳${BnFormatter.toBn(requiredAmount)} পরিশোধের জন্য রিচার্জ করুন।',
                                );
                                return;
                              }
                              if (isDirectTeacherPay && trxController.text.trim().isEmpty) {
                                AppDialog.showTopNotification(
                                  context: context,
                                  title: 'TrxID আবশ্যক',
                                  message: 'অনুগ্রহ করে ম্যানুয়াল পেমেন্টের প্রাপ্ত Transaction ID (TrxID) প্রদান করুন।',
                                  isWarning: true,
                                );
                                return;
                              }

                              final navigator = Navigator.of(modalCtx);
                              setModalState(() => isSubmitting = true);
                              try {
                                final res = await ApiClient.dio.post(
                                  '/batches/${widget.batchId}/pay-monthly-fee',
                                  data: {
                                    'payment_method': isDirectTeacherPay ? selectedMethod : 'wallet',
                                    'payment_month': targetMonth,
                                    'transaction_id': isDirectTeacherPay ? trxController.text.trim() : 'WALLET_${DateTime.now().millisecondsSinceEpoch}',
                                  },
                                );

                                if (!context.mounted) return;

                                if (res.data['success'] == true) {
                                  if (modalCtx.mounted) {
                                    navigator.pop();
                                  }
                                  AppDialog.showTopNotification(
                                    context: context,
                                    title: 'ফি পরিশোধ সম্পন্ন',
                                    message: res.data['message'] ?? 'মাসিক ফি পরিশোধ সফলভাবে সম্পন্ন হয়েছে!',
                                    isSuccess: true,
                                  );
                                  _fetchWorkspace();
                                  _fetchPayments();
                                } else {
                                  AppDialog.showTopNotification(
                                    context: context,
                                    title: 'ফি পরিশোধ ব্যর্থ হয়েছে',
                                    message: res.data['message'] ?? 'পেমেন্ট অথবা ফি পরিশোধ প্রক্রিয়াকরণে সমস্যা হয়েছে।',
                                    isError: true,
                                  );
                                }
                              } catch (e) {
                                if (!context.mounted) return;
                                String errMsg = 'পেমেন্ট প্রক্রিয়াকরণে সমস্যা হয়েছে।';
                                if (e is DioException && e.response?.data is Map) {
                                  errMsg = (e.response?.data['message'] ?? errMsg).toString();
                                }
                                AppDialog.showTopNotification(
                                  context: context,
                                  title: 'ফি পরিশোধ ব্যর্থ',
                                  message: errMsg,
                                  isError: true,
                                );
                              } finally {
                                if (modalCtx.mounted) {
                                  setModalState(() => isSubmitting = false);
                                }
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 44),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: isSubmitting
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : Text(
                              isDirectTeacherPay ? 'ফি পরিশোধের তথ্য সাবমিট করুন' : 'ওয়ালেট থেকে ফি পরিশোধ করুন',
                              style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildEmptyPlaceholder(String text) {
    return Container(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          children: [
            const Icon(Icons.inbox_rounded, size: 36, color: Colors.grey),
            const SizedBox(height: 6),
            Text(text, style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  Widget _buildTeacherPaymentTile(dynamic item, BuildContext ctx, bool isDark) {
    if (item is! Map) return const SizedBox.shrink();
    final m = item;
    final provider = (m['provider'] ?? m['method'] ?? 'বিকাশ').toString();
    final number = (m['number'] ?? m['phone'] ?? m['bank_account'] ?? '').toString();
    final type = (m['type'] ?? 'Personal').toString();
    final isBank = type.toLowerCase() == 'bank' || provider.contains('ব্যাংক') || provider.toLowerCase().contains('bank');
    final bankName = (m['bank_name'] ?? '').toString();
    final bankBranch = (m['bank_branch'] ?? '').toString();

    Color accent = const Color(0xFFE2136E);
    if (provider.contains('নগদ') || provider.toLowerCase().contains('nagad')) accent = const Color(0xFFF7931E);
    if (provider.contains('রকেট') || provider.toLowerCase().contains('rocket')) accent = const Color(0xFF0284C7);
    if (isBank) accent = const Color(0xFF0F766E);

    return Container(
      margin: const EdgeInsets.only(top: 5),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: accent.withValues(alpha: 0.35), width: 0.8),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              isBank ? 'Bank' : provider,
              style: AppTheme.bnStyle(fontSize: 10, fontWeight: FontWeight.bold, color: accent),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isBank && bankName.isNotEmpty)
                  Text(
                    bankName,
                    style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                Row(
                  children: [
                    if (isBank)
                      Text('হিসাব: ', style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey)),
                    Text(
                      number,
                      style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: accent),
                    ),
                    if (isBank && bankBranch.isNotEmpty)
                      Expanded(
                        child: Text(
                          ' ($bankBranch)',
                          style: AppTheme.bnStyle(fontSize: 9.5, color: Colors.grey),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (number.isNotEmpty)
            InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: number));
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    content: Text(isBank ? 'ব্যাংক একাউন্ট নম্বর ($number) কপি করা হয়েছে' : '$provider নম্বর ($number) কপি করা হয়েছে'),
                    duration: const Duration(seconds: 1),
                    backgroundColor: accent,
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text('কপি', style: AppTheme.bnStyle(fontSize: 10, fontWeight: FontWeight.bold, color: accent)),
              ),
            ),
        ],
      ),
    );
  }
}