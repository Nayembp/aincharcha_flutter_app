import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/utils/tts_helper.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../core/widgets/category_progress_bar.dart';
import '../../core/widgets/highlightable_text_view.dart';
import '../../core/widgets/study_action_row.dart';
import '../../core/widgets/voice_search_field.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/shell_navigation_provider.dart';
import '../../core/widgets/packages_unlock_card.dart';

class BroadQuestionsScreen extends StatefulWidget {
  final int? initialSubjectId;
  const BroadQuestionsScreen({super.key, this.initialSubjectId});

  @override
  State<BroadQuestionsScreen> createState() => _BroadQuestionsScreenState();
}

class _BroadQuestionsScreenState extends State<BroadQuestionsScreen> {
  // Static memory cache for 0ms instant subject broad question switching
  static final Map<int, List<dynamic>> _cachedSubjectBroadQuestions = {};

  Map<String, dynamic>? _selectedSubject;
  String _topicSearch = '';
  String _questionSearch = '';
  String _selectedExamTrack = 'all';
  bool _showFavoritesOnly = false;
  bool _highlightMode = false;
  final _searchController = TextEditingController();
  final _topicSearchController = TextEditingController();

  bool _isLoadingLive = false;
  List<dynamic> _liveQuestions = [];
  int? _expandedId;
  final TtsHelper _tts = TtsHelper();

