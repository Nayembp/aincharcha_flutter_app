import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';
import 'package:url_launcher/url_launcher.dart';
import '../api/api_client.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/bn_formatter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/shell_navigation_provider.dart';
import '../../screens/wallet/wallet_screen.dart';

class AppDialog {
  static OverlayEntry? _activeTopBanner;

  /// Top Sliding Notification Banner Component
  static void showTopNotification({
    required BuildContext context,
    required String message,
    String? title,
    bool isError = false,
    bool isSuccess = false,
    bool isWarning = false,
    Duration duration = const Duration(seconds: 3),
  }) {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    try {
      if (_activeTopBanner?.mounted == true) {
        _activeTopBanner?.remove();
      }
    } catch (_) {}
    _activeTopBanner = null;

    late OverlayEntry overlayEntry;

    final Color bg = isError
        ? const Color(0xFFDC2626)
        : (isSuccess ? const Color(0xFF059669) : (isWarning ? const Color(0xFFD97706) : const Color(0xFF2563EB)));

    final IconData icon = isError
        ? Icons.error_outline_rounded
        : (isSuccess ? Icons.check_circle_outline_rounded : (isWarning ? Icons.wifi_off_rounded : Icons.info_outline_rounded));

    overlayEntry = OverlayEntry(
      builder: (ctx) => Positioned(
        top: MediaQuery.of(ctx).padding.top + 10,
        left: 14,
        right: 14,
        child: Material(
          color: Colors.transparent,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutBack,
            builder: (context, value, child) {
              return Transform.translate(
                offset: Offset(0, (1 - value) * -40),
                child: Opacity(
                  opacity: value.clamp(0.0, 1.0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Icon(icon, color: Colors.white, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (title != null && title.isNotEmpty)
                                Text(
                                  title,
                                  style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
                                ),
                              Text(
                                message,
                                style: AppTheme.bnStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 18),
                          onPressed: () {
                            if (overlayEntry.mounted) overlayEntry.remove();
                            if (_activeTopBanner == overlayEntry) _activeTopBanner = null;
                          },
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
    );

    _activeTopBanner = overlayEntry;
    overlay.insert(overlayEntry);

    Future.delayed(duration, () {
      if (overlayEntry.mounted) {
        overlayEntry.remove();
      }
      if (_activeTopBanner == overlayEntry) {
        _activeTopBanner = null;
      }
    });
  }

  static void showLoading({
    required BuildContext context,
    required String message,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.all(20),
        content: Row(
          children: [
            const CircularProgressIndicator(strokeWidth: 2.5),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static void showSuccess({
    required BuildContext context,
    required String title,
    required String message,
    VoidCallback? onConfirm,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: Icon(Icons.check_circle_rounded, color: AppColors.success, size: 36),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 140,
              height: 40,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  onConfirm?.call();
                },
                child: const Text('ঠিক আছে', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static void showError({
    required BuildContext context,
    required String title,
    required String message,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: Icon(Icons.error_rounded, color: AppColors.error, size: 36),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 140,
              height: 40,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('ঠিক আছে', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static void showInfo({
    required BuildContext context,
    required String title,
    required String message,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 36),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 140,
              height: 40,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('ঠিক আছে', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static void showPremiumAlert({
    required BuildContext context,
    required String title,
    required String message,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: const Color(0xFFD97706).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: Icon(Icons.workspace_premium_rounded, color: Color(0xFFD97706), size: 36),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD97706),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  showPackagesModal(context);
                },
                child: const Text('প্যাকেজ দেখুন ও কিনুন', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static void showPackagesModal(BuildContext context) async {
    List<dynamic> packages = [];

    try {
      final res = await ApiClient.dio.get('/packages');
      if (res.data['success'] == true) {
        packages = res.data['packages'] as List? ?? [];
      }
    } catch (_) {}

    if (!context.mounted) return;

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
                    'আইনচর্চার সকল আইনের ধারা, ৫,০০০+ এমসিকিউ প্রশ্নব্যাংক, মডেল টেস্ট ও অডিও-ভিডিও লেকচার আনলক করতে প্যাকেজ বেছে নিন।',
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
                                      waiveBatchFee ? '★ অ্যাপ স্টাডি + টিচার ব্যাচের প্ল্যাটফর্ম চার্জ ফ্রি অন্তর্ভুক্ত' : '★ প্রশ্নব্যাংক, মডেল টেস্ট ও অডিও-ভিডিও কনটেন্ট',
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
                                                  if (context.mounted && buyRes.data['success'] == true) {
                                                    final auth = Provider.of<AuthProvider>(context, listen: false);
                                                    await auth.fetchProfile();
                                                    if (context.mounted) {
                                                      AppDialog.showSuccess(
                                                        context: context,
                                                        title: 'প্যাকেজ সক্রিয় হয়েছে!',
                                                        message: buyRes.data['message'] ?? 'প্যাকেজ সফলভাবে সক্রিয় করা হয়েছে!',
                                                      );
                                                    }
                                                  }
                                                } on DioException catch (e) {
                                                  if (context.mounted) {
                                                    final msg = e.response?.data?['message']?.toString() ?? 'প্যাকেজ ক্রয় সম্পন্ন করা যায়নি।';
                                                    AppDialog.showError(
                                                      context: context,
                                                      title: 'প্যাকেজ ক্রয় ব্যর্থ',
                                                      message: msg,
                                                    );
                                                  }
                                                } catch (e) {
                                                  if (context.mounted) {
                                                    AppDialog.showError(
                                                      context: context,
                                                      title: 'প্যাকেজ ক্রয় ব্যর্থ',
                                                      message: 'প্যাকেজ ক্রয় সম্পন্ন করা যায়নি। অনুগ্রহ করে আবার চেষ্টা করুন।',
                                                    );
                                                  }
                                                }
                                              },
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: const Color(0xFF059669),
                                                padding: const EdgeInsets.symmetric(vertical: 9),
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
                                                      showDirectPackagePaymentModal(context, pkg);
                                                    },
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor: const Color(0xFF0F766E),
                                                      padding: const EdgeInsets.symmetric(vertical: 9),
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
                                                      padding: const EdgeInsets.symmetric(vertical: 9),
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

  /// Direct Package Payment Modal with bKash / Nagad / Rocket / Bank
  static void showDirectPackagePaymentModal(
    BuildContext context,
    Map<String, dynamic> pkg, {
    VoidCallback? onSuccess,
  }) async {
    final price = BnFormatter.parseDouble(pkg['price']);
    final pkgTitle = pkg['title'] ?? pkg['name'] ?? 'প্যাকেজ';

    Map<String, dynamic>? settings;
    try {
      final res = await ApiClient.dio.get('/settings/payment-info');
      if (res.data['success'] == true) {
        settings = res.data['settings'] as Map<String, dynamic>?;
      }
    } catch (_) {}

    if (!context.mounted) return;

    final bkashNo = (settings?['payment_bkash'] ?? '').toString().trim();
    final nagadNo = (settings?['payment_nagad'] ?? '').toString().trim();
    final rocketNo = (settings?['payment_rocket'] ?? '').toString().trim();
    final bankName = (settings?['payment_bank_name'] ?? '').toString().trim();
    final bankAccount = (settings?['payment_bank_account'] ?? '').toString().trim();
    final bankBranch = (settings?['payment_bank_branch'] ?? '').toString().trim();
    final bankInfo = (settings?['payment_bank'] ?? '').toString().trim();
    final hasBank = bankAccount.isNotEmpty || bankInfo.isNotEmpty;
    final pureBankAcc = bankAccount.isNotEmpty ? bankAccount : bankInfo;

    String selectedMethod = 'bkash';
    if (bkashNo.isEmpty && nagadNo.isNotEmpty) {
      selectedMethod = 'nagad';
    } else if (bkashNo.isEmpty && nagadNo.isEmpty && rocketNo.isNotEmpty) {
      selectedMethod = 'rocket';
    } else if (bkashNo.isEmpty && nagadNo.isEmpty && rocketNo.isEmpty && hasBank) {
      selectedMethod = 'bank';
    }

    final trxCtrl = TextEditingController();
    final senderCtrl = TextEditingController();
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (bCtx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final isDark = Provider.of<ThemeProvider>(modalCtx, listen: false).isDarkMode;

          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 550, maxHeight: MediaQuery.of(modalCtx).size.height * 0.90),
              child: Container(
                padding: EdgeInsets.only(
                  left: 18,
                  right: 18,
                  top: 18,
                  bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 18,
                ),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                const Icon(Icons.payment_rounded, color: Color(0xFF059669), size: 22),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text('প্যাকেজ ক্রয়ের সরাসরি আবেদন', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                          ),
                          IconButton(icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => Navigator.pop(modalCtx)),
                        ],
                      ),
                      const Divider(height: 12),

                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD97706).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFD97706).withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(pkgTitle, style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                                Text('নির্ধারিত ফি', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                              ],
                            ),
                            Text('৳ ${BnFormatter.toBn(price)}', style: AppTheme.bnStyle(fontSize: 18, fontWeight: FontWeight.bold, color: const Color(0xFFD97706))),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      Text(
                        'অফিশিয়াল পেমেন্ট নম্বর (কপি করতে ট্যাপ করুন):',
                        style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),

                      if (bkashNo.isNotEmpty)
                        _buildPaymentAccountTile(modalCtx, 'বিকাশ', bkashNo, const Color(0xFFE2136E), isDark),
                      if (nagadNo.isNotEmpty)
                        _buildPaymentAccountTile(modalCtx, 'নগদ', nagadNo, const Color(0xFFF7931E), isDark),
                      if (rocketNo.isNotEmpty)
                        _buildPaymentAccountTile(modalCtx, 'রকেট', rocketNo, const Color(0xFF0284C7), isDark),
                      if (hasBank)
                        _buildBankTile(modalCtx, bankName.isNotEmpty ? bankName : 'অফিশিয়াল ব্যাংক একাউন্ট', pureBankAcc, bankBranch, isDark),

                      const SizedBox(height: 12),
                      Text('পেমেন্ট মাধ্যম নির্বাচন করুন:', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),

                      Row(
                        children: [
                          if (bkashNo.isNotEmpty)
                            _buildMethodChip('bkash', 'বিকাশ', selectedMethod, const Color(0xFFE2136E), () => setModalState(() => selectedMethod = 'bkash')),
                          if (nagadNo.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            _buildMethodChip('nagad', 'নগদ', selectedMethod, const Color(0xFFF7931E), () => setModalState(() => selectedMethod = 'nagad')),
                          ],
                          if (rocketNo.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            _buildMethodChip('rocket', 'রকেট', selectedMethod, const Color(0xFF0284C7), () => setModalState(() => selectedMethod = 'rocket')),
                          ],
                          if (hasBank) ...[
                            const SizedBox(width: 6),
                            _buildMethodChip('bank', 'ব্যাংক', selectedMethod, const Color(0xFF0F766E), () => setModalState(() => selectedMethod = 'bank')),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),

                      TextField(
                        controller: senderCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: 'যে নম্বর থেকে টাকা পাঠিয়েছেন',
                          labelStyle: AppTheme.bnStyle(fontSize: 12),
                          hintText: '01XXXXXXXXX',
                          prefixIcon: const Icon(Icons.phone_rounded, size: 18),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 10),

                      TextField(
                        controller: trxCtrl,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          labelText: 'Transaction ID (TrxID) *',
                          labelStyle: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold),
                          hintText: 'যেমন: BLX98765432',
                          prefixIcon: const Icon(Icons.receipt_long_rounded, size: 18),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 16),

                      ElevatedButton(
                        onPressed: isSubmitting
                            ? null
                            : () async {
                                final trx = trxCtrl.text.trim();
                                if (trx.isEmpty) {
                                  ScaffoldMessenger.of(modalCtx).showSnackBar(
                                    SnackBar(content: Text('অনুগ্রহ করে ট্রানজেকশন আইডি (TrxID) দিন', style: AppTheme.bnStyle(color: Colors.white)), backgroundColor: Colors.red),
                                  );
                                  return;
                                }

                                setModalState(() => isSubmitting = true);
                                try {
                                  final res = await ApiClient.dio.post('/packages/buy', data: {
                                    'package_id': pkg['id'],
                                    'payment_method': selectedMethod,
                                    'transaction_id': trx,
                                    'sender_number': senderCtrl.text.trim(),
                                  });

                                  if (modalCtx.mounted) Navigator.pop(modalCtx);
                                  if (!context.mounted) return;

                                  if (res.data['success'] == true) {
                                    final auth = Provider.of<AuthProvider>(context, listen: false);
                                    await auth.fetchProfile();
                                    if (!context.mounted) return;
                                    AppDialog.showSuccess(
                                      context: context,
                                      title: 'আবেদন সফল হয়েছে!',
                                      message: res.data['message'] ?? 'প্যাকেজ ক্রয়ের আবেদন সফল হয়েছে! অ্যাডমিন দ্রুত যাচাই করে সক্রিয় করবেন।',
                                    );
                                    onSuccess?.call();
                                  }
                                } on DioException catch (e) {
                                  if (modalCtx.mounted) setModalState(() => isSubmitting = false);
                                  if (!context.mounted) return;
                                  final msg = e.response?.data?['message']?.toString() ?? 'প্যাকেজ ক্রয়ের আবেদন ব্যর্থ হয়েছে।';
                                  AppDialog.showError(context: context, title: 'ব্যর্থ হয়েছে', message: msg);
                                } catch (e) {
                                  if (modalCtx.mounted) setModalState(() => isSubmitting = false);
                                  if (!context.mounted) return;
                                  AppDialog.showError(context: context, title: 'ব্যর্থ হয়েছে', message: 'প্যাকেজ আবেদন সম্পন্ন করা যায়নি। পুনরায় চেষ্টা করুন।');
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: isSubmitting
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                            : Text('প্যাকেজ ক্রয়ের আবেদন জমা দিন', style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  static Widget _buildPaymentAccountTile(BuildContext context, String title, String number, Color color, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text(title, style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
            ],
          ),
          InkWell(
            onTap: () {
              Clipboard.setData(ClipboardData(text: number));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('$number কপি হয়েছে!', style: AppTheme.bnStyle(color: Colors.white)), duration: const Duration(seconds: 2)),
              );
            },
            child: Row(
              children: [
                Text(number, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                const SizedBox(width: 4),
                const Icon(Icons.copy_rounded, size: 14, color: Colors.grey),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Widget _buildBankTile(BuildContext context, String bankName, String accNo, String branch, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF0F766E).withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(bankName, style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF0F766E))),
              InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: accNo));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('অ্যাকাউন্ট নম্বর $accNo কপি হয়েছে!', style: AppTheme.bnStyle(color: Colors.white)), duration: const Duration(seconds: 2)),
                  );
                },
                child: Row(
                  children: [
                    Text(accNo, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                    const SizedBox(width: 4),
                    const Icon(Icons.copy_rounded, size: 14, color: Colors.grey),
                  ],
                ),
              ),
            ],
          ),
          if (branch.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text('শাখা: $branch', style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey)),
            ),
        ],
      ),
    );
  }

  static Widget _buildMethodChip(String method, String label, String current, Color color, VoidCallback onTap) {
    final isSel = method == current;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSel ? color.withValues(alpha: 0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: isSel ? color : Colors.grey.withValues(alpha: 0.3), width: isSel ? 1.5 : 1),
          ),
          child: Text(
            label,
            style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: isSel ? FontWeight.bold : FontWeight.normal, color: isSel ? color : null),
          ),
        ),
      ),
    );
  }

  static void showTeacherJoinDialog(BuildContext context, {String? phone, String? whatsapp}) {
    showTeacherContactModal(context: context, phone: phone, whatsapp: whatsapp);
  }

  static void showTeacherContactModal({
    required BuildContext context,
    String? phone,
    String? whatsapp,
  }) {
    final contactPhone = phone ?? '01742201187';
    final contactWa = whatsapp ?? contactPhone;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.co_present_rounded, color: AppColors.primary, size: 28),
            ),
            const SizedBox(height: 12),
            const Text(
              'টিচার হিসেবে যোগদান করুন',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 6),
            const Text(
              'আইনচর্চা প্ল্যাটফর্মে ইন্সট্রাক্টর বা শিক্ষক হিসেবে আপনার নিজস্ব ব্যাচ চালু করতে ও লাইভ ক্লাস পরিচালনা করতে সরাসরি যোগাযোগ করুন।',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 20),

            // Phone Box
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  Icon(Icons.headset_mic_rounded, color: AppColors.primary, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('অফিসিয়াল হেল্পলাইন', style: TextStyle(fontSize: 11, color: Colors.grey)),
                        Text(contactPhone, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => launchUrl(Uri.parse('tel:$contactPhone')),
                    icon: const Icon(Icons.call, size: 14),
                    label: const Text('কল করুন', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // WhatsApp Box
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.success.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.chat_bubble_rounded, color: AppColors.success, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('হোয়াটসঅ্যাপ সাপোর্ট', style: TextStyle(fontSize: 11, color: Colors.grey)),
                        Text(contactWa, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () => launchUrl(Uri.parse('https://wa.me/88$contactWa?text=আইনচর্চায়_টিচার_হিসেবে_যোগদান_করতে_চাই')),
                    icon: const Icon(Icons.send_rounded, size: 14),
                    label: const Text('WhatsApp', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            SizedBox(
              width: double.infinity,
              height: 42,
              child: TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('বন্ধ করুন', style: TextStyle(color: Colors.grey, fontSize: 13)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}