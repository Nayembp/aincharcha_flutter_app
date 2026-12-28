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
import '../../core/widgets/app_html_view.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../core/widgets/category_progress_bar.dart';
import '../../core/widgets/study_action_row.dart';
import '../../core/widgets/voice_search_field.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/shell_navigation_provider.dart';
import '../../core/widgets/packages_unlock_card.dart';

class TikasScreen extends StatefulWidget {
  final int? initialSubjectId;
  const TikasScreen({super.key, this.initialSubjectId});

  @override
  State<TikasScreen> createState() => _TikasScreenState();
}

class _TikasScreenState extends State<TikasScreen> {
  // Static memory cache for 0ms instant subject tika switching
  static final Map<int, List<dynamic>> _cachedSubjectTikas = {};

  Map<String, dynamic>? _selectedSubject;
  String _topicSearch = '';
  String _tikaSearch = '';
  bool _showFavoritesOnly = false;
  final _searchController = TextEditingController();
  final _topicSearchController = TextEditingController();

  bool _isLoadingLive = false;
  List<dynamic> _liveTikas = [];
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
    List<dynamic> initialList = _cachedSubjectTikas[subjectId] ?? [];

    // 2. OfflineSyncService bundle fallback
    if (initialList.isEmpty) {
      initialList = syncService.getTikasBySubject(categoryId: subjectId);
      if (initialList.isNotEmpty) {
        _cachedSubjectTikas[subjectId] = initialList;
      }
    }

