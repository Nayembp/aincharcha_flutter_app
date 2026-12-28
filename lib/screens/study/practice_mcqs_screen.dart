import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_html_view.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../core/widgets/app_dialog.dart';
import '../../core/widgets/packages_unlock_card.dart';
import '../../core/widgets/category_progress_bar.dart';
import '../../core/widgets/study_action_row.dart';
import '../../core/widgets/voice_search_field.dart';
import '../../providers/auth_provider.dart';
import '../../providers/shell_navigation_provider.dart';
import '../../providers/theme_provider.dart';
import '../wallet/wallet_screen.dart';

class PracticeMcqsScreen extends StatefulWidget {
  final int? initialSubjectId;
  const PracticeMcqsScreen({super.key, this.initialSubjectId});

  @override
  State<PracticeMcqsScreen> createState() => _PracticeMcqsScreenState();
}

class _PracticeMcqsScreenState extends State<PracticeMcqsScreen> {
  static final Map<int, List<dynamic>> _cachedSubjectMcqs = {};
  Map<String, dynamic>? _selectedSubject;
  String _topicSearch = '';
  String _questionSearch = '';
  bool _showFavoritesOnly = false;
  final _searchController = TextEditingController();
  final _topicSearchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _isLoadingLive = false;
  List<dynamic> _liveQuestions = [];
  bool _isStudyMode = false;
  int _visibleCount = 25;

