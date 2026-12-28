import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/exam_model.dart';
import '../../../providers/exam_provider.dart';
import '../../exams/mcq_exam_screen.dart';

/// Scoped live exam banner using Selector so ExamProvider updates
/// only rebuild this banner rather than the entire HomeScreen.
class HomeLiveExamBanner extends StatelessWidget {
  const HomeLiveExamBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Selector<ExamProvider, List<ExamModel>>(
      selector: (_, prov) => prov.centralLiveExams,
      builder: (context, liveExams, _) {
        if (liveExams.isEmpty) return const SizedBox.shrink();

        final firstExam = liveExams.first;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(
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
                  color: Colors.red.withValues(alpha: 0.25),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                const Icon(Icons.sensors_rounded, color: Colors.white, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'লাইভ পরীক্ষা চলমান!',
                        style: AppTheme.bnStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                      Text(
                        firstExam.name.isNotEmpty ? firstExam.name : 'কেন্দ্রীয় মডেল টেস্ট',
                        style: AppTheme.bnStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => McqExamScreen(examId: firstExam.id),
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.red.shade800,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: Text(
                    'অংশ নিন',
                    style: AppTheme.bnStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                      color: Colors.red.shade800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
