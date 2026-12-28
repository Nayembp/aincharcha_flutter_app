import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../providers/exam_provider.dart';
import '../../providers/theme_provider.dart';
import 'answer_sheet_screen.dart';
import 'exam_result_screen.dart';

class McqExamScreen extends StatefulWidget {
  final int? batchId;
  final int? examId;
  final bool isModelTest;

  const McqExamScreen({
    super.key,
    this.batchId,
    this.examId,
    this.isModelTest = false,
  });

  @override
  State<McqExamScreen> createState() => _McqExamScreenState();
}

class _McqExamScreenState extends State<McqExamScreen> with TickerProviderStateMixin {
  bool _hasTriggeredTimeoutDialog = false;
  bool _omrModeEnabled = true; // Feature toggle for OMR real-time filling
  int? _animatingQId;
  int? _animatingOptIndex;
  late AnimationController _omrController;
  late Animation<double> _omrAnimation;

  @override
  void initState() {
    super.initState();
    _omrController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200), // 1.2s to fill
    );
    _omrAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(
      parent: _omrController,
      curve: Curves.linear,
    ));

    _omrController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (_animatingQId != null && _animatingOptIndex != null) {
          final prov = Provider.of<ExamProvider>(context, listen: false);
          prov.selectAnswer(_animatingQId!, _animatingOptIndex!);
        }
        setState(() {
          _animatingQId = null;
          _animatingOptIndex = null;
        });
        _omrController.reset();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final examProv = Provider.of<ExamProvider>(context, listen: false);
      if (widget.isModelTest) {
        // Already initialized via startModelTestSession
      } else if (widget.batchId != null && widget.examId != null) {
        examProv.startBatchExam(widget.batchId!, widget.examId!);
      } else if (widget.examId != null) {
        examProv.startGlobalLiveExam(widget.examId!).then((res) {
          if (res is Map && res['already_attempted'] == true && mounted) {
            _showAlreadyAttemptedDialog(Map<String, dynamic>.from(res));
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _omrController.dispose();
    super.dispose();
  }

  void _showAlreadyAttemptedDialog(Map<String, dynamic> data) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.info_outline_rounded, color: Colors.orange, size: 22),
            const SizedBox(width: 8),
            Text('পরীক্ষায় পূর্বে অংশ নিয়েছেন', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          data['message'] ?? 'আপনি ইতিমধ্যে এই পরীক্ষায় অংশ নিয়েছেন। একই পরীক্ষায় একাধিকবার অংশ নেওয়া যাবে না।',
          style: AppTheme.bnStyle(fontSize: 12),
        ),
        actions: [
          if (data['result_id'] != null)
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AnswerSheetScreen(resultId: data['result_id'] as int),
                  ),
                );
              },
              child: const Text('উত্তরপত্র দেখুন'),
            ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text('ঠিক আছে'),
          ),
        ],
      ),
    );
  }

  void _checkTimeUp(ExamProvider examProvider) {
    if (examProvider.isTimeUp && !_hasTriggeredTimeoutDialog && mounted) {
      _hasTriggeredTimeoutDialog = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.alarm_on_rounded, color: AppColors.error, size: 22),
                const SizedBox(width: 8),
                Text('সময় শেষ!', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.error)),
              ],
            ),
            content: Text(
              'পরীক্ষার নির্ধারিত সময় শেষ হয়ে গেছে। আপনার দেওয়া উত্তরগুলো জমা দিতে নিচে কনফার্ম করুন।',
              style: AppTheme.bnStyle(fontSize: 12.5),
            ),
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: () {
                  Navigator.pop(ctx);
                  _performSubmission();
                },
                child: const Text('উত্তরপত্র কনফার্ম ও জমা দিন'),
              ),
            ],
          ),
        );
      });
    }
  }

  Future<void> _confirmAndSubmit() async {
    final examProvider = Provider.of<ExamProvider>(context, listen: false);
    final totalQ = examProvider.questions.length;
    final answered = examProvider.selectedAnswers.length;
    final skipped = totalQ - answered;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('উত্তরপত্র জমা দেবেন?', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'আপনি মোট ${BnFormatter.toBn(totalQ)} টি প্রশ্নের মধ্যে ${BnFormatter.toBn(answered)} টির উত্তর দিয়েছেন এবং ${BnFormatter.toBn(skipped)} টি ছেড়ে দিয়েছেন।',
              style: AppTheme.bnStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            Text(
              'আপনি কি নিশ্চিতভাবে আপনার উত্তরপত্র সাবমিট করতে চান?',
              style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.primary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('না, আরও চেক করব'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('হ্যাঁ, জমা দিন'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _performSubmission();
    }
  }

  Future<void> _performSubmission() async {
    final examProvider = Provider.of<ExamProvider>(context, listen: false);

    if (widget.isModelTest) {
      final res = await examProvider.submitModelTest();
      if (res != null && mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const ExamResultScreen()),
        );
      }
    } else if (widget.batchId != null && widget.examId != null) {
      final ok = await examProvider.submitBatchMcqExam(widget.batchId!, widget.examId!);
      if (ok && mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const ExamResultScreen()),
        );
      }
    } else if (widget.examId != null) {
      final res = await examProvider.submitGlobalLiveExam(widget.examId!);
      if (res != null && mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const ExamResultScreen()),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final examProvider = Provider.of<ExamProvider>(context);
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;

    _checkTimeUp(examProvider);

    if (examProvider.isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final exam = examProvider.currentExam;
    final questions = examProvider.questions;

    if (exam == null || questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('MCQ পরীক্ষা')),
        body: Center(
          child: Text('কোনো প্রশ্ন লোড করা যায়নি।', style: AppTheme.bnStyle(fontSize: 13, color: Colors.grey)),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final exit = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('পরীক্ষা ত্যাগ করবেন?', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            content: Text(
              'মাঝপথে ত্যাগ করলে আপনার উত্তরপত্র স্বয়ংক্রিয়ভাবে জমা হবে না এবং পরীক্ষা বাতিল গণ্য হতে পারে।',
              style: AppTheme.bnStyle(fontSize: 12.5),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('পরীক্ষায় থাকুন'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('বের হয়ে যান'),
              ),
            ],
          ),
        );
        if (exit == true && context.mounted) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
        appBar: AppBar(
          title: Text(exam.name, style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          actions: [
            // OMR Toggle
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('রিয়েল টাইম OMR', style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey)),
                Transform.scale(
                  scale: 0.75,
                  child: Switch(
                    value: _omrModeEnabled,
                    onChanged: (val) {
                      setState(() {
                        _omrModeEnabled = val;
                        if (!val && _omrController.isAnimating) {
                          _omrController.stop();
                          final qId = _animatingQId;
                          final oIdx = _animatingOptIndex;
                          _animatingQId = null;
                          _animatingOptIndex = null;
                          if (qId != null && oIdx != null) {
                            examProvider.selectAnswer(qId, oIdx);
                          }
                        }
                      });
                    },
                    activeThumbColor: AppColors.primary,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Column(
          children: [
            // Status bar: total questions, timer, and answered counter
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('মোট প্রশ্ন', style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey)),
                      Text(
                        '${BnFormatter.toBn(questions.length)} টি',
                        style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  
                  // Centered Timer
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: examProvider.remainingSeconds < 300
                          ? Colors.red.withValues(alpha: 0.12)
                          : AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: examProvider.remainingSeconds < 300 ? Colors.red : AppColors.primary,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.timer_outlined,
                          color: examProvider.remainingSeconds < 300 ? Colors.red : AppColors.primary,
                          size: 16,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          BnFormatter.toBnTimer(examProvider.remainingSeconds),
                          style: AppTheme.bnStyle(
                            color: examProvider.remainingSeconds < 300 ? Colors.red : AppColors.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('উত্তর দেওয়া হয়েছে', style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey)),
                      Text(
                        '${BnFormatter.toBn(examProvider.selectedAnswers.length)} টি',
                        style: AppTheme.bnStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Vertical Stack of Questions (Below each other, like practice MCQs)
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
                itemCount: questions.length + 1, // +1 for the submit button card at bottom
                itemBuilder: (ctx, index) {
                  if (index == questions.length) {
                    // Bottom Submit Section
                    return Container(
                      margin: const EdgeInsets.symmetric(vertical: 16),
                      child: ElevatedButton.icon(
                        onPressed: examProvider.isSubmitting ? null : _confirmAndSubmit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: examProvider.isSubmitting
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                            : const Icon(Icons.check_circle_rounded, size: 20),
                        label: Text(
                          examProvider.isSubmitting ? 'উত্তরপত্র জমা হচ্ছে...' : 'উত্তরপত্র সাবমিট করুন',
                          style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                    );
                  }

                  final q = questions[index];
                  final selectedOpt = examProvider.selectedAnswers[q.id];

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${BnFormatter.toBn(index + 1)}.',
                                style: AppTheme.bnStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                q.question,
                                style: AppTheme.bnStyle(
                                  fontSize: 16.0,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // 4 Options
                        _buildOption(q.id, 1, q.option1, selectedOpt, examProvider, isDark),
                        _buildOption(q.id, 2, q.option2, selectedOpt, examProvider, isDark),
                        _buildOption(q.id, 3, q.option3, selectedOpt, examProvider, isDark),
                        _buildOption(q.id, 4, q.option4, selectedOpt, examProvider, isDark),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOption(int questionId, int optIndex, String optText, int? selectedOption, ExamProvider provider, bool isDark) {
    if (optText.trim().isEmpty) return const SizedBox.shrink();

    final isSelected = selectedOption == optIndex;
    final prefix = optIndex == 1 ? 'ক' : (optIndex == 2 ? 'খ' : (optIndex == 3 ? 'গ' : 'ঘ'));

    Color bgColor = isSelected
        ? AppColors.primary.withValues(alpha: 0.12)
        : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC));
    Color borderColor = isSelected
        ? AppColors.primary
        : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder);
    Color textColor = isSelected
        ? AppColors.primary
        : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary);

    final bool isAnimatingThis = _animatingQId == questionId && _animatingOptIndex == optIndex;
    // OMR Mode rule: If any option is already selected and OMR mode is ON, block further changes for this question
    final bool isAlreadyFilledInOmrMode = _omrModeEnabled && selectedOption != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: GestureDetector(
        onTapDown: (_) {
          if (provider.isTimeUp) return;
          if (isAlreadyFilledInOmrMode && !isSelected) {
            ScaffoldMessenger.of(context).clearSnackBars();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('রিয়েল OMR চালু আছে। টপবারে দেখুন।', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
                    Text('রিয়েল পরীক্ষায় বৃত্ত ভরাট করলে তা আর পরিবর্তন করা যায় না।', style: AppTheme.bnStyle(fontSize: 11, color: Colors.white70)),
                  ],
                ),
                backgroundColor: const Color(0xFFD97706),
                duration: const Duration(seconds: 3),
                behavior: SnackBarBehavior.floating,
              ),
            );
            return;
          }
          if (isSelected) return;
          
          if (!_omrModeEnabled) {
            provider.selectAnswer(questionId, optIndex);
            return;
          }
          // Start OMR Fill Animation
          setState(() {
            _animatingQId = questionId;
            _animatingOptIndex = optIndex;
          });
          _omrController.forward(from: 0.0);
        },
        onTapUp: (_) {
          if (_omrModeEnabled && isAnimatingThis && _omrController.status != AnimationStatus.completed) {
            _omrController.stop();
            setState(() {
              _animatingQId = null;
              _animatingOptIndex = null;
            });
          }
        },
        onTapCancel: () {
          if (_omrModeEnabled && isAnimatingThis && _omrController.status != AnimationStatus.completed) {
            _omrController.stop();
            setState(() {
              _animatingQId = null;
              _animatingOptIndex = null;
            });
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: borderColor, width: isSelected ? 1.2 : 0.8),
          ),
          child: Row(
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.primary : (isDark ? Colors.black26 : Colors.white),
                      shape: BoxShape.circle,
                      border: Border.all(color: borderColor, width: 0.8),
                    ),
                    child: Center(
                      child: Text(
                        prefix,
                        style: AppTheme.bnStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: isSelected ? Colors.white : textColor,
                        ),
                      ),
                    ),
                  ),
                  if (isAnimatingThis)
                    SizedBox(
                      width: 26,
                      height: 26,
                      child: AnimatedBuilder(
                        animation: _omrAnimation,
                        builder: (context, child) {
                          return CircularProgressIndicator(
                            value: _omrAnimation.value,
                            strokeWidth: 3,
                            color: AppColors.primary,
                            backgroundColor: Colors.transparent,
                          );
                        },
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  optText,
                  style: AppTheme.bnStyle(
                    fontSize: 15.0,
                    color: textColor,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
              if (isSelected)
                Icon(Icons.check_circle_rounded, size: 16, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}