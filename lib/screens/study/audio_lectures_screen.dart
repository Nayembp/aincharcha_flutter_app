import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/services/audio_lecture_player_service.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/voice_search_field.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_dialog.dart';
import '../../models/audio_lecture_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/download_provider.dart';
import '../../providers/shell_navigation_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/app_top_bar.dart';
import '../wallet/wallet_screen.dart';

class AudioLecturesScreen extends StatefulWidget {
  final int? initialSubjectId;
  const AudioLecturesScreen({super.key, this.initialSubjectId});

  @override
  State<AudioLecturesScreen> createState() => _AudioLecturesScreenState();
}

class _AudioLecturesScreenState extends State<AudioLecturesScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<AudioLectureModel> _allAudios = [];

  Map<String, dynamic>? _selectedSubject;
  int? _selectedChapterId; // null = all chapters, 0 = general lectures, >0 = specific chapter
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  // Shared singleton background audio player service
  final AudioLecturePlayerService _playerService = AudioLecturePlayerService.instance;

  void _onPlayerServiceChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _playerService.addListener(_onPlayerServiceChanged);

    // 0ms INSTANT LOAD: Load cached audios immediately from storage before any network request
    final cached = StorageService.getCachedAudioLectures();
    if (cached.isNotEmpty) {
      try {
        _allAudios = cached
            .map((a) => AudioLectureModel.fromJson(a as Map<String, dynamic>))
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
          _selectedSubject = match;
        }
      }
    });
    _fetchAudioLectures();
  }

  @override
  void dispose() {
    _playerService.removeListener(_onPlayerServiceChanged);
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchAudioLectures() async {
    if (_allAudios.isEmpty) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final res = await ApiClient.dio.get(ApiEndpoints.audioLectures);
      if (res.data['success'] == true) {
        final rawList = res.data['audios'] as List? ?? [];
        final list = rawList
            .map((a) => AudioLectureModel.fromJson(a as Map<String, dynamic>))
            .toList();

        setState(() {
          _allAudios = list;
          _isLoading = false;
        });
        await StorageService.saveCachedAudioLectures(rawList);
      } else {
        if (_allAudios.isEmpty) {
          setState(() {
            _errorMessage = res.data['message'] ?? 'অডিও লেকচার লোড করা যায়নি।';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (_allAudios.isEmpty) {
        setState(() {
          _errorMessage = 'অডিও লেকচার লোড করতে নেটওয়ার্ক সমস্যা হয়েছে।';
          _isLoading = false;
        });
      }
    }
  }

  // Filter logic based on Subject, Chapter and Search Query
  List<AudioLectureModel> get _filteredAudios {
    List<AudioLectureModel> list = _allAudios;

    if (_selectedSubject != null) {
      final subId = _selectedSubject!['id'];
      list = list.where((a) => a.subjectId == subId).toList();
    }

    if (_selectedChapterId != null && _selectedChapterId != -1) {
      if (_selectedChapterId == 0) {
        list = list.where((a) => a.chapterId == null).toList();
      } else {
        list = list.where((a) => a.chapterId == _selectedChapterId).toList();
      }
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      list = list.where((a) {
        return a.title.toLowerCase().contains(q) ||
            a.topicName.toLowerCase().contains(q) ||
            a.subjectName.toLowerCase().contains(q) ||
            (a.chapterName != null && a.chapterName!.toLowerCase().contains(q));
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
    return Icons.headphones_rounded;
  }

  String _formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(d.inMinutes.remainder(60));
    final seconds = twoDigits(d.inSeconds.remainder(60));
    return '${BnFormatter.toBn(minutes)}:${BnFormatter.toBn(seconds)}';
  }

  Future<void> _toggleAudioPlay(AudioLectureModel audio, String localPath) async {
    try {
      await _playerService.toggleOrPlay(
        audio,
        playlist: _filteredAudios,
      );
    } catch (e) {
      if (mounted) {
        AppDialog.showError(
          context: context,
          title: 'প্লেব্যাক সমস্যা',
          message: 'অডিও ফাইলটি প্লে করতে সমস্যা হয়েছে। অডিও ফাইলটি ফাইল রিফ্রেশ বা রে-ডাউনলোড করে চেষ্টা করুন।',
        );
      }
    }
  }

  Future<void> _stopAudio() async {
    await _playerService.stop();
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
                    'আইনচর্চার সকল আইনের ধারা, অডিও ও ভিডিও লেকচার, ৫,০০০+ এমসিকিউ প্রশ্নব্যাংক ও মডেল টেস্ট আনলক করতে প্যাকেজ বেছে নিন।',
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
                            Provider.of<ShellNavigationProvider>(context, listen: false).pushSubPage(const WalletScreen(), title: 'ওয়ালেট ও রিচার্জ');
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
                                      waiveBatchFee ? '★ অ্যাপ স্টাডি + টিচার ব্যাচের প্ল্যাটফর্ম চার্জ ফ্রি অন্তর্ভুক্ত' : '★ শুধুমাত্র অ্যাপের প্রশ্নব্যাংক ও অডিও-ভিডিও কনটেন্ট',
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
                                                      Provider.of<ShellNavigationProvider>(context, listen: false).pushSubPage(const WalletScreen(), title: 'ওয়ালেট ও রিচার্জ');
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

    final subjects = syncService.subjects;
    final chapters = syncService.chapters;

    // Filtered Chapters for selected subject
    final activeChapters = _selectedSubject != null
        ? chapters.where((c) => c['subject_id'] == _selectedSubject!['id']).toList()
        : [];

    // Dynamic Sub-Module Free/Paid & Limit Check
    final bool isPremiumEnforced = authUser?.appPremiumEnforced ?? true;
    final modCfg = syncService.platformInfo['module_limits']?['audio'];
    final bool isModulePaid = (modCfg is Map) ? (modCfg['is_paid'] == true) : false;
    final int freeLimit = (modCfg is Map) ? (int.tryParse(modCfg['free_limit']?.toString() ?? '') ?? 15) : 15;
    final bool hasFullAccess = !isPremiumEnforced || !isModulePaid || (authUser?.hasActivePlan == true);

    final currentAudioList = _filteredAudios;
    final audiosToDisplay = hasFullAccess ? currentAudioList : currentAudioList.take(freeLimit).toList();
    final bool showUnlockCard = !hasFullAccess && (currentAudioList.length > freeLimit);

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: hasSubPage ? null : const AppTopBar(title: 'অডিও লেকচার হাব', showBackButton: true),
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
                VoiceSearchField(
                  controller: _searchCtrl,
                  hintText: 'অডিও শিরোনাম, টপিক বা বিষয় দিয়ে খুঁজুন...',
                  isDark: isDark,
                  onChanged: (val) => setState(() => _searchQuery = val),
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
                              Provider.of<ShellNavigationProvider>(context, listen: false).setLocalBackHandler(null);
                            }
                          });
                        },
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.arrow_back_rounded, size: 13, color: AppColors.primary),
                              const SizedBox(width: 4),
                              Text(
                                _selectedChapterId != null ? 'অধ্যায় তালিকা' : 'সকল আইন ও বিষয়',
                                style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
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
              audiosToDisplay: audiosToDisplay,
              showUnlockCard: showUnlockCard,
              subjects: subjects,
              activeChapters: activeChapters,
              currentAudioList: currentAudioList,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent({
    required bool isDark,
    required List<AudioLectureModel> audiosToDisplay,
    required bool showUnlockCard,
    required List<dynamic> subjects,
    required List<dynamic> activeChapters,
    required List<AudioLectureModel> currentAudioList,
  }) {
    if (_isLoading && _allAudios.isEmpty) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }

    if (_errorMessage != null && _allAudios.isEmpty) {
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
                onPressed: _fetchAudioLectures,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text('পুনরায় চেষ্টা করুন', style: AppTheme.bnStyle(fontSize: 12)),
              ),
            ],
          ),
        ),
      );
    }

    // LEVEL 1: ALL SUBJECTS / LAWS LIST (When no subject selected & not searching)
    if (_selectedSubject == null && _searchQuery.isEmpty) {
      final activeSubjects = subjects.where((subj) {
        final subId = BnFormatter.parseInt(subj['id']);
        final count = _allAudios.where((a) => a.subjectId == subId).length;
        return count > 0; // Only show subjects where audio lectures exist!
      }).toList();

      if (activeSubjects.isEmpty) {
        return RefreshIndicator(
          onRefresh: () async {
            final syncService = Provider.of<OfflineSyncService>(context, listen: false);
            await syncService.syncWithServer();
            await _fetchAudioLectures();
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
                            color: AppColors.primary.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.headphones_rounded, size: 48, color: AppColors.primary),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'বর্তমানে কোনো অডিও লেকচার পাওয়া যায়নি',
                          style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'নতুন অডিও লেকচার যুক্ত হলে এখানে স্বয়ংক্রিয়ভাবে প্রদর্শিত হবে। পেজটি টান দিয়ে রিফ্রেশ করতে পারেন।',
                          style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 18),
                        ElevatedButton.icon(
                          onPressed: () async {
                            final syncService = Provider.of<OfflineSyncService>(context, listen: false);
                            await syncService.syncWithServer();
                            await _fetchAudioLectures();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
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
          await _fetchAudioLectures();
        },
        child: ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: activeSubjects.length,
          itemBuilder: (context, index) {
            final subj = activeSubjects[index];
            final name = (subj['name'] ?? 'আইন').toString();
            final count = _allAudios.where((a) => a.subjectId == BnFormatter.parseInt(subj['id'])).length;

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
                  });
                  Provider.of<ShellNavigationProvider>(context, listen: false).setLocalBackHandler(() {
                    if (mounted) {
                      setState(() {
                        _selectedSubject = null;
                        _selectedChapterId = null;
                      });
                    }
                  });
                },
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: const Color(0xFFEA580C).withValues(alpha: 0.12),
                        child: Icon(_getLawIcon(name), color: const Color(0xFFEA580C), size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Text(
                              '${BnFormatter.toBn(count)}টি অডিও লেকচার',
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

    // LEVEL 2: DIRECT AUDIO LIST FOR SELECTED SUBJECT (With Chapter Chips)
    return Column(
      children: [
        // Horizontal Chapter / Topic Chips Filter
        if (_selectedSubject != null && _searchQuery.isEmpty && activeChapters.isNotEmpty)
          _buildChapterChipsFilter(activeChapters, isDark),

        // Audio Cards List
        Expanded(
          child: RefreshIndicator(
            onRefresh: _fetchAudioLectures,
            child: audiosToDisplay.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.mic_off_rounded, size: 54, color: Colors.grey),
                          const SizedBox(height: 12),
                          Text('এই অধ্যায়ে কোনো অডিও লেকচার পাওয়া যায়নি', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Text('অন্য কোনো অধ্যায় নির্বাচন করুন অথবা সকল অধ্যায় বেছে নিন।',
                              textAlign: TextAlign.center, style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 30),
                    itemCount: audiosToDisplay.length + (showUnlockCard ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (showUnlockCard && index == audiosToDisplay.length) {
                        return _buildUnlockCard(isDark, currentAudioList.length - 15);
                      }
                      final audio = audiosToDisplay[index];
                      return _buildAudioCard(audio, isDark);
                    },
                  ),
          ),
        ),
      ],
    );
  }

  // --- CHAPTER CHIPS FILTER ROW ---
  Widget _buildChapterChipsFilter(List<dynamic> activeChapters, bool isDark) {
    return Container(
      width: double.infinity,
      color: isDark ? AppColors.darkSurface : Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            // All Chapters Chip
            _buildFilterChip(
              label: 'সকল অধ্যায় (${BnFormatter.toBn(_allAudios.where((a) => a.subjectId == _selectedSubject!['id']).length)})',
              isSelected: _selectedChapterId == null,
              onTap: () => setState(() => _selectedChapterId = null),
              isDark: isDark,
            ),
            const SizedBox(width: 8),

            // General / Subject-level Chip
            _buildFilterChip(
              label: 'সাধারণ অডিও',
              isSelected: _selectedChapterId == 0,
              onTap: () => setState(() => _selectedChapterId = 0),
              isDark: isDark,
            ),
            const SizedBox(width: 8),

            // Individual Chapter Chips
            ...activeChapters.map((chap) {
              final chapId = BnFormatter.parseInt(chap['id']);
              final chapCount = _allAudios.where((a) => a.chapterId == chapId).length;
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
              ? AppColors.primary
              : (isDark ? const Color(0xFF0F172A) : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? AppColors.primary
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
            'আরও ${BnFormatter.toBn(remainingCount)}টি অডিও শুনতে প্যাকেজ সক্রিয় করুন',
            style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold, color: isDark ? Colors.amber.shade300 : const Color(0xFFB45309)),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'প্রথম ১৫টি অডিও সম্পূর্ণ ফ্রি। পরবর্তী সকল অডিও লেকচার শুনতে প্রিমিয়াম প্যাকেজ আনলক করুন।',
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

  // --- MODERN GLASSMORPHIC COMPACT NARROW AUDIO CARD ---
  Widget _buildAudioCard(AudioLectureModel audio, bool isDark) {
    final downloadProvider = Provider.of<DownloadProvider>(context);
    final audioTitleKey = 'অডিও_${audio.id}_${audio.title}';
    final existingDownload = downloadProvider.findDownload(title: audioTitleKey, url: audio.fileUrl);

    bool isDownloadedLocally = false;
    bool needsUpdate = false;

    if (existingDownload != null) {
      if (kIsWeb) {
        isDownloadedLocally = true;
      } else {
        try {
          final file = File(existingDownload.localPath);
          if (file.existsSync() && file.lengthSync() > 0) {
            isDownloadedLocally = true;
            if (existingDownload.fileSize > 0 && existingDownload.fileSize != audio.fileSize) {
              needsUpdate = true;
            }
          }
        } catch (_) {}
      }
    }

    final isCurrentlyDownloading = downloadProvider.isDownloading && downloadProvider.currentDownloadingTitle == audioTitleKey;
    final isQueuedForDownload = downloadProvider.isQueued(audioTitleKey);
    final isPlayingThisAudio = _playerService.currentAudio?.id == audio.id;
    final isPlaying = _playerService.isPlaying;
    final position = _playerService.position;
    final duration = _playerService.duration;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isPlayingThisAudio
            ? (isDark
                ? const Color(0xFF052E16).withValues(alpha: 0.85)
                : const Color(0xFFECFDF5).withValues(alpha: 0.90))
            : (isDark
                ? const Color(0xFF1E293B).withValues(alpha: 0.65)
                : Colors.white.withValues(alpha: 0.85)),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isPlayingThisAudio
              ? const Color(0xFF059669)
              : (isDark ? Colors.white.withValues(alpha: 0.12) : Colors.grey.shade300),
          width: isPlayingThisAudio ? 1.2 : 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // SINGLE NARROW COMPACT HEADER ROW
          Row(
            children: [
              // Glass Avatar Icon
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isPlayingThisAudio
                      ? const Color(0xFF059669).withValues(alpha: 0.18)
                      : AppColors.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isPlayingThisAudio
                        ? const Color(0xFF059669).withValues(alpha: 0.4)
                        : AppColors.primary.withValues(alpha: 0.2),
                  ),
                ),
                child: Icon(
                  isPlayingThisAudio
                      ? (isPlaying ? Icons.graphic_eq_rounded : Icons.pause_rounded)
                      : Icons.headphones_rounded,
                  size: 19,
                  color: isPlayingThisAudio ? const Color(0xFF059669) : AppColors.primary,
                ),
              ),
              const SizedBox(width: 10),

              // Title & Subtitle Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      audio.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bnStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            audio.subjectName,
                            style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: AppColors.primary),
                          ),
                        ),
                        if (audio.chapterName != null && audio.chapterName!.isNotEmpty) ...[
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '• ${audio.chapterName!}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey.shade600),
                            ),
                          ),
                        ],
                        const SizedBox(width: 4),
                        Text(
                          BnFormatter.toBn(audio.formattedSize),
                          style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // RIGHT SIDE GLASS ACTION BUTTONS
              if (isCurrentlyDownloading) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          value: downloadProvider.downloadProgress > 0 ? downloadProvider.downloadProgress : null,
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${(downloadProvider.downloadProgress * 100).toInt()}%',
                        style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.primary),
                      ),
                    ],
                  ),
                ),
              ] else if (isQueuedForDownload) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.hourglass_top_rounded, size: 15, color: Colors.amber),
                      const SizedBox(width: 3),
                      Text(
                        'কিউতে',
                        style: AppTheme.bnStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.amber.shade700),
                      ),
                    ],
                  ),
                ),
              ] else if (needsUpdate) ...[
                IconButton(
                  onPressed: () => _triggerDownload(audio, audioTitleKey),
                  tooltip: 'আপডেট ডাউনলোড করুন',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                    padding: const EdgeInsets.all(6),
                  ),
                  icon: Icon(Icons.download_rounded, size: 18, color: AppColors.primary),
                ),
              ] else if (isDownloadedLocally) ...[
                IconButton(
                  onPressed: () => _toggleAudioPlay(audio, existingDownload?.localPath ?? ''),
                  tooltip: isPlayingThisAudio ? (isPlaying ? 'পজ' : 'প্লে') : 'শুনুন',
                  style: IconButton.styleFrom(
                    backgroundColor: isPlayingThisAudio
                        ? Colors.red.shade600
                        : const Color(0xFF059669),
                    padding: const EdgeInsets.all(6),
                  ),
                  icon: Icon(
                    isPlayingThisAudio
                        ? (isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded)
                        : Icons.play_arrow_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
              ] else ...[
                IconButton(
                  onPressed: () => _triggerDownload(audio, audioTitleKey),
                  tooltip: 'ডাউনলোড করুন',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                    padding: const EdgeInsets.all(6),
                  ),
                  icon: Icon(Icons.download_rounded, size: 18, color: AppColors.primary),
                ),
              ],
            ],
          ),

          // INLINE EXPANDED GLASS PLAYER DRAWER (ONLY ACTIVE FOR CURRENT PLAYING AUDIO)
          if (isPlayingThisAudio) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0F172A).withValues(alpha: 0.75)
                    : const Color(0xFFF1F5F9).withValues(alpha: 0.90),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF059669).withValues(alpha: 0.3)),
              ),
              child: Column(
                children: [
                  // Position & Duration Text + Auto-Play + Speed Control
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatDuration(position),
                        style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: _playerService.toggleAutoPlay,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: _playerService.autoPlayEnabled
                                    ? const Color(0xFF059669).withValues(alpha: 0.14)
                                    : Colors.grey.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.playlist_play_rounded,
                                    size: 14,
                                    color: _playerService.autoPlayEnabled ? const Color(0xFF059669) : Colors.grey,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    _playerService.autoPlayEnabled ? 'অটো: চালু' : 'অটো: বন্ধ',
                                    style: AppTheme.bnStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: _playerService.autoPlayEnabled ? const Color(0xFF059669) : Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          PopupMenuButton<double>(
                            tooltip: 'প্লেব্যাক স্পিড',
                            initialValue: _playerService.playbackSpeed,
                            onSelected: _playerService.setPlaybackSpeed,
                            itemBuilder: (_) => AudioLecturePlayerService.speedOptions.map((spd) {
                              final label = spd == spd.toInt().toDouble()
                                  ? '${spd.toInt()}.0x'
                                  : '${spd}x';
                              return PopupMenuItem<double>(
                                value: spd,
                                height: 34,
                                child: Text(
                                  label,
                                  style: AppTheme.bnStyle(
                                    fontSize: 12,
                                    fontWeight: spd == _playerService.playbackSpeed ? FontWeight.bold : FontWeight.normal,
                                    color: spd == _playerService.playbackSpeed ? AppColors.primary : null,
                                  ),
                                ),
                              );
                            }).toList(),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.speed_rounded, size: 13, color: AppColors.primary),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${_playerService.playbackSpeed}x',
                                    style: AppTheme.bnStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        _formatDuration(duration),
                        style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey),
                      ),
                    ],
                  ),

                  // Smooth Glass Seek Slider
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 2.5,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                    ),
                    child: Slider(
                      value: position.inSeconds.toDouble().clamp(
                            0.0,
                            duration.inSeconds.toDouble() > 0 ? duration.inSeconds.toDouble() : 100.0,
                          ),
                      min: 0.0,
                      max: duration.inSeconds.toDouble() > 0 ? duration.inSeconds.toDouble() : 100.0,
                      activeColor: const Color(0xFF059669),
                      inactiveColor: Colors.grey.withValues(alpha: 0.3),
                      onChanged: (val) {
                        _playerService.seek(Duration(seconds: val.toInt()));
                      },
                    ),
                  ),

                  // Glass Controls Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Previous Lecture
                      IconButton(
                        icon: Icon(
                          Icons.skip_previous_rounded,
                          size: 22,
                          color: _playerService.hasPrevious ? null : Colors.grey.withValues(alpha: 0.4),
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: _playerService.hasPrevious ? _playerService.skipToPrevious : null,
                      ),
                      const SizedBox(width: 10),

                      // -10s Seek
                      IconButton(
                        icon: const Icon(Icons.replay_10_rounded, size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () {
                          final target = position - const Duration(seconds: 10);
                          _playerService.seek(target < Duration.zero ? Duration.zero : target);
                        },
                      ),
                      const SizedBox(width: 12),

                      // Play / Pause Glass Circle
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: const Color(0xFF059669),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: Icon(isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: Colors.white, size: 20),
                          onPressed: () => _toggleAudioPlay(audio, existingDownload?.localPath ?? ''),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Stop Glass Circle
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: Colors.red.shade600,
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: const Icon(Icons.stop_rounded, color: Colors.white, size: 18),
                          onPressed: _stopAudio,
                        ),
                      ),
                      const SizedBox(width: 12),

                      // +10s Seek
                      IconButton(
                        icon: const Icon(Icons.forward_10_rounded, size: 20),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () {
                          final target = position + const Duration(seconds: 10);
                          _playerService.seek(target > duration ? duration : target);
                        },
                      ),
                      const SizedBox(width: 10),

                      // Next Lecture
                      IconButton(
                        icon: Icon(
                          Icons.skip_next_rounded,
                          size: 22,
                          color: _playerService.hasNext ? null : Colors.grey.withValues(alpha: 0.4),
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: _playerService.hasNext ? _playerService.skipToNext : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _triggerDownload(AudioLectureModel audio, String titleKey) {
    final downloadProvider = Provider.of<DownloadProvider>(context, listen: false);
    downloadProvider.startDownload(
      url: audio.fileUrl,
      title: titleKey,
      fileType: 'audio',
    );
  }
}
