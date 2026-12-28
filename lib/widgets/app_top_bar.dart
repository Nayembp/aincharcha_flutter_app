import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/services/offline_sync_service.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/shell_navigation_provider.dart';
import '../core/widgets/app_dialog.dart';
import 'notices_bottom_sheet.dart';
import 'app_network_image.dart';

class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String? title;
  final bool showBackButton;
  final VoidCallback? onBack;
  final List<Widget>? actions;

  const AppTopBar({
    super.key,
    this.title,
    this.showBackButton = false,
    this.onBack,
    this.actions,
  });

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    final authProvider = Provider.of<AuthProvider>(context);
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
    final syncService = Provider.of<OfflineSyncService>(context);
    final user = authProvider.user;

    // Dynamic Sync Status Color
    final Color syncIconColor = syncService.isSyncing
        ? AppColors.primary
        : (syncService.isOfflineMode ? const Color(0xFFF59E0B) : const Color(0xFF10B981));

    return AppBar(
      elevation: 0,
      centerTitle: true,
      backgroundColor: isDark
          ? AppColors.darkSurface.withValues(alpha: 0.95)
          : Colors.white.withValues(alpha: 0.95),
      leadingWidth: showBackButton ? 56 : 96,
      leading: showBackButton
          ? Padding(
              padding: const EdgeInsets.all(8.0),
              child: InkWell(
                onTap: onBack ?? () => Navigator.pop(context),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark ? Colors.white.withValues(alpha: 0.2) : Colors.black.withValues(alpha: 0.06),
                    ),
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 16,
                    color: isDark ? Colors.white : AppColors.lightTextPrimary,
                  ),
                ),
              ),
            )
          : Builder(
              builder: (ctx) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Drawer Menu Button
                  Padding(
                    padding: const EdgeInsets.only(left: 8.0, top: 8.0, bottom: 8.0),
                    child: InkWell(
                      onTap: () => Scaffold.of(ctx).openDrawer(),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.menu_rounded,
                          size: 19,
                          color: isDark ? Colors.white : AppColors.lightTextPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),

                  // Sync Option (Icon only - Live vs Local Storage Color & Tap for Auto-Sync)
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0, bottom: 8.0),
                    child: Tooltip(
                      message: syncService.isSyncing
                          ? 'ডাটা সিঙ্ক হচ্ছে...'
                          : (syncService.isOfflineMode ? 'অফলাইন মোড (ট্যাপ করে রিলোড করুন)' : 'অনলাইন লাইভ (ট্যাপ করে ক্যাশ ক্লিয়ার ও রিফ্রেশ)'),
                      child: InkWell(
                        onTap: () async {
                          if (!syncService.isSyncing) {
                            final isSuccess = await syncService.clearAppCacheAndSync();
                            if (ctx.mounted) {
                              if (isSuccess) {
                                AppDialog.showTopNotification(
                                  context: ctx,
                                  title: 'ফুল অ্যাপ ক্যাশ রিফ্রেশ',
                                  message: 'অনলাইন সার্ভার থেকে ডাটা সফলভাবে রিফ্রেশ ও সিঙ্ক হয়েছে!',
                                  isSuccess: true,
                                );
                              } else {
                                AppDialog.showTopNotification(
                                  context: ctx,
                                  title: 'ইন্টারনেট সংযোগ বিচ্ছিন্ন',
                                  message: 'ইন্টারনেট সংযোগ পাওয়া যায়নি। অফলাইন ক্যাশ মোডে আছেন।',
                                  isWarning: true,
                                );
                              }
                            }
                          }
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: syncIconColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: syncIconColor.withValues(alpha: 0.3),
                              width: 1,
                            ),
                          ),
                          child: syncService.isSyncing
                              ? SizedBox(
                                  width: 17,
                                  height: 17,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(syncIconColor),
                                  ),
                                )
                              : Icon(
                                  syncService.isOfflineMode
                                      ? Icons.cloud_queue_rounded
                                      : Icons.cloud_done_rounded,
                                  size: 17,
                                  color: syncIconColor,
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
      title: title != null
          ? Text(
              title!,
              style: AppTheme.bnStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15.5,
                color: isDark ? Colors.white : AppColors.lightTextPrimary,
              ),
            )
          : Builder(
              builder: (_) {
                final info = syncService.platformInfo;
                final logoUrl = (isDark ? info['app_logo_dark'] : info['app_logo_light'])?.toString();
                if (logoUrl != null && logoUrl.isNotEmpty) {
                  return SizedBox(
                    height: 38,
                    child: AppNetworkImage(
                      imageUrl: logoUrl,
                      fit: BoxFit.contain,
                      width: 140,
                      height: 38,
                      placeholder: Image.asset('assets/images/logo.png', fit: BoxFit.contain),
                      errorWidget: Image.asset('assets/images/logo.png', fit: BoxFit.contain),
                    ),
                  );
                }
                return SizedBox(
                  height: 36,
                  child: Image.asset(
                    'assets/images/logo.png',
                    fit: BoxFit.contain,
                  ),
                );
              },
            ),
      actions: actions ??
          [
            // Notification Bell (Notices & Announcements)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Tooltip(
                message: 'নোটিশ ও ঘোষণা',
                child: InkWell(
                  onTap: () {
                    authProvider.clearUnreadNotices();
                    NoticesBottomSheet.show(context);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Icon(
                          Icons.notifications_none_rounded,
                          size: 19,
                          color: isDark ? Colors.white : AppColors.primary,
                        ),
                        if (authProvider.unreadNoticesCount > 0)
                          Positioned(
                            top: -1,
                            right: -1,
                            child: Container(
                              width: 6.5,
                              height: 6.5,
                              decoration: const BoxDecoration(
                                color: Color(0xFFEF4444),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Dark / Light Theme Toggle Switch
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: InkWell(
                onTap: () => themeProvider.toggleTheme(),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                    size: 18,
                    color: isDark ? AppColors.warning : AppColors.darkBackground,
                  ),
                ),
              ),
            ),

            // User Profile Avatar (Extreme Right - Click goes to Profile)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: InkWell(
                onTap: () {
                  if (nav.hasSubPage) {
                    nav.clearSubPages();
                  }
                  nav.switchTab(4); // Switch to Profile tab
                },
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.3),
                      width: 1.2,
                    ),
                  ),
                  child: (user?.imageUrl != null &&
                          user!.imageUrl!.isNotEmpty &&
                          !user.imageUrl!.contains('avatar/user-profile.png'))
                      ? AppNetworkImage(
                          imageUrl: user.imageUrl,
                          width: 26,
                          height: 26,
                          isCircle: true,
                          placeholder: CircleAvatar(
                            radius: 13,
                            backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                            child: Icon(Icons.person_rounded, size: 17, color: AppColors.primary),
                          ),
                          errorWidget: CircleAvatar(
                            radius: 13,
                            backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                            child: Icon(Icons.person_rounded, size: 17, color: AppColors.primary),
                          ),
                        )
                      : CircleAvatar(
                          radius: 13,
                          backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                          child: Icon(
                            Icons.person_rounded,
                            size: 17,
                            color: AppColors.primary,
                          ),
                        ),
                ),
              ),
            ),
          ],
    );
  }
}