import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/shell_navigation_provider.dart';
import '../screens/settings/theme_settings_sheet.dart';
import '../screens/pages/dynamic_page_screen.dart';
import '../core/widgets/app_dialog.dart';

class AppSidebarDrawer extends StatelessWidget {
  const AppSidebarDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final user = auth.user;
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);

    return Drawer(
      backgroundColor: isDark ? AppColors.darkBackground : Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            // App Logo Banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    padding: const EdgeInsets.all(2),
                    child: ClipOval(
                      child: Image.asset('assets/images/logo.png', fit: BoxFit.contain),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'আইনচর্চা অ্যাপ',
                    style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),

            // User Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : const Color(0xFFF8FAFC),
                border: Border(
                  bottom: BorderSide(
                    color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                  ),
                ),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                    child: Text(
                      user?.name.isNotEmpty == true ? user!.name[0].toUpperCase() : 'আ',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.primary),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'আইন শিক্ষার্থী',
                          style: AppTheme.bnStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user?.phone ?? '',
                          style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Scrollable Menu Items
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                children: [
                  _buildSectionHeader('সার্ভিস ও ওয়ালেট'),
                  _buildMenuItem(
                    icon: Icons.account_balance_wallet_rounded,
                    title: 'ওয়ালেট ও রিচার্জ',
                    color: const Color(0xFF0F766E),
                    onTap: () {
                      Navigator.pop(context);
                      nav.switchTab(2);
                    },
                  ),
                  _buildMenuItem(
                    icon: Icons.palette_rounded,
                    title: 'থিম ও কালার সেটিংস',
                    color: AppColors.primary,
                    onTap: () {
                      Navigator.pop(context);
                      ThemeSettingsSheet.show(context);
                    },
                  ),

                  const Divider(height: 18),
                  _buildSectionHeader('তথ্য ও সহায়তা'),
                  _buildMenuItem(
                    icon: Icons.policy_rounded,
                    title: 'গোপনীয়তা নীতি (Privacy Policy)',
                    color: const Color(0xFF64748B),
                    onTap: () {
                      Navigator.pop(context);
                      nav.pushSubPage(
                        const DynamicPageScreen(slug: 'privacy-policy', title: 'গোপনীয়তা নীতি'),
                        title: 'গোপনীয়তা নীতি',
                      );
                    },
                  ),
                  _buildMenuItem(
                    icon: Icons.info_outline_rounded,
                    title: 'আমাদের সম্পর্কে (About Us)',
                    color: const Color(0xFF6366F1),
                    onTap: () {
                      Navigator.pop(context);
                      nav.pushSubPage(
                        const DynamicPageScreen(slug: 'about-us', title: 'আমাদের সম্পর্কে'),
                        title: 'আমাদের সম্পর্কে',
                      );
                    },
                  ),
                  _buildMenuItem(
                    icon: Icons.gavel_rounded,
                    title: 'ব্যবহারের নিয়ম ও শর্তাবলী',
                    color: const Color(0xFF0284C7),
                    onTap: () {
                      Navigator.pop(context);
                      nav.pushSubPage(
                        const DynamicPageScreen(slug: 'terms-and-conditions', title: 'ব্যবহারের নিয়ম ও শর্তাবলী'),
                        title: 'ব্যবহারের নিয়ম ও শর্তাবলী',
                      );
                    },
                  ),
                  _buildMenuItem(
                    icon: Icons.support_agent_rounded,
                    title: 'হেল্পলাইন ও সাপোর্ট',
                    color: const Color(0xFF14B8A6),
                    onTap: () {
                      Navigator.pop(context);
                      AppDialog.showTeacherJoinDialog(context, phone: '01742201187');
                    },
                  ),
                ],
              ),
            ),

            // Logout & Version Footer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                  ),
                ),
              ),
              child: Column(
                children: [
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.logout_rounded, color: AppColors.error, size: 20),
                    title: Text(
                      'লগআউট',
                      style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.error),
                    ),
                    onTap: () async {
                      Navigator.pop(context);
                      await auth.logout();
                    },
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'আইনচর্চা v1.0.0+1 • সফটনেক্স বিডি',
                    style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 12, top: 8, bottom: 4),
      child: Text(
        title,
        style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ListTile(
      dense: true,
      visualDensity: const VisualDensity(horizontal: 0, vertical: -2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      leading: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
      title: Text(
        title,
        style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Colors.grey),
      onTap: onTap,
    );
  }
}