  @override
  void initState() {
    super.initState();
    _tts.addListener(_onTtsChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final syncService = Provider.of<OfflineSyncService>(context, listen: false);
      syncService.refreshSubjectsLive();
      if (syncService.subjects.isEmpty && !syncService.isSyncing) { syncService.syncWithServer(force: true); }
      if (widget.initialSubjectId != null && syncService.subjects.isNotEmpty) {
        final match = syncService.subjects.firstWhere(
          (s) => s['id'] == widget.initialSubjectId,
          orElse: () => null,
        );
        if (match != null) {
          _onSelectSubject(match);
        }
      }
    });
  }

  void _onTtsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tts.removeListener(_onTtsChanged);
    _tts.dispose();
    _searchController.dispose();
    _topicSearchController.dispose();
    super.dispose();
  }

  void _onSelectSubject(Map<String, dynamic> subject) async {
    final syncService = Provider.of<OfflineSyncService>(context, listen: false);
    final subjectId = BnFormatter.parseInt(subject['id']);

    // 1. Instant static memory cache (0ms)
    List<dynamic> initialList = _cachedSubjectBroadQuestions[subjectId] ?? [];

    // 2. OfflineSyncService bundle fallback
    if (initialList.isEmpty) {
      initialList = syncService.getBroadQuestionsBySubject(categoryId: subjectId);
      if (initialList.isNotEmpty) {
        _cachedSubjectBroadQuestions[subjectId] = initialList;
      }
    }

    // 3. SharedPreferences persistent disk cache
    if (initialList.isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString('broad_questions_$subjectId');
        if (raw != null) {
          initialList = jsonDecode(raw) as List? ?? [];
          _cachedSubjectBroadQuestions[subjectId] = initialList;
        }
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _selectedSubject = subject;
        _questionSearch = '';
        _searchController.clear();
        _expandedId = null;
        _liveQuestions = initialList;
        _isLoadingLive = initialList.isEmpty;
      });
      Provider.of<ShellNavigationProvider>(context, listen: false).setLocalSubPageActive(true);
    }

    // Background silent refresh (updates cache & UI without blocking or delay)
    _fetchLiveQuestions(subjectId);
  }

  Future<void> _fetchLiveQuestions(int subjectId, {bool forceRefresh = false}) async {
    if (_liveQuestions.isEmpty && mounted) {
      setState(() => _isLoadingLive = true);
    }
    try {
      final res = await ApiClient.dio.get(
        '/study/broad-questions',
        queryParameters: {
          'category_id': subjectId,
          if (forceRefresh) 'refresh': '1',
        },
      );
      if (res.data is Map && res.data['success'] == true) {
        final data = res.data['broad_questions'];
        final list = (data is Map && data['data'] is List) ? data['data'] : (data is List ? data : []);
        _cachedSubjectBroadQuestions[subjectId] = list;

        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('broad_questions_$subjectId', jsonEncode(list));
        } catch (_) {}

        if (mounted) {
          setState(() {
            _liveQuestions = list;
            if (_selectedSubject != null) {
              _selectedSubject!['broad_questions_count'] = list.length;
            }
          });
          final syncService = Provider.of<OfflineSyncService>(context, listen: false);
          syncService.updateSubjectCount(subjectId, 'broad_questions_count', list.length);
          syncService.upsertBroadQuestions(subjectId, list);
        }
      }
    } catch (_) {
      // Graceful offline fallback
    } finally {
      if (mounted) setState(() => _isLoadingLive = false);
    }
  }

  IconData _getLawIcon(String name) {
    if (name.contains('ফৌজদারী') || name.contains('কার্যবিধি')) return Icons.gavel_rounded;
    if (name.contains('দন্ডবিধি') || name.contains('দণ্ডবিধি')) return Icons.shield_rounded;
    if (name.contains('সাক্ষ্য')) return Icons.verified_user_rounded;
    if (name.contains('পিআরবি') || name.contains('পুলিশ')) return Icons.local_police_rounded;
    if (name.contains('সড়ক')) return Icons.directions_car_rounded;
    if (name.contains('মাইনর')) return Icons.menu_book_rounded;
    return Icons.menu_book_rounded;
  }

  Color _getLawColor(int index) {
    const colors = [
      Color(0xFF0D9488),
      Color(0xFF2563EB),
      Color(0xFFDC2626),
      Color(0xFF059669),
      Color(0xFF7C3AED),
      Color(0xFFD97706),
      Color(0xFF0284C7),
    ];
    return colors[index % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final syncService = Provider.of<OfflineSyncService>(context);

    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_selectedSubject != null && widget.initialSubjectId == null) {
        nav.setLocalBackHandler(() {
          if (mounted) {
            setState(() => _selectedSubject = null);
          }
        });
      } else {
        nav.setLocalBackHandler(null);
      }
    });

    return PopScope(
      canPop: _selectedSubject == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedSubject != null) {
          setState(() => _selectedSubject = null);
          nav.setLocalSubPageActive(false);
        }
      },
      child: Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
        body: _selectedSubject == null
            ? _buildSubjectGrid(isDark, syncService)
            : _buildQuestionsList(isDark, syncService),
      ),
    );
  }

  Widget _buildSubjectGrid(bool isDark, OfflineSyncService syncService) {
    final subjects = syncService.subjects.where((s) {
      final subId = BnFormatter.parseInt(s['id']);
      int count = BnFormatter.parseInt(s['broad_questions_count']);
      if (count == 0) {
        count = syncService.cachedBroadQuestions.where((c) {
          final cSubId = BnFormatter.parseInt(c['category_id'] ?? c['subject_id'] ?? c['topic_id']);
          return cSubId == subId;
        }).length;
      }
      if (count == 0) {
        return false; // Hide subjects with 0 Broad Questions
      }
      if (_topicSearch.isEmpty) return true;
      final name = (s['name'] ?? '').toString().toLowerCase();
      return name.contains(_topicSearch.toLowerCase());
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: VoiceSearchField(
            controller: _topicSearchController,
            hintText: 'আইনের বিষয় বা টপিক অনুসন্ধান করুন...',
            isDark: isDark,
            onChanged: (v) => setState(() => _topicSearch = v),
          ),
        ),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final track in const [
                {'key': 'all', 'label': 'সব'},
                {'key': 'constable_to_asi', 'label': 'কনস্টেবল → এএসআই'},
                {'key': 'asi_to_si', 'label': 'এএসআই → এসআই'},
                {'key': 'constable_to_atsi', 'label': 'কনস্টেবল → এটিএসআই'},
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(track['label']!, style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _selectedExamTrack == track['key'] ? Colors.white : (isDark ? Colors.white70 : Colors.black87))),
                    selected: _selectedExamTrack == track['key'],
                    selectedColor: const Color(0xFF0D9488),
                    backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                    onSelected: (_) => setState(() => _selectedExamTrack = track['key']!),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: subjects.isEmpty
              ? (syncService.isSyncing
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                  : Center(
                      child: Text('কোনো বিষয় পাওয়া যায়নি', style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
                    ))
              : RefreshIndicator(
                  onRefresh: () async {
                    await syncService.refreshSubjectsLive();
                    await syncService.syncWithServer(force: true);
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 80),
                    shrinkWrap: true,
                    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                    itemCount: subjects.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (ctx, i) {
                    final sub = subjects[i];
                    final name = sub['name'] ?? 'বিষয়';
                    final color = _getLawColor(i);
                    final iconData = _getLawIcon(name);
                    final subId = BnFormatter.parseInt(sub['id']);
                    int count = BnFormatter.parseInt(sub['broad_questions_count']);
                    if (count == 0) {
                      count = syncService.cachedBroadQuestions.where((c) {
                        final cSubId = BnFormatter.parseInt(c['category_id'] ?? c['subject_id'] ?? c['topic_id']);
                        return cSubId == subId;
                      }).length;
                    }
                    final imageUrl = sub['image_url'] as String?;

                    return InkWell(
                      onTap: () => _onSelectSubject(sub),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurface : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                            width: 0.8,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.02),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: (imageUrl != null && imageUrl.isNotEmpty)
                                  ? CachedNetworkImage(
                                      imageUrl: imageUrl,
                                      fit: BoxFit.contain,
                                      memCacheWidth: 80,
                                      memCacheHeight: 80,
                                      placeholder: (_, _) => Icon(iconData, color: color, size: 20),
                                      errorWidget: (_, _, _) => Icon(iconData, color: color, size: 20),
                                    )
                                  : Icon(iconData, color: color, size: 20),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: AppTheme.bnStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: color.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      '${BnFormatter.toBnNumber(count)}টি অন্তর্ভুক্ত',
                                      style: AppTheme.bnStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: color,
                                      ),
                                    ),
                                  ),
                                  Builder(
                                    builder: (_) {
                                      final subjId = BnFormatter.parseInt(sub['id']);
                                      final subjItems = syncService.broadQuestions.where((b) => BnFormatter.parseInt(b['category_id']) == subjId);
                                      final readCnt = subjItems.where((b) => syncService.isRead('broad', BnFormatter.parseInt(b['id']))).length;
                                      return CategoryProgressBar(
                                        readCount: readCnt,
                                        totalCount: count,
                                        accentColor: color,
                                        isDark: isDark,
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: isDark ? Colors.white38 : Colors.black26,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
        ),
      ],
    );
  }

  Widget _buildQuestionsList(bool isDark, OfflineSyncService syncService) {
    final subId = BnFormatter.parseInt(_selectedSubject!['id']);

    final baseList = _liveQuestions.isNotEmpty
        ? _liveQuestions
        : (_cachedSubjectBroadQuestions[subId] ?? syncService.getBroadQuestionsBySubject(categoryId: subId));

    final allQuestions = baseList.where((b) {
      if (_selectedExamTrack != 'all') {
        final ex = (b['exam_name'] ?? '').toString();
        if (!ex.contains(_selectedExamTrack)) return false;
      }
      if (_showFavoritesOnly && !syncService.isLocalFavorite('broad', BnFormatter.parseInt(b['id']))) {
        return false;
      }
      if (_questionSearch.isEmpty) return true;
      final q = (b['question'] ?? '').toString().toLowerCase();
      final a = (b['answer'] ?? '').toString().toLowerCase();
      return q.contains(_questionSearch.toLowerCase()) || a.contains(_questionSearch.toLowerCase());
    }).toList();

    // Plan Access & Dynamic Sub-Module Free/Paid Limit Check
    final authUser = Provider.of<AuthProvider>(context, listen: false).user;
    final bool isPremiumEnforced = authUser?.appPremiumEnforced ?? true;
    final modCfg = syncService.platformInfo['module_limits']?['broad'];
    final bool isModulePaid = (modCfg is Map) ? (modCfg['is_paid'] == true) : false;
    final int freeLimit = (modCfg is Map) ? (int.tryParse(modCfg['free_limit']?.toString() ?? '') ?? 15) : 15;
    final bool hasFullAccess = !isPremiumEnforced || !isModulePaid || (authUser?.hasActivePlan == true);

    final questions = hasFullAccess ? allQuestions : allQuestions.take(freeLimit).toList();
    final bool showUnlockCard = !hasFullAccess && (allQuestions.length > freeLimit);

    // Group by chapters
    final chapters = syncService.getChaptersBySubject(subId);
    final Map<int, String> chapterNames = {
      for (var c in chapters)
        BnFormatter.parseInt(c['id']): (c['name'] ?? c['title'] ?? '${c['number'] ?? ''} ${c['heading'] ?? ''}'.trim()).toString()
    };

    final Map<String, List<dynamic>> grouped = {};
    for (var b in questions) {
      final chId = BnFormatter.parseInt(b['chapter_id']);
      final chTitle = chapterNames[chId] ?? 'সাধারণ অধ্যায় / বিষয়াবলি';
      grouped.putIfAbsent(chTitle, () => []).add(b);
    }

    final subjectName = (_selectedSubject!['name'] ?? _selectedSubject!['title'] ?? '').toString();

    return Column(
      children: [
        // Custom Back Button Header
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            border: Border(
              bottom: BorderSide(
                color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                width: 0.8,
              ),
            ),
          ),
          child: Row(
            children: [
              InkWell(
                onTap: () {
                  setState(() => _selectedSubject = null);
                  Provider.of<ShellNavigationProvider>(context, listen: false).setLocalSubPageActive(false);
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.arrow_back_rounded, size: 14, color: AppColors.primary),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  subjectName,
                  style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              FavoriteFilterButton(
                showFavoritesOnly: _showFavoritesOnly,
                onToggle: () => setState(() => _showFavoritesOnly = !_showFavoritesOnly),
              ),
              const SizedBox(width: 4),
              InkWell(
                onTap: () => setState(() => _highlightMode = !_highlightMode),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _highlightMode ? Colors.amber.withValues(alpha: 0.28) : Colors.grey.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _highlightMode ? Colors.amber.shade700 : Colors.grey.withValues(alpha: 0.3),
                      width: 0.8,
                    ),
                  ),
                  child: Icon(
                    Icons.border_color_rounded,
                    size: 14,
                    color: _highlightMode ? Colors.amber.shade900 : Colors.grey,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                onTap: () => _tts.toggleVoiceMode(),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: _tts.voiceModeEnabled
                        ? const Color(0xFF059669).withValues(alpha: 0.16)
                        : Colors.grey.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _tts.voiceModeEnabled ? const Color(0xFF059669) : Colors.grey.withValues(alpha: 0.35),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _tts.voiceModeEnabled ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                        size: 14,
                        color: _tts.voiceModeEnabled ? const Color(0xFF059669) : Colors.grey,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _tts.voiceModeEnabled ? 'ভয়েস ON' : 'ভয়েস OFF',
                        style: AppTheme.bnStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: _tts.voiceModeEnabled ? const Color(0xFF059669) : Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: VoiceSearchField(
            controller: _searchController,
            hintText: 'রচনামূলক প্রশ্ন বা উত্তর খুঁজুন...',
            isDark: isDark,
            onChanged: (v) => setState(() => _questionSearch = v),
          ),
        ),
        SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final track in const [
                {'key': 'all', 'label': 'সব'},
                {'key': 'constable_to_asi', 'label': 'কনস্টেবল → এএসআই'},
                {'key': 'asi_to_si', 'label': 'এএসআই → এসআই'},
                {'key': 'constable_to_atsi', 'label': 'কনস্টেবল → এটিএসআই'},
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(track['label']!, style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _selectedExamTrack == track['key'] ? Colors.white : (isDark ? Colors.white70 : Colors.black87))),
                    selected: _selectedExamTrack == track['key'],
                    selectedColor: const Color(0xFF0D9488),
                    backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                    onSelected: (_) => setState(() => _selectedExamTrack = track['key']!),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
            ],
          ),
        ),
        if (_isLoadingLive && baseList.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (questions.isEmpty)
          Expanded(
            child: AppEmptyState(
              defaultMessage: 'এই বিষয়ের অধীনে কোনো রচনামূলক প্রশ্ন পাওয়া যায়নি।',
              onRetry: _selectedSubject != null ? () => _fetchLiveQuestions(subId, forceRefresh: true) : null,
            ),
          )
        else
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _fetchLiveQuestions(subId, forceRefresh: true),
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 80),
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                itemCount: grouped.keys.length + (showUnlockCard ? 1 : 0),
              itemBuilder: (ctx, chIndex) {
                if (chIndex == grouped.keys.length && showUnlockCard) {
                  return PackagesUnlockCard(
                    title: 'আরও ${BnFormatter.toBnNumber((allQuestions.length - 15).toString())}টি প্রশ্ন পড়তে প্যাকেজ সক্রিয় করুন',
                    subtitle: 'ফ্রি প্রিভিউ হিসেবে প্রথম ১৫টি প্রশ্ন উন্মুক্ত রয়েছে। পূর্ণাঙ্গ প্রশ্ন পড়তে প্যাকেজ কিনুন।',
                    accentColor: const Color(0xFF0D9488),
                    isDark: isDark,
                  );
                }
                final chTitle = grouped.keys.elementAt(chIndex);
                final chQuestions = grouped[chTitle]!;

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                      width: 0.8,
                    ),
                  ),
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      initiallyExpanded: _questionSearch.isNotEmpty,
                      tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                      childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                      leading: const Icon(Icons.folder_outlined, size: 18, color: Color(0xFF0D9488)),
                      title: Text(
                        chTitle,
                        style: AppTheme.bnStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF0D9488),
                        ),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D9488).withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${BnFormatter.toBn(chQuestions.length)} টি',
                          style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF0D9488)),
                        ),
                      ),
                      children: chQuestions.asMap().entries.map((entry) => _buildQuestionCard(entry.key + 1, entry.value, isDark)).toList(),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQuestionCard(int serial, dynamic q, bool isDark) {
    final id = BnFormatter.parseInt(q['id']);
    final title = (q['question'] ?? q['title'] ?? q['name'] ?? '').toString();
    final content = (q['answer'] ?? q['content'] ?? q['description'] ?? '').toString();
    final note = (q['note'] ?? '').toString().trim();
    final examYear = (q['exam_year'] ?? '').toString().trim();
    final importance = BnFormatter.parseInt(q['importance']);
    final stars = importance >= 3 ? '★★★' : (importance == 2 ? '★★' : (importance == 1 ? '★' : ''));
    final isExpanded = _expandedId == id;
    final cardKey = GlobalKey();

    return Container(
      key: cardKey,
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isExpanded
              ? const Color(0xFF0D9488)
              : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
          width: isExpanded ? 1.2 : 0.8,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              final willExpand = !isExpanded;
              setState(() {
                _expandedId = willExpand ? id : null;
              });
              if (willExpand) {
                if (_tts.voiceModeEnabled) {
                  _tts.toggleSpeak(id, title, content);
                }
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  final ctx = cardKey.currentContext;
                  if (ctx != null) {
                    Scrollable.ensureVisible(ctx, alignment: 0.05, duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
                  }
                });
              }
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D9488).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'প্রশ্ন - ${BnFormatter.toBnNumber(serial.toString())}',
                      style: AppTheme.bnStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0D9488),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (stars.isNotEmpty || examYear.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 2,
                              children: [
                                if (stars.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(stars, style: const TextStyle(fontSize: 10, color: Colors.amber, fontWeight: FontWeight.bold)),
                                  ),
                                if (examYear.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0D9488).withValues(alpha: 0.10),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(BnFormatter.toBnNumber(examYear), style: AppTheme.bnStyle(fontSize: 9.5, color: const Color(0xFF0D9488), fontWeight: FontWeight.w600)),
                                  ),
                              ],
                            ),
                          ),
                        Text(
                          title,
                          style: AppTheme.bnStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15.5,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 250),
                    child: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: Colors.grey),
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
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (note.isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withValues(alpha: isDark ? 0.12 : 0.10),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.amber.withValues(alpha: 0.35), width: 0.8),
                                ),
                                child: Text(
                                  note,
                                  style: AppTheme.bnStyle(
                                    fontSize: 14.0,
                                    color: isDark ? Colors.amber.shade200 : Colors.brown.shade800,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            if (_tts.voiceModeEnabled)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: ElevatedButton.icon(
                                    onPressed: () => _tts.toggleSpeak(id, title, content),
                                    icon: Icon(
                                      (_tts.isSpeaking && _tts.speakingId == id)
                                          ? Icons.stop_rounded
                                          : Icons.play_arrow_rounded,
                                      size: 16,
                                    ),
                                    label: Text(
                                      (_tts.isSpeaking && _tts.speakingId == id) ? 'থামুন' : 'উত্তর শুনুন',
                                      style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Colors.white),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: (_tts.isSpeaking && _tts.speakingId == id)
                                          ? Colors.redAccent
                                          : const Color(0xFF059669),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                ),
                              ),
                            HighlightableTextView(
                              moduleKey: 'broad',
                              itemId: id,
                              html: content,
                              isDark: isDark,
                              highlightMode: _highlightMode,
                              fontSize: 16.0,
                            ),
                            const SizedBox(height: 10),
                            StudyActionRow(
                              moduleKey: 'broad',
                              reportType: 'broad_question',
                              itemId: id,
                              itemTitle: title,
                            ),
                          ],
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