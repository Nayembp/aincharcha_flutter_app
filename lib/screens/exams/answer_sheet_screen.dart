import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_html_view.dart';
import '../../providers/theme_provider.dart';

class AnswerSheetScreen extends StatefulWidget {
  final int? resultId;
  final int? examId;
  final bool isArchive;
  final String? examTitle;
  final List<dynamic>? initialAnswerSheet;
  final Map<String, dynamic>? initialResultData;

  const AnswerSheetScreen({
    super.key,
    this.resultId,
    this.examId,
    this.isArchive = false,
    this.examTitle,
    this.initialAnswerSheet,
    this.initialResultData,
  });

  @override
  State<AnswerSheetScreen> createState() => _AnswerSheetScreenState();
}

class _AnswerSheetScreenState extends State<AnswerSheetScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _resultData;
  String? _serverExamName;
  List<dynamic> _answerSheet = [];
  bool _isArchiveMode = false;

  @override
  void initState() {
    super.initState();
    _isArchiveMode = widget.isArchive;

    if (widget.initialAnswerSheet != null && widget.initialAnswerSheet!.isNotEmpty) {
      _answerSheet = widget.initialAnswerSheet!;
      _resultData = widget.initialResultData;
      _isLoading = false;
    } else {
      _fetchAnswerSheet();
    }
  }

  Future<void> _fetchAnswerSheet() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final targetId = widget.resultId ?? widget.examId;
      if (targetId == null) {
        setState(() {
          _errorMessage = 'উত্তরপত্রের আইডি পাওয়া যায়নি।';
          _isLoading = false;
        });
        return;
      }

      final res = await ApiClient.dio.get('/exams/answer-sheet/$targetId');
      if (res.data['success'] == true) {
        setState(() {
          _resultData = res.data['result'];
          _serverExamName = res.data['exam_name'];
          _answerSheet = res.data['answer_sheet'] as List? ?? [];
          if (res.data['is_archive'] == true) {
            _isArchiveMode = true;
          }
        });
      } else {
        setState(() {
          _errorMessage = res.data['message'] ?? 'উত্তরপত্র লোড করা যায়নি।';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'উত্তরপত্র লোড করতে সমস্যা হয়েছে। ইন্টারনেট সংযোগ চেক করুন।';
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;

    final title = widget.examTitle ?? _serverExamName ?? (_isArchiveMode ? 'প্রশ্নব্যাংক সমাধান ও উত্তরপত্র' : 'মডেল টেস্ট উত্তরপত্র');
    final score = BnFormatter.parseDouble(_resultData?['score']);
    final isPassed = _resultData?['is_passed'] == true || score >= 30.0;
    final correct = _resultData?['correct_answers'] ?? 0;
    final incorrect = _resultData?['incorrect_answers'] ?? 0;
    final notAnswered = _resultData?['not_answered'] ?? 0;
    final total = _resultData?['total_questions'] ?? _answerSheet.length;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        title: Text(
          title,
          style: AppTheme.bnStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: Stack(
        children: [
          if (_isLoading)
            const Center(child: CircularProgressIndicator())
          else if (_errorMessage != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error),
                    const SizedBox(height: 12),
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: AppTheme.bnStyle(fontSize: 13, color: Colors.grey),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: _fetchAnswerSheet,
                      child: const Text('পুনরায় চেষ্টা করুন'),
                    ),
                  ],
                ),
              ),
            )
          else if (_answerSheet.isEmpty)
            Center(
              child: Text(
                'এই পরীক্ষার কোনো প্রশ্ন বা উত্তরপত্র পাওয়া যায়নি।',
                style: AppTheme.bnStyle(fontSize: 13, color: Colors.grey),
              ),
            )
          else
            ListView(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 80),
              children: [
                // 1. Summary Card
                if (_isArchiveMode || _resultData == null || _resultData!['id'] == null)
                  // Archive / Official Solution Paper Banner
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF0284C7).withValues(alpha: 0.4),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.blue.withValues(alpha: 0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0284C7).withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.assignment_turned_in_rounded, size: 24, color: Color(0xFF0284C7)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'অফিসিয়াল প্রশ্নপত্র ও সমাধান',
                                style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'সর্বমোট ${BnFormatter.toBn(_answerSheet.length)}টি প্রশ্নের সঠিক উত্তর ও তথ্যসূত্র সহ নির্ভুল ব্যাখ্যা।',
                                style: AppTheme.bnStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  // Student Personal Result Banner
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isPassed ? const Color(0xFF059669) : const Color(0xFFDC2626),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (isPassed ? Colors.green : Colors.red).withValues(alpha: 0.08),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'প্রাপ্ত মোট স্কোর',
                                  style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey),
                                ),
                                Text(
                                  '${BnFormatter.toBn(score)} / ${BnFormatter.toBn(total)}',
                                  style: AppTheme.bnStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: isPassed ? const Color(0xFF059669) : const Color(0xFFDC2626),
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: (isPassed ? const Color(0xFF059669) : const Color(0xFFDC2626)).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                isPassed ? 'উত্তীর্ণ (Passed)' : 'অনুরূপ ফলাফল (Failed)',
                                style: AppTheme.bnStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isPassed ? const Color(0xFF059669) : const Color(0xFFDC2626),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const Divider(height: 1),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _buildStatItem('সঠিক উত্তর', correct, const Color(0xFF059669)),
                            _buildStatItem('ভুল উত্তর', incorrect, const Color(0xFFDC2626)),
                            _buildStatItem('ছেড়ে দেওয়া', notAnswered, Colors.grey),
                          ],
                        ),
                      ],
                    ),
                  ),

                // 2. Question Items with Detailed Explanations
                ...List.generate(_answerSheet.length, (idx) {
                  return _buildQuestionCard(idx + 1, _answerSheet[idx], isDark);
                }),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, dynamic count, Color color) {
    return Column(
      children: [
        Text(
          BnFormatter.toBn(count ?? 0),
          style: AppTheme.bnStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
        ),
        Text(label, style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey)),
      ],
    );
  }

  Widget _buildQuestionCard(int index, dynamic item, bool isDark) {
    final question = item['question'] ?? '';
    final opt1 = item['option_1'] ?? '';
    final opt2 = item['option_2'] ?? '';
    final opt3 = item['option_3'] ?? '';
    final opt4 = item['option_4'] ?? '';
    final correctAns = (item['correct_answer'] ?? '1').toString().trim();
    final userAns = item['user_answer']?.toString().trim();
    final isCorrect = item['is_correct'] == true || (userAns != null && userAns == correctAns);
    final explanation = (item['explanation'] ?? '').toString().trim();

    Color cardBorder = isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder;
    if (_isArchiveMode || userAns == null) {
      cardBorder = isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder;
    } else if (isCorrect) {
      cardBorder = const Color(0xFF059669).withValues(alpha: 0.5);
    } else {
      cardBorder = const Color(0xFFDC2626).withValues(alpha: 0.5);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cardBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: (_isArchiveMode || userAns == null
                          ? AppColors.primary
                          : (isCorrect ? const Color(0xFF059669) : const Color(0xFFDC2626)))
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '${BnFormatter.toBn(index)}.',
                  style: AppTheme.bnStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: _isArchiveMode || userAns == null
                        ? AppColors.primary
                        : (isCorrect ? const Color(0xFF059669) : const Color(0xFFDC2626)),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  question,
                  style: AppTheme.bnStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    height: 1.45,
                  ),
                ),
              ),
              if (!_isArchiveMode) ...[
                if (userAns == null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text('ছেড়ে দেওয়া', style: AppTheme.bnStyle(fontSize: 10.0, color: Colors.grey)),
                  )
                else if (isCorrect)
                  const Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFF059669))
                else
                  const Icon(Icons.cancel_rounded, size: 16, color: Color(0xFFDC2626)),
              ],
            ],
          ),
          const SizedBox(height: 8),

          _buildAnswerOption('1', opt1, userAns, correctAns, isDark),
          _buildAnswerOption('2', opt2, userAns, correctAns, isDark),
          _buildAnswerOption('3', opt3, userAns, correctAns, isDark),
          _buildAnswerOption('4', opt4, userAns, correctAns, isDark),

          if (explanation.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isDark ? AppColors.darkCardBorder : Colors.green.shade100,
                  width: 0.8,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.lightbulb_outline_rounded, size: 12, color: AppColors.success),
                      const SizedBox(width: 4),
                      Text(
                        'ব্যাখ্যা ও তথ্যসূত্র:',
                        style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: AppColors.success),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  AppHtmlView(
                    html: explanation,
                    isDark: isDark,
                    fontSize: 16.0,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAnswerOption(String key, String text, String? userAns, String correctAns, bool isDark) {
    if (text.isEmpty) return const SizedBox.shrink();

    final isCorrectOption = key == correctAns;
    final isSelectedByUser = key == userAns;

    Color bgColor = isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC);
    Color borderColor = isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder;
    Color textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    if (isCorrectOption) {
      bgColor = const Color(0xFF059669).withValues(alpha: 0.12);
      borderColor = const Color(0xFF059669);
      textColor = const Color(0xFF059669);
    } else if (isSelectedByUser && !isCorrectOption) {
      bgColor = const Color(0xFFDC2626).withValues(alpha: 0.12);
      borderColor = const Color(0xFFDC2626);
      textColor = const Color(0xFFDC2626);
    }

    final prefix = key == '1' ? 'ক' : (key == '2' ? 'খ' : (key == '3' ? 'গ' : 'ঘ'));

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: borderColor, width: 0.8),
        ),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: isCorrectOption
                    ? const Color(0xFF059669)
                    : (isSelectedByUser ? const Color(0xFFDC2626) : (isDark ? Colors.black26 : Colors.white)),
                shape: BoxShape.circle,
                border: Border.all(color: borderColor, width: 0.8),
              ),
              child: Center(
                child: Text(
                  prefix,
                  style: AppTheme.bnStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    color: isCorrectOption || isSelectedByUser ? Colors.white : textColor,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: AppTheme.bnStyle(
                  fontSize: 11.5,
                  color: textColor,
                  fontWeight: isCorrectOption || isSelectedByUser ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
            if (isCorrectOption)
              Text('(সঠিক উত্তর)', style: AppTheme.bnStyle(fontSize: 10, color: const Color(0xFF059669), fontWeight: FontWeight.bold))
            else if (isSelectedByUser)
              Text('(আপনার উত্তর)', style: AppTheme.bnStyle(fontSize: 10, color: const Color(0xFFDC2626), fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}
