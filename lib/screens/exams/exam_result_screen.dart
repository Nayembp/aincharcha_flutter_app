import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../providers/exam_provider.dart';
import '../../providers/theme_provider.dart';
import 'answer_sheet_screen.dart';

class ExamResultScreen extends StatelessWidget {
  const ExamResultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final examProvider = Provider.of<ExamProvider>(context);
    final result = examProvider.lastResult ?? {};

    final score = BnFormatter.parseDouble(result['score']);
    final isPassed = result['is_passed'] == true || score >= 30.0;
    final totalQ = result['total_questions'] ?? 0;
    final correct = result['correct_answers'] ?? result['total_correct'] ?? 0;
    final wrong = result['incorrect_answers'] ?? result['total_incorrect'] ?? 0;
    final notAnswered = result['not_answered'] ?? (totalQ - (correct + wrong));
    final resultId = result['result_id'] as int? ?? (result['id'] as int? ?? 0);

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        title: Text('পরীক্ষার ফলাফল', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              // Trophy / Alert Icon
              Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: (isPassed ? const Color(0xFF059669) : const Color(0xFFDC2626)).withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Icon(
                      isPassed ? Icons.emoji_events_rounded : Icons.sentiment_dissatisfied_rounded,
                      size: 42,
                      color: isPassed ? const Color(0xFF059669) : const Color(0xFFDC2626),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                isPassed ? 'অভিনন্দন! আপনি উত্তীর্ণ হয়েছেন' : 'দুঃখিত! আপনি উত্তীর্ণ হতে পারেননি',
                textAlign: TextAlign.center,
                style: AppTheme.bnStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isPassed ? const Color(0xFF059669) : const Color(0xFFDC2626),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'পুলিশ পদোন্নতি প্রিলিমিনারি পাস মার্ক ৩০.০০',
                textAlign: TextAlign.center,
                style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.grey),
              ),
              const SizedBox(height: 16),

              // Main Score & Result Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isPassed ? const Color(0xFF059669) : const Color(0xFFDC2626),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (isPassed ? Colors.green : Colors.red).withValues(alpha: 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(
                        color: isPassed ? const Color(0xFF059669) : const Color(0xFFDC2626),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isPassed ? 'Pass (উত্তীর্ণ)' : 'Fail (অকৃতকার্য)',
                        style: AppTheme.bnStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'প্রাপ্ত নম্বর',
                      style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      BnFormatter.toBn(score),
                      style: AppTheme.bnStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: isPassed ? const Color(0xFF059669) : const Color(0xFFDC2626),
                      ),
                    ),
                    const Divider(height: 24),

                    // 4 Stat Items Grid
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _statItem('মোট প্রশ্ন', BnFormatter.toBn(totalQ), Colors.grey),
                        _statItem('সঠিক উত্তর', BnFormatter.toBn(correct), const Color(0xFF059669)),
                        _statItem('ভুল উত্তর', BnFormatter.toBn(wrong), const Color(0xFFDC2626)),
                        _statItem('ছেড়ে দেওয়া', BnFormatter.toBn(notAnswered), Colors.orange),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // View Answer Sheet Button
              ElevatedButton.icon(
                onPressed: () {
                  final inMemorySheet = examProvider.buildAnswerSheetForCurrentQuestions();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AnswerSheetScreen(
                        resultId: resultId > 0 ? resultId : null,
                        initialAnswerSheet: inMemorySheet.isNotEmpty ? inMemorySheet : null,
                        initialResultData: result,
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.description_rounded, size: 18),
                label: Text(
                  'উত্তরপত্র দেখুন (বিস্তারিত সমাধান সহ)',
                  style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
              const SizedBox(height: 10),

              // Back to Hub Button
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.arrow_back_rounded, size: 16),
                label: Text(
                  'মডেল টেস্ট হাবে ফিরে যান',
                  style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: AppTheme.bnStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
        const SizedBox(height: 2),
        Text(label, style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey)),
      ],
    );
  }
}