    // 3. SharedPreferences persistent disk cache
    if (initialList.isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString('tikas_$subjectId');
        if (raw != null) {
          initialList = jsonDecode(raw) as List? ?? [];
          _cachedSubjectTikas[subjectId] = initialList;
        }
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _selectedSubject = subject;
        _tikaSearch = '';
        _searchController.clear();
        _expandedId = null;
        _liveTikas = initialList;
        _isLoadingLive = initialList.isEmpty;
      });
    }

    // Background silent refresh (updates cache & UI without delay or jumping)
    _fetchLiveTikas(subjectId);
  }

  Future<void> _fetchLiveTikas(int subjectId, {bool forceRefresh = false}) async {
    if (_liveTikas.isEmpty && mounted) {
      setState(() => _isLoadingLive = true);
    }
    try {
      final res = await ApiClient.dio.get(
        '/study/tikas',
        queryParameters: {
          'category_id': subjectId,
          if (forceRefresh) 'refresh': '1',
        },
      );
      if (res.data is Map && res.data['success'] == true) {
        final data = res.data['tikas'];
        final list = (data is Map && data['data'] is List) ? data['data'] : (data is List ? data : []);
        _cachedSubjectTikas[subjectId] = list;

        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('tikas_$subjectId', jsonEncode(list));
        } catch (_) {}

        if (mounted) {
          setState(() {
            _liveTikas = list;
            if (_selectedSubject != null) {
              _selectedSubject!['tikas_count'] = list.length;
            }
          });
          final syncService = Provider.of<OfflineSyncService>(context, listen: false);
          syncService.updateSubjectCount(subjectId, 'tikas_count', list.length);
          syncService.upsertTikas(subjectId, list);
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
    return Icons.bookmark_rounded;
  }

  Color _getLawColor(int index) {
    const colors = [
      Color(0xFFD97706),
      Color(0xFF2563EB),
      Color(0xFFDC2626),
      Color(0xFF059669),
      Color(0xFF7C3AED),
      Color(0xFF0284C7),
      Color(0xFF0D9488),
    ];
    return colors[index % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final syncService = Provider.of<OfflineSyncService>(context);

    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);

    // Sync local state to global provider so Back returns to category list before exiting module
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
            : _buildTikasList(isDark, syncService),
      ),
    );
  }

  Widget _buildSubjectGrid(bool isDark, OfflineSyncService syncService) {
    final subjects = syncService.subjects.where((s) {
      final subId = BnFormatter.parseInt(s['id']);
      int count = BnFormatter.parseInt(s['tikas_count']);
      if (count == 0) {
        count = syncService.cachedTikas.where((c) {
          final cSubId = BnFormatter.parseInt(c['category_id'] ?? c['subject_id'] ?? c['topic_id']);
          return cSubId == subId;
        }).length;
      }
      if (count == 0) {
        return false; // Hide subjects with 0 Tikas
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
        Expanded(
          child: subjects.isEmpty
              ? Center(
                  child: Text('কোনো বিষয় পাওয়া যায়নি', style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
                )
              : RefreshIndicator(
                  onRefresh: () async {
                    await syncService.refreshSubjectsLive();
                    await syncService.syncWithServer(force: true);
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 80),
                    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                    shrinkWrap: true,
                    itemCount: subjects.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (ctx, i) {
                    final sub = subjects[i];
                    final name = sub['name'] ?? 'বিষয়';
                    final color = _getLawColor(i);
                    final iconData = _getLawIcon(name);
                    final subId = BnFormatter.parseInt(sub['id']);
                    int count = BnFormatter.parseInt(sub['tikas_count']);
                    if (count == 0) {
                      count = syncService.cachedTikas.where((c) {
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
                                      final subjItems = syncService.tikas.where((t) => BnFormatter.parseInt(t['category_id']) == subjId);
                                      final readCnt = subjItems.where((t) => syncService.isRead('tika', BnFormatter.parseInt(t['id']))).length;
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

  Widget _buildTikasList(bool isDark, OfflineSyncService syncService) {
    final subId = BnFormatter.parseInt(_selectedSubject!['id']);

    final baseList = _liveTikas.isNotEmpty
        ? _liveTikas
        : (_cachedSubjectTikas[subId] ?? syncService.getTikasBySubject(categoryId: subId));

    final allTikas = baseList.where((t) {
      if (_showFavoritesOnly && !syncService.isLocalFavorite('tika', BnFormatter.parseInt(t['id']))) {
        return false;
      }
      if (_tikaSearch.isEmpty) return true;
      final q = (t['question'] ?? '').toString().toLowerCase();
      final a = (t['answer'] ?? '').toString().toLowerCase();
      return q.contains(_tikaSearch.toLowerCase()) || a.contains(_tikaSearch.toLowerCase());
    }).toList();

    // Plan Access & Dynamic Sub-Module Free/Paid Limit Check
    final authUser = Provider.of<AuthProvider>(context, listen: false).user;
    final bool isPremiumEnforced = authUser?.appPremiumEnforced ?? true;
    final modCfg = syncService.platformInfo['module_limits']?['tika'];
    final bool isModulePaid = (modCfg is Map) ? (modCfg['is_paid'] == true) : false;
    final int freeLimit = (modCfg is Map) ? (int.tryParse(modCfg['free_limit']?.toString() ?? '') ?? 15) : 15;
    final bool hasFullAccess = !isPremiumEnforced || !isModulePaid || (authUser?.hasActivePlan == true);

    final tikas = hasFullAccess ? allTikas : allTikas.take(freeLimit).toList();
    final bool showUnlockCard = !hasFullAccess && (allTikas.length > freeLimit);

    // Group by chapters
    final chapters = syncService.getChaptersBySubject(subId);
    final Map<int, String> chapterNames = {
      for (var c in chapters)
        BnFormatter.parseInt(c['id']): (c['name'] ?? c['title'] ?? 'অধ্যায় ${c['chapter_no'] ?? ''}').toString()
    };

    final Map<String, List<dynamic>> grouped = {};
    for (var t in tikas) {
      final chId = BnFormatter.parseInt(t['chapter_id']);
      final chTitle = chapterNames[chId] ?? 'সাধারণ অধ্যায় / বিষয়াবলি';
      grouped.putIfAbsent(chTitle, () => []).add(t);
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
              const SizedBox(width: 6),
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
            hintText: 'টিকা বিষয়বস্তু অনুসন্ধান করুন...',
            isDark: isDark,
            onChanged: (v) => setState(() => _tikaSearch = v),
          ),
        ),
        if (_isLoadingLive && baseList.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else if (tikas.isEmpty)
          Expanded(
            child: AppEmptyState(
              defaultMessage: 'এই বিষয়ের অধীনে কোনো টিকা পাওয়া যায়নি।',
              onRetry: _selectedSubject != null ? () => _fetchLiveTikas(_selectedSubject!['id']) : null,
            ),
          )
        else
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _fetchLiveTikas(subId),
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 80),
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                itemCount: grouped.keys.length + (showUnlockCard ? 1 : 0),
              itemBuilder: (ctx, chIndex) {
                if (chIndex == grouped.keys.length && showUnlockCard) {
                  return PackagesUnlockCard(
                    title: 'আরও ${BnFormatter.toBnNumber(allTikas.length - 15)}টি টিকা পড়তে প্যাকেজ সক্রিয় করুন',
                    subtitle: 'ফ্রি প্রিভিউ হিসেবে প্রথম ১৫টি টিকা উন্মুক্ত রয়েছে। পূর্ণাঙ্গ টিকা পড়তে প্যাকেজ কিনুন।',
                    accentColor: const Color(0xFFD97706),
                    isDark: isDark,
                  );
                }
                final chTitle = grouped.keys.elementAt(chIndex);
                final chTikas = grouped[chTitle]!;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 8, bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.folder_outlined, size: 14, color: const Color(0xFFD97706)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              chTitle,
                              style: AppTheme.bnStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFD97706),
                              ),
                            ),
                          ),
                          Text(
                            '${BnFormatter.toBn(chTikas.length)} টি',
                            style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    ...chTikas.asMap().entries.map((entry) => _buildTikaCard(entry.key + 1, entry.value, isDark)),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTikaCard(int serial, dynamic tika, bool isDark) {
    final id = BnFormatter.parseInt(tika['id']);
    final title = (tika['question'] ?? tika['title'] ?? tika['name'] ?? '').toString();
    final content = (tika['answer'] ?? tika['content'] ?? tika['description'] ?? '').toString();
    final isExpanded = _expandedId == id;

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isExpanded
              ? const Color(0xFFD97706)
              : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
          width: isExpanded ? 1.2 : 0.8,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              setState(() {
                _expandedId = isExpanded ? null : id;
              });
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD97706).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'টিকা - ${BnFormatter.toBnNumber(serial.toString())}',
                      style: AppTheme.bnStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFD97706),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: AppTheme.bnStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15.5,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ),
                    ),
                  ),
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
                                      (_tts.isSpeaking && _tts.speakingId == id) ? 'থামুন' : 'টিকা শুনুন',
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
                            AppHtmlView(
                              html: content,
                              isDark: isDark,
                              fontSize: 16.0,
                            ),
                            const SizedBox(height: 10),
                            StudyActionRow(
                              moduleKey: 'tika',
                              reportType: 'tika',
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