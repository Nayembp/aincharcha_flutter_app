import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_html_view.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../providers/download_provider.dart';
import '../../providers/shell_navigation_provider.dart';
import '../../providers/theme_provider.dart';

class SuchiScreen extends StatefulWidget {
  final int? initialSubjectId;
  const SuchiScreen({super.key, this.initialSubjectId});

  @override
  State<SuchiScreen> createState() => _SuchiScreenState();
}

class _SuchiScreenState extends State<SuchiScreen> {
  // Static memory cache for 0ms instant subject clause switching
  static final Map<int, List<dynamic>> _cachedSubjectClauses = {};

  Map<String, dynamic>? _selectedSubject;
  int? _selectedChapterId;
  String _topicSearch = '';
  String _clauseSearch = '';
  final _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _isLoadingLive = false;
  List<dynamic> _liveClauses = [];
  int? _expandedClauseId;
  int _visibleCount = 35;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final syncService = Provider.of<OfflineSyncService>(context, listen: false);
      syncService.refreshSubjectsLive();
      if (syncService.subjects.isEmpty && !syncService.isSyncing) {
        syncService.syncWithServer(force: true);
      }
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

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 250) {
      if (mounted) {
        setState(() {
          _visibleCount += 35;
        });
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onSelectSubject(Map<String, dynamic> subject) async {
    final syncService = Provider.of<OfflineSyncService>(context, listen: false);
    final subjectId = BnFormatter.parseInt(subject['id']);

    // 1. Check in-memory static cache (0ms instant)
    List<dynamic> initialClauses = _cachedSubjectClauses[subjectId] ?? [];

    // 2. Check OfflineSyncService bundle fallback
    if (initialClauses.isEmpty) {
      initialClauses = syncService.getClausesBySubject(subjectId: subjectId);
    }

    // 3. Check SharedPreferences local cache
    if (initialClauses.isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString('suchi_clauses_$subjectId');
        if (raw != null) {
          initialClauses = jsonDecode(raw) as List? ?? [];
          _cachedSubjectClauses[subjectId] = initialClauses;
        }
      } catch (_) {}
    }

    if (mounted) {
      setState(() {
        _selectedSubject = subject;
        _selectedChapterId = null;
        _clauseSearch = '';
        _searchController.clear();
        _liveClauses = initialClauses;
        _expandedClauseId = null;
        _visibleCount = 35;
        _isLoadingLive = initialClauses.isEmpty;
      });
    }

    // Background refresh
    _fetchLiveClauses(subjectId);
  }

  Future<void> _fetchLiveClauses(int subjectId) async {
    if (_liveClauses.isEmpty) {
      setState(() => _isLoadingLive = true);
    }

    try {
      final res = await ApiClient.dio.get('/study/suci', queryParameters: {'subject_id': subjectId, 'refresh': '1'});
      if (res.data['success'] == true) {
        final data = res.data['clauses'];
        final list = (data is Map && data['data'] is List) ? data['data'] : (data is List ? data : []);
        _cachedSubjectClauses[subjectId] = list;

        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('suchi_clauses_$subjectId', jsonEncode(list));
        } catch (_) {}

        if (mounted) {
          setState(() {
            _liveClauses = list;
          });
          final syncService = Provider.of<OfflineSyncService>(context, listen: false);
          syncService.updateSubjectCount(subjectId, 'clauses_count', list.length);
          syncService.upsertClauses(subjectId, list);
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
    if (name.contains('দণ্ডবিধি') || name.contains('দন্ডবিধি')) return Icons.shield_rounded;
    if (name.contains('সাক্ষ্য')) return Icons.verified_user_rounded;
    if (name.contains('পিআরবি') || name.contains('পুলিশ')) return Icons.local_police_rounded;
    if (name.contains('সড়ক')) return Icons.directions_car_rounded;
    return Icons.menu_book_rounded;
  }

  Color _getLawColor(int index) {
    const colors = [
      Color(0xFF022F97),
      Color(0xFF059669),
      Color(0xFF2563EB),
      Color(0xFFD97706),
      Color(0xFF7C3AED),
      Color(0xFF0D9488),
      Color(0xFFDC2626),
    ];
    return colors[index % colors.length];
  }

  Widget _buildChapterPill({
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primaryFor(isDark)
                : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? AppColors.primaryFor(isDark)
                  : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
              width: 0.8,
            ),
          ),
          child: Center(
            child: Text(
              title,
              style: AppTheme.bnStyle(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected
                    ? Colors.white
                    : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Audio Lecture Card with Local Caching & Playback
  Widget _buildAudioPlayerCard(
    BuildContext context,
    int clauseId,
    String clauseNum,
    String brief,
    String audioUrl,
    bool isDark,
  ) {
    final downloadProvider = Provider.of<DownloadProvider>(context);
    final audioTitle = 'ধারা_${clauseNum}_অডিও';

    // Check if downloaded in local storage index
    final matchingDownloads = downloadProvider.downloads.where(
      (item) => item.title == audioTitle || item.fileName.contains('ধারা_${clauseNum}_অডিও'),
    ).toList();
    final isDownloaded = matchingDownloads.isNotEmpty && File(matchingDownloads.first.localPath).existsSync();

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(0xFF059669).withValues(alpha: 0.35),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF059669).withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.headphones_rounded, color: Color(0xFF059669), size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'অডিও লেকচার',
                      style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: (isDownloaded ? const Color(0xFF059669) : const Color(0xFF0284C7)).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        isDownloaded ? 'অফলাইন ক্যাশ' : 'ক্লাউড অডিও',
                        style: AppTheme.bnStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: isDownloaded ? const Color(0xFF059669) : const Color(0xFF0284C7),
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  isDownloaded ? 'ডিভাইস থেকে সরাসরি ০ সেকেন্ডে শুনুন' : 'একবার ডাউনলোড করলে পরবর্তীতে অফলাইনে শোনা যাবে',
                  style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),

          if (isDownloaded) ...[
            IconButton(
              icon: const Icon(Icons.play_circle_fill_rounded, color: Color(0xFF059669), size: 30),
              tooltip: 'প্লে করুন',
              onPressed: () {
                downloadProvider.openFile(matchingDownloads.first);
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: Colors.grey, size: 18),
              tooltip: 'অফলাইন ডিলিট',
              onPressed: () {
                downloadProvider.deleteItem(matchingDownloads.first);
              },
            ),
          ] else ...[
            if (downloadProvider.isDownloading && downloadProvider.currentDownloadingTitle == audioTitle)
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF059669)),
              )
            else
              ElevatedButton.icon(
                onPressed: () async {
                  if (kIsWeb) {
                    final uri = Uri.parse(audioUrl);
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri);
                    }
                  } else {
                    final ok = await downloadProvider.startDownload(
                      url: audioUrl,
                      title: audioTitle,
                      fileType: 'mp3',
                    );
                    if (ok && context.mounted) {
                      final updated = downloadProvider.downloads.firstWhere((x) => x.title == audioTitle);
                      downloadProvider.openFile(updated);
                    }
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.play_arrow_rounded, size: 16),
                label: Text(
                  'শুনুন',
                  style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final syncService = Provider.of<OfflineSyncService>(context);
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);

    // Sync local state to global provider so main_shell doesn't intercept the back button
    WidgetsBinding.instance.addPostFrameCallback((_) {
      nav.setLocalSubPageActive(_selectedSubject != null);
    });

    return PopScope(
      canPop: _selectedSubject == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedSubject != null) {
          setState(() {
            _selectedSubject = null;
            _expandedClauseId = null;
          });
          nav.setLocalSubPageActive(false);
        }
      },
      child: Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
        body: _selectedSubject == null
            ? _buildSubjectsIndex(context, isDark, syncService)
            : _buildClausesView(context, isDark, syncService),
      ),
    );
  }

  // LEVEL 1: SUBJECTS TOPIC INDEX
  Widget _buildSubjectsIndex(BuildContext context, bool isDark, OfflineSyncService syncService) {
    final rawSubjects = syncService.subjects;
    final subjects = rawSubjects.where((s) {
      final name = (s['name'] ?? '').toString();
      // Exclude "পূর্ববর্তী পরিক্ষার প্রশ্নসমূহ" category from Law Index
      if (name.contains('পূর্ববর্তী') || name.contains('বিগত')) {
        return false;
      }
      final subId = BnFormatter.parseInt(s['id']);
      final count = BnFormatter.parseInt(s['clauses_count']);
      final cachedCount = syncService.getClausesBySubject(subjectId: subId).length;
      if (count == 0 && cachedCount == 0) {
        return false; // Hide 0 data subjects
      }
      if (_topicSearch.isEmpty) return true;
      return name.toLowerCase().contains(_topicSearch.toLowerCase());
    }).toList();

    return RefreshIndicator(
      onRefresh: () async {
        await syncService.refreshSubjectsLive();
        await syncService.syncWithServer(force: true);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 80),
        children: [
          // Search Box
          Container(
            height: 38,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'আইনের বিষয় খুঁজুন...',
                hintStyle: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
                prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Colors.grey),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
              onChanged: (val) => setState(() => _topicSearch = val.trim()),
            ),
          ),
          const SizedBox(height: 10),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'আইনের সূচিপত্র নির্বাচন করুন (${BnFormatter.toBnNumber(subjects.length)}টি বিষয়)',
                style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              if (syncService.isSyncing)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 8),

          if (subjects.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Column(
                  children: [
                    if (syncService.isSyncing) ...[
                      const CircularProgressIndicator(strokeWidth: 2.5),
                      const SizedBox(height: 12),
                      Text('আইনের সূচিপত্র ও বিষয়াবলী লোড হচ্ছে...', style: AppTheme.bnStyle(fontSize: 12.5, color: Colors.grey)),
                    ] else ...[
                      const Icon(Icons.folder_off_outlined, size: 40, color: Colors.grey),
                      const SizedBox(height: 8),
                      Text('কোন বিষয় পাওয়া যায়নি', style: AppTheme.bnStyle(fontSize: 12.5, color: Colors.grey)),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        onPressed: () => syncService.syncWithServer(),
                        child: const Text('পুনরায় চেষ্টা করুন'),
                      ),
                    ],
                  ],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: subjects.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (ctx, i) {
                final s = subjects[i];
                final count = s['clauses_count'] ?? syncService.getClausesBySubject(subjectId: s['id']).length;
                final iconData = _getLawIcon(s['name'] ?? '');
                final color = _getLawColor(i);
                final imageUrl = s['image_url'] as String?;

                return InkWell(
                  onTap: () => _onSelectSubject(s),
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
                                s['name'] ?? '',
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
                                  '${BnFormatter.toBnNumber(count)}টি ধারা অন্তর্ভুক্ত',
                                  style: AppTheme.bnStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios_rounded, size: 12, color: AppColors.primaryFor(isDark)),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  // LEVEL 2: UNDER-TOPIC CLAUSES VIEW WITH LOADER & SCROLL CHUNK LOADING
  Widget _buildClausesView(BuildContext context, bool isDark, OfflineSyncService syncService) {
    final subjectId = BnFormatter.parseInt(_selectedSubject!['id']);
    final subjectName = _selectedSubject!['name'] ?? 'আইন';
    final chapters = syncService.getChaptersBySubject(subjectId);

    // Source list (Live if loaded, otherwise local cache)
    final sourceList = _liveClauses.isNotEmpty
        ? _liveClauses
        : syncService.getClausesBySubject(subjectId: subjectId);

    // Filter by Chapter and Search
    final filteredClauses = sourceList.where((c) {
      if (_selectedChapterId != null && c['chapter_id'] != _selectedChapterId) {
        return false;
      }
      if (_clauseSearch.isEmpty) return true;
      final q = _clauseSearch.toLowerCase();
      final clauseNum = c['clause']?.toString().toLowerCase() ?? '';
      final brief = c['brief']?.toString().toLowerCase() ?? '';
      final desc = c['description']?.toString().toLowerCase() ?? '';
      return clauseNum.contains(q) || brief.contains(q) || desc.contains(q);
    }).toList();

    // Scroll Chunking
    final int previewLimit = _visibleCount;
    final displayClauses = filteredClauses.take(previewLimit).toList();
    final bool hasMore = _visibleCount < filteredClauses.length;

    return Stack(
      children: [
        Column(
          children: [
            // Top Navigation & Chapter Filter Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                border: Border(
                  bottom: BorderSide(
                    color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                    width: 0.8,
                  ),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      InkWell(
                        onTap: () {
                          setState(() {
                            _selectedSubject = null;
                            _expandedClauseId = null;
                          });
                          Provider.of<ShellNavigationProvider>(context, listen: false).setLocalSubPageActive(false);
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.arrow_back_rounded, size: 14, color: AppColors.primaryFor(isDark)),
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
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${BnFormatter.toBnNumber(filteredClauses.length)}টি ধারা',
                          style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.primaryFor(isDark)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Search Box
                  Container(
                    height: 34,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'ধারা নম্বর বা বিষয়বস্তু দিয়ে খুঁজুন...',
                        hintStyle: AppTheme.bnStyle(fontSize: 11, color: Colors.grey),
                        prefixIcon: const Icon(Icons.search_rounded, size: 16, color: Colors.grey),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 7),
                      ),
                      onChanged: (val) => setState(() => _clauseSearch = val.trim()),
                    ),
                  ),

                  // Chapter Filter Pills
                  if (chapters.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 28,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          _buildChapterPill(
                            title: 'সকল অধ্যায়',
                            isSelected: _selectedChapterId == null,
                            onTap: () => setState(() => _selectedChapterId = null),
                            isDark: isDark,
                          ),
                          ...chapters.map((ch) {
                            final chId = BnFormatter.parseInt(ch['id']);
                            final chNum = ch['number'] ?? 'অধ্যায়';
                            final chHeading = ch['heading'] ?? '';
                            final title = chHeading.isNotEmpty ? '$chNum: $chHeading' : chNum;
                            return _buildChapterPill(
                              title: title,
                              isSelected: _selectedChapterId == chId,
                              onTap: () => setState(() => _selectedChapterId = chId),
                              isDark: isDark,
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Clauses List with Explicit Loader
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  await _fetchLiveClauses(subjectId);
                },
                child: _isLoadingLive && _liveClauses.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(),
                            SizedBox(height: 10),
                            Text('আইনের ধারা লোড হচ্ছে...', style: TextStyle(color: Colors.grey, fontSize: 12)),
                          ],
                        ),
                      )
                    : displayClauses.isEmpty
                        ? AppEmptyState(
                            defaultMessage: 'এই বিষয়ের অধীনে কোনো ধারা পাওয়া যায়নি।',
                            onRetry: _selectedSubject != null ? () => _fetchLiveClauses(_selectedSubject!['id']) : null,
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 80),
                            itemCount: displayClauses.length + (hasMore ? 1 : 0),
                            itemBuilder: (ctx, i) {
                              if (i >= displayClauses.length) {
                                return const Center(
                                  child: Padding(
                                    padding: EdgeInsets.symmetric(vertical: 14),
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    ),
                                  ),
                                );
                              }

                              final c = displayClauses[i];
                              final id = BnFormatter.parseInt(c['id']);
                              // Clean up if API sends "ধারা ১" instead of just "১"
                              final rawClauseNum = c['clause']?.toString() ?? '${i + 1}';
                              final clauseNum = rawClauseNum.replaceAll(RegExp(r'ধারা\s*-?\s*'), '').trim();

                              final brief = c['brief']?.toString().trim() ?? '';
                              final description = c['description']?.toString().trim() ?? '';
                              final audioUrl = c['audio_url'] as String?;
                              final isExpanded = _expandedClauseId == id;
                              final isLoved = syncService.isClauseLoved(id);

                              return Card(
                                margin: const EdgeInsets.only(bottom: 6),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  side: BorderSide(
                                    color: isExpanded
                                        ? AppColors.primaryFor(isDark)
                                        : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
                                    width: isExpanded ? 1.2 : 0.8,
                                  ),
                                ),
                                child: InkWell(
                                  onTap: () {
                                    setState(() {
                                      _expandedClauseId = isExpanded ? null : id;
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(10),
                                  child: Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: AppColors.primaryFor(isDark).withValues(alpha: 0.12),
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                'ধারা ${BnFormatter.toBnNumber(clauseNum)}',
                                                style: AppTheme.bnStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 11.5,
                                                  color: AppColors.primaryFor(isDark),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),

                                            Expanded(
                                              child: Text(
                                                brief.isNotEmpty ? brief : 'ধারা ${BnFormatter.toBnNumber(clauseNum)} এর বিবরণ',
                                                style: AppTheme.bnStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12.5,
                                                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                                ),
                                                maxLines: isExpanded ? null : 2,
                                                overflow: isExpanded ? null : TextOverflow.ellipsis,
                                              ),
                                            ),

                                            if (audioUrl != null && audioUrl.isNotEmpty)
                                              const Padding(
                                                padding: EdgeInsets.only(right: 4),
                                                child: Icon(Icons.headphones_rounded, size: 16, color: Color(0xFF059669)),
                                              ),

                                            IconButton(
                                              iconSize: 18,
                                              visualDensity: VisualDensity.compact,
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(),
                                              icon: Icon(
                                                isLoved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                                color: isLoved ? Colors.red : Colors.grey,
                                              ),
                                              onPressed: () => syncService.toggleLoveClause(id),
                                            ),
                                            const SizedBox(width: 6),

                                            AnimatedRotation(
                                              turns: isExpanded ? 0.5 : 0,
                                              duration: const Duration(milliseconds: 200),
                                              child: Icon(
                                                Icons.keyboard_arrow_down_rounded,
                                                size: 18,
                                                color: isExpanded ? AppColors.primaryFor(isDark) : Colors.grey,
                                              ),
                                            ),
                                          ],
                                        ),

                                        AnimatedSize(
                                          duration: const Duration(milliseconds: 280),
                                          curve: Curves.fastOutSlowIn,
                                          alignment: Alignment.topCenter,
                                          child: isExpanded
                                              ? Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    const Divider(height: 14),

                                                    // Audio Lecture Player if available
                                                    if (audioUrl != null && audioUrl.isNotEmpty) ...[
                                                      _buildAudioPlayerCard(context, id, clauseNum, brief, audioUrl, isDark),
                                                      const SizedBox(height: 10),
                                                    ],

                                                    if (description.isNotEmpty)
                                                      AppHtmlView(
                                                        html: description,
                                                        fontSize: 13,
                                                        isDark: isDark,
                                                      )
                                                    else
                                                      Text(
                                                        'এই ধারার পূর্ণাঙ্গ ব্যাখ্যা শীঘ্রই যুক্ত হবে।',
                                                        style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
                                                      ),
                                                  ],
                                                )
                                              : const SizedBox.shrink(),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
