import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/app_html_view.dart';
import '../../models/video_lecture_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/shell_navigation_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/app_top_bar.dart';

class VideoLecturesScreen extends StatefulWidget {
  final int? initialSubjectId;
  const VideoLecturesScreen({super.key, this.initialSubjectId});

  @override
  State<VideoLecturesScreen> createState() => _VideoLecturesScreenState();
}

class _VideoLecturesScreenState extends State<VideoLecturesScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<VideoLectureModel> _allVideos = [];

  Map<String, dynamic>? _selectedSubject;
  int? _selectedChapterId; // null = all chapters, 0 = general videos, >0 = specific chapter
  String _searchQuery = '';

  // Currently Playing Video State
  VideoLectureModel? _activeVideo;

  @override
  void initState() {
    super.initState();

    // 0ms INSTANT LOAD: Load cached video lectures immediately from local storage
    final cached = StorageService.getCachedVideoLectures();
    if (cached.isNotEmpty) {
      try {
        _allVideos = cached
            .map((v) => VideoLectureModel.fromJson(v as Map<String, dynamic>))
            .toList();
        _isLoading = false;
      } catch (_) {}
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final syncService = Provider.of<OfflineSyncService>(context, listen: false);
      if (syncService.subjects.isEmpty && !syncService.isSyncing) {
        syncService.syncWithServer();
      }
      if (widget.initialSubjectId != null && syncService.subjects.isNotEmpty) {
        final match = syncService.subjects.firstWhere(
          (s) => s['id'] == widget.initialSubjectId,
          orElse: () => null,
        );
        if (match != null) {
          setState(() {
            _selectedSubject = match;
            _selectedChapterId = null;
          });
        }
      }
    });

    _fetchVideoLectures();
  }

  Future<void> _fetchVideoLectures() async {
    if (_allVideos.isEmpty) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final res = await ApiClient.dio.get(ApiEndpoints.videoLectures);
      if (res.data['success'] == true) {
        final list = (res.data['videos'] as List? ?? [])
            .map((v) => VideoLectureModel.fromJson(v as Map<String, dynamic>))
            .toList();

        if (mounted) {
          setState(() {
            _allVideos = list;
            _isLoading = false;
            _errorMessage = null;
          });
        }

        // Cache locally for 0ms load next time
        await StorageService.saveCachedVideoLectures(list.map((v) => v.toJson()).toList());
      } else {
        if (_allVideos.isEmpty && mounted) {
          setState(() {
            _errorMessage = res.data['message'] ?? 'ভিডিও লেকচার লোড করা যায়নি।';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (_allVideos.isEmpty && mounted) {
        setState(() {
          _errorMessage = 'ভিডিও লেকচার লোড করতে নেটওয়ার্ক সমস্যা হয়েছে।';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _openExternalVideo(VideoLectureModel video) async {
    try {
      final yId = video.effectiveYoutubeId;
      Uri uri;
      if (yId != null && yId.isNotEmpty) {
        uri = Uri.parse('https://www.youtube.com/watch?v=$yId');
      } else {
        uri = Uri.parse(video.videoUrl);
      }
      final success = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!success) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      }
    } catch (_) {
      try {
        final uri = Uri.parse(video.videoUrl.isNotEmpty ? video.videoUrl : 'https://www.youtube.com');
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      } catch (_) {}
    }
  }

  List<VideoLectureModel> get _filteredVideos {
    List<VideoLectureModel> list = _allVideos;

    if (_selectedSubject != null && _selectedSubject!['id'] != -1) {
      final subId = _selectedSubject!['id'];
      list = list.where((v) => v.subjectId == subId).toList();
    }

    if (_selectedChapterId != null && _selectedChapterId != -1) {
      if (_selectedChapterId == 0) {
        list = list.where((v) => v.chapterId == null).toList();
      } else {
        list = list.where((v) => v.chapterId == _selectedChapterId).toList();
      }
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      list = list.where((v) {
        return v.title.toLowerCase().contains(q) ||
            v.topicName.toLowerCase().contains(q) ||
            v.subjectName.toLowerCase().contains(q) ||
            (v.chapterName != null && v.chapterName!.toLowerCase().contains(q));
      }).toList();
    }

    return list;
  }

  IconData _getLawIcon(String name) {
    if (name.contains('ফৌজদারী') || name.contains('কার্যবিধি')) return Icons.gavel_rounded;
    if (name.contains('দন্ডবিধি') || name.contains('দণ্ডবিধি')) return Icons.shield_rounded;
    if (name.contains('সাক্ষ্য')) return Icons.verified_user_rounded;
    if (name.contains('পিআরবি') || name.contains('পুলিশ')) return Icons.local_police_rounded;
    if (name.contains('সড়ক')) return Icons.directions_car_rounded;
    if (name.contains('মাইনর')) return Icons.menu_book_rounded;
    return Icons.play_circle_fill_rounded;
  }

  // --- PACKAGE UNLOCK MODAL ---
  void _showPackagesUnlockModal() async {
    List<dynamic> packages = [];

    try {
      final res = await ApiClient.dio.get('/packages');
      if (res.data['success'] == true) {
        packages = res.data['packages'] as List? ?? [];
      }
    } catch (_) {}

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Provider.of<ThemeProvider>(ctx, listen: false).isDarkMode;
        final user = Provider.of<AuthProvider>(context, listen: false).user;
        final balance = user?.walletBalance ?? 0.0;

        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 550, maxHeight: MediaQuery.of(ctx).size.height * 0.88),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.workspace_premium_rounded, color: Color(0xFFD97706), size: 22),
                          const SizedBox(width: 8),
                          Text('আইনচর্চা প্রিমিয়াম প্যাকেজসমূহ', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      IconButton(icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => Navigator.pop(ctx)),
                    ],
                  ),
                  const Divider(height: 12),
                  Text(
                    'আইনচর্চার সকল আইনের ধারা, ভিডিও লেকচার, অডিও, ৫,০০০+ এমসিকিউ প্রশ্নব্যাংক ও মডেল টেস্ট আনলক করতে প্যাকেজ বেছে নিন।',
                    style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.grey),
                  ),
                  const SizedBox(height: 10),

                  // Wallet Spendable Status Card
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.account_balance_wallet_rounded, size: 20, color: Color(0xFF059669)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text('ব্যয়যোগ্য ব্যালেন্স: ', style: AppTheme.bnStyle(fontSize: 11.5, color: isDark ? Colors.grey.shade400 : Colors.grey.shade700)),
                                  Text(
                                    '৳ ${BnFormatter.toBn(balance)}',
                                    style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                                  ),
                                ],
                              ),
                              if ((user?.walletLockedBalance ?? 0) > 0)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    'পেন্ডিং ব্যাচ আবেদন লকড: ৳ ${BnFormatter.toBn(user!.walletLockedBalance)} (মোট: ৳ ${BnFormatter.toBn(user.walletGrossBalance)})',
                                    style: AppTheme.bnStyle(fontSize: 10, color: const Color(0xFFD97706), fontWeight: FontWeight.w600),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            Provider.of<ShellNavigationProvider>(context, listen: false).switchTab(2);
                          },
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'রিচার্জ',
                            style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFFD97706)),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: packages.isEmpty
                        ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
                        : ListView.separated(
                            itemCount: packages.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (c, idx) {
                              final pkg = packages[idx];
                              final price = BnFormatter.parseDouble(pkg['price']);
                              final canAfford = balance >= price;
                              final waiveBatchFee = pkg['waive_platform_charge'] == true;

                              return Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: waiveBatchFee ? const Color(0xFF059669) : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
                                    width: waiveBatchFee ? 1.4 : 0.8,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(pkg['title'] ?? pkg['name'] ?? '', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFD97706).withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text('৳ ${BnFormatter.toBn(price)}', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: const Color(0xFFD97706))),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      waiveBatchFee ? '★ অ্যাপ স্টাডি + টিচার ব্যাচের প্ল্যাটফর্ম চার্জ ফ্রি অন্তর্ভুক্ত' : '★ শুধুমাত্র অ্যাপের প্রশ্নব্যাংক ও ভিডিও কনটেন্ট',
                                      style: AppTheme.bnStyle(fontSize: 11, color: waiveBatchFee ? const Color(0xFF059669) : Colors.grey, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 10),
                                    SizedBox(
                                      width: double.infinity,
                                      child: canAfford
                                          ? ElevatedButton.icon(
                                              onPressed: () async {
                                                final confirm = await showDialog<bool>(
                                                  context: ctx,
                                                  builder: (dlgCtx) => AlertDialog(
                                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                                    title: Row(
                                                      children: [
                                                        const Icon(Icons.help_outline_rounded, color: Color(0xFFD97706), size: 22),
                                                        const SizedBox(width: 8),
                                                        Text('প্যাকেজ ক্রয়ের নিশ্চয়তা', style: AppTheme.bnStyle(fontSize: 14.5, fontWeight: FontWeight.bold)),
                                                      ],
                                                    ),
                                                    content: Text(
                                                      'আপনি কি নিশ্চিত যে আপনার ওয়ালেট ব্যালেন্স থেকে ৳${BnFormatter.toBn(price)} কেটে নিয়ে "${pkg['title'] ?? pkg['name']}" প্যাকেজটি সক্রিয় করতে চান?',
                                                      style: AppTheme.bnStyle(fontSize: 12.5, height: 1.4),
                                                    ),
                                                    actions: [
                                                      TextButton(
                                                        onPressed: () => Navigator.pop(dlgCtx, false),
                                                        child: Text('বাতিল', style: AppTheme.bnStyle(color: Colors.grey)),
                                                      ),
                                                      ElevatedButton(
                                                        onPressed: () => Navigator.pop(dlgCtx, true),
                                                        style: ElevatedButton.styleFrom(
                                                          backgroundColor: const Color(0xFFD97706),
                                                          foregroundColor: Colors.white,
                                                        ),
                                                        child: Text('হ্যাঁ, নিশ্চিত করুন', style: AppTheme.bnStyle(fontWeight: FontWeight.bold)),
                                                      ),
                                                    ],
                                                  ),
                                                );

                                                if (confirm != true) return;

                                                if (ctx.mounted) Navigator.pop(ctx);
                                                try {
                                                  final buyRes = await ApiClient.dio.post('/packages/buy', data: {
                                                    'package_id': pkg['id'],
                                                    'payment_method': 'wallet',
                                                    'transaction_id': 'WALLET',
                                                  });
                                                  if (!mounted) return;
                                                  if (buyRes.data['success'] == true) {
                                                    final auth = Provider.of<AuthProvider>(context, listen: false);
                                                    final messenger = ScaffoldMessenger.of(context);
                                                    await auth.fetchProfile();
                                                    if (!mounted) return;
                                                    messenger.showSnackBar(
                                                      SnackBar(
                                                        content: Text(buyRes.data['message'] ?? 'প্যাকেজ সক্রিয় হয়েছে!', style: AppTheme.bnStyle(color: Colors.white)),
                                                        backgroundColor: const Color(0xFF059669),
                                                      ),
                                                    );
                                                    setState(() {});
                                                  }
                                                } on DioException catch (e) {
                                                  if (!mounted) return;
                                                  final msg = e.response?.data?['message']?.toString() ?? 'প্যাকেজ ক্রয় সম্পন্ন করা যায়নি।';
                                                  AppDialog.showError(context: context, title: 'ব্যর্থ হয়েছে', message: msg);
                                                } catch (e) {
                                                  if (!mounted) return;
                                                  AppDialog.showError(context: context, title: 'ব্যর্থ হয়েছে', message: 'প্যাকেজ ক্রয় সম্পন্ন করা যায়নি। পুনরায় চেষ্টা করুন।');
                                                }
                                              },
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: const Color(0xFF059669),
                                                padding: const EdgeInsets.symmetric(vertical: 8),
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                              ),
                                              icon: const Icon(Icons.check_circle_rounded, size: 16, color: Colors.white),
                                              label: Text('ওয়ালেট দিয়ে কিনুন (৳ ${BnFormatter.toBn(price)})', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                                            )
                                          : Row(
                                              children: [
                                                Expanded(
                                                  child: ElevatedButton.icon(
                                                    onPressed: () {
                                                      Navigator.pop(ctx);
                                                      AppDialog.showDirectPackagePaymentModal(
                                                        context,
                                                        pkg,
                                                        onSuccess: () => setState(() {}),
                                                      );
                                                    },
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor: const Color(0xFF0F766E),
                                                      padding: const EdgeInsets.symmetric(vertical: 8),
                                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                    ),
                                                    icon: const Icon(Icons.payment_rounded, size: 16, color: Colors.white),
                                                    label: Text('সরাসরি কিনুন (বিকাশ/নগদ)', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white)),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: OutlinedButton.icon(
                                                    onPressed: () {
                                                      Navigator.pop(ctx);
                                                      Provider.of<ShellNavigationProvider>(context, listen: false).switchTab(2);
                                                    },
                                                    style: OutlinedButton.styleFrom(
                                                      side: const BorderSide(color: Color(0xFFD97706)),
                                                      padding: const EdgeInsets.symmetric(vertical: 8),
                                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                    ),
                                                    icon: const Icon(Icons.account_balance_wallet_rounded, size: 16, color: Color(0xFFD97706)),
                                                    label: Text('ওয়ালেট রিচার্জ', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFFD97706))),
                                                  ),
                                                ),
                                              ],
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
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final authUser = Provider.of<AuthProvider>(context).user;
    final syncService = Provider.of<OfflineSyncService>(context);
    final hasSubPage = Provider.of<ShellNavigationProvider>(context).hasSubPage;

    final syncSubjects = syncService.subjects;
    final syncChapters = syncService.chapters;

    // Filtered Chapters for selected subject
    final activeChapters = _selectedSubject != null
        ? syncChapters.where((c) => c['subject_id'] == _selectedSubject!['id']).toList()
        : [];

    // Freemium 15 Items Limit
    final bool isPremiumEnforced = authUser?.appPremiumEnforced ?? true;
    final bool hasFullAccess = !isPremiumEnforced || (authUser?.hasActivePlan == true);

    final currentVideoList = _filteredVideos;
    final videosToDisplay = hasFullAccess ? currentVideoList : currentVideoList.take(15).toList();
    final bool showUnlockCard = !hasFullAccess && (currentVideoList.length > 15);

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: hasSubPage ? null : const AppTopBar(title: 'ভিডিও লেকচার হাব', showBackButton: true),
      body: Column(
        children: [
          // Search & Navigation Header Bar
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              border: Border(bottom: BorderSide(color: isDark ? AppColors.darkCardBorder : Colors.grey.shade200)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Search Input
                TextField(
                  onChanged: (val) {
                    setState(() {
                      _searchQuery = val;
                    });
                  },
                  style: AppTheme.bnStyle(
                    fontSize: 12.5,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'ভিডিও শিরোনাম, টপিক বা বিষয় দিয়ে খুঁজুন...',
                    hintStyle: AppTheme.bnStyle(fontSize: 12, color: isDark ? AppColors.darkTextSecondary : Colors.grey),
                    prefixIcon: Icon(Icons.search_rounded, size: 20, color: AppColors.primaryFor(isDark)),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              setState(() {
                                _searchQuery = '';
                              });
                            },
                          )
                        : null,
                    isDense: true,
                    filled: true,
                    fillColor: isDark ? const Color(0xFF0F172A) : Colors.grey.shade100,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  ),
                ),

                // Breadcrumb Navigation
                if (_selectedSubject != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      InkWell(
                        onTap: () {
                          setState(() {
                            if (_selectedChapterId != null) {
                              _selectedChapterId = null;
                            } else {
                              _selectedSubject = null;
                            }
                            _activeVideo = null;
                          });
                        },
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDC2626).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.arrow_back_rounded, size: 13, color: Color(0xFFDC2626)),
                              const SizedBox(width: 4),
                              Text(
                                _selectedChapterId != null ? 'অধ্যায় তালিকা' : 'সকল আইন ও বিষয়',
                                style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFFDC2626)),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${_selectedSubject!['name']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // Main Content Hierarchy
          Expanded(
            child: _buildMainContent(
              isDark: isDark,
              videosToDisplay: videosToDisplay,
              showUnlockCard: showUnlockCard,
              subjects: syncSubjects,
              activeChapters: activeChapters,
              currentVideoList: currentVideoList,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent({
    required bool isDark,
    required List<VideoLectureModel> videosToDisplay,
    required bool showUnlockCard,
    required List<dynamic> subjects,
    required List<dynamic> activeChapters,
    required List<VideoLectureModel> currentVideoList,
  }) {
    if (_isLoading && _allVideos.isEmpty) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }

    if (_errorMessage != null && _allVideos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error),
              const SizedBox(height: 12),
              Text(_errorMessage!, style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _fetchVideoLectures,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text('পুনরায় চেষ্টা করুন', style: AppTheme.bnStyle(fontSize: 12)),
              ),
            ],
          ),
        ),
      );
    }

    // LEVEL 1: ALL SUBJECTS LIST (When no subject selected & not searching)
    if (_selectedSubject == null && _searchQuery.isEmpty) {
      final activeSubjects = subjects.where((subj) {
        final subId = BnFormatter.parseInt(subj['id']);
        final count = _allVideos.where((v) => v.subjectId == subId).length;
        return count > 0; // Only show subjects where video lectures exist!
      }).toList();

      if (activeSubjects.isEmpty) {
        // FAILSAFE: If videos exist in database/cache, show them directly so user is never blocked!
        if (_allVideos.isNotEmpty) {
          return _buildVideosList(isDark, videosToDisplay, showUnlockCard, currentVideoList);
        }

        return RefreshIndicator(
          onRefresh: () async {
            final syncService = Provider.of<OfflineSyncService>(context, listen: false);
            await syncService.syncWithServer();
            await _fetchVideoLectures();
          },
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDC2626).withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.videocam_off_rounded, size: 48, color: Color(0xFFDC2626)),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'বর্তমানে কোনো ভিডিও লেকচার পাওয়া যায়নি',
                          style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'নতুন ভিডিও লেকচার যুক্ত হলে এখানে স্বয়ংক্রিয়ভাবে প্রদর্শিত হবে। পেজটি টান দিয়ে রিফ্রেশ করতে পারেন।',
                          style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 18),
                        ElevatedButton.icon(
                          onPressed: () async {
                            final syncService = Provider.of<OfflineSyncService>(context, listen: false);
                            await syncService.syncWithServer();
                            await _fetchVideoLectures();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFDC2626),
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.refresh_rounded, size: 18, color: Colors.white),
                          label: Text(
                            'সার্ভার থেকে রিফ্রেশ করুন',
                            style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      return RefreshIndicator(
        onRefresh: () async {
          final syncService = Provider.of<OfflineSyncService>(context, listen: false);
          await syncService.syncWithServer();
          await _fetchVideoLectures();
        },
        child: ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: activeSubjects.length + 1,
          itemBuilder: (context, index) {
            // Index 0: Quick access to "All Video Lectures"
            if (index == 0) {
              return Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 12),
                color: const Color(0xFFDC2626).withValues(alpha: 0.08),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: const Color(0xFFDC2626).withValues(alpha: 0.35), width: 1),
                ),
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _selectedSubject = {'id': -1, 'name': 'সকল ভিডিও লেকচার'};
                      _selectedChapterId = null;
                      _activeVideo = null;
                    });
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: const Color(0xFFDC2626),
                          child: const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('সকল ভিডিও লেকচার', style: AppTheme.bnStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: const Color(0xFFDC2626))),
                              const SizedBox(height: 2),
                              Text(
                                'মোট ${BnFormatter.toBn(_allVideos.length)}টি ভিডিও একনজরে দেখুন',
                                style: AppTheme.bnStyle(fontSize: 11.5, color: isDark ? Colors.white70 : Colors.black87),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_forward_ios_rounded, size: 15, color: Color(0xFFDC2626)),
                      ],
                    ),
                  ),
                ),
              );
            }

            final subj = activeSubjects[index - 1];
            final name = (subj['name'] ?? 'আইন').toString();
            final count = _allVideos.where((v) => v.subjectId == BnFormatter.parseInt(subj['id'])).length;

            return Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 10),
              color: isDark ? AppColors.darkSurface : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
              ),
              child: InkWell(
                onTap: () {
                  setState(() {
                    _selectedSubject = subj;
                    _selectedChapterId = null;
                    _activeVideo = null;
                  });
                },
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: const Color(0xFFDC2626).withValues(alpha: 0.12),
                        child: Icon(_getLawIcon(name), color: const Color(0xFFDC2626), size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Text(
                              '${BnFormatter.toBn(count)}টি ভিডিও লেকচার',
                              style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.arrow_forward_ios_rounded, size: 15, color: Colors.grey),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
    }

    // LEVEL 2: DIRECT VIDEO LIST WITH CHAPTER CHIPS
    return Column(
      children: [
        // Horizontal Chapter Filter Chips
        if (_selectedSubject != null && _searchQuery.isEmpty && activeChapters.isNotEmpty)
          _buildChapterFilterBar(isDark, activeChapters),

        // Video Cards List
        Expanded(
          child: _buildVideosList(isDark, videosToDisplay, showUnlockCard, currentVideoList),
        ),
      ],
    );
  }

  Widget _buildVideosList(
    bool isDark,
    List<VideoLectureModel> videosToDisplay,
    bool showUnlockCard,
    List<VideoLectureModel> currentVideoList,
  ) {
    return RefreshIndicator(
      onRefresh: _fetchVideoLectures,
      child: videosToDisplay.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.videocam_off_rounded, size: 54, color: Colors.grey),
                    const SizedBox(height: 12),
                    Text('এই অধ্যায়ে কোনো ভিডিও লেকচার পাওয়া যায়নি', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('অন্য কোনো অধ্যায় নির্বাচন করুন অথবা সকল অধ্যায় বেছে নিন।',
                        textAlign: TextAlign.center, style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 30),
              itemCount: videosToDisplay.length + (showUnlockCard ? 1 : 0),
              itemBuilder: (context, index) {
                if (showUnlockCard && index == videosToDisplay.length) {
                  return _buildUnlockCard(isDark, currentVideoList.length - 15);
                }
                final video = videosToDisplay[index];
                return _buildVideoCard(video, isDark);
              },
            ),
    );
  }

  // --- HORIZONTAL CHAPTER FILTER BAR ---
  Widget _buildChapterFilterBar(bool isDark, List<dynamic> activeChapters) {
    return Container(
      width: double.infinity,
      color: isDark ? AppColors.darkSurface : Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            // Chip 1: All Chapters
            _buildFilterChip(
              label: 'সকল অধ্যায় (${BnFormatter.toBn(_allVideos.where((v) => v.subjectId == _selectedSubject!['id']).length)})',
              isSelected: _selectedChapterId == null,
              onTap: () => setState(() => _selectedChapterId = null),
              isDark: isDark,
            ),
            const SizedBox(width: 8),

            // Chip 2: General Videos
            _buildFilterChip(
              label: 'সাধারণ ভিডিও',
              isSelected: _selectedChapterId == 0,
              onTap: () => setState(() => _selectedChapterId = 0),
              isDark: isDark,
            ),
            const SizedBox(width: 8),

            // Subsequent Chips: Individual Chapters
            ...activeChapters.map((chap) {
              final chapId = BnFormatter.parseInt(chap['id']);
              final chapCount = _allVideos.where((v) => v.chapterId == chapId).length;
              final numberStr = chap['number'] != null ? 'অধ্যায় ${chap['number']}' : '';
              final headingStr = chap['heading']?.toString() ?? '';
              final title = numberStr.isNotEmpty ? '$numberStr: $headingStr' : headingStr;

              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _buildFilterChip(
                  label: '$title (${BnFormatter.toBn(chapCount)})',
                  isSelected: _selectedChapterId == chapId,
                  onTap: () => setState(() => _selectedChapterId = chapId),
                  isDark: isDark,
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFFDC2626)
              : (isDark ? const Color(0xFF0F172A) : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? const Color(0xFFDC2626)
                : (isDark ? AppColors.darkCardBorder : Colors.grey.shade300),
            width: 0.8,
          ),
        ),
        child: Text(
          label,
          style: AppTheme.bnStyle(
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
          ),
        ),
      ),
    );
  }

  // --- UNLOCK CARD FOR FREEMIUM LIMIT ---
  Widget _buildUnlockCard(bool isDark, int remainingCount) {
    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF1E293B), const Color(0xFF0F172A)]
              : [const Color(0xFFFEF3C7), const Color(0xFFFFFBEB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD97706), width: 1.2),
      ),
      child: Column(
        children: [
          const Icon(Icons.workspace_premium_rounded, color: Color(0xFFD97706), size: 36),
          const SizedBox(height: 8),
          Text(
            'আরও ${BnFormatter.toBn(remainingCount)}টি ভিডিও দেখতে প্যাকেজ সক্রিয় করুন',
            style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold, color: isDark ? Colors.amber.shade300 : const Color(0xFFB45309)),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'প্রথম ১৫টি ভিডিও সম্পূর্ণ ফ্রি। পরবর্তী সকল ভিডিও লেকচার দেখতে প্রিমিয়াম প্যাকেজ আনলক করুন।',
            textAlign: TextAlign.center,
            style: AppTheme.bnStyle(fontSize: 11.5, color: isDark ? Colors.white70 : Colors.black87),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _showPackagesUnlockModal,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD97706),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(Icons.lock_open_rounded, size: 16, color: Colors.white),
            label: Text('প্রিমিয়াম প্যাকেজ আনলক করুন', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // --- PROFESSIONAL VIDEO CARD WITH HIGH-RES THUMBNAIL & CLEAN EMBED PLAYER ---
  Widget _buildVideoCard(VideoLectureModel video, bool isDark) {
    final isPlayingThisVideo = _activeVideo?.id == video.id;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isPlayingThisVideo
              ? const Color(0xFFDC2626)
              : (isDark ? Colors.white.withValues(alpha: 0.12) : Colors.grey.shade300),
          width: isPlayingThisVideo ? 1.2 : 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. RESPONSIVE 16:9 FULL-WIDTH VIDEO PLAYER CONTAINER OR THUMBNAIL
          if (isPlayingThisVideo) ...[
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                  child: video.sourceType == 'upload'
                      ? AppHtmlView(
                          html: '''
                            <div style="position:relative; width:100%; height:0; padding-bottom:56.25%; background:#000; overflow:hidden;">
                              <video controls autoplay preload="metadata" playsinline controlsList="nodownload" style="position:absolute; top:0; left:0; width:100%; height:100%; object-fit:contain; background:#000;">
                                <source src="${ApiEndpoints.resolveImageUrl(video.videoUrl)}" type="video/mp4">
                                আপনার ব্রাউজারে বা ডিভাইসে এই ভিডিওটি প্লে করা যাচ্ছে না।
                              </video>
                            </div>
                          ''',
                        )
                      : AppHtmlView(
                          html: '''
                            <div style="position:relative; width:100%; height:0; padding-bottom:56.25%; background:#000; overflow:hidden;">
                              <iframe
                                style="position:absolute; top:0; left:0; width:100%; height:100%; border:none; background:#000;"
                                src="${video.embedUrl}"
                                title="${video.title}"
                                frameborder="0"
                                allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share; fullscreen"
                                allowfullscreen="true">
                              </iframe>
                            </div>
                          ''',
                        ),
                ),
              ),
            ),
          ] else ...[
            // FULL-WIDTH THUMBNAIL PREVIEW WITH PLAY BUTTON
            InkWell(
              onTap: () {
                setState(() => _activeVideo = video);
              },
              borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                        image: video.effectiveYoutubeId != null
                            ? DecorationImage(
                                image: NetworkImage('https://img.youtube.com/vi/${video.effectiveYoutubeId}/hqdefault.jpg'),
                                fit: BoxFit.cover,
                                opacity: 0.88,
                              )
                            : null,
                      ),
                      child: video.effectiveYoutubeId == null
                          ? const Center(
                              child: Icon(Icons.play_circle_fill_rounded, size: 54, color: Color(0xFFDC2626)),
                            )
                          : null,
                    ),
                  ),

                  // Bottom Gradient Shadow for readability
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.black.withValues(alpha: 0.75), Colors.transparent],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                      ),
                    ),
                  ),

                  // Glowing Play Circle
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDC2626).withValues(alpha: 0.90),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.red.withValues(alpha: 0.4),
                          blurRadius: 10,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 32),
                  ),

                  // Source Type Badge (YOUTUBE / DIRECT MP4)
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.70),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        video.sourceType.toUpperCase(),
                        style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // 2. DETAILS FOOTER
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Subject & Chapter Badges
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDC2626).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        video.subjectName,
                        style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFFDC2626)),
                      ),
                    ),
                    if (video.chapterName != null && video.chapterName!.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            video.chapterName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.bnStyle(fontSize: 10, color: isDark ? Colors.grey.shade300 : Colors.grey.shade700, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),

                // Title
                Text(
                  video.title,
                  style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),

                if (video.topicName.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text('টপিক: ${video.topicName}', style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.grey.shade600)),
                ],
                const SizedBox(height: 10),

                // Play / Stop Action Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'উৎস: ${video.sourceType.toUpperCase()} | ${video.formattedSize}',
                        style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (video.effectiveYoutubeId != null || video.sourceType == 'youtube')
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: OutlinedButton.icon(
                          onPressed: () => _openExternalVideo(video),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xFFDC2626), width: 0.9),
                            foregroundColor: const Color(0xFFDC2626),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          icon: const Icon(Icons.open_in_new_rounded, size: 14),
                          label: Text(
                            'ইউটিউব',
                            style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ElevatedButton.icon(
                      onPressed: () {
                        setState(() {
                          _activeVideo = isPlayingThisVideo ? null : video;
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isPlayingThisVideo ? Colors.red.shade600 : const Color(0xFFDC2626),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        elevation: 0,
                      ),
                      icon: Icon(
                        isPlayingThisVideo ? Icons.stop_rounded : Icons.play_arrow_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                      label: Text(
                        isPlayingThisVideo ? 'প্লেয়ার বন্ধ' : 'ভিডিও দেখুন',
                        style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
