import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../widgets/app_network_image.dart';
import 'widgets/home_banner_carousel.dart';
import 'widgets/home_live_exam_banner.dart';
import 'widgets/home_study_modules_grid.dart';
import 'widgets/home_teachers_section.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/api/api_client.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_dialog.dart';
import '../../providers/batch_provider.dart';
import '../../models/batch_model.dart';
import '../../providers/theme_provider.dart';
import '../../providers/shell_navigation_provider.dart';
import '../batches/browse_batches_screen.dart';
import '../batches/batch_workspace_screen.dart';
import '../wallet/wallet_screen.dart';
import '../search/global_search_screen.dart';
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
            final batchId = BnFormatter.parseInt(current['batch_id']);
            final isNotice = current['is_notice'] == true || current['type'] == 'notice';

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
                          final text = (item['body_text'] ?? item['content'] ?? item['description'] ?? '').toString();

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
                                  nav.pushSubPage(const WalletScreen(), title: 'ওয়ালেট ও রিচার্জ');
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
                                                color: (isThisActive ? const Color(0xFF059669) : Colors.grey).withValues(alpha: 0.12),
                                                borderRadius: BorderRadius.circular(8),
                                                border: Border.all(color: (isThisActive ? const Color(0xFF059669) : Colors.grey).withValues(alpha: 0.3)),
                                              ),
                                              child: Row(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    isThisActive ? Icons.verified_rounded : Icons.info_outline_rounded,
                                                    color: isThisActive ? const Color(0xFF059669) : Colors.grey.shade600,
                                                    size: 16,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    isThisActive ? 'সক্রিয় প্যাকেজ (Active)' : 'অন্য একটি প্যাকেজ সক্রিয় আছে',
                                                    style: AppTheme.bnStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.bold,
                                                      color: isThisActive ? const Color(0xFF059669) : Colors.grey.shade600,
                                                    ),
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
                                                    if (!mounted) return;
                                                    showDialog(
                                                      context: context,
                                                      barrierDismissible: false,
                                                      builder: (_) => PopScope(
                                                        canPop: false,
                                                        child: AlertDialog(
                                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                                          content: Row(
                                                            children: [
                                                              const CircularProgressIndicator(color: Color(0xFFD97706)),
                                                              const SizedBox(width: 16),
                                                              Expanded(
                                                                child: Text('প্যাকেজ সক্রিয় করা হচ্ছে...', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                    );
                                                    try {
                                                      final res = await ApiClient.dio.post('/packages/buy', data: {
                                                        'package_id': p['id'],
                                                        'payment_method': 'wallet',
                                                        'transaction_id': 'WALLET',
                                                      });
                                                      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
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
                                                      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
                                                      if (!mounted) return;
                                                      final msg = e.response?.data?['message']?.toString() ?? 'প্যাকেজ ক্রয় সম্পন্ন করা যায়নি।';
                                                      AppDialog.showError(context: context, title: 'ব্যর্থ হয়েছে', message: msg);
                                                    } catch (e) {
                                                      if (mounted && Navigator.canPop(context)) Navigator.pop(context);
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
                                                          nav.pushSubPage(const WalletScreen(), title: 'ওয়ালেট ও রিচার্জ');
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
    final syncService = Provider.of<OfflineSyncService>(context, listen: false);
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
    final batchProv = Provider.of<BatchProvider>(context);
    final enrolledBatches = batchProv.myBatches;
    final dashboardBatches = (_dashboardData?['enrolled_batches'] as List<dynamic>?) ?? [];
    final hasEnrolledBatch = enrolledBatches.isNotEmpty || dashboardBatches.isNotEmpty;

    final activeTeachers = _teachers.isNotEmpty ? _teachers : ((_dashboardData?['teachers'] as List<dynamic>?) ?? []);

    return RefreshIndicator(
      onRefresh: () async {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        await Future.wait([
          auth.fetchProfile(),
          _fetchDashboard(),
          batchProv.fetchMyBatches(),
          _fetchBanners(),
          _fetchTeachers(force: true),
          _fetchPackages(),
          syncService.syncWithServer(force: true),
          syncService.refreshSubjectsLive(),
        ]);
      },
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Global Smart Search Bar (First on Home Page)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 10),
              child: InkWell(
                onTap: () => nav.pushSubPage(const GlobalSearchScreen(), title: 'স্মার্ট সার্চ'),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.28),
                      width: 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.06),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, size: 20, color: AppColors.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'ধারা, প্রশ্ন, টিকা বা MCQ খুঁজুন...',
                          style: AppTheme.bnStyle(
                            fontSize: 13.0,
                            color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.10),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.mic_rounded, size: 17, color: AppColors.primary),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // 2. Promotional Banners Carousel (Second: Right after Search, before Categories)
            if (_banners.isNotEmpty)
              HomeBannerCarousel(
                banners: _banners,
                isDark: isDark,
                onFallbackTap: _showPackagesModal,
              ),

            // 3. Active Live Exam Banner (Scoped Selector — zero HomeScreen rebuilds)
            const HomeLiveExamBanner(),

            // 4. Ordered Modules Grid + Dynamic CMS Pages
            HomeStudyModulesGrid(
              isDark: isDark,
              hasActivePlan: _activePlan != null && _activePlan!['has_active_plan'] == true,
              dynamicPages: _dynamicPages,
              onPackagesTap: _showPackagesModal,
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
                                          'Active',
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

            // 7. Popular Teachers Showcase (Extracted Widget)
            HomeTeachersSection(
              teachers: activeTeachers,
              isDark: isDark,
              onRetry: () => _fetchTeachers(force: true),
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
