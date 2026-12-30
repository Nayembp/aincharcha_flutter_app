import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/api/api_client.dart';
import '../core/services/notification_service.dart';
import '../core/services/offline_sync_service.dart';
import '../core/widgets/app_dialog.dart';
import '../widgets/notices_bottom_sheet.dart';
import '../widgets/floating_audio_player.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../providers/exam_provider.dart';
import '../providers/batch_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/shell_navigation_provider.dart';
import '../widgets/app_top_bar.dart';
import '../widgets/app_sidebar_drawer.dart';
import '../widgets/ambient_3d_background.dart';
import 'home/home_screen.dart';
import 'batches/my_batches_screen.dart';
import 'batches/batch_workspace_screen.dart';
import 'chat/community_chat_screen.dart';
import 'exams/exams_hub_screen.dart';
import 'exams/mcq_exam_screen.dart';
import 'exams/live_exam_merit_list_screen.dart';
import 'wallet/wallet_screen.dart';
import 'profile/profile_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  DateTime? _lastBackPressTime;
  bool _dismissInitialSync = false;
  Timer? _initialSyncTimeoutTimer;
  String _installedAppVersion = '1.0.2';
  static const MethodChannel _appInfoChannel = MethodChannel('com.aincharcha/app_info');
  bool _isCheckingPlayUpdate = false;

  // 5 core destinations: Home, Model Test, Community Chat (Center Elevated), My Batches, Profile
  final List<Widget> _pages = const [
    HomeScreen(),
    ExamsHubScreen(),
    CommunityChatScreen(),
    MyBatchesScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Auto-dismiss initial sync screen after 3.5 seconds so user is never trapped
    _initialSyncTimeoutTimer = Timer(const Duration(milliseconds: 3500), () {
      if (mounted && !_dismissInitialSync) {
        setState(() {
          _dismissInitialSync = true;
        });
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final syncService = Provider.of<OfflineSyncService>(context, listen: false);
        syncService.setOfflineMode(ApiClient.isOffline);
        syncService.fetchPlatformInfoAndCheckDelta();
        _checkPlayStoreInAppUpdate();
      }
    });
    _loadInstalledAppVersion();

    ApiClient.onNetworkOffline = (msg) {
      if (!mounted) return;
      Provider.of<OfflineSyncService>(context, listen: false).setOfflineMode(true);
      AppDialog.showTopNotification(
        context: context,
        title: 'ইন্টারনেট সংযোগ বিচ্ছিন্ন',
        message: msg,
        isWarning: true,
      );
    };

    ApiClient.onConnectionRestored = (msg) {
      if (!mounted) return;
      Provider.of<OfflineSyncService>(context, listen: false).setOfflineMode(false);
      AppDialog.showTopNotification(
        context: context,
        title: 'ইন্টারনেট সংযোগ ফিরে এসেছে',
        message: msg,
        isSuccess: true,
      );
    };

    NotificationService.setTapHandler((data) {
      if (!mounted) return;
      final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final type = (data['type'] ?? '').toString().toLowerCase();
      final actionUrl = (data['action_url'] ?? '').toString().toLowerCase();
      final batchId = int.tryParse((data['batch_id'] ?? '').toString()) ?? 0;
      final examId = int.tryParse((data['exam_id'] ?? '').toString()) ?? 0;

      auth.fetchProfile();
      nav.clearSubPages();

      if (type.contains('recharge') || type.contains('wallet') || type.contains('package') || actionUrl.contains('wallet')) {
        nav.pushSubPage(const WalletScreen(), title: 'ওয়ালেট ও রিচার্জ');
      } else if (type.contains('merit') || actionUrl.contains('merit')) {
        nav.pushSubPage(const LiveExamMeritListScreen(), title: 'লাইভ পরীক্ষার মেধা তালিকা');
      } else if (examId > 0) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => McqExamScreen(examId: examId)),
        );
      } else if (type.contains('exam') || actionUrl.contains('exam')) {
        nav.switchTab(1);
      } else if (batchId > 0) {
        Provider.of<BatchProvider>(context, listen: false).fetchMyBatches();
        final batchTitle = (data['batch_title'] ?? 'ব্যাচ ওয়ার্কস্পেস').toString();
        nav.pushSubPage(
          BatchWorkspaceScreen(batchId: batchId, batchTitle: batchTitle),
          title: batchTitle,
        );
      } else if (type.contains('batch') || type.contains('zoom') || type.contains('vault') || actionUrl.contains('batch')) {
        Provider.of<BatchProvider>(context, listen: false).fetchMyBatches();
        nav.switchTab(3);
      } else if (type.contains('chat') || actionUrl.contains('chat')) {
        nav.switchTab(2);
      } else {
        final noticeId = (data['notice_id'] ?? '').toString();
        NoticesBottomSheet.show(
          context,
          initialNoticeId: noticeId.isNotEmpty ? noticeId : null,
        );
      }
    });

    // Single Device Session Heartbeat Polling (Every 12 seconds)
    _deviceHeartbeatTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        if (auth.isAuthenticated) {
          auth.fetchProfile();
        }
      }
    });

    // Local Study Time Tracker (Every 30 seconds)
    _studyTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        Provider.of<OfflineSyncService>(context, listen: false).recordStudySeconds(30);
      }
    });
  }

  Timer? _deviceHeartbeatTimer;
  Timer? _studyTimer;

  @override
  void dispose() {
    ApiClient.onNetworkOffline = null;
    ApiClient.onConnectionRestored = null;
    _initialSyncTimeoutTimer?.cancel();
    _deviceHeartbeatTimer?.cancel();
    _studyTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _loadInstalledAppVersion() async {
    try {
      final ver = await _appInfoChannel.invokeMethod<String>('getVersion');
      if (ver != null && ver.isNotEmpty && mounted) {
        setState(() {
          _installedAppVersion = ver.split('+').first.trim();
        });
      }
    } catch (_) {}
  }

  Future<void> _checkPlayStoreInAppUpdate() async {
    if (kIsWeb || !Platform.isAndroid || _isCheckingPlayUpdate) return;
    _isCheckingPlayUpdate = true;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability == UpdateAvailability.updateAvailable) {
        if (info.immediateUpdateAllowed) {
          await InAppUpdate.performImmediateUpdate();
        } else if (info.flexibleUpdateAllowed) {
          final res = await InAppUpdate.startFlexibleUpdate();
          if (res == AppUpdateResult.success) {
            await InAppUpdate.completeFlexibleUpdate();
          }
        }
      }
    } catch (_) {
      // Silently ignore on debug/sideloaded builds where Play Store API is unavailable
    } finally {
      _isCheckingPlayUpdate = false;
    }
  }

  bool _isVersionOlder(String current, String minVer) {
    final c = current.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final m = minVer.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    for (int i = 0; i < 3; i++) {
      final cv = i < c.length ? c[i] : 0;
      final mv = i < m.length ? m[i] : 0;
      if (cv < mv) return true;
      if (cv > mv) return false;
    }
    return false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    if (state == AppLifecycleState.resumed) {
      ApiClient.setAppForeground(true);
      Provider.of<OfflineSyncService>(context, listen: false).fetchPlatformInfoAndCheckDelta();
      Provider.of<AuthProvider>(context, listen: false).fetchProfile();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      ApiClient.setAppForeground(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.isDarkMode;
    final isGlass = themeProvider.isGlassmorphic;
    final nav = Provider.of<ShellNavigationProvider>(context);
    final examProvider = Provider.of<ExamProvider>(context);
    final syncService = Provider.of<OfflineSyncService>(context);
    final hasLiveExam = examProvider.centralLiveExams.isNotEmpty;

    // Show First Time Initialization Screen on fresh install briefly while initial bundle syncs (max 3.5s failsafe)
    final showInitialSync = !_dismissInitialSync &&
        syncService.lastSyncedAt == null &&
        syncService.isSyncing;

    if (showInitialSync) {
      return _buildFirstTimeSyncScreen(isDark);
    }

    final pInfo = syncService.platformInfo;
    if (pInfo['maintenance_mode'] == true) {
      return Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : Colors.white,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.engineering_rounded, size: 72, color: Color(0xFFD97706)),
                const SizedBox(height: 16),
                Text('অ্যাপ মেইনটেন্যান্স চলছে', style: AppTheme.bnStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Text(
                  pInfo['maintenance_message']?.toString() ?? 'সিস্টেম আপডেটের কাজ চলছে। কিছুক্ষণ পর আবার চেষ্টা করুন।',
                  textAlign: TextAlign.center,
                  style: AppTheme.bnStyle(fontSize: 14, color: Colors.grey),
                ),
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () => syncService.fetchPlatformInfoAndCheckDelta(),
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text('পুনরায় চেক করুন', style: AppTheme.bnStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final minVer = pInfo['min_app_version']?.toString() ?? '1.0.4';
    if (pInfo['force_update'] == true && _isVersionOlder(_installedAppVersion, minVer)) {
      final playUrl = pInfo['play_store_url']?.toString() ?? 'https://play.google.com/store/apps/details?id=com.Ain.charcha';
      return PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: isDark ? AppColors.darkBackground : Colors.white,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.system_update_rounded, size: 72, color: AppColors.primary),
                  const SizedBox(height: 16),
                  Text('নতুন ভার্সন আপডেট প্রয়োজন', style: AppTheme.bnStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  Text(
                    'আইনচর্চার নতুন আপডেট (v${pInfo['latest_app_version'] ?? minVer}) Google Play Store-এ এসেছে। অ্যাপ ব্যবহার চালিয়ে যেতে আপডেট করুন।',
                    textAlign: TextAlign.center,
                    style: AppTheme.bnStyle(fontSize: 14, color: Colors.grey),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () async {
                      if (!kIsWeb && Platform.isAndroid) {
                        try {
                          final info = await InAppUpdate.checkForUpdate();
                          if (info.updateAvailability == UpdateAvailability.updateAvailable &&
                              info.immediateUpdateAllowed) {
                            await InAppUpdate.performImmediateUpdate();
                            return;
                          }
                        } catch (_) {}
                      }
                      await launchUrl(Uri.parse(playUrl), mode: LaunchMode.externalApplication);
                    },
                    icon: const Icon(Icons.shop_rounded, color: Colors.white),
                    label: Text('Play Store থেকে আপডেট করুন', style: AppTheme.bnStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        // 1. Pop local inner subpage (e.g. subject detail -> category list) or main subpage stack
        if (nav.handleBack()) {
          return;
        }

        // 2. If on a secondary tab, return smoothly to Home Tab (0)
        if (nav.currentTabIndex != 0) {
          nav.switchTab(0);
          return;
        }

        // 3. We are on Home Tab with no subpages -> require double-tap within 2s to exit
        final now = DateTime.now();
        if (_lastBackPressTime == null || now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
          _lastBackPressTime = now;
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'অ্যাপ বন্ধ করতে আবার ব্যাক প্রেস করুন',
                style: AppTheme.bnStyle(fontSize: 12.5, color: Colors.white),
                textAlign: TextAlign.center,
              ),
              backgroundColor: const Color(0xFF1E293B),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
              margin: const EdgeInsets.fromLTRB(40, 0, 40, 80),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
          );
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppTopBar(
          title: nav.subPageTitle,
          showBackButton: nav.hasSubPage,
          onBack: nav.hasSubPage ? () => nav.handleBack() : null,
        ),
        drawer: const AppSidebarDrawer(),
        body: Stack(
          children: [
            Ambient3DBackground(
              isDark: isDark,
              isGlass: isGlass,
              child: nav.hasSubPage
                  ? nav.subPage!
                  : IndexedStack(
                      index: nav.currentTabIndex,
                      children: _pages,
                    ),
            ),
            if ((nav.hasSubPage || nav.currentTabIndex != 2) && nav.subPage is! CommunityChatScreen)
              Positioned(
                right: 14,
                bottom: 16,
                child: ClipOval(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Material(
                      color: const Color(0xFF25D366).withValues(alpha: 0.78),
                      shape: const CircleBorder(),
                      elevation: 6,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () async {
                          final raw = (pInfo['whatsapp'] ?? pInfo['helpline'] ?? '01742201187').toString().replaceAll(RegExp(r'[^\d+]'), '');
                          final wa = raw.startsWith('0') ? '88$raw' : raw;
                          final uri = Uri.parse('https://wa.me/$wa');
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        },
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.85),
                              width: 1.8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF25D366).withValues(alpha: 0.35),
                                blurRadius: 12,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: const Icon(Icons.support_agent_rounded, color: Colors.white, size: 28),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            const FloatingAudioPlayer(),
          ],
        ),
        bottomNavigationBar: Container(
          height: 64 + MediaQuery.of(context).padding.bottom,
          decoration: BoxDecoration(
            color: isGlass
                ? (isDark ? const Color(0xDC1E293B) : Colors.white.withValues(alpha: 0.90))
                : (isDark ? const Color(0xFF1E293B) : Colors.white),
            border: Border(
              top: BorderSide(
                color: isGlass
                    ? (isDark ? Colors.white.withValues(alpha: 0.10) : Colors.black.withValues(alpha: 0.06))
                    : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
                width: 0.8,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                blurRadius: 10,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            bottom: true,
            child: Align(
              alignment: Alignment.center,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 550),
                child: SizedBox(
                  height: 68,
                  child: Row(
                    children: [
                      // Tab 0: Home
                      Expanded(
                        child: _buildNavTab(
                          index: 0,
                          icon: Icons.home_outlined,
                          activeIcon: Icons.home_rounded,
                          label: 'হোম',
                          isSelected: nav.currentTabIndex == 0,
                          isDark: isDark,
                          onTap: () => nav.switchTab(0),
                        ),
                      ),

                      // Tab 1: Model Test (with blinking live badge if live exam exists)
                      Expanded(
                        child: _buildNavTab(
                          index: 1,
                          icon: Icons.fact_check_outlined,
                          activeIcon: Icons.fact_check_rounded,
                          label: 'মডেল টেস্ট',
                          isSelected: nav.currentTabIndex == 1,
                          isDark: isDark,
                          hasLiveBadge: hasLiveExam,
                          onTap: () => nav.switchTab(1),
                        ),
                      ),

                      // Tab 2: Community Chat (Center Elevated Floating Button)
                      Expanded(
                        child: _buildCenterChatButton(
                          isSelected: nav.currentTabIndex == 2,
                          isDark: isDark,
                          onTap: () => nav.switchTab(2),
                        ),
                      ),

                      // Tab 3: My Batches
                      Expanded(
                        child: _buildNavTab(
                          index: 3,
                          icon: Icons.menu_book_outlined,
                          activeIcon: Icons.menu_book_rounded,
                          label: 'আমার ব্যাচ',
                          isSelected: nav.currentTabIndex == 3,
                          isDark: isDark,
                          onTap: () {
                            Provider.of<BatchProvider>(context, listen: false).fetchMyBatches();
                            nav.switchTab(3);
                          },
                        ),
                      ),

                      // Tab 4: Profile
                      Expanded(
                        child: _buildNavTab(
                          index: 4,
                          icon: Icons.account_circle_outlined,
                          activeIcon: Icons.account_circle_rounded,
                          label: 'প্রোফাইল',
                          isSelected: nav.currentTabIndex == 4,
                          isDark: isDark,
                          onTap: () => nav.switchTab(4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavTab({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
    bool hasLiveBadge = false,
  }) {
    final color = isSelected
        ? AppColors.primaryFor(isDark)
        : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: EdgeInsets.symmetric(
                horizontal: isSelected ? 12 : 0,
                vertical: isSelected ? 2 : 0,
              ),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primaryFor(isDark).withValues(alpha: 0.15) : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(isSelected ? activeIcon : icon, color: color, size: 21),
                  if (hasLiveBadge)
                    Positioned(
                      top: -2,
                      right: -4,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                          border: Border.all(color: isDark ? const Color(0xFF1E293B) : Colors.white, width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.red.withValues(alpha: 0.6),
                              blurRadius: 4,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: AppTheme.bnStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCenterChatButton({
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Transform.translate(
        offset: const Offset(0, -10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryLight],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                border: Border.all(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  width: 3.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: isSelected ? 0.55 : 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Center(
                child: Icon(Icons.forum_rounded, color: Colors.white, size: 20),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'চ্যাট',
              style: AppTheme.bnStyle(
                fontSize: 9.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected ? AppColors.primaryFor(isDark) : (isDark ? Colors.white70 : Colors.black87),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFirstTimeSyncScreen(bool isDark) {
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(10),
                child: ClipOval(
                  child: Image.asset(
                    'assets/images/logo.png',
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'আইনচর্চায় স্বাগতম',
                style: AppTheme.bnStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'প্রথমবার ব্যবহারের জন্য তথ্য প্রস্তুত করা হচ্ছে...',
                textAlign: TextAlign.center,
                style: AppTheme.bnStyle(fontSize: 13, color: isDark ? Colors.white70 : Colors.black54),
              ),
              const SizedBox(height: 24),
              const SizedBox(
                width: 32,
                height: 32,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'ধারা, এমসিকিউ, টিকা ও মডেল টেস্ট অফলাইনে সিঙ্ক হচ্ছে...',
                  textAlign: TextAlign.center,
                  style: AppTheme.bnStyle(fontSize: 11.5, color: AppColors.primary, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 28),
              OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _dismissInitialSync = true;
                  });
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  side: BorderSide(color: AppColors.primary.withValues(alpha: 0.4)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                ),
                icon: Icon(Icons.arrow_forward_rounded, size: 18, color: AppColors.primary),
                label: Text(
                  'সরাসরি অ্যাপে প্রবেশ করুন',
                  style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}