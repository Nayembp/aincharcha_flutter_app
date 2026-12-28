import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_html_view.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/app_top_bar.dart';

class WrittenExamResultScreen extends StatefulWidget {
  final int batchId;
  final int examId;
  final String examTitle;
  final int? submissionId;
  final String? studentName;

  const WrittenExamResultScreen({
    super.key,
    required this.batchId,
    required this.examId,
    required this.examTitle,
    this.submissionId,
    this.studentName,
  });

  @override
  State<WrittenExamResultScreen> createState() => _WrittenExamResultScreenState();
}

class _WrittenExamResultScreenState extends State<WrittenExamResultScreen> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _examData;
  Map<String, dynamic>? _submissionData;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _fetchWrittenResult();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchWrittenResult() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final endpoint = widget.submissionId != null
          ? ApiEndpoints.batchWrittenSubmission(widget.batchId, widget.submissionId!)
          : '/batches/${widget.batchId}/exams/${widget.examId}/written-result';

      final res = await ApiClient.dio.get(endpoint);
      if (res.data['success'] == true) {
        setState(() {
          _examData = res.data['exam'];
          _submissionData = res.data['submission'];
        });
      } else {
        setState(() {
          _errorMessage = res.data['message'] ?? 'লিখিত পরীক্ষার ফলাফল পাওয়া যায়নি।';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'ফলাফল লোড করতে সমস্যা হয়েছে। ইন্টারনেট সংযোগ চেক করুন।';
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppTopBar(
        title: widget.studentName != null ? '${widget.studentName} - খাতা ও মার্কস' : widget.examTitle,
        showBackButton: true,
      ),
      body: Stack(
        children: [
          if (_isLoading)
            const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
          else if (_errorMessage != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error),
                    const SizedBox(height: 12),
                    Text(_errorMessage!, style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      onPressed: _fetchWrittenResult,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: Text('পুনরায় চেষ্টা করুন', style: AppTheme.bnStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
            )
          else
            _buildResultContent(isDark),
        ],
      ),
    );
  }

  Widget _buildResultContent(bool isDark) {
    final totalMarks = BnFormatter.parseDouble(_examData?['total_marks'], 50.0);
    final obtainedMarks = _submissionData?['obtained_marks'] != null ? BnFormatter.parseDouble(_submissionData?['obtained_marks']) : null;
    final status = (_submissionData?['status'] ?? 'submitted').toString();
    final isReviewed = status == 'teacher_reviewed' || status == 'ai_evaluated';
    final teacherComment = _submissionData?['teacher_comment']?.toString();
    final fileUrls = (_submissionData?['file_urls'] as List<dynamic>?) ?? [];

    return NestedScrollView(
      headerSliverBuilder: (context, innerBoxIsScrolled) => [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Score & Evaluation Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isReviewed
                          ? [const Color(0xFF065F46), const Color(0xFF047857)]
                          : [const Color(0xFF92400E), const Color(0xFFB45309)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              isReviewed ? 'মূল্যায়ন সম্পন্ন' : 'খাতা জমা হয়েছে (অপেক্ষমাণ)',
                              style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ),
                          Text(
                            'পূর্ণমান: ${BnFormatter.toBn(totalMarks)}',
                            style: AppTheme.bnStyle(fontSize: 11, color: Colors.white70),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            isReviewed ? BnFormatter.toBn(obtainedMarks ?? 0) : 'মূল্যায়নাধীন',
                            style: AppTheme.bnStyle(
                              fontSize: isReviewed ? 28 : 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          if (isReviewed) ...[
                            const SizedBox(width: 6),
                            Text(
                              '/ ${BnFormatter.toBn(totalMarks)} নম্বর',
                              style: AppTheme.bnStyle(fontSize: 13, color: Colors.white70),
                            ),
                          ],
                        ],
                      ),

                      // Human-Readable Examiner Observation & Feedback (Clean, no AI tokens)
                      _buildEvaluationObservationSection(teacherComment, _submissionData?['ai_feedback']),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // 2. Tab Selector
                Container(
                  height: 38,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    labelColor: Colors.white,
                    unselectedLabelColor: isDark ? Colors.white60 : Colors.black87,
                    labelStyle: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    tabs: [
                      Tab(text: 'খাতার ছবি (${fileUrls.length} পৃষ্ঠা)'),
                      const Tab(text: 'প্রশ্নভিত্তিক মূল্যায়ন'),
                      const Tab(text: 'মডেল সমাধান'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildSubmittedScriptsTab(fileUrls, isDark),
          _buildQuestionEvaluationsTab(isDark),
          _buildQuestionsAndAnswerKeysTab(isDark),
        ],
      ),
    );
  }

  // --- TAB 1: Questions & Model Answers ---
  Widget _buildQuestionsAndAnswerKeysTab(bool isDark) {
    final questions = _examData?['written_questions']?.toString() ?? '';
    final answerKeys = _examData?['written_answer_keys']?.toString() ?? '';
    final rawPdfUrl = _examData?['question_file_url']?.toString();
    final questionFileUrl = rawPdfUrl != null && rawPdfUrl.isNotEmpty ? ApiEndpoints.resolveImageUrl(rawPdfUrl) : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (questionFileUrl != null && questionFileUrl.isNotEmpty) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFFDC2626), size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('অফিসিয়াল প্রশ্নপত্র (PDF)', style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => launchUrl(Uri.parse(questionFileUrl), mode: LaunchMode.externalApplication),
                    icon: const Icon(Icons.open_in_new_rounded, size: 14),
                    label: Text('দেখুন', style: AppTheme.bnStyle(fontSize: 11)),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Question Paper Content
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.help_outline_rounded, size: 16, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Text('লিখিত পরীক্ষার প্রশ্নাবলী', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary)),
                  ],
                ),
                const Divider(height: 16),
                if (questions.isNotEmpty)
                  AppHtmlView(html: questions, isDark: isDark, fontSize: 16.0)
                else
                  Text('প্রশ্নপত্র সংরক্ষিত নেই।', style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),

          // Official Model Answers & Sections
          Container(
            margin: const EdgeInsets.only(bottom: 24),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.verified_rounded, size: 16, color: Color(0xFF059669)),
                    const SizedBox(width: 6),
                    Text('আদর্শ সমাধান ও রেফারেন্স', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: const Color(0xFF059669))),
                  ],
                ),
                const Divider(height: 16),
                if (answerKeys.isNotEmpty)
                  AppHtmlView(html: answerKeys, isDark: isDark, fontSize: 16.0)
                else
                  Text('মডেল সমাধান এখনো প্রকাশিত হয়নি।', style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- TAB 2: Question-by-Question Evaluation ---
  Widget _buildQuestionEvaluationsTab(bool isDark) {
    final questionEvals = (_submissionData?['question_evaluations'] as List<dynamic>?) ?? [];

    if (questionEvals.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.assignment_outlined, size: 48, color: Colors.grey),
              const SizedBox(height: 12),
              Text(
                'প্রশ্নভিত্তিক বিস্তারিত মূল্যায়ন এখনো অন্তর্ভুক্ত করা হয়নি বা সাধারণ মূল্যায়ন করা হয়েছে।',
                textAlign: TextAlign.center,
                style: AppTheme.bnStyle(fontSize: 12.5, color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: questionEvals.length,
      itemBuilder: (ctx, i) {
        final qe = questionEvals[i];
        final qNum = qe['question_number'] ?? (i + 1);
        final qText = (qe['question_text'] ?? '').toString();
        final maxMarks = BnFormatter.parseDouble(qe['max_marks'], 10.0);
        final obtainedMarks = BnFormatter.parseDouble(qe['obtained_marks'], 0.0);
        final mistakes = (qe['mistakes'] ?? qe['feedback'] ?? '').toString();
        final modelAnswer = (qe['model_answer'] ?? '').toString();

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'প্রশ্ন #${BnFormatter.toBn(qNum)}',
                        style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF059669).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFF059669).withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        'প্রাপ্ত: ${BnFormatter.toBn(obtainedMarks)} / ${BnFormatter.toBn(maxMarks)} নম্বর',
                        style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                      ),
                    ),
                  ],
                ),
                if (qText.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    qText,
                    style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ],
                const Divider(height: 18),
                // Mistakes & Feedback Box
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: mistakes.isNotEmpty ? (isDark ? const Color(0xFF451A03) : const Color(0xFFFFFBEB)) : (isDark ? const Color(0xFF064E3B) : const Color(0xFFF0FDF4)),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: mistakes.isNotEmpty ? (isDark ? const Color(0xFFB45309) : const Color(0xFFFDE68A)) : (isDark ? const Color(0xFF059669) : const Color(0xFFBBF7D0)),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        mistakes.isNotEmpty ? Icons.warning_amber_rounded : Icons.check_circle_outline_rounded,
                        size: 16,
                        color: mistakes.isNotEmpty ? const Color(0xFFD97706) : const Color(0xFF059669),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'মূল্যায়ন ও ভুল বিশ্লেষণ:',
                              style: AppTheme.bnStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: mistakes.isNotEmpty ? const Color(0xFFD97706) : const Color(0xFF059669),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              mistakes.isNotEmpty ? mistakes : 'কোনো বিশেষ ভুল চিহ্নিত হয়নি। উত্তর যথাযথ হয়েছে।',
                              style: AppTheme.bnStyle(
                                fontSize: 11.5,
                                color: isDark ? Colors.white70 : Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (modelAnswer.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: isDark ? AppColors.darkCardBorder : Colors.blueGrey.shade100),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.menu_book_rounded, size: 14, color: AppColors.primary),
                            const SizedBox(width: 6),
                            Text(
                              'মডেল উত্তরের মূল পয়েন্ট / ধারা:',
                              style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.primary),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          modelAnswer,
                          style: AppTheme.bnStyle(fontSize: 11, color: isDark ? Colors.white70 : Colors.black87),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // --- TAB 3: Submitted Answer Scripts ---
  Widget _buildSubmittedScriptsTab(List<dynamic> rawFileUrls, bool isDark) {
    if (rawFileUrls.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.description_outlined, size: 48, color: Colors.grey),
              const SizedBox(height: 12),
              Text('কোনো উত্তরপত্রের ফাইল আপলোড করা হয়নি।', style: AppTheme.bnStyle(fontSize: 13, color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 0.75,
      ),
      itemCount: rawFileUrls.length,
      itemBuilder: (ctx, i) {
        final rawUrl = rawFileUrls[i].toString();
        final url = ApiEndpoints.resolveImageUrl(rawUrl);
        final isPdf = url.toLowerCase().contains('.pdf');

        return InkWell(
          onTap: () {
            if (isPdf) {
              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
            } else {
              _showFullScreenImage(url);
            }
          },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (isPdf)
                    Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.picture_as_pdf_rounded, size: 40, color: Color(0xFFDC2626)),
                          const SizedBox(height: 6),
                          Text('PDF স্ক্রিপ্ট', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          Text('ট্যাপ করে দেখুন', style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey)),
                        ],
                      ),
                    )
                  else if (kIsWeb)
                    Image.network(
                      url,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.broken_image_rounded, size: 36, color: Colors.grey),
                            const SizedBox(height: 4),
                            Text('ছবি লোড করা যায়নি', style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey)),
                          ],
                        ),
                      ),
                    )
                  else
                    CachedNetworkImage(
                      imageUrl: url,
                      fit: BoxFit.cover,
                      placeholder: (context, url) => const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      errorWidget: (context, url, error) => Image.network(
                        url,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.broken_image_rounded, size: 36, color: Colors.grey),
                              const SizedBox(height: 4),
                              Text('ছবি দেখা যাচ্ছে না', style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'পৃষ্ঠা ${BnFormatter.toBn(i + 1)}',
                        style: AppTheme.bnStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showFullScreenImage(String imageUrl) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black87,
        insetPadding: const EdgeInsets.all(8),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.contain,
                    placeholder: (context, url) => const Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5)),
                    errorWidget: (context, url, error) => Image.network(imageUrl, fit: BoxFit.contain),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white, size: 24),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEvaluationObservationSection(String? teacherComment, dynamic rawFeedback) {
    if ((teacherComment == null || teacherComment.trim().isEmpty) &&
        (rawFeedback == null || rawFeedback.toString().trim().isEmpty)) {
      return const SizedBox.shrink();
    }

    Map<String, dynamic>? parsedFeedback;
    String? plainTextFeedback;

    if (rawFeedback is Map<String, dynamic>) {
      parsedFeedback = rawFeedback;
    } else if (rawFeedback is String) {
      final trimmed = rawFeedback.trim();
      if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
        try {
          final decoded = jsonDecode(trimmed);
          if (decoded is Map<String, dynamic>) {
            parsedFeedback = decoded;
          }
        } catch (_) {
          plainTextFeedback = trimmed;
        }
      } else {
        plainTextFeedback = trimmed;
      }
    }

    final points = (parsedFeedback?['points_identified'] as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList() ??
        [];
    final missing = (parsedFeedback?['missing_elements'] as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList() ??
        [];
    final generalSummary = parsedFeedback?['evaluation_summary']?.toString().trim() ??
        parsedFeedback?['summary']?.toString().trim() ??
        parsedFeedback?['general_observation']?.toString().trim() ??
        plainTextFeedback;

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.rate_review_rounded, size: 16, color: Colors.amberAccent),
              const SizedBox(width: 6),
              Text(
                'পরীক্ষকের মূল্যায়ন পর্যবেক্ষণ:',
                style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.amberAccent),
              ),
            ],
          ),
          if (teacherComment != null && teacherComment.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(teacherComment.trim(), style: AppTheme.bnStyle(fontSize: 12, color: Colors.white, height: 1.4)),
          ],
          if (generalSummary != null && generalSummary.isNotEmpty && generalSummary != teacherComment) ...[
            const SizedBox(height: 6),
            Text(generalSummary, style: AppTheme.bnStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.9), height: 1.4)),
          ],
          if (points.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('প্রশংসনীয় দিকসমূহ:', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF6EE7B7))),
            const SizedBox(height: 4),
            ...points.map((p) => Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('✓ ', style: TextStyle(color: Color(0xFF6EE7B7), fontSize: 12, fontWeight: FontWeight.bold)),
                      Expanded(child: Text(p, style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.white70, height: 1.35))),
                    ],
                  ),
                )),
          ],
          if (missing.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('উন্নতি ও ঘাটতির ক্ষেত্র:', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFFFDE68A))),
            const SizedBox(height: 4),
            ...missing.map((m) => Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('• ', style: TextStyle(color: Color(0xFFFDE68A), fontSize: 13, fontWeight: FontWeight.bold)),
                      Expanded(child: Text(m, style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.white70, height: 1.35))),
                    ],
                  ),
                )),
          ],
        ],
      ),
    );
  }
}