  // Quiz state for practice mode
  final Map<int, String> _userAnswers = {};
  final Set<int> _showExplanation = {};
  int _correctCount = 0;
  int _wrongCount = 0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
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
          _onSelectSubject(match);
        }
      }
    });
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 250) {
      if (mounted) {
        setState(() {
          _visibleCount += 25;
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

  void _onSelectSubject(Map<String, dynamic> subject) {
    final syncService = Provider.of<OfflineSyncService>(context, listen: false);
    final subId = BnFormatter.parseInt(subject['id']);

    final localCached = syncService.cachedMcqs
        .where((m) => (m['topic_id'] == subId || m['category_id'] == subId || m['subject_id'] == subId))
        .toList();
    final cached = _cachedSubjectMcqs[subId] ?? localCached;

    setState(() {
      _selectedSubject = subject;
      _questionSearch = '';
      _searchController.clear();
      _userAnswers.clear();
      _showExplanation.clear();
      _correctCount = 0;
      _wrongCount = 0;
      _liveQuestions = cached;
      _visibleCount = 25;
      _isLoadingLive = cached.isEmpty;
    });

    // Always fetch full subject MCQs from API if not yet cached for this subject,
    // because offline bundle only stores a partial subset (e.g. 200/500 out of 2217).
    if (_cachedSubjectMcqs[subId] == null) {
      _fetchLiveQuestions(subId);
    }
  }

  Future<void> _fetchLiveQuestions(int subjectId) async {
    if (_liveQuestions.isEmpty) {
      setState(() => _isLoadingLive = true);
    }
    try {
      final res = await ApiClient.dio.get('/practice/mcqs', queryParameters: {'subject_id': subjectId});
      if (res.data['success'] == true) {
        final data = res.data['questions'];
        final list = (data is Map && data['data'] is List) ? data['data'] : (data is List ? data : []);
        _cachedSubjectMcqs[subjectId] = list;
        if (mounted) {
          setState(() {
            _liveQuestions = list;
          });
        }
      }
    } catch (_) {
      // Graceful offline fallback
    } finally {
      if (mounted) setState(() => _isLoadingLive = false);
    }
  }

  void _showPackagesUnlockModal() async {
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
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
                    'আইনচর্চার সকল আইনের ধারা, ৫,০০০+ এমসিকিউ প্রশ্নব্যাংক ও মডেল টেস্ট আনলক করতে প্যাকেজ বেছে নিন।',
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
                                      waiveBatchFee ? '★ অ্যাপ স্টাডি + টিচার ব্যাচের প্ল্যাটফর্ম চার্জ ফ্রি অন্তর্ভুক্ত' : '★ শুধুমাত্র অ্যাপের প্রশ্নব্যাংক ও স্টাডি কনটেন্ট',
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
                                              icon: const Icon(Icons.bolt_rounded, size: 18),
                                              label: Text('ওয়ালেট দিয়ে কিনুন (৳ ${BnFormatter.toBn(price)})', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
                                              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF059669)),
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
                                                    icon: const Icon(Icons.payment_rounded, size: 16),
                                                    label: Text('সরাসরি কিনুন (বিকাশ/নগদ)', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white)),
                                                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F766E)),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: OutlinedButton.icon(
                                                    onPressed: () {
                                                      Navigator.pop(ctx);
                                                      nav.pushSubPage(const WalletScreen(), title: 'আমার ওয়ালেট ও রিচার্জ');
                                                    },
                                                    icon: const Icon(Icons.account_balance_wallet_rounded, size: 16, color: Color(0xFFD97706)),
                                                    label: Text('ওয়ালেট রিচার্জ', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFFD97706))),
                                                    style: OutlinedButton.styleFrom(
                                                      side: const BorderSide(color: Color(0xFFD97706)),
                                                      padding: const EdgeInsets.symmetric(vertical: 9),
                                                    ),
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
      Color(0xFF059669),
      Color(0xFF2563EB),
      Color(0xFFDC2626),
      Color(0xFF7C3AED),
      Color(0xFFD97706),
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
            setState(() {
              _selectedSubject = null;
              _userAnswers.clear();
            });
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
          setState(() {
            _selectedSubject = null;
            _userAnswers.clear();
          });
          nav.setLocalSubPageActive(false);
        }
      },
      child: _selectedSubject != null
          ? _buildQuestionsView(isDark, syncService)
          : _buildSubjectsList(isDark, syncService),
    );
  }

  int _subjectMcqCount(Map<String, dynamic> s, OfflineSyncService syncService) {
    final subId = BnFormatter.parseInt(s['id']);
    int count = BnFormatter.parseInt(s['mcqs_count']);
    if (count == 0) {
      count = syncService.cachedMcqs.where((m) {
        final mTopId = BnFormatter.parseInt(m['topic_id'] ?? m['category_id'] ?? m['subject_id']);
        final mCatId = BnFormatter.parseInt(m['category_id'] ?? m['topic_id'] ?? m['subject_id']);
        return mTopId == subId || mCatId == subId;
      }).length;
    }
    return count;
  }

  // LEVEL 1: TOPIC SELECTION LIST
  Widget _buildSubjectsList(bool isDark, OfflineSyncService syncService) {
    final subjects = syncService.subjects.where((s) {
      final name = (s['name'] ?? '').toString();
      if (name.contains('পূর্ববর্তী') || name.contains('বিগত')) {
        return false;
      }
      if (_subjectMcqCount(s, syncService) == 0) {
        return false; // Hide subjects with 0 MCQs
      }
      if (_topicSearch.isEmpty) return true;
      return name.toLowerCase().contains(_topicSearch.toLowerCase());
    }).toList();

    return RefreshIndicator(
      onRefresh: () => syncService.syncWithServer(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 80),
        children: [
          // Search Box
          VoiceSearchField(
            controller: _topicSearchController,
            hintText: 'MCQ অনুশীলনের বিষয় খুঁজুন...',
            isDark: isDark,
            onChanged: (val) => setState(() => _topicSearch = val),
          ),
          const SizedBox(height: 10),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'বিষয়ভিত্তিক MCQ অনুশীলন (${BnFormatter.toBnNumber(subjects.length)}টি বিষয়)',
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
                      Text('এমসিকিউ বিষয়াবলী লোড হচ্ছে...', style: AppTheme.bnStyle(fontSize: 12.5, color: Colors.grey)),
                    ] else ...[
                      const Icon(Icons.folder_off_outlined, size: 40, color: Colors.grey),
                      const SizedBox(height: 8),
                      Text('কোন বিষয় পাওয়া যায়নি', style: AppTheme.bnStyle(fontSize: 12.5, color: Colors.grey)),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        onPressed: () => syncService.syncWithServer(),
                        child: const Text('পুনরায় চেষ্টা করুন'),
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
                final count = _subjectMcqCount(s, syncService);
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
                                  '${BnFormatter.toBnNumber(count)}টি প্রশ্ন অন্তর্ভুক্ত',
                                  style: AppTheme.bnStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
                                ),
                              ),
                              Builder(
                                builder: (_) {
                                  final subjId = BnFormatter.parseInt(s['id']);
                                  final subjItems = syncService.practiceMcqs.where((m) =>
                                      BnFormatter.parseInt(m['topic_id'] ?? m['category_id'] ?? m['subject_id']) == subjId);
                                  final readCnt = subjItems.where((m) => syncService.isRead('mcq', BnFormatter.parseInt(m['id']))).length;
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
                        Icon(Icons.arrow_forward_ios_rounded, size: 12, color: AppColors.primary),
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

  // LEVEL 2: UNDER-TOPIC QUESTIONS VIEW WITH STICKY BREADCRUMB & SCROLL CHUNK LOADING
  Widget _buildQuestionsView(bool isDark, OfflineSyncService syncService) {
    final subId = BnFormatter.parseInt(_selectedSubject!['id']);
    final subjectName = _selectedSubject!['name'] ?? 'এমসিকিউ বিষয়';

    final baseList = _liveQuestions.isNotEmpty
        ? _liveQuestions
        : syncService.cachedMcqs.where((m) => (m['topic_id'] == subId || m['category_id'] == subId || m['subject_id'] == subId)).toList();

    final questions = baseList.where((q) {
      if (_showFavoritesOnly && !syncService.isMcqLoved(BnFormatter.parseInt(q['id']))) {
        return false;
      }
      if (_questionSearch.isEmpty) return true;
      final text = (q['question'] ?? '').toString().toLowerCase();
      return text.contains(_questionSearch.toLowerCase());
    }).toList();

    // Plan Access & Dynamic Sub-Module Free/Paid Limit Check
    final authUser = Provider.of<AuthProvider>(context, listen: false).user;
    final bool isPremiumEnforced = authUser?.appPremiumEnforced ?? true;
    final modCfg = syncService.platformInfo['module_limits']?['mcq'];
    final bool isModulePaid = (modCfg is Map) ? (modCfg['is_paid'] == true) : false;
    final int freeLimit = (modCfg is Map) ? (int.tryParse(modCfg['free_limit']?.toString() ?? '') ?? 15) : 15;
    final bool hasFullAccess = !isPremiumEnforced || !isModulePaid || (authUser?.hasActivePlan == true);

    // Scroll Chunking (Free preview capped at freeLimit if paid & no active plan)
    final int previewLimit = hasFullAccess ? _visibleCount : freeLimit;
    final displayQuestions = questions.take(previewLimit).toList();
    final bool showUnlockCard = !hasFullAccess && (questions.length > freeLimit);
    final bool hasMore = hasFullAccess && (_visibleCount < questions.length);

    return Stack(
      children: [
        Column(
          children: [
            // Sticky Breadcrumb Navigation Header (Clear Active Topic Name & Total Count)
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
                            _userAnswers.clear();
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
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${BnFormatter.toBnNumber(questions.length)}টি প্রশ্ন',
                          style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                      ),
                      if (!_isStudyMode && (_correctCount > 0 || _wrongCount > 0)) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF059669).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            '✓ ${BnFormatter.toBnNumber(_correctCount)}',
                            style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                          ),
                        ),
                        const SizedBox(width: 3),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDC2626).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            '✗ ${BnFormatter.toBnNumber(_wrongCount)}',
                            style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFFDC2626)),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Search Box
                  VoiceSearchField(
                    controller: _searchController,
                    hintText: 'প্রশ্ন খুঁজুন...',
                    isDark: isDark,
                    onChanged: (val) => setState(() => _questionSearch = val),
                  ),
                  const SizedBox(height: 6),
                  const SizedBox(height: 6),

                  // Mode Toggle Bar (অনুশীলন মোড vs রিভিশন মোড)
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _isStudyMode = false),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            decoration: BoxDecoration(
                              color: !_isStudyMode
                                  ? const Color(0xFF059669).withValues(alpha: 0.15)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: !_isStudyMode ? const Color(0xFF059669) : Colors.grey.shade300,
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.edit_note_rounded, size: 14, color: !_isStudyMode ? const Color(0xFF059669) : Colors.grey),
                                const SizedBox(width: 4),
                                Text(
                                  'অনুশীলন মোড',
                                  style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: !_isStudyMode ? const Color(0xFF059669) : Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _isStudyMode = true),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            decoration: BoxDecoration(
                              color: _isStudyMode
                                  ? AppColors.primary.withValues(alpha: 0.15)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: _isStudyMode ? AppColors.primary : Colors.grey.shade300,
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.menu_book_rounded, size: 14, color: _isStudyMode ? AppColors.primary : Colors.grey),
                                const SizedBox(width: 4),
                                Text(
                                  'রিভিশন মোড (উত্তর সহ)',
                                  style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: _isStudyMode ? AppColors.primary : Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Questions List with Explicit Loader
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  await _fetchLiveQuestions(subId);
                  await syncService.syncWithServer();
                },
                child: _isLoadingLive && questions.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 50),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const CircularProgressIndicator(strokeWidth: 2.5),
                              const SizedBox(height: 12),
                              Text('প্রশ্ন লোড হচ্ছে...', style: AppTheme.bnStyle(fontSize: 12.5, color: Colors.grey)),
                            ],
                          ),
                        ),
                      )
                    : questions.isEmpty
                        ? AppEmptyState(
                            defaultMessage: 'এই বিষয়ের অধীনে কোনো প্রশ্ন পাওয়া যায়নি।',
                            onRetry: () => _fetchLiveQuestions(subId),
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(10, 8, 10, 80),
                            itemCount: displayQuestions.length + (showUnlockCard ? 1 : 0) + (hasMore ? 1 : 0),
                            itemBuilder: (ctx, i) {
                              if (i == displayQuestions.length && showUnlockCard) {
                                return PackagesUnlockCard(
                                  title: 'সকল MCQ আনলক করুন',
                                  subtitle: 'ফ্রি প্রিভিউ হিসেবে প্রথম ১৫টি MCQ উন্মুক্ত রয়েছে। বাকি সকল প্রশ্ন ও বিস্তারিত ব্যাখ্যা আনলক করতে স্টাডি প্যাকেজ সক্রিয় করুন।',
                                  accentColor: AppColors.primary,
                                  isDark: isDark,
                                  buttonLabel: 'প্যাকেজসমূহ দেখুন ও সক্রিয় করুন',
                                  onTap: _showPackagesUnlockModal,
                                );
                              }
                              if (i >= displayQuestions.length) {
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

                              final q = displayQuestions[i];
                              final id = BnFormatter.parseInt(q['id']);
                              final qText = q['question'] ?? '';
                              final opt1 = q['option_1'] ?? '';
                              final opt2 = q['option_2'] ?? '';
                              final opt3 = q['option_3'] ?? '';
                              final opt4 = q['option_4'] ?? '';
                              final correctAns = q['answer']?.toString() ?? '1';
                              final explanation = q['explanation'] ?? q['note'] ?? '';
                              final isLoved = syncService.isMcqLoved(id);

                              final selectedOpt = _userAnswers[id];
                              final isAnswered = selectedOpt != null;

                              return Card(
                                margin: const EdgeInsets.only(bottom: 8),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  side: BorderSide(
                                    color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                                    width: 0.8,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Question Header: Number inline with Question + Favorite + Report
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            margin: const EdgeInsets.only(top: 2),
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                            decoration: BoxDecoration(
                                              color: AppColors.primary.withValues(alpha: 0.12),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              '${BnFormatter.toBnNumber(i + 1)}.',
                                              style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primary),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: AppHtmlView(
                                              html: qText,
                                              fontSize: 15.5,
                                              isDark: isDark,
                                              textStyle: AppTheme.bnStyle(
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.bold,
                                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                                height: 1.55,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if ((q['exam_year'] ?? '').toString().isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.amber.withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(5),
                                          ),
                                          child: Text(
                                            'বিগত: ${q['exam_year']}',
                                            style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.amber.shade900),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 10),

                                      // Options
                                      ...[
                                        {'k': '1', 'v': opt1, 'l': 'ক'},
                                        {'k': '2', 'v': opt2, 'l': 'খ'},
                                        {'k': '3', 'v': opt3, 'l': 'গ'},
                                        {'k': '4', 'v': opt4, 'l': 'ঘ'},
                                      ].map((opt) {
                                        final optKey = opt['k'] as String;
                                        final optLabel = opt['l'] as String;
                                        final optVal = (opt['v'] ?? '').toString();
                                        if (optVal.isEmpty) return const SizedBox.shrink();

                                        Color optBg = Colors.transparent;
                                        Color optBorder = isDark ? Colors.white.withValues(alpha: 0.12) : Colors.grey.shade300;
                                        Color textColor = isDark ? Colors.white70 : Colors.black87;

                                        if (_isStudyMode) {
                                          if (optKey == correctAns) {
                                            optBg = const Color(0xFF059669).withValues(alpha: 0.15);
                                            optBorder = const Color(0xFF059669);
                                            textColor = const Color(0xFF059669);
                                          }
                                        } else if (isAnswered) {
                                          if (optKey == correctAns) {
                                            optBg = const Color(0xFF059669).withValues(alpha: 0.15);
                                            optBorder = const Color(0xFF059669);
                                            textColor = const Color(0xFF059669);
                                          } else if (selectedOpt == optKey) {
                                            optBg = const Color(0xFFDC2626).withValues(alpha: 0.15);
                                            optBorder = const Color(0xFFDC2626);
                                            textColor = const Color(0xFFDC2626);
                                          }
                                        }

                                        return Padding(
                                          padding: const EdgeInsets.only(bottom: 6),
                                          child: InkWell(
                                            onTap: (_isStudyMode || isAnswered)
                                                ? null
                                                : () {
                                                    setState(() {
                                                      _userAnswers[id] = optKey;
                                                      if (optKey == correctAns) {
                                                        _correctCount++;
                                                      } else {
                                                        _wrongCount++;
                                                      }
                                                    });
                                                  },
                                            borderRadius: BorderRadius.circular(8),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                              decoration: BoxDecoration(
                                                color: optBg,
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(color: optBorder, width: 0.8),
                                              ),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    width: 24,
                                                    height: 24,
                                                    alignment: Alignment.center,
                                                    decoration: BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      border: Border.all(color: optBorder, width: 1),
                                                    ),
                                                    child: Text(
                                                      optLabel,
                                                      style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: textColor),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Text(optVal, style: AppTheme.bnStyle(fontSize: 15.5, color: textColor, height: 1.5)),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      }),

                                      // Explanation if expanded or in study mode
                                      if ((_isStudyMode || isAnswered) && explanation.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF0284C7).withValues(alpha: 0.08),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              const Icon(Icons.info_outline_rounded, size: 14, color: Color(0xFF0284C7)),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  'ব্যাখ্যা: $explanation',
                                                  style: AppTheme.bnStyle(fontSize: 14.5, color: isDark ? Colors.white70 : Colors.black87, height: 1.55),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 10),
                                      StudyActionRow(
                                        moduleKey: 'mcq',
                                        reportType: 'mcq',
                                        itemId: id,
                                        itemTitle: qText.toString().replaceAll(RegExp(r'<[^>]*>'), ''),
                                        customIsLoved: isLoved,
                                        onToggleLove: () => syncService.toggleLoveMcq(id),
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
        ),
      ],
    );
  }
}