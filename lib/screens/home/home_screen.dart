import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../widgets/app_network_image.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_dialog.dart';
import '../../providers/exam_provider.dart';
import '../../providers/batch_provider.dart';
import '../../models/batch_model.dart';
import '../../providers/theme_provider.dart';
import '../../providers/shell_navigation_provider.dart';
import '../batches/browse_batches_screen.dart';
import '../batches/teachers_list_screen.dart';
import '../batches/teacher_batches_screen.dart';
import '../batches/batch_workspace_screen.dart';
import '../exams/exams_hub_screen.dart';
import '../exams/mcq_exam_screen.dart';
import '../exams/live_exam_merit_list_screen.dart';
import '../study/suchi_screen.dart';
import '../study/tikas_screen.dart';
import '../study/comparisons_screen.dart';
import '../study/broad_questions_screen.dart';
import '../study/audio_lectures_screen.dart';
import '../study/video_lectures_screen.dart';
import '../study/practice_mcqs_screen.dart';
import '../progress/my_progress_screen.dart';
import '../study/previous_year_questions_screen.dart';
import '../pages/dynamic_page_screen.dart';
import '../../core/utils/url_helper.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  // Static memory cache to eliminate flicker on tab switches and re-renders
  static List<dynamic> _cachedBanners = [];
  static List<dynamic> _cachedTeachers = [];
  static List<dynamic> _cachedPackages = [];
  static List<dynamic> _cachedDynamicPages = [];
  static Map<String, dynamic>? _cachedDashboard;

  Map<String, dynamic>? _dashboardData;
  List<dynamic> _banners = [];
  List<dynamic> _teachers = [];
  List<dynamic> _packages = [];
  List<dynamic> _dynamicPages = [];
  Map<String, dynamic>? _activePlan;

  int _currentBannerIndex = 0;
  final PageController _bannerController = PageController();
  Timer? _bannerTimer;
  static bool _hasShownPopupInSession = false;


  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 0ms instant display from static cache
    _dashboardData = _cachedDashboard;
    _banners = _cachedBanners;
    _teachers = _cachedTeachers;
    _packages = _cachedPackages;
    _dynamicPages = _cachedDynamicPages;

    // Restore local persistent teachers, banners, and dynamic pages if static cache was empty
    _loadPersistentTeachers();
    _loadPersistentBanners();
    _loadPersistentDynamicPages();

    // Staggered background fetch to avoid server bottleneck and optimize speed
    _fetchInitialDataStaggered();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndShowPopupAd();
      _startBannerAutoSlide();
    });
  }

  Future<void> _fetchInitialDataStaggered() async {
    await _fetchDashboard();
    if (!mounted) return;
    await Future.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    await _fetchBanners();
    if (!mounted) return;
    await Future.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    await _fetchTeachers();
    if (!mounted) return;
    await Future.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    await _fetchPackages();
    if (!mounted) return;
    await Future.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    await _fetchDynamicPages();
  }

  Future<void> _loadPersistentDynamicPages() async {
    if (_dynamicPages.isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString('cached_home_dynamic_pages');
        if (raw != null && raw.isNotEmpty) {
          final list = jsonDecode(raw) as List? ?? [];
          if (list.isNotEmpty && mounted && _dynamicPages.isEmpty) {
            _cachedDynamicPages = list;
            setState(() {
              _dynamicPages = list;
            });
          }
        }
      } catch (_) {}
    }
  }

  Future<void> _fetchDynamicPages() async {
    try {
      final res = await ApiClient.dio.get('/platform/pages');
      if (res.data['success'] == true && mounted) {
        final list = res.data['pages'] as List? ?? [];
        _cachedDynamicPages = list;
        setState(() {
          _dynamicPages = list;
        });
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cached_home_dynamic_pages', jsonEncode(list));
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bannerTimer?.cancel();
    _bannerController.dispose();
    super.dispose();
  }

  Future<void> _loadPersistentBanners() async {
    if (_banners.isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString('cached_home_banners');
        if (raw != null && raw.isNotEmpty) {
          final list = jsonDecode(raw) as List? ?? [];
          if (list.isNotEmpty && mounted && _banners.isEmpty) {
            _cachedBanners = list;
            setState(() {
              _banners = list;
            });
            _startBannerAutoSlide();
          }
        }
      } catch (_) {}
    }
  }

  Future<void> _loadPersistentTeachers() async {
    if (_teachers.isEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString('cached_home_teachers');
        if (raw != null && raw.isNotEmpty) {
          final list = jsonDecode(raw) as List? ?? [];
          if (list.isNotEmpty && mounted && _teachers.isEmpty) {
            _cachedTeachers = list;
            setState(() {
              _teachers = list;
            });
          }
        }
      } catch (_) {}
    }
  }

  Future<void> _fetchDashboard() async {
    try {
      final res = await ApiClient.dio.get('/student/dashboard');
      if (res.data['success'] == true && mounted) {
        final data = res.data['dashboard'] ?? res.data;
        _cachedDashboard = data;
        setState(() {
          _dashboardData = data;
        });
      }
    } catch (_) {}
  }

  void _startBannerAutoSlide() {
    _bannerTimer?.cancel();
    if (_banners.length <= 1) return;
    _bannerTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!mounted || !_bannerController.hasClients) return;
      int next = _currentBannerIndex + 1;
      if (next >= _banners.length) next = 0;
      _bannerController.animateToPage(
        next,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
      );
    });
  }

  Future<void> _checkAndShowPopupAd() async {
    if (_hasShownPopupInSession) return;
    try {
      final res = await ApiClient.dio.get('/platform/popup-ad');
      if (res.data['success'] == true && res.data['has_popup'] == true && mounted) {
        _hasShownPopupInSession = true;
        List<dynamic> popups = [];
        if (res.data['popups'] is List && (res.data['popups'] as List).isNotEmpty) {
          popups = (res.data['popups'] as List);
        } else if (res.data['popup'] != null) {
          popups = [res.data['popup']];
        }
        if (popups.isNotEmpty) {
          _showMultiPopupDialog(popups);
        }
      }
    } catch (_) {}
  }

  void _showMultiPopupDialog(List<dynamic> popups) {
    if (popups.isEmpty) return;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        int activeIndex = 0;
        final pageCtrl = PageController();
        final isDark = Provider.of<ThemeProvider>(ctx, listen: false).isDarkMode;

        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final current = popups[activeIndex];
            final title = (current['title'] ?? 'বিজ্ঞপ্তি').toString();
            final linkUrl = (current['link_url'] ?? '').toString();
            final batchTitle = (current['batch_title'] ?? '').toString();
            final batchId = current['batch_id'] as int? ?? 0;
            final isNotice = current['type'] == 'notice' || current['content'] != null;

            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
              insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header Bar
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isNotice ? const Color(0xFFDC2626) : AppColors.primary,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              isNotice ? 'জরুরি নোটিশ' : 'বিজ্ঞপ্তি',
                              style: AppTheme.bnStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              title,
                              style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (popups.length > 1) ...[
                            Text(
                              '${BnFormatter.toBn(activeIndex + 1)}/${BnFormatter.toBn(popups.length)}',
                              style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                            ),
                            const SizedBox(width: 4),
                          ],
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 20),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ),

                    // Multi-page or Single-page View
                    SizedBox(
                      height: 220,
                      child: PageView.builder(
                        controller: pageCtrl,
                        itemCount: popups.length,
                        onPageChanged: (idx) {
                          setDialogState(() => activeIndex = idx);
                        },
                        itemBuilder: (context, i) {
                          final item = popups[i];
                          final img = (item['image_url'] ?? '').toString();
                          final text = (item['content'] ?? item['description'] ?? '').toString();

                          return SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (img.isNotEmpty) ...[
                                  AppNetworkImage(
                                    imageUrl: img,
                                    fit: BoxFit.cover,
                                    width: double.infinity,
                                    height: text.isNotEmpty ? 130 : 210,
                                    errorWidget: const SizedBox.shrink(),
                                  ),
                                ],
                                if (text.isNotEmpty) ...[
                                  Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Text(
                                      text,
                                      style: AppTheme.bnStyle(
                                        fontSize: 12.5,
                                        height: 1.5,
                                        color: isDark ? Colors.white70 : Colors.black87,
                                      ),
                                    ),
                                  ),
                                ],
                                if (img.isEmpty && text.isEmpty) ...[
                                  Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Center(
                                      child: Text(
                                        (item['title'] ?? '').toString(),
                                        style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),

                    // Page Dots Indicator (if > 1)
                    if (popups.length > 1) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(popups.length, (idx) {
                            final isSel = idx == activeIndex;
                            return Container(
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: isSel ? 16 : 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: isSel ? AppColors.primary : Colors.grey.withValues(alpha: 0.3),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            );
                          }),
                        ),
                      ),
                    ],

                    // Action Buttons Footer
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(ctx),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              ),
                              child: Text('বন্ধ করুন', style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
                            ),
                          ),
                          if (batchId > 0 || linkUrl.isNotEmpty) ...[
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  if (batchId > 0) {
                                    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
                                    nav.pushSubPage(
                                      BatchWorkspaceScreen(
                                        batchId: batchId,
                                        batchTitle: batchTitle.isNotEmpty ? batchTitle : 'ওয়ার্কস্পেস',
                                      ),
                                      title: batchTitle.isNotEmpty ? batchTitle : 'ওয়ার্কস্পেস',
                                    );
                                  } else if (linkUrl.isNotEmpty) {
                                    UrlHelper.openUrl(context, linkUrl);
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: Text(
                                  batchId > 0 ? 'ব্যাচে যান' : 'বিস্তারিত দেখুন',
                                  style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFallbackBannerCard(String title, dynamic b, bool isDark) {
    final sub = b['subtitle'] ?? b['body_text'] ?? '';
    final teacherName = b['teacher_name'];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (teacherName != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.amber,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      teacherName,
                      style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  title,
                  style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (sub.toString().isNotEmpty)
                  Text(
                    sub.toString(),
                    style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.white70),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const Icon(Icons.arrow_circle_right_rounded, color: Colors.white, size: 28),
        ],
      ),
    );
  }

  Future<void> _fetchBanners() async {
    try {
      final res = await ApiClient.dio.get('/banners');
      if (res.data['success'] == true && mounted) {
        final list = res.data['banners'] as List? ?? [];
        _cachedBanners = list;
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('cached_home_banners', jsonEncode(list));
        } catch (_) {}
        setState(() {
          _banners = list;
        });
        _startBannerAutoSlide();
      }
    } catch (_) {}
  }

  bool _isLoadingTeachers = false;
  Future<void> _fetchTeachers({bool force = false}) async {
    if (_isLoadingTeachers) return;
    _isLoadingTeachers = true;
    try {
      final res = await ApiClient.dio.get('/teachers');
      if (res.data['success'] == true && mounted) {
        final list = res.data['teachers'] as List? ?? [];
        _cachedTeachers = list;
        try {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('cached_home_teachers', jsonEncode(list));
        } catch (_) {}
        setState(() {
          _teachers = list;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) _isLoadingTeachers = false;
    }
  }

  Future<void> _fetchPackages() async {
    try {
      final res = await ApiClient.dio.get('/packages');
      if (res.data['success'] == true && mounted) {
        final list = res.data['packages'] as List? ?? [];
        final active = res.data['active_plan'] as Map<String, dynamic>?;
        _cachedPackages = list;
        setState(() {
          _packages = list;
          _activePlan = active;
        });
      }
    } catch (_) {}
  }


  void _showPackagesModal() {
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Provider.of<ThemeProvider>(ctx, listen: false).isDarkMode;
        final user = Provider.of<AuthProvider>(context, listen: false).user;
        final balance = user?.walletBalance ?? 0.0;
        bool isRefreshing = _packages.isEmpty;

        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            // Auto fetch if empty on modal open
            if (_packages.isEmpty && !isRefreshing) {
              isRefreshing = true;
              _fetchPackages().then((_) {
                if (modalCtx.mounted) {
                  setModalState(() => isRefreshing = false);
                }
              });
            }

            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 550, maxHeight: MediaQuery.of(ctx).size.height * 0.88),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.workspace_premium_rounded, color: Colors.amber, size: 22),
                              const SizedBox(width: 8),
                              Text('আইনচর্চা অল-অ্যাক্সেস প্যাকেজসমূহ', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                            ],
                          ),
                          Row(
                            children: [
                              IconButton(
                                icon: isRefreshing
                                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.refresh_rounded, size: 20),
                                tooltip: 'রিফ্রেশ করুন',
                                onPressed: isRefreshing
                                    ? null
                                    : () async {
                                        setModalState(() => isRefreshing = true);
                                        await _fetchPackages();
                                        if (modalCtx.mounted) setModalState(() => isRefreshing = false);
                                      },
                              ),
                              IconButton(icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => Navigator.pop(ctx)),
                            ],
                          ),
                        ],
                      ),
                      const Divider(height: 12),

                      if (_activePlan != null && (_activePlan!['has_active_plan'] == true || _activePlan!['is_active'] == true)) ...[
                        // Active Package Details Card
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF059669).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF059669).withValues(alpha: 0.4), width: 1),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.verified_rounded, color: Color(0xFF059669), size: 18),
                                      const SizedBox(width: 6),
                                      Text(
                                        _activePlan!['plan_name'] ?? 'সক্রিয় প্রিমিয়াম প্ল্যান',
                                        style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF059669),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      'সক্রিয় (Active)',
                                      style: AppTheme.bnStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              if (_activePlan!['purchase_date_bn'] != null)
                                Text('ক্রয়ের তারিখ: ${_activePlan!['purchase_date_bn']}', style: AppTheme.bnStyle(fontSize: 11.5)),
                              if (_activePlan!['expiry_date_bn'] != null)
                                Text('মেয়াদ উত্তীর্ণ: ${_activePlan!['expiry_date_bn']} (${_activePlan!['days_remaining_bn'] ?? ''} দিন বাকি)', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              Text(
                                'আপনার প্রিমিয়াম সাবস্ক্রিপশন সক্রিয় রয়েছে। মেয়াদ শেষ হওয়ার পূর্বে দ্বিতীয়বার টাকা কাটার কোনো সুযোগ নেই।',
                                style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ] else ...[
                        Text(
                          'যেকোনো প্যাকেজ সাবস্ক্রাইব করে সকল আইনের ধারা, ৫,০০০+ MCQ, শর্ট টিকা ও বিগত বছরের প্রশ্ন আনলক করুন।',
                          style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.grey),
                        ),
                        const SizedBox(height: 10),

                        // Wallet Spendable Status Card
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          margin: const EdgeInsets.only(bottom: 12),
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
                                  nav.switchTab(2);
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
                      ],

                      if (isRefreshing && _packages.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(32),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircularProgressIndicator(strokeWidth: 2.5),
                                const SizedBox(height: 12),
                                Text('সর্বশেষ প্যাকেজ তালিকা লোড হচ্ছে...', style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
                              ],
                            ),
                          ),
                        )
                      else if (_packages.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.inbox_outlined, size: 36, color: Colors.grey),
                                const SizedBox(height: 8),
                                Text('কোনো সক্রিয় প্যাকেজ পাওয়া যায়নি', style: AppTheme.bnStyle(fontSize: 12.5, color: Colors.grey)),
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    setModalState(() => isRefreshing = true);
                                    await _fetchPackages();
                                    if (modalCtx.mounted) setModalState(() => isRefreshing = false);
                                  },
                                  icon: const Icon(Icons.refresh_rounded, size: 16),
                                  label: Text('আবার চেষ্টা করুন', style: AppTheme.bnStyle(fontSize: 12)),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Expanded(
                          child: ListView.separated(
                            itemCount: _packages.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (pCtx, pIdx) {
                              final p = _packages[pIdx];
                              final price = BnFormatter.parseDouble(p['price']);
                              final features = (p['features'] as List?) ?? [];
                              final canAfford = balance >= price;
                              final isThisActive = p['is_active'] == true || (_activePlan != null && (_activePlan!['plan_id'] == p['id'] || _activePlan!['plan_name'] == p['name']));
                              final hasActive = (_activePlan != null && (_activePlan!['has_active_plan'] == true || _activePlan!['is_active'] == true)) || isThisActive;

                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                                    width: 0.8,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          p['title'] ?? 'প্যাকেজ',
                                          style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: Colors.amber.withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            '৳ ${BnFormatter.toBn(price)}',
                                            style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.amber.shade800),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    ...features.map((f) => Padding(
                                      padding: const EdgeInsets.only(bottom: 3),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Icon(Icons.check_circle_rounded, size: 14, color: Color(0xFF059669)),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(f.toString(), style: AppTheme.bnStyle(fontSize: 11.5, height: 1.3)),
                                          ),
                                        ],
                                      ),
                                    )),

                                    const SizedBox(height: 12),

                                    SizedBox(
                                      width: double.infinity,
                                      child: hasActive
                                          ? Container(
                                              padding: const EdgeInsets.symmetric(vertical: 10),
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF059669).withValues(alpha: 0.12),
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(color: const Color(0xFF059669).withValues(alpha: 0.3)),
                                              ),
                                              child: Row(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  const Icon(Icons.verified_rounded, color: Color(0xFF059669), size: 16),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    isThisActive ? 'সক্রিয় প্যাকেজ (Active)' : 'ইতিমধ্যে প্যাকেজ সক্রিয় রয়েছে',
                                                    style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                                                  ),
                                                ],
                                              ),
                                            )
                                          : (canAfford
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
                                                          'আপনি কি নিশ্চিত যে আপনার ওয়ালেট ব্যালেন্স থেকে ৳${BnFormatter.toBn(price)} কেটে নিয়ে "${p['title']}" প্যাকেজটি সক্রিয় করতে চান?',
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
                                                      final res = await ApiClient.dio.post('/packages/buy', data: {
                                                        'package_id': p['id'],
                                                        'payment_method': 'wallet',
                                                        'transaction_id': 'WALLET',
                                                      });
                                                      if (!mounted) return;
                                                      if (res.data['success'] == true) {
                                                        final auth = Provider.of<AuthProvider>(context, listen: false);
                                                        await auth.fetchProfile();
                                                        await _fetchPackages();
                                                        if (!mounted) return;
                                                        AppDialog.showSuccess(
                                                          context: context,
                                                          title: 'প্যাকেজ সক্রিয় হয়েছে!',
                                                          message: res.data['message'] ?? 'প্যাকেজ সফলভাবে ক্রয় সম্পন্ন হয়েছে।',
                                                        );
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
                                                  label: Text('ওয়ালেট দিয়ে কিনুন (৳ ${BnFormatter.toBn(price)})', style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.white)),
                                                  style: ElevatedButton.styleFrom(
                                                    backgroundColor: const Color(0xFFD97706),
                                                    padding: const EdgeInsets.symmetric(vertical: 10),
                                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                  ),
                                                )
                                              : Row(
                                                  children: [
                                                    Expanded(
                                                      child: ElevatedButton.icon(
                                                        onPressed: () {
                                                          Navigator.pop(ctx);
                                                          AppDialog.showDirectPackagePaymentModal(
                                                            context,
                                                            p,
                                                            onSuccess: () async {
                                                              await _fetchPackages();
                                                            },
                                                          );
                                                        },
                                                        icon: const Icon(Icons.payment_rounded, size: 16),
                                                        label: Text('সরাসরি কিনুন (বিকাশ/নগদ)', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white)),
                                                        style: ElevatedButton.styleFrom(
                                                          backgroundColor: const Color(0xFF0F766E),
                                                          padding: const EdgeInsets.symmetric(vertical: 10),
                                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: OutlinedButton.icon(
                                                        onPressed: () {
                                                          Navigator.pop(ctx);
                                                          nav.switchTab(2);
                                                        },
                                                        icon: const Icon(Icons.account_balance_wallet_rounded, size: 16, color: Color(0xFFD97706)),
                                                        label: Text('ওয়ালেট রিচার্জ', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFFD97706))),
                                                        style: OutlinedButton.styleFrom(
                                                          side: const BorderSide(color: Color(0xFFD97706)),
                                                          padding: const EdgeInsets.symmetric(vertical: 10),
                                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                )),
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
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final syncService = Provider.of<OfflineSyncService>(context);
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
    final examProv = Provider.of<ExamProvider>(context);
    final authUser = Provider.of<AuthProvider>(context).user;
    final batchProv = Provider.of<BatchProvider>(context);
    final enrolledBatches = batchProv.myBatches;
    final dashboardBatches = (_dashboardData?['enrolled_batches'] as List<dynamic>?) ?? [];
    final hasEnrolledBatch = enrolledBatches.isNotEmpty || dashboardBatches.isNotEmpty;

    final liveExams = examProv.centralLiveExams;
    final activeTeachers = _teachers.isNotEmpty ? _teachers : ((_dashboardData?['teachers'] as List<dynamic>?) ?? []);

    return RefreshIndicator(
      onRefresh: () async {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        await auth.fetchProfile();
        await _fetchDashboard();
        await batchProv.fetchMyBatches();
        await _fetchBanners();
        await _fetchTeachers(force: true);
        await _fetchPackages();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkAndShowPopupAd();
        _startBannerAutoSlide();
      });
      await syncService.syncWithServer(force: true);
      await syncService.refreshSubjectsLive();
      },
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Executive Wallet Balance Card with 1-Tap Recharge Button
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF0F172A), const Color(0xFF1E293B)]
                      : [AppColors.primary, AppColors.primaryDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark ? Colors.white.withValues(alpha: 0.12) : AppColors.primaryLight.withValues(alpha: 0.3),
                  width: 0.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isDark ? Colors.black : AppColors.primary).withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => nav.switchTab(2),
                      borderRadius: BorderRadius.circular(8),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'আমার ওয়ালেট ব্যালেন্স',
                                  style: AppTheme.bnStyle(fontSize: 10, color: Colors.white70),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  '৳ ${BnFormatter.toBn(authUser?.walletBalance ?? 0)}',
                                  style: AppTheme.bnStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () => nav.switchTab(2),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber.shade400,
                      foregroundColor: const Color(0xFF78350F),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 14, color: Color(0xFF78350F)),
                    label: Text(
                      'রিচার্জ করুন',
                      style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF78350F)),
                    ),
                  ),
                ],
              ),
            ),

            // 2. Active Live Exam Banner (If active)
            if (liveExams.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFDC2626), Color(0xFF991B1B)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.red.withValues(alpha: 0.25),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(Icons.sensors_rounded, color: Colors.white, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'লাইভ পরীক্ষা চলমান!',
                            style: AppTheme.bnStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                          Text(
                            liveExams.first.name.isNotEmpty ? liveExams.first.name : 'কেন্দ্রীয় মডেল টেস্ট',
                            style: AppTheme.bnStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 11,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => McqExamScreen(
                              examId: liveExams.first.id,
                            ),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.red.shade800,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: Text(
                        'অংশ নিন',
                        style: AppTheme.bnStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 11.5,
                          color: Colors.red.shade800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],

            // 3. Compact 10 Base Modules Grid (4 Items per Row)
            Row(
              children: [
                Expanded(
                  child: _buildSquareModuleCard(
                    title: 'আইনের ধারা',
                    icon: Icons.gavel_rounded,
                    color: const Color(0xFF2563EB),
                    isDark: isDark,
                    onTap: () => nav.pushSubPage(const SuchiScreen(), title: 'আইনের ধারা ও সূচি'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSquareModuleCard(
                    title: 'MCQ অনুশীলন',
                    icon: Icons.check_circle_outline_rounded,
                    color: const Color(0xFF059669),
                    isDark: isDark,
                    onTap: () => nav.pushSubPage(const PracticeMcqsScreen(), title: 'MCQ সেলফ প্র্যাকটিস'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSquareModuleCard(
                    title: 'মডেল টেস্ট',
                    icon: Icons.assignment_rounded,
                    color: const Color(0xFFDC2626),
                    isDark: isDark,
                    onTap: () => nav.switchTab(1),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSquareModuleCard(
                    title: 'পার্থক্য সমূহ',
                    icon: Icons.compare_arrows_rounded,
                    color: const Color(0xFF7C3AED),
                    isDark: isDark,
                    onTap: () => nav.pushSubPage(const ComparisonsScreen(), title: 'পার্থক্য সমূহ'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            Row(
              children: [
                Expanded(
                  child: _buildSquareModuleCard(
                    title: 'টিকা সমূহ',
                    icon: Icons.bookmark_rounded,
                    color: const Color(0xFFD97706),
                    isDark: isDark,
                    onTap: () => nav.pushSubPage(const TikasScreen(), title: 'টিকা সমূহ'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSquareModuleCard(
                    title: 'রচনামূলক',
                    icon: Icons.menu_book_rounded,
                    color: const Color(0xFF0D9488),
                    isDark: isDark,
                    onTap: () => nav.pushSubPage(const BroadQuestionsScreen(), title: 'রচনামূলক প্রশ্নাবলি'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSquareModuleCard(
                    title: 'প্রশ্ন আর্কাইভ',
                    icon: Icons.inventory_2_rounded,
                    color: const Color(0xFF475569),
                    isDark: isDark,
                    onTap: () => nav.pushSubPage(const ExamsHubScreen(initialTab: 3), title: 'বিগত পরীক্ষার আর্কাইভ'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSquareModuleCard(
                    title: (_activePlan != null && _activePlan!['has_active_plan'] == true)
                        ? 'আমার প্যাকেজ'
                        : 'প্যাকেজ সমূহ',
                    icon: (_activePlan != null && _activePlan!['has_active_plan'] == true)
                        ? Icons.verified_rounded
                        : Icons.workspace_premium_rounded,
                    color: (_activePlan != null && _activePlan!['has_active_plan'] == true)
                        ? const Color(0xFF059669)
                        : Colors.amber.shade800,
                    isDark: isDark,
                    onTap: _showPackagesModal,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            Row(
              children: [
                Expanded(
                  child: _buildSquareModuleCard(
                    title: 'লাইভ রুটিন',
                    icon: Icons.calendar_month_rounded,
                    color: const Color(0xFF0284C7),
                    isDark: isDark,
                    onTap: () => nav.pushSubPage(const ExamsHubScreen(initialTab: 2), title: 'পরীক্ষার রুটিন'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSquareModuleCard(
                    title: 'বিগত প্রশ্ন',
                    icon: Icons.history_edu_rounded,
                    color: const Color(0xFF4F46E5),
                    isDark: isDark,
                    onTap: () => nav.pushSubPage(const PreviousYearQuestionsScreen(), title: 'বিগত সালের প্রশ্ন'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSquareModuleCard(
                    title: 'আমার অগ্রগতি',
                    icon: Icons.trending_up_rounded,
                    color: const Color(0xFF059669),
                    isDark: isDark,
                    onTap: () => nav.pushSubPage(const MyProgressScreen(), title: 'আমার অগ্রগতি'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildSquareModuleCard(
                    title: 'মেরিট লিস্ট',
                    icon: Icons.military_tech_rounded,
                    color: const Color(0xFFD97706),
                    isDark: isDark,
                    onTap: () => nav.pushSubPage(const LiveExamMeritListScreen(), title: 'লাইভ পরীক্ষার মেধা তালিকা'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Row 4 and beyond: Audio lecture + Dynamic CMS Pages (Arranged in matching 4-column square module cards)
            Builder(
              builder: (context) {
                final List<Widget> extraCards = [];

                // 1. Audio Lecture Module Card
                extraCards.add(
                  _buildSquareModuleCard(
                    title: 'অডিও লেকচার',
                    icon: Icons.headphones_rounded,
                    color: const Color(0xFFEA580C),
                    isDark: isDark,
                    onTap: () => nav.pushSubPage(const AudioLecturesScreen(), title: 'অডিও লেকচার হাব'),
                  ),
                );

                // 2. Video Lecture Module Card
                extraCards.add(
                  _buildSquareModuleCard(
                    title: 'ভিডিও লেকচার',
                    icon: Icons.play_circle_fill_rounded,
                    color: const Color(0xFFDC2626),
                    isDark: isDark,
                    onTap: () => nav.pushSubPage(const VideoLecturesScreen(), title: 'ভিডিও লেকচার হাব'),
                  ),
                );

                // 2. Dynamic CMS Pages (শর্টকাট, পেমেন্ট পলিসি, প্রাইভেসি পলিসি ইত্যাদি)
                final dynamicColors = [
                  const Color(0xFFD97706), // Amber
                  const Color(0xFF059669), // Emerald
                  const Color(0xFF2563EB), // Blue
                  const Color(0xFF7C3AED), // Purple
                  const Color(0xFFE11D48), // Rose
                  const Color(0xFF0891B2), // Cyan
                ];

                for (int i = 0; i < _dynamicPages.length; i++) {
                  final page = _dynamicPages[i];
                  final title = (page['title'] ?? '').toString();
                  final slug = (page['slug'] ?? '').toString().toLowerCase();
                  if (title.isEmpty || slug.isEmpty) continue;

                  IconData pageIcon = Icons.article_rounded;
                  if (slug.contains('shortcut') || title.contains('শর্টকাট')) {
                    pageIcon = Icons.bolt_rounded;
                  } else if (slug.contains('payment') || title.contains('পেমেন্ট')) {
                    pageIcon = Icons.account_balance_wallet_rounded;
                  } else if (slug.contains('privacy') || title.contains('প্রাইভেসি')) {
                    pageIcon = Icons.security_rounded;
                  } else if (slug.contains('term') || title.contains('শর্ত')) {
                    pageIcon = Icons.gavel_rounded;
                  } else if (slug.contains('help') || title.contains('সহায়তা')) {
                    pageIcon = Icons.help_outline_rounded;
                  }

                  extraCards.add(
                    _buildSquareModuleCard(
                      title: title,
                      icon: pageIcon,
                      color: dynamicColors[i % dynamicColors.length],
                      isDark: isDark,
                      onTap: () {
                        nav.pushSubPage(
                          DynamicPageScreen(slug: slug, title: title),
                          title: title,
                        );
                      },
                    ),
                  );
                }

                // Chunk all extra cards into 4-item rows
                final List<Widget> gridRows = [];
                for (int i = 0; i < extraCards.length; i += 4) {
                  final rowChildren = <Widget>[];
                  for (int j = 0; j < 4; j++) {
                    if (j > 0) rowChildren.add(const SizedBox(width: 8));
                    final itemIndex = i + j;
                    if (itemIndex < extraCards.length) {
                      rowChildren.add(Expanded(child: extraCards[itemIndex]));
                    } else {
                      rowChildren.add(const Expanded(child: SizedBox.shrink()));
                    }
                  }
                  if (gridRows.isNotEmpty) gridRows.add(const SizedBox(height: 8));
                  gridRows.add(Row(children: rowChildren));
                }

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: gridRows,
                );
              },
            ),

            const SizedBox(height: 12),

            // 4. Active Enrolled Batch OR "কোন শিক্ষকের ব্যাচে ভর্তি হননি?" Banner
            if (hasEnrolledBatch) ...[
              Builder(
                builder: (context) {
                  // Deduplicate all enrolled batches
                  final Map<int, dynamic> uniqueBatches = {};
                  for (final b in enrolledBatches) {
                    if (b.id > 0) uniqueBatches[b.id] = b;
                  }
                  for (final b in dashboardBatches) {
                    final id = b is BatchModel ? b.id : (b is Map ? (b['id'] as int? ?? 0) : 0);
                    if (id > 0 && !uniqueBatches.containsKey(id)) uniqueBatches[id] = b;
                  }
                  final allBatches = uniqueBatches.values.toList();

                  if (allBatches.isEmpty) return const SizedBox.shrink();

                  // Single Enrolled Batch
                  if (allBatches.length == 1) {
                    final activeBatch = allBatches.first;
                    final title = activeBatch is BatchModel ? activeBatch.title : (activeBatch is Map ? (activeBatch['title'] ?? 'আমার ব্যাচ') : 'আমার ব্যাচ');
                    final bId = activeBatch is BatchModel ? activeBatch.id : (activeBatch is Map ? (activeBatch['id'] as int? ?? 0) : 0);
                    final tName = activeBatch is BatchModel 
                        ? activeBatch.teacherName 
                        : (activeBatch is Map ? (activeBatch['teacher']?['name'] ?? 'শিক্ষক') : 'শিক্ষক');
                    final academy = activeBatch is BatchModel
                        ? activeBatch.academyName
                        : (activeBatch is Map ? (activeBatch['teacher']?['academy_name'] ?? activeBatch['teacher']?['institution'] ?? activeBatch['teacher']?['institute'] ?? '') : '');

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isDark 
                              ? AppColors.currentPalette.darkGradient
                              : AppColors.currentPalette.lightGradient,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.primaryLight.withValues(alpha: 0.35),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: isDark ? Colors.black.withValues(alpha: 0.25) : AppColors.primary.withValues(alpha: 0.06),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.school_rounded, color: AppColors.primary, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  children: [
                                    if (academy.toString().isNotEmpty) ...[
                                      Flexible(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                          decoration: BoxDecoration(
                                            color: AppColors.primary.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            academy.toString(),
                                            style: AppTheme.bnStyle(
                                              fontSize: 9.5, 
                                              fontWeight: FontWeight.bold, 
                                              color: AppColors.primary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                    ],
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: AppColors.success,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        'ভর্তি সক্রিয়',
                                        style: AppTheme.bnStyle(fontSize: 8.5, fontWeight: FontWeight.bold, color: Colors.white),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  title,
                                  style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  'শিক্ষক: $tName',
                                  style: AppTheme.bnStyle(fontSize: 10.5, color: isDark ? Colors.white70 : Colors.black87),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: () {
                              if (bId > 0) {
                                nav.pushSubPage(
                                  BatchWorkspaceScreen(batchId: bId, batchTitle: title),
                                  title: title,
                                );
                              } else {
                                nav.switchTab(3);
                              }
                            },
                            icon: const Icon(Icons.door_front_door_rounded, size: 13),
                            label: Text(
                              'প্রবেশ',
                              style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              minimumSize: const Size(0, 32),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              elevation: 0,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  // Multiple Enrolled Batches
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.school_rounded, size: 16, color: AppColors.primary),
                              const SizedBox(width: 6),
                              Text(
                                'আমার ভর্তি হওয়া ব্যাচসমূহ (${allBatches.length}টি)',
                                style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          InkWell(
                            onTap: () => nav.switchTab(3),
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              child: Text(
                                'সকল ব্যাচ >',
                                style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.primary),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 84,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount: allBatches.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (ctx, idx) {
                            final b = allBatches[idx];
                            final title = b is BatchModel ? b.title : (b is Map ? (b['title'] ?? 'ব্যাচ') : 'ব্যাচ');
                            final bId = b is BatchModel ? b.id : (b is Map ? (b['id'] as int? ?? 0) : 0);
                            final tName = b is BatchModel 
                                ? b.teacherName 
                                : (b is Map ? (b['teacher']?['name'] ?? 'শিক্ষক') : 'শিক্ষক');
                            final academy = b is BatchModel
                                ? b.academyName
                                : (b is Map ? (b['teacher']?['academy_name'] ?? b['teacher']?['institution'] ?? b['teacher']?['institute'] ?? '') : '');

                            return Container(
                              width: 245,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: isDark 
                                      ? AppColors.currentPalette.darkGradient
                                      : AppColors.currentPalette.lightGradient,
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.primaryLight.withValues(alpha: 0.35),
                                  width: 0.8,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: isDark ? Colors.black.withValues(alpha: 0.2) : AppColors.primary.withValues(alpha: 0.05),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  // Line 1: Academy tag + Status
                                  Row(
                                    children: [
                                      if (academy.toString().isNotEmpty) ...[
                                        Expanded(
                                          child: Text(
                                            academy.toString(),
                                            style: AppTheme.bnStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.primary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                      ] else ...[
                                        const Spacer(),
                                      ],
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: AppColors.success,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'সক্রিয়',
                                          style: AppTheme.bnStyle(fontSize: 8, fontWeight: FontWeight.bold, color: Colors.white),
                                        ),
                                      ),
                                    ],
                                  ),

                                  // Line 2: Batch Title
                                  Text(
                                    title,
                                    style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),

                                  // Line 3: Teacher Name + Entry Button
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'শিক্ষক: $tName',
                                          style: AppTheme.bnStyle(fontSize: 9.5, color: isDark ? Colors.white70 : Colors.black87),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () {
                                          if (bId > 0) {
                                            nav.pushSubPage(
                                              BatchWorkspaceScreen(batchId: bId, batchTitle: title),
                                              title: title,
                                            );
                                          } else {
                                            nav.switchTab(3);
                                          }
                                        },
                                        borderRadius: BorderRadius.circular(6),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: AppColors.primary,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                'প্রবেশ',
                                                style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.white),
                                              ),
                                              const SizedBox(width: 2),
                                              const Icon(Icons.arrow_forward_ios_rounded, size: 8, color: Colors.white),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ] else ...[
              InkWell(
                onTap: () => nav.pushSubPage(const BrowseBatchesScreen(), title: 'নতুন ব্যাচে ভর্তি হন'),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.school_rounded, color: AppColors.primary, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'কোন শিক্ষকের ব্যাচে ভর্তি হননি?',
                              style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              'লাইভ ক্লাস ও হ্যান্ড নোটস পেতে পছন্দের শিক্ষকের ব্যাচ বেছে নিন',
                              style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: AppColors.primary),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),

                        // 5. Promotional Banners Carousel
            if (_banners.isNotEmpty) ...[
              SizedBox(
                height: 110,
                child: PageView.builder(
                  controller: _bannerController,
                  itemCount: _banners.length,
                  onPageChanged: (idx) => setState(() => _currentBannerIndex = idx),
                  itemBuilder: (ctx, i) {
                    final b = _banners[i];
                    final title = (b['title'] ?? 'বিশেষ অফার').toString();
                    final imageUrl = (b['image_url'] ?? '').toString();
                    final linkUrl = (b['link_url'] ?? '').toString();
                    final batchId = b['batch_id'] as int? ?? 0;
                    final batchTitle = (b['batch_title'] ?? 'ওয়ার্কস্পেস').toString();

                    return InkWell(
                      onTap: () {
                        if (batchId > 0) {
                          final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
                          nav.pushSubPage(
                            BatchWorkspaceScreen(batchId: batchId, batchTitle: batchTitle),
                            title: batchTitle,
                          );
                        } else if (linkUrl.isNotEmpty) {
                          launchUrl(Uri.parse(linkUrl), mode: LaunchMode.externalApplication);
                        } else {
                          _showPackagesModal();
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: AppNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: 110,
                            errorWidget: _buildFallbackBannerCard(title, b, isDark),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 6),
              // Dots Indicator
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_banners.length, (i) {
                  return Container(
                    width: _currentBannerIndex == i ? 14 : 5,
                    height: 4,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: _currentBannerIndex == i ? AppColors.primary : Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 22),
            ],
            // 7. Popular Teachers Showcase (Executive Side-by-Side Cards)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD97706).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.workspace_premium_rounded, size: 18, color: Color(0xFFD97706)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'শীর্ষ শিক্ষক ও মেন্টরবৃন্দ',
                              style: AppTheme.bnStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                              ),
                            ),
                            Text(
                              'আইন বিশেষজ্ঞদের তত্ত্বাবধানে পূর্ণাঙ্গ প্রস্তুতি',
                              style: AppTheme.bnStyle(
                                fontSize: 10.5,
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () => nav.pushSubPage(const TeachersListScreen(), title: 'শিক্ষকবৃন্দ'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    backgroundColor: AppColors.primary.withValues(alpha: 0.08),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  ),
                  label: Text(
                    'সব দেখুন',
                    style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                  ),
                  icon: Icon(Icons.arrow_forward_ios_rounded, size: 10, color: AppColors.primary),
                ),
              ],
            ),
            const SizedBox(height: 10),

            if (activeTeachers.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
                ),
                child: Center(
                  child: Column(
                    children: [
                      const Icon(Icons.school_outlined, size: 36, color: Colors.grey),
                      const SizedBox(height: 8),
                      Text('অনলাইনে শিক্ষকের তালিকা লোড হচ্ছে...', style: AppTheme.bnStyle(color: Colors.grey, fontSize: 12)),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () => _fetchTeachers(force: true),
                        child: Text('পুনরায় লোড করুন', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.primary)),
                      ),
                    ],
                  ),
                ),
              )
            else
              SizedBox(
                height: 172,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: activeTeachers.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (ctx, i) {
                    final t = activeTeachers[i];
                    final name = (t['name'] ?? 'শিক্ষক').toString();
                    final academyName = (t['institution_name'] ?? t['institution'] ?? t['academy_name'] ?? '').toString().trim();
                    final designation = (t['designation'] ?? '').toString().trim();
                    final avatarUrl = (t['avatar_url'] ?? '').toString();
                    final batches = (t['batches'] as List?) ?? [];
                    final isFeatured = (t['is_featured'] == true) || (t['is_featured'] == 1);
                    final batchesCount = (t['batches_count'] as int?) ?? batches.length;
                    final firstBatch = batches.isNotEmpty ? batches.first : null;

                    return InkWell(
                      onTap: () {
                        nav.pushSubPage(
                          TeacherBatchesScreen(teacher: t),
                          title: '$name - এর ব্যাচসমূহ',
                        );
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        width: 325,
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurface : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isFeatured
                                ? const Color(0xFFF59E0B)
                                : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
                            width: isFeatured ? 1.4 : 0.8,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: isFeatured
                                  ? const Color(0xFFF59E0B).withValues(alpha: 0.12)
                                  : Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Row(
                            children: [
                              // LEFT SIDE: Large Portrait Photo (36% width ~ 118px)
                              SizedBox(
                                width: 118,
                                height: double.infinity,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    AppNetworkImage(
                                      imageUrl: avatarUrl,
                                      fit: BoxFit.cover,
                                      fallbackInitials: name.isNotEmpty ? name[0] : 'শ',
                                      fallbackIcon: Icons.person,
                                    ),

                                    // Gradient overlay at bottom for high legibility
                                    Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          stops: const [0.55, 1.0],
                                          colors: [
                                            Colors.transparent,
                                            Colors.black.withValues(alpha: 0.75),
                                          ],
                                        ),
                                      ),
                                    ),

                                    // Featured Gold Badge (Top Left)
                                    if (isFeatured)
                                      Positioned(
                                        top: 7,
                                        left: 7,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2.5),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFD97706),
                                            borderRadius: BorderRadius.circular(5),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(alpha: 0.3),
                                                blurRadius: 4,
                                              ),
                                            ],
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(Icons.star_rounded, size: 10, color: Colors.white),
                                              const SizedBox(width: 2.5),
                                              Text(
                                                'প্রিমিয়াম',
                                                style: AppTheme.bnStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.white),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),

                                    // Batch Count Pill (Bottom Center)
                                    Positioned(
                                      bottom: 6,
                                      left: 6,
                                      right: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2.5),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(alpha: 0.65),
                                          borderRadius: BorderRadius.circular(5),
                                          border: Border.all(color: Colors.white24, width: 0.5),
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.school_outlined, size: 10, color: Colors.white70),
                                            const SizedBox(width: 3),
                                            Flexible(
                                              child: Text(
                                                '${BnFormatter.toBn(batchesCount)} টি ব্যাচ',
                                                style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.white),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // RIGHT SIDE: Details & Batch Preview & Action Button (~64% width)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      // 1. Academy / Institution tag
                                      Row(
                                        children: [
                                          Icon(Icons.account_balance_rounded, size: 11, color: AppColors.primary),
                                          const SizedBox(width: 4),
                                          Expanded(
                                            child: Text(
                                              academyName.isNotEmpty ? academyName : 'আইনচর্চা ল একাডেমি',
                                              style: AppTheme.bnStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.primary,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),

                                      // 2. Teacher Name
                                      Text(
                                        name,
                                        style: AppTheme.bnStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                          color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),

                                      // 3. Designation
                                      Text(
                                        designation.isNotEmpty ? designation : 'আইন শিক্ষক ও প্রশিক্ষক',
                                        style: AppTheme.bnStyle(
                                          fontSize: 10.5,
                                          color: isDark ? Colors.white60 : Colors.black54,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),

                                      // 4. Batch Teaser Chip
                                      if (firstBatch != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                                          decoration: BoxDecoration(
                                            color: isDark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF1F5F9),
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(
                                              color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                                              width: 0.6,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  firstBatch['title']?.toString() ?? 'চলমান ব্যাচ',
                                                  style: AppTheme.bnStyle(fontSize: 10, fontWeight: FontWeight.w600),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                '৳${BnFormatter.toBn(BnFormatter.parseDouble(firstBatch['monthly_fee']))}',
                                                style: AppTheme.bnStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                  color: const Color(0xFF059669),
                                                ),
                                              ),
                                            ],
                                          ),
                                        )
                                      else
                                        Text(
                                          'শীঘ্রই নতুন ব্যাচ শুরু হচ্ছে',
                                          style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey),
                                        ),

                                      // 5. Button
                                      SizedBox(
                                        height: 28,
                                        width: double.infinity,
                                        child: ElevatedButton(
                                          onPressed: () {
                                            nav.pushSubPage(
                                              TeacherBatchesScreen(teacher: t),
                                              title: '$name - এর ব্যাচসমূহ',
                                            );
                                          },
                                          style: ElevatedButton.styleFrom(
                                            padding: EdgeInsets.zero,
                                            backgroundColor: isFeatured ? const Color(0xFFD97706) : AppColors.primary,
                                            foregroundColor: Colors.white,
                                            elevation: 0,
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                'ব্যাচসমূহ দেখুন',
                                                style: AppTheme.bnStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              const Icon(Icons.arrow_forward_rounded, size: 12, color: Colors.white),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSquareModuleCard({
    required String title,
    required IconData icon,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final isGlass = Provider.of<ThemeProvider>(context).isGlassmorphic;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: AppColors.glassCardDecoration(
          isDark: isDark,
          isGlass: isGlass,
          radius: 10,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 5),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTheme.bnStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _fetchInitialDataStaggered();
      try {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        if (auth.isAuthenticated) {
          auth.fetchProfile();
        }
      } catch (_) {}
    }
  }
}
