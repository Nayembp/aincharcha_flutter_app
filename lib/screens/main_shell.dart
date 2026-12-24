import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/api/api_client.dart';
import '../core/services/offline_sync_service.dart';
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
import 'exams/exams_hub_screen.dart';
import 'profile/profile_screen.dart';
import 'wallet/wallet_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  DateTime? _lastBackPressTime;
  bool _dismissInitialSync = false;
  Timer? _initialSyncTimeoutTimer;

  // 5 core destinations: Home, Model Test, Wallet (Center Elevated), My Batches, Profile
  final List<Widget> _pages = const [
    HomeScreen(),
    ExamsHubScreen(),
    WalletScreen(),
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

    ApiClient.onNetworkOffline = (msg) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.cloud_off_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  msg,
                  style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFFD97706),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 80),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    };

    ApiClient.onConnectionRestored = (msg) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.cloud_done_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  msg,
                  style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF059669),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 80),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    };

    // Single Device Session Heartbeat Polling (Every 12 seconds)
    _deviceHeartbeatTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        if (auth.isAuthenticated) {
          auth.fetchProfile();
        }
      }
    });
  }

  Timer? _deviceHeartbeatTimer;

  @override
  void dispose() {
    _initialSyncTimeoutTimer?.cancel();
    _deviceHeartbeatTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      Provider.of<AuthProvider>(context, listen: false).fetchProfile();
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

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        // 1. If we have subpages on navigation stack, pop one step back
        if (nav.hasSubPage) {
          nav.popSubPage();
          return;
        }

        // 1.5. If a local subpage (like Tikas, Suchi, etc) is active, let it handle its own PopScope
        if (nav.localSubPageActive) {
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
          onBack: nav.hasSubPage ? () => nav.popSubPage() : null,
        ),
        drawer: const AppSidebarDrawer(),
        body: Ambient3DBackground(
          isDark: isDark,
          isGlass: isGlass,
          child: nav.hasSubPage
              ? nav.subPage!
              : IndexedStack(
                  index: nav.currentTabIndex,
                  children: _pages,
                ),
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
                          icon: Icons.assignment_outlined,
                          activeIcon: Icons.assignment_rounded,
                          label: 'মডেল টেস্ট',
                          isSelected: nav.currentTabIndex == 1,
                          isDark: isDark,
                          hasLiveBadge: hasLiveExam,
                          onTap: () => nav.switchTab(1),
                        ),
                      ),

                      // Tab 2: Wallet (Center Elevated Floating Button - Exactly 50% width)
                      Expanded(
                        child: _buildCenterWalletButton(
                          isSelected: nav.currentTabIndex == 2,
                          isDark: isDark,
                          onTap: () => nav.switchTab(2),
                        ),
                      ),

                      // Tab 3: My Batches
                      Expanded(
                        child: _buildNavTab(
                          index: 3,
                          icon: Icons.school_outlined,
                          activeIcon: Icons.school_rounded,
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
                          icon: Icons.person_outline_rounded,
                          activeIcon: Icons.person_rounded,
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

  Widget _buildCenterWalletButton({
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
                child: Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 20),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'ওয়ালেট',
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