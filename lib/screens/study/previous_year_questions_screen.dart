import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../core/widgets/app_html_view.dart';
import '../../providers/shell_navigation_provider.dart';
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
  String _selectedTrack = 'all'; // all, constable_to_asi, asi_to_si, constable_to_atsi
  String _selectedPaperType = 'all'; // all, written, book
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

  String _bnToEn(String s) {
    const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    var out = s;
    for (int i = 0; i < 10; i++) {
      out = out.replaceAll(bn[i], i.toString());
    }
    return out;
  }

  String _enToBn(String s) {
    const bn = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
    var out = s;
    for (int i = 0; i < 10; i++) {
      out = out.replaceAll(i.toString(), bn[i]);
    }
    return out;
  }

  void _loadFromLocalSyncService() {
    if (!mounted) return;
    final sync = Provider.of<OfflineSyncService>(context, listen: false);
    final yearSet = <String>{};
    final yrRegex = RegExp(r'\b(19\d{2}|20\d{2})\b');

    void collectYears(List<dynamic> items) {
      for (final item in items) {
        final raw = _bnToEn((item['exam_year'] ?? '').toString());
        for (final m in yrRegex.allMatches(raw)) {
          final yr = m.group(1)!;
          if ((int.tryParse(yr) ?? 0) <= 2025) yearSet.add(yr);
        }
      }
    }

    collectYears(sync.practiceMcqs);
    collectYears(sync.broadQuestions);
    collectYears(sync.tikas);
    collectYears(sync.comparisons);

    final years = yearSet.toList()..sort((a, b) => b.compareTo(a));
    final selYr = (_selectedYear != null && _selectedYear!.isNotEmpty)
        ? _bnToEn(_selectedYear!)
        : (years.isNotEmpty ? years.first : null);
    final selYrBn = selYr != null ? _enToBn(selYr) : null;

    bool matches(dynamic item) {
      final rawYr = (item['exam_year'] ?? '').toString();
      if (rawYr.trim().isEmpty) return false;
      if (selYr != null && !rawYr.contains(selYr) && (selYrBn == null || !rawYr.contains(selYrBn))) {
        return false;
      }
      if (_selectedTrack != 'all') {
        final tr = (item['exam_track'] ?? '').toString();
        if (tr.isNotEmpty && !tr.contains(_selectedTrack)) return false;
      }
      if (_selectedPaperType != 'all') {
        final pt = (item['paper_type'] ?? 'written').toString();
        final normPt = pt.isEmpty ? 'written' : pt;
        if (normPt != _selectedPaperType) return false;
      }
      return true;
    }

    final mcqs = sync.practiceMcqs.where(matches).take(100).toList();
    final written = sync.broadQuestions.where(matches).take(50).toList();
    final tikas = sync.tikas.where(matches).take(50).toList();
    final comps = sync.comparisons.where(matches).take(50).toList();

    setState(() {
      _availableYears = years;
      _selectedYear = selYr;
      _counts = {
        'mcq': mcqs.length,
        'written': written.length,
        'tika': tikas.length,
        'comparison': comps.length,
        'total': mcqs.length + written.length + tikas.length + comps.length,
      };
      _mcqs = (_selectedType == 'all' || _selectedType == 'mcq') ? mcqs : [];
      _written = (_selectedType == 'all' || _selectedType == 'written') ? written : [];
      _tikas = (_selectedType == 'all' || _selectedType == 'tika') ? tikas : [];
      _comparisons = (_selectedType == 'all' || _selectedType == 'comparison') ? comps : [];
      _isLoading = false;
      _errorMessage = null;
    });
  }

  Future<void> _fetchQuestions() async {
    final cacheKey = 'cached_prev_years_v4_${_selectedYear ?? 'all'}_${_selectedType}_${_selectedTrack}_$_selectedPaperType';
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedRaw = prefs.getString(cacheKey);
      if (cachedRaw != null) {
        final data = jsonDecode(cachedRaw) as Map<String, dynamic>;
        if (mounted) {
          setState(() {
            _availableYears = (data['available_years'] is List ? data['available_years'] as List : []).map((y) => y.toString()).toList();
            _counts = data['counts'] is Map ? Map<String, dynamic>.from(data['counts']) : {};
            _mcqs = data['mcqs'] is List ? data['mcqs'] as List : [];
            _written = data['written'] is List ? data['written'] as List : [];
            _tikas = data['tikas'] is List ? data['tikas'] as List : [];
            _comparisons = data['comparisons'] is List ? data['comparisons'] as List : [];
            _isLoading = false;
            _errorMessage = null;
          });
        }
      }
    } catch (_) {}

    if (_mcqs.isEmpty && _written.isEmpty && _tikas.isEmpty && _comparisons.isEmpty) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      String url = '${ApiEndpoints.previousYearsQuestions}?type=$_selectedType&exam_track=$_selectedTrack&paper_type=$_selectedPaperType';
      if (_selectedYear != null && _selectedYear!.isNotEmpty) {
        url += '&year=$_selectedYear';
      }

      final res = await ApiClient.dio.get(url);
      if (res.data is Map && res.data['success'] == true) {
        final yearsRaw = (res.data['available_years'] is List ? res.data['available_years'] as List : []);
        final years = yearsRaw.map((y) => y.toString()).toList();

        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(cacheKey, jsonEncode(res.data));
        } catch (_) {}

        setState(() {
          _availableYears = years;
          _selectedYear = (_selectedYear != null && _selectedYear!.isNotEmpty)
              ? _selectedYear
              : (res.data['selected_year']?.toString() ?? (_availableYears.isNotEmpty ? _availableYears.first : null));
          _counts = res.data['counts'] is Map ? Map<String, dynamic>.from(res.data['counts']) : {};
          _mcqs = res.data['mcqs'] is List ? res.data['mcqs'] as List : [];
          _written = res.data['written'] is List ? res.data['written'] as List : [];
          _tikas = res.data['tikas'] is List ? res.data['tikas'] as List : [];
          _comparisons = res.data['comparisons'] is List ? res.data['comparisons'] as List : [];
          _errorMessage = null;
        });
      } else {
        _loadFromLocalSyncService();
      }
    } catch (_) {
      _loadFromLocalSyncService();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final hasSubPage = Provider.of<ShellNavigationProvider>(context).hasSubPage;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: hasSubPage
          ? null
          : AppBar(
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
                      setState(() {
                        _selectedYear = yr;
                        _isLoading = true;
                      });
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
                          '${BnFormatter.toBn(yr)} সাল',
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

          // 2. Exam Track Filter Pills (সব পরীক্ষা, কনস্টেবল→এএসআই, এএসআই→এসআই, কনস্টেবল→এটিএসআই)
          Container(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final tr in const [
                    {'key': 'all', 'label': 'সব পরীক্ষা'},
                    {'key': 'constable_to_asi', 'label': 'কনস্টেবল → এএসআই'},
                    {'key': 'asi_to_si', 'label': 'এএসআই → এসআই'},
                    {'key': 'constable_to_atsi', 'label': 'কনস্টেবল → এটিএসআই'},
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _selectedTrack = tr['key']!;
                            _isLoading = true;
                          });
                          _fetchQuestions();
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: _selectedTrack == tr['key']
                                ? const Color(0xFF0D9488)
                                : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _selectedTrack == tr['key'] ? const Color(0xFF0D9488) : Colors.grey.shade300,
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            tr['label']!,
                            style: AppTheme.bnStyle(
                              fontSize: 11,
                              fontWeight: _selectedTrack == tr['key'] ? FontWeight.bold : FontWeight.w500,
                              color: _selectedTrack == tr['key'] ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // 2b. Paper Type Filter Pills (সব, লিখিত, পুস্তকসহ)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final pt in const [
                    {'key': 'all', 'label': 'সব মাধ্যম'},
                    {'key': 'written', 'label': 'লিখিত (Written)'},
                    {'key': 'book', 'label': 'পুস্তকসহ (Book)'},
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _selectedPaperType = pt['key']!;
                            _isLoading = true;
                          });
                          _fetchQuestions();
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: _selectedPaperType == pt['key']
                                ? const Color(0xFF7C3AED)
                                : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC)),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _selectedPaperType == pt['key'] ? const Color(0xFF7C3AED) : Colors.grey.shade300,
                              width: 0.8,
                            ),
                          ),
                          child: Text(
                            pt['label']!,
                            style: AppTheme.bnStyle(
                              fontSize: 10.5,
                              fontWeight: _selectedPaperType == pt['key'] ? FontWeight.bold : FontWeight.w500,
                              color: _selectedPaperType == pt['key'] ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // 3. Question Types Filter Pills (সব, এমসিকিউ, রচনামূলক, টিকা, পার্থক্য)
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

          if (_isLoading && (_mcqs.isNotEmpty || _written.isNotEmpty || _tikas.isNotEmpty || _comparisons.isNotEmpty))
            const LinearProgressIndicator(minHeight: 2.2),

          // 3. Question Items Body
          Expanded(
            child: _isLoading && _mcqs.isEmpty && _written.isEmpty && _tikas.isEmpty && _comparisons.isEmpty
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
        setState(() {
          _selectedType = type;
          _isLoading = true;
        });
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

    final entries = <Widget Function()>[];

    if (_mcqs.isNotEmpty) {
      entries.add(() => _buildSectionHeader('বিগত সালের MCQ প্রশ্নসমূহ', _mcqs.length, const Color(0xFF0284C7)));
      for (int i = 0; i < _mcqs.length; i++) {
        final item = _mcqs[i];
        entries.add(() => _buildMcqCard(i + 1, item, isDark));
      }
      entries.add(() => const SizedBox(height: 12));
    }

    if (_written.isNotEmpty) {
      entries.add(() => _buildSectionHeader('বিগত সালের রচনামূলক (Broad) প্রশ্ন', _written.length, const Color(0xFF7C3AED)));
      for (int i = 0; i < _written.length; i++) {
        final item = _written[i];
        entries.add(() => _buildWrittenCard(i + 1, item, isDark));
      }
      entries.add(() => const SizedBox(height: 12));
    }

    if (_tikas.isNotEmpty) {
      entries.add(() => _buildSectionHeader('বিগত সালের সংক্ষিপ্ত টিকা', _tikas.length, const Color(0xFF059669)));
      for (int i = 0; i < _tikas.length; i++) {
        final item = _tikas[i];
        entries.add(() => _buildTikaCard(i + 1, item, isDark));
      }
      entries.add(() => const SizedBox(height: 12));
    }

    if (_comparisons.isNotEmpty) {
      entries.add(() => _buildSectionHeader('বিগত সালের আইনি পার্থক্য', _comparisons.length, const Color(0xFFD97706)));
      for (int i = 0; i < _comparisons.length; i++) {
        final item = _comparisons[i];
        entries.add(() => _buildComparisonCard(i + 1, item, isDark));
      }
      entries.add(() => const SizedBox(height: 12));
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 80),
      itemCount: entries.length,
      itemBuilder: (context, index) => entries[index](),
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
              Text(title, style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
            ],
          ),
          Text('${BnFormatter.toBn(count)} টি', style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildYearBadge(String year, Color color) {
    if (year.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          '${BnFormatter.toBn(year)} সাল',
          style: AppTheme.bnStyle(fontSize: 10.0, fontWeight: FontWeight.w600, color: color),
        ),
      ),
    );
  }

  Widget _buildMcqCard(int index, dynamic q, bool isDark) {
    final qId = int.tryParse(q['id']?.toString() ?? '') ?? 0;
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
              Text('${BnFormatter.toBn(index)}.', style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 15.5)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  (q['question'] ?? '').toString(),
                  style: AppTheme.bnStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                  ),
                ),
              ),
            ],
          ),
          _buildYearBadge(year, const Color(0xFF0284C7)),
          const SizedBox(height: 10),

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
              icon: Icon(isRevealed ? Icons.visibility_off_rounded : Icons.check_circle_outline_rounded, size: 15),
              label: Text(
                isRevealed ? 'উত্তর লুকান' : 'সঠিক উত্তর দেখুন',
                style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
              ),
            ),
          ),

          if (isRevealed && note.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.green.shade200, width: 0.8),
              ),
              child: Text(
                'ব্যাখ্যা: $note',
                style: AppTheme.bnStyle(fontSize: 14.0, color: isDark ? Colors.white70 : const Color(0xFF166534)),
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
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: showCorrect ? const Color(0xFF059669).withValues(alpha: 0.12) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: showCorrect ? const Color(0xFF059669) : Colors.grey.withValues(alpha: 0.25),
          width: showCorrect ? 1.2 : 0.7,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$prefix. ', style: AppTheme.bnStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: showCorrect ? const Color(0xFF059669) : null)),
          Expanded(
            child: Text(
              optText.toString(),
              style: AppTheme.bnStyle(fontSize: 14.5, color: showCorrect ? const Color(0xFF059669) : null),
            ),
          ),
          if (showCorrect) const Icon(Icons.check_circle_rounded, size: 16, color: Color(0xFF059669)),
        ],
      ),
    );
  }

  Widget _buildWrittenCard(int index, dynamic w, bool isDark) {
    final year = w['exam_year']?.toString() ?? _selectedYear ?? '';
    final wId = 100000 + (int.tryParse(w['id']?.toString() ?? '') ?? 0);
    final isExpanded = _revealedAnswers.contains(wId);
    const accent = Color(0xFF0D9488);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isExpanded ? accent : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
          width: isExpanded ? 1.2 : 0.8,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              setState(() {
                if (isExpanded) {
                  _revealedAnswers.remove(wId);
                } else {
                  _revealedAnswers.add(wId);
                }
              });
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${BnFormatter.toBn(index)}. ${(w['question'] ?? '').toString()}',
                          style: AppTheme.bnStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          ),
                        ),
                        _buildYearBadge(year, accent),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 250),
                    child: const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.fastOutSlowIn,
            alignment: Alignment.topCenter,
            child: isExpanded
                ? Column(
                    children: [
                      Divider(
                        height: 1,
                        thickness: 0.6,
                        color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: AppHtmlView(
                          html: (w['answer'] ?? 'কোনো উত্তর দেওয়া নেই।').toString(),
                          isDark: isDark,
                          fontSize: 16.0,
                        ),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildTikaCard(int index, dynamic t, bool isDark) {
    final year = t['exam_year']?.toString() ?? _selectedYear ?? '';
    final tId = 200000 + (int.tryParse(t['id']?.toString() ?? '') ?? 0);
    final isExpanded = _revealedAnswers.contains(tId);
    const accent = Color(0xFF059669);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isExpanded ? accent : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
          width: isExpanded ? 1.2 : 0.8,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              setState(() {
                if (isExpanded) {
                  _revealedAnswers.remove(tId);
                } else {
                  _revealedAnswers.add(tId);
                }
              });
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${BnFormatter.toBn(index)}. ${(t['question'] ?? '').toString()}',
                          style: AppTheme.bnStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          ),
                        ),
                        _buildYearBadge(year, accent),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 250),
                    child: const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.fastOutSlowIn,
            alignment: Alignment.topCenter,
            child: isExpanded
                ? Column(
                    children: [
                      Divider(
                        height: 1,
                        thickness: 0.6,
                        color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: AppHtmlView(
                          html: (t['answer'] ?? 'কোনো উত্তর নেই।').toString(),
                          isDark: isDark,
                          fontSize: 16.0,
                        ),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  List<String> _parseComparisonPoints(dynamic raw) {
    if (raw is List) {
      return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    }
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return [];
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is List) {
          return decoded.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
        }
      } catch (_) {}
      return [trimmed];
    }
    return [];
  }

  Widget _buildComparisonCard(int index, dynamic c, bool isDark) {
    final year = c['exam_year']?.toString() ?? _selectedYear ?? '';
    final cId = 300000 + (int.tryParse(c['id']?.toString() ?? '') ?? 0);
    final isExpanded = _revealedAnswers.contains(cId);
    final details = (c['details'] is List ? c['details'] as List : []);
    const accent = Color(0xFFD97706);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isExpanded ? accent : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
          width: isExpanded ? 1.2 : 0.8,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              setState(() {
                if (isExpanded) {
                  _revealedAnswers.remove(cId);
                } else {
                  _revealedAnswers.add(cId);
                }
              });
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${BnFormatter.toBn(index)}. ${(c['question'] ?? 'পার্থক্য').toString()}',
                          style: AppTheme.bnStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          ),
                        ),
                        _buildYearBadge(year, accent),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 250),
                    child: const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 280),
            curve: Curves.fastOutSlowIn,
            alignment: Alignment.topCenter,
            child: isExpanded && details.isNotEmpty
                ? Column(
                    children: [
                      Divider(
                        height: 1,
                        thickness: 0.6,
                        color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          children: details.whereType<Map>().map((d) {
                            final leftT = (d['left_title'] ?? '').toString();
                            final rightT = (d['right_title'] ?? '').toString();
                            final leftPts = _parseComparisonPoints(d['left_points']);
                            final rightPts = _parseComparisonPoints(d['right_points']);

                            return Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(8),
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
                                          Text(leftT, style: AppTheme.bnStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: AppColors.primary)),
                                        ...leftPts.map((p) => Padding(
                                              padding: const EdgeInsets.only(top: 3),
                                              child: Text('• $p', style: AppTheme.bnStyle(fontSize: 14.5)),
                                            )),
                                      ],
                                    ),
                                  ),
                                  Container(height: 30, width: 1, color: Colors.grey.withValues(alpha: 0.3), margin: const EdgeInsets.symmetric(horizontal: 8)),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if (rightT.isNotEmpty)
                                          Text(rightT, style: AppTheme.bnStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: accent)),
                                        ...rightPts.map((p) => Padding(
                                              padding: const EdgeInsets.only(top: 3),
                                              child: Text('• $p', style: AppTheme.bnStyle(fontSize: 14.5)),
                                            )),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
