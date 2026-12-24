import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/app_html_view.dart';
import '../../providers/exam_provider.dart';
import 'written_exam_result_screen.dart';

class WrittenExamScreen extends StatefulWidget {
  final int batchId;
  final int examId;

  const WrittenExamScreen({super.key, required this.batchId, required this.examId});

  @override
  State<WrittenExamScreen> createState() => _WrittenExamScreenState();
}

class _WrittenExamScreenState extends State<WrittenExamScreen> {
  final List<XFile> _capturedFiles = [];
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<ExamProvider>(context, listen: false).startExam(widget.batchId, widget.examId);
    });
  }

  void _snapPhoto() async {
    try {
      final photo = await _picker.pickImage(source: ImageSource.camera, imageQuality: 85);
      if (photo != null) {
        setState(() => _capturedFiles.add(photo));
      }
    } catch (e) {
      if (mounted) {
        AppDialog.showError(
          context: context,
          title: 'ক্যামেরা সমস্যা',
          message: 'ক্যামেরা চালু করতে সমস্যা হয়েছে। আপনার ব্রাউজার বা ডিভাইসের ক্যামেরা পারমিশন চেক করুন।',
        );
      }
    }
  }

  void _pickGallery() async {
    try {
      final images = await _picker.pickMultiImage(imageQuality: 85);
      if (images.isNotEmpty) {
        setState(() => _capturedFiles.addAll(images));
      }
    } catch (e) {
      if (mounted) {
        AppDialog.showError(
          context: context,
          title: 'গ্যালারি সমস্যা',
          message: 'ছবি নির্বাচন করতে সমস্যা হয়েছে। আবার চেষ্টা করুন।',
        );
      }
    }
  }

  void _submitScript() async {
    if (_capturedFiles.isEmpty) {
      AppDialog.showError(
        context: context,
        title: 'ছবি প্রয়োজন',
        message: 'অন্তত একটি পাতার ছবি তুলুন বা গ্যালারি থেকে যোগ করুন!',
      );
      return;
    }

    final examProvider = Provider.of<ExamProvider>(context, listen: false);
    final success = await examProvider.submitWrittenExam(
      batchId: widget.batchId,
      examId: widget.examId,
      files: _capturedFiles,
    );

    if (success && mounted) {
      AppDialog.showSuccess(
        context: context,
        title: 'খাতা জমা হয়েছে',
        message: 'আপনার লিখিত পরীক্ষার খাতা সফলভাবে জমা হয়েছে! শিক্ষক বা এআই দ্রুত পরীক্ষা করে নম্বর প্রকাশ করবেন।',
      );
      Navigator.pop(context);
    } else if (mounted) {
      AppDialog.showError(
        context: context,
        title: 'জমা দেওয়া যায়নি',
        message: examProvider.errorMessage ?? 'খাতা জমা দিতে সমস্যা হয়েছে। অনুগ্রহ করে ইন্টারনেট সংযোগ চেক করে আবার চেষ্টা করুন।',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final examProvider = Provider.of<ExamProvider>(context);
    final exam = examProvider.currentExam;

    return Scaffold(
      appBar: AppBar(
        title: Text('লিখিত পরীক্ষা ও খাতা জমা', style: AppTheme.bnStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
      body: examProvider.isLoading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    exam?.name ?? 'লিখিত পরীক্ষা',
                    style: AppTheme.bnStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),

                  // Question Paper Display
                  Card(
                    elevation: 0,
                    color: Colors.grey.withValues(alpha: 0.08),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: Colors.grey.shade300, width: 0.8),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.description_outlined, color: AppColors.primary, size: 20),
                              const SizedBox(width: 6),
                              Text('লিখিত প্রশ্নাবলি', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                            ],
                          ),
                          const Divider(height: 16),
                          AppHtmlView(
                            html: exam?.writtenQuestions ?? 'কোনো প্রশ্নপত্র দেওয়া হয়নি।',
                            fontSize: 13.5,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  // IF ALREADY SUBMITTED: Display Green Success Card
                  if (examProvider.alreadySubmitted) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF059669).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF059669), width: 1.2),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.check_circle_rounded, color: Color(0xFF059669), size: 48),
                          const SizedBox(height: 10),
                          Text(
                            'উত্তরপত্র সফলভাবে জমা দেওয়া হয়েছে!',
                            style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            examProvider.errorMessage ?? 'আপনি ইতিমধ্যে এই লিখিত পরীক্ষার উত্তরপত্র জমা দিয়েছেন। শিক্ষক খাতা মূল্যায়ন শেষ করলে ফলাফল প্রকাশিত হবে।',
                            textAlign: TextAlign.center,
                            style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey.shade700),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => WrittenExamResultScreen(
                                    batchId: widget.batchId,
                                    examId: widget.examId,
                                    examTitle: exam?.name ?? 'লিখিত পরীক্ষা',
                                  ),
                                ),
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF7C3AED),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            ),
                            icon: const Icon(Icons.rate_review_rounded, color: Colors.white, size: 18),
                            label: Text(
                              'লিখিত ফলাফল ও উত্তরপত্র দেখুন',
                              style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    // Upload Section Header
                    Text(
                      'উত্তরপত্রের ছবি যোগ করুন (খাতার পাতা)',
                      style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),

                    // Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _snapPhoto,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.camera_alt_rounded, size: 18),
                            label: Text('ক্যামেরা দিয়ে ছবি', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickGallery,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.photo_library_rounded, size: 18),
                            label: Text('গ্যালারি থেকে নিন', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Attached images list with thumbnails
                    if (_capturedFiles.isNotEmpty) ...[
                      Text(
                        'মোট নির্বাচিত পাতা: ${BnFormatter.toBn(_capturedFiles.length)}টি',
                        style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey.shade700, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: List.generate(_capturedFiles.length, (idx) {
                          return Stack(
                            children: [
                              Container(
                                width: 84,
                                height: 100,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.primary, width: 1),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(7),
                                  child: FutureBuilder<Uint8List>(
                                    future: _capturedFiles[idx].readAsBytes(),
                                    builder: (context, snapshot) {
                                      if (snapshot.hasData) {
                                        return Image.memory(
                                          snapshot.data!,
                                          fit: BoxFit.cover,
                                          width: 84,
                                          height: 100,
                                        );
                                      }
                                      return Center(
                                        child: Text(
                                          'পাতা ${BnFormatter.toBn(idx + 1)}',
                                          style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: GestureDetector(
                                  onTap: () => setState(() => _capturedFiles.removeAt(idx)),
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(
                                      color: Colors.red,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.close_rounded, size: 14, color: Colors.white),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 2,
                                left: 2,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.6),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  child: Text(
                                    'পৃষ্ঠা ${BnFormatter.toBn(idx + 1)}',
                                    style: AppTheme.bnStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }),
                      ),
                      const SizedBox(height: 24),
                    ],

                    ElevatedButton.icon(
                      onPressed: examProvider.isSubmitting ? null : _submitScript,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        backgroundColor: const Color(0xFF059669),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: examProvider.isSubmitting
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Icon(Icons.cloud_upload_rounded, color: Colors.white),
                      label: Text(
                        examProvider.isSubmitting ? 'খাতা জমা হচ্ছে...' : 'খাতা জমা দিন',
                        style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
