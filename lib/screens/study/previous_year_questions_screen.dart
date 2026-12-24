import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../core/widgets/app_html_view.dart';
import '../../providers/theme_provider.dart';

class PreviousYearQuestionsScreen extends StatefulWidget {
  const PreviousYearQuestionsScreen({super.key});

  @override
  State<PreviousYearQuestionsScreen> createState() => _PreviousYearQuestionsScreenState();
}

class _PreviousYearQuestionsScreenState extends State<PreviousYearQuestionsScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  String? _selectedYear;
  String _selectedType = 'all'; // all, mcq, written, tika, comparison
  List<String> _availableYears = [];
  Map<String, dynamic> _counts = {};
  List<dynamic> _mcqs = [];
  List<dynamic> _written = [];
  List<dynamic> _tikas = [];
  List<dynamic> _comparisons = [];

  final Set<int> _revealedAnswers = {};

  @override
  void initState() {
    super.initState();
    _fetchQuestions();
  }

  Future<void> _fetchQuestions() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      String url = '${ApiEndpoints.previousYearsQuestions}?type=$_selectedType';
      if (_selectedYear != null && _selectedYear!.isNotEmpty) {
        url += '&year=$_selectedYear';
      }

      final res = await ApiClient.dio.get(url);
      if (res.data['success'] == true) {
        final yearsRaw = (res.data['available_years'] as List? ?? []);
        final years = yearsRaw.map((y) => y.toString()).toList();

        setState(() {
          _availableYears = years;
          _selectedYear = (_selectedYear != null && _selectedYear!.isNotEmpty)
              ? _selectedYear
              : (res.data['selected_year']?.toString() ?? (_availableYears.isNotEmpty ? _availableYears.first : null));
          _counts = res.data['counts'] ?? {};
          _mcqs = res.data['mcqs'] as List? ?? [];
          _written = res.data['written'] as List? ?? [];
          _tikas = res.data['tikas'] as List? ?? [];
          _comparisons = res.data['comparisons'] as List? ?? [];
        });
      } else {
        setState(() {
          _errorMessage = res.data['message'] ?? 'প্রশ্নব্যাংক লোড করা সম্ভব হয়নি।';
        });
      }
    } catch (_) {
      setState(() {
        _errorMessage = 'ইন্টারনেট সংযোগ বিচ্ছিন্ন। অফলাইনে বিগত সালের প্রশ্ন লোড করা যায়নি।';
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
      appBar: AppBar(
        title: Text(
          'বিগত সালের প্রশ্নব্যাংক ও সমাধান',
          style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, size: 20),
            onPressed: _fetchQuestions,
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. Years Selector Carousel
          if (_availableYears.isNotEmpty)
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _availableYears.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (ctx, i) {
                  final yr = _availableYears[i];
                  final isSel = _selectedYear == yr;
                  return InkWell(
                    onTap: () {
                      setState(() => _selectedYear = yr);
                      _fetchQuestions();
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: isSel ? AppColors.primary : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSel ? AppColors.primary : Colors.grey.shade400,
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          '$yr সাল',
                          style: AppTheme.bnStyle(
                            fontSize: 12,
                            fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                            color: isSel ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

          // 2. Question Types Filter Pills (সব, এমসিকিউ, রচনামূলক, টিকা, পার্থক্য)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : const Color(0xFFF1F5F9),
              border: Border(
                bottom: BorderSide(
                  color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                  width: 0.8,
                ),
              ),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildTypeChip('all', 'সকল (${_counts['total'] ?? 0})', isDark),
                  const SizedBox(width: 6),
                  _buildTypeChip('mcq', 'MCQ (${_counts['mcq'] ?? 0})', isDark),
                  const SizedBox(width: 6),
                  _buildTypeChip('written', 'রচনামূলক (${_counts['written'] ?? 0})', isDark),
                  const SizedBox(width: 6),
                  _buildTypeChip('tika', 'টিকা (${_counts['tika'] ?? 0})', isDark),
                  const SizedBox(width: 6),
                  _buildTypeChip('comparison', 'পার্থক্য (${_counts['comparison'] ?? 0})', isDark),
                ],
              ),
            ),
          ),

          // 3. Question Items Body
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                    ? AppEmptyState(
                        defaultMessage: _errorMessage!,
                        onRetry: _fetchQuestions,
                      )
                    : _buildItemsList(isDark),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeChip(String type, String label, bool isDark) {
    final isSel = _selectedType == type;
    return InkWell(
      onTap: () {
        setState(() => _selectedType = type);
        _fetchQuestions();
      },
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isSel ? const Color(0xFFD97706) : (isDark ? const Color(0xFF0F172A) : Colors.white),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSel ? const Color(0xFFD97706) : Colors.grey.shade300,
            width: 0.8,
          ),
        ),
        child: Text(
          label,
          style: AppTheme.bnStyle(
            fontSize: 11,
            fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
            color: isSel ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
          ),
        ),
      ),
    );
  }

  Widget _buildItemsList(bool isDark) {
    final hasNoData = _mcqs.isEmpty && _written.isEmpty && _tikas.isEmpty && _comparisons.isEmpty;

    if (hasNoData) {
      return AppEmptyState(
        defaultMessage: 'নির্বাচিত বছরের কোনো প্রশ্ন পাওয়া যায়নি। অন্য সাল নির্বাচন করে দেখুন।',
        onRetry: _fetchQuestions,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 80),
      children: [
        // 1. MCQs Section
        if (_mcqs.isNotEmpty) ...[
          _buildSectionHeader('বিগত সালের MCQ প্রশ্নসমূহ', _mcqs.length, const Color(0xFF0284C7)),
          ..._mcqs.asMap().entries.map((entry) {
            return _buildMcqCard(entry.key + 1, entry.value, isDark);
          }),
          const SizedBox(height: 12),
        ],

        // 2. Broad Written Questions Section
        if (_written.isNotEmpty) ...[
          _buildSectionHeader('বিগত সালের রচনামূলক (Broad) প্রশ্ন', _written.length, const Color(0xFF7C3AED)),
          ..._written.asMap().entries.map((entry) {
            return _buildWrittenCard(entry.key + 1, entry.value, isDark);
          }),
          const SizedBox(height: 12),
        ],

        // 3. Tikas Section
        if (_tikas.isNotEmpty) ...[
          _buildSectionHeader('বিগত সালের সংক্ষিপ্ত টিকা', _tikas.length, const Color(0xFF059669)),
          ..._tikas.asMap().entries.map((entry) {
            return _buildTikaCard(entry.key + 1, entry.value, isDark);
          }),
          const SizedBox(height: 12),
        ],

        // 4. Comparisons Section
        if (_comparisons.isNotEmpty) ...[
          _buildSectionHeader('বিগত সালের আইনি পার্থক্য', _comparisons.length, const Color(0xFFD97706)),
          ..._comparisons.asMap().entries.map((entry) {
            return _buildComparisonCard(entry.key + 1, entry.value, isDark);
          }),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildSectionHeader(String title, int count, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(width: 4, height: 16, color: color),
              const SizedBox(width: 8),
              Text(title, style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color)),
            ],
          ),
          Text('${BnFormatter.toBn(count)} টি', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildMcqCard(int index, dynamic q, bool isDark) {
    final qId = q['id'] as int? ?? 0;
    final year = q['exam_year']?.toString() ?? _selectedYear ?? '';
    final isRevealed = _revealedAnswers.contains(qId);
    final correctAns = q['answer']?.toString().trim();
    final note = (q['note'] ?? '').toString().trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${BnFormatter.toBn(index)}.', style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  q['question'] ?? '',
                  style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, height: 1.35),
                ),
              ),
              if (year.isNotEmpty) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text('$year সাল', style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFF0284C7))),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),

          _buildOptionRow('১', q['option_1'], correctAns == '1' || correctAns == 'option_1' || correctAns == 'a', isRevealed, isDark),
          _buildOptionRow('২', q['option_2'], correctAns == '2' || correctAns == 'option_2' || correctAns == 'b', isRevealed, isDark),
          _buildOptionRow('৩', q['option_3'], correctAns == '3' || correctAns == 'option_3' || correctAns == 'c', isRevealed, isDark),
          _buildOptionRow('৪', q['option_4'], correctAns == '4' || correctAns == 'option_4' || correctAns == 'd', isRevealed, isDark),

          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                setState(() {
                  if (isRevealed) {
                    _revealedAnswers.remove(qId);
                  } else {
                    _revealedAnswers.add(qId);
                  }
                });
              },
              icon: Icon(isRevealed ? Icons.visibility_off_rounded : Icons.check_circle_outline_rounded, size: 14),
              label: Text(
                isRevealed ? 'উত্তর লুকান' : 'সঠিক উত্তর দেখুন',
                style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
          ),

          if (isRevealed && note.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.green.shade200, width: 0.6),
              ),
              child: Text(
                'ব্যাখ্যা: $note',
                style: AppTheme.bnStyle(fontSize: 11, color: isDark ? Colors.white70 : const Color(0xFF166534)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOptionRow(String prefix, dynamic optText, bool isCorrect, bool isRevealed, bool isDark) {
    if (optText == null || optText.toString().trim().isEmpty) return const SizedBox.shrink();

    final showCorrect = isRevealed && isCorrect;

    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: showCorrect ? const Color(0xFF059669).withValues(alpha: 0.12) : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: showCorrect ? const Color(0xFF059669) : Colors.grey.withValues(alpha: 0.2),
          width: showCorrect ? 1.2 : 0.6,
        ),
      ),
      child: Row(
        children: [
          Text('$prefix. ', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: showCorrect ? const Color(0xFF059669) : null)),
          Expanded(
            child: Text(
              optText.toString(),
              style: AppTheme.bnStyle(fontSize: 11.5, color: showCorrect ? const Color(0xFF059669) : null),
            ),
          ),
          if (showCorrect) const Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF059669)),
        ],
      ),
    );
  }

  Widget _buildWrittenCard(int index, dynamic w, bool isDark) {
    final year = w['exam_year']?.toString() ?? _selectedYear ?? '';
    final wId = 100000 + (w['id'] as int? ?? 0);
    final isRevealed = _revealedAnswers.contains(wId);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${BnFormatter.toBn(index)}.', style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  w['question'] ?? '',
                  style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, height: 1.35),
                ),
              ),
              if (year.isNotEmpty) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF7C3AED).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text('$year সাল', style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFF7C3AED))),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                setState(() {
                  if (isRevealed) {
                    _revealedAnswers.remove(wId);
                  } else {
                    _revealedAnswers.add(wId);
                  }
                });
              },
              icon: Icon(isRevealed ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 16),
              label: Text(
                isRevealed ? 'উত্তর সংক্ষেপ করুন' : 'বিস্তারিত উত্তর দেখুন',
                style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          if (isRevealed) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
              ),
              child: AppHtmlView(
                html: w['answer'] ?? 'কোনো উত্তর দেওয়া নেই।',
                isDark: isDark,
                fontSize: 11.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTikaCard(int index, dynamic t, bool isDark) {
    final year = t['exam_year']?.toString() ?? _selectedYear ?? '';
    final tId = 200000 + (t['id'] as int? ?? 0);
    final isRevealed = _revealedAnswers.contains(tId);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${BnFormatter.toBn(index)}.', style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  t['question'] ?? '',
                  style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, height: 1.35),
                ),
              ),
              if (year.isNotEmpty) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF059669).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text('$year সাল', style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFF059669))),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                setState(() {
                  if (isRevealed) {
                    _revealedAnswers.remove(tId);
                  } else {
                    _revealedAnswers.add(tId);
                  }
                });
              },
              icon: Icon(isRevealed ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, size: 16),
              label: Text(
                isRevealed ? 'টিকা সংক্ষেপ করুন' : 'টিকার ব্যাখ্যা পড়ুন',
                style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          if (isRevealed) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
              ),
              child: AppHtmlView(
                html: t['answer'] ?? 'কোনো উত্তর নেই।',
                isDark: isDark,
                fontSize: 11.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildComparisonCard(int index, dynamic c, bool isDark) {
    final year = c['exam_year']?.toString() ?? _selectedYear ?? '';
    final details = (c['details'] as List? ?? []);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${BnFormatter.toBn(index)}.', style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  c['question'] ?? 'পার্থক্য',
                  style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, height: 1.35),
                ),
              ),
              if (year.isNotEmpty) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD97706).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text('$year সাল', style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFFD97706))),
                ),
              ],
            ],
          ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...details.map((d) {
              final leftT = d['left_title'] ?? '';
              final rightT = d['right_title'] ?? '';
              final leftP = d['left_points'] ?? '';
              final rightP = d['right_points'] ?? '';

              return Container(
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.grey.withValues(alpha: 0.2)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (leftT.isNotEmpty)
                            Text(leftT, style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary)),
                          Text(leftP, style: AppTheme.bnStyle(fontSize: 10.5)),
                        ],
                      ),
                    ),
                    Container(height: 30, width: 1, color: Colors.grey.withValues(alpha: 0.3), margin: const EdgeInsets.symmetric(horizontal: 6)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (rightT.isNotEmpty)
                            Text(rightT, style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFFD97706))),
                          Text(rightP, style: AppTheme.bnStyle(fontSize: 10.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}
