import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_html_view.dart';
import '../../core/widgets/voice_search_field.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/theme_provider.dart';

class GlobalSearchScreen extends StatefulWidget {
  final String initialQuery;
  const GlobalSearchScreen({super.key, this.initialQuery = ''});

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  String _query = '';
  String _activeFilter = 'all'; // all, clause, broad, tika, comp, mcq
  int? _expandedIndex;

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery;
    _ctrl.text = widget.initialQuery;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// Phonetic Bengali/English normalizer so minor spelling mistakes still match
  String _normalize(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('ী', 'ি')
        .replaceAll('ূ', 'ু')
        .replaceAll('ষ', 'শ')
        .replaceAll('স', 'শ')
        .replaceAll('য', 'জ')
        .replaceAll('ড়', 'র')
        .replaceAll('ঢ়', 'র')
        .replaceAll('ণ', 'ন')
        .replaceAll('ং', 'ঙ')
        .replaceAll('ঁ', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  int _matchScore(String haystackRaw, String queryRaw) {
    if (queryRaw.trim().isEmpty) return 0;
    final h = haystackRaw.toLowerCase();
    final q = queryRaw.toLowerCase().trim();
    if (h.contains(q)) return 100;

    final hn = _normalize(haystackRaw);
    final qn = _normalize(queryRaw);
    if (qn.isEmpty) return 0;
    if (hn.contains(qn)) return 80;

    final tokens = qn.split(' ').where((t) => t.length >= 2).toList();
    if (tokens.isEmpty) return 0;
    int hits = 0;
    for (final t in tokens) {
      if (hn.contains(t)) hits++;
    }
    if (hits == tokens.length) return 60;
    if (hits > 0 && tokens.length > 1) return 30 * hits;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final sync = Provider.of<OfflineSyncService>(context);

    final List<Map<String, dynamic>> results = [];
    if (_query.trim().isNotEmpty) {
      if (_activeFilter == 'all' || _activeFilter == 'clause') {
        for (final c in sync.clauses) {
          final text = '${c['clause'] ?? ''} ${c['brief'] ?? ''} ${c['description'] ?? ''}';
          final sc = _matchScore(text, _query);
          if (sc > 0) {
            results.add({
              'score': sc,
              'type': 'সূচী / ধারা',
              'kind': 'clause',
              'color': const Color(0xFF0F766E),
              'title': '${c['clause'] ?? ''} — ${c['brief'] ?? ''}',
              'body': (c['description'] ?? '').toString(),
              'subId': BnFormatter.parseInt(c['topic_id']),
            });
          }
        }
      }
      if (_activeFilter == 'all' || _activeFilter == 'broad') {
        for (final b in sync.broadQuestions) {
          final text = '${b['question'] ?? ''} ${b['answer'] ?? ''}';
          final sc = _matchScore(text, _query);
          if (sc > 0) {
            results.add({
              'score': sc,
              'type': 'রচনামূলক',
              'kind': 'broad',
              'color': const Color(0xFF1D4ED8),
              'title': b['question'] ?? '',
              'body': (b['answer'] ?? '').toString(),
              'subId': BnFormatter.parseInt(b['category_id']),
            });
          }
        }
      }
      if (_activeFilter == 'all' || _activeFilter == 'tika') {
        for (final t in sync.tikas) {
          final text = '${t['question'] ?? ''} ${t['answer'] ?? ''}';
          final sc = _matchScore(text, _query);
          if (sc > 0) {
            results.add({
              'score': sc,
              'type': 'টিকা',
              'kind': 'tika',
              'color': const Color(0xFF9333EA),
              'title': t['question'] ?? '',
              'body': (t['answer'] ?? '').toString(),
              'subId': BnFormatter.parseInt(t['category_id']),
            });
          }
        }
      }
      if (_activeFilter == 'all' || _activeFilter == 'comp') {
        for (final cm in sync.comparisons) {
          final sc = _matchScore(cm['question']?.toString() ?? '', _query);
          if (sc > 0) {
            results.add({
              'score': sc,
              'type': 'পার্থক্য',
              'kind': 'comp',
              'color': const Color(0xFFD97706),
              'title': cm['question'] ?? '',
              'body': (cm['answer'] ?? cm['description'] ?? '').toString(),
              'subId': BnFormatter.parseInt(cm['category_id']),
            });
          }
        }
      }
      if (_activeFilter == 'all' || _activeFilter == 'mcq') {
        for (final m in sync.practiceMcqs) {
          final sc = _matchScore(m['question']?.toString() ?? '', _query);
          if (sc > 0) {
            final ansKey = (m['answer'] ?? m['correct_option'] ?? '').toString();
            final ansText = m['option_$ansKey'] ?? m[ansKey] ?? ansKey;
            final exp = (m['explanation'] ?? '').toString();
            results.add({
              'score': sc,
              'type': 'MCQ',
              'kind': 'mcq',
              'color': const Color(0xFF059669),
              'title': m['question'] ?? '',
              'body': '<p><strong>সঠিক উত্তর:</strong> $ansText</p>${exp.isNotEmpty ? '<p><strong>ব্যাখ্যা:</strong> $exp</p>' : ''}',
              'subId': BnFormatter.parseInt(m['topic_id'] ?? m['category_id']),
            });
          }
        }
      }
      results.sort((a, b) => (b['score'] as int).compareTo(a['score'] as int));
    }

    final displayResults = results.take(80).toList();

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            color: isDark ? AppColors.darkSurface : Colors.white,
            child: Column(
              children: [
                VoiceSearchField(
                  controller: _ctrl,
                  hintText: 'ধারা, প্রশ্ন, টিকা বা MCQ লিখুন বা মুখে বলুন...',
                  isDark: isDark,
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final f in [
                        ['all', 'সবগুলো'],
                        ['clause', 'সূচী/ধারা'],
                        ['broad', 'রচনামূলক'],
                        ['tika', 'টিকা'],
                        ['comp', 'পার্থক্য'],
                        ['mcq', 'MCQ'],
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(f[1], style: AppTheme.bnStyle(fontSize: 12)),
                            selected: _activeFilter == f[0],
                            onSelected: (_) => setState(() => _activeFilter = f[0]),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _query.trim().isEmpty
                ? Center(
                    child: Text(
                      'সকল আইন, ধারা, রচনামূলক, টিকা, পার্থক্য ও MCQ\nঅফলাইনে তাৎক্ষণিক খুঁজুন (টাইপ বা ভয়েস)।',
                      textAlign: TextAlign.center,
                      style: AppTheme.bnStyle(fontSize: 14, color: Colors.grey),
                    ),
                  )
                : displayResults.isEmpty
                    ? Center(
                        child: Text(
                          '"$_query" এর সাথে মিল রেখে কোনো তথ্য পাওয়া যায়নি।',
                          style: AppTheme.bnStyle(fontSize: 14, color: Colors.grey),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 80),
                        itemCount: displayResults.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (ctx, i) {
                          final r = displayResults[i];
                          final color = r['color'] as Color;
                          final isExpanded = _expandedIndex == i;
                          final bodyHtml = (r['body'] ?? '').toString().trim();

                          return Container(
                            decoration: BoxDecoration(
                              color: isDark ? AppColors.darkSurface : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isExpanded
                                    ? color
                                    : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
                                width: isExpanded ? 1.2 : 0.8,
                              ),
                            ),
                            child: Column(
                              children: [
                                InkWell(
                                  onTap: () => setState(() => _expandedIndex = isExpanded ? null : i),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: color.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            r['type'],
                                            style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: color),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            r['title'],
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.w600),
                                          ),
                                        ),
                                        AnimatedRotation(
                                          turns: isExpanded ? 0.5 : 0.0,
                                          duration: const Duration(milliseconds: 220),
                                          child: const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: Colors.grey),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                ClipRect(
                                  child: AnimatedSize(
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeInOut,
                                    alignment: Alignment.topCenter,
                                    child: isExpanded
                                        ? Column(
                                            children: [
                                              const Divider(height: 1),
                                              Padding(
                                                padding: const EdgeInsets.all(12),
                                                child: bodyHtml.isNotEmpty
                                                    ? AppHtmlView(html: bodyHtml, isDark: isDark, fontSize: 13.5)
                                                    : Text(
                                                        'বিস্তারিত তথ্য পাওয়া যায়নি।',
                                                        style: AppTheme.bnStyle(fontSize: 13, color: Colors.grey),
                                                      ),
                                              ),
                                            ],
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
