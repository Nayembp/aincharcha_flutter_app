import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/bn_formatter.dart';
import '../core/widgets/app_empty_state.dart';
import '../providers/auth_provider.dart';
import '../providers/batch_provider.dart';
import '../providers/shell_navigation_provider.dart';
import '../providers/theme_provider.dart';
import '../screens/wallet/wallet_screen.dart';

class NoticesBottomSheet extends StatefulWidget {
  final String? initialNoticeId;

  const NoticesBottomSheet({super.key, this.initialNoticeId});

  static Future<void> show(BuildContext context, {String? initialNoticeId}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NoticesBottomSheet(initialNoticeId: initialNoticeId),
    );
  }

  @override
  State<NoticesBottomSheet> createState() => _NoticesBottomSheetState();
}

class _NoticesBottomSheetState extends State<NoticesBottomSheet> {
  bool _isLoading = true;
  List<dynamic> _notices = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchNotices();
  }

  Future<void> _fetchNotices() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final res = await ApiClient.dio.get('/student/notices');
      if (res.data['success'] == true) {
        final data = res.data['notices'];
        final list = (data is Map && data['data'] is List)
            ? data['data']
            : (data is List ? data : []);
        if (mounted) {
          Provider.of<AuthProvider>(context, listen: false).clearUnreadNotices();
          setState(() {
            _notices = list;
            _isLoading = false;
          });
          final targetId = widget.initialNoticeId;
          if (targetId != null && targetId.isNotEmpty) {
            final match = list.cast<dynamic>().where((item) {
              final id = (item['id'] ?? '').toString();
              return id == targetId || id == 'system_$targetId';
            }).firstOrNull;
            if (match != null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _showNoticeDetail(context, match);
              });
            }
          }
        }
      } else {
        if (mounted) {
          setState(() {
            _error = res.data['message'] ?? 'নোটিশ লোড করা সম্ভব হয়নি';
            _isLoading = false;
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'ইন্টারনেট সমস্যা। পুনরায় চেষ্টা করুন।';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _dismissNotice(String noticeId, int index) async {
    setState(() {
      _notices.removeAt(index);
    });
    try {
      await ApiClient.dio.delete('/student/notices/$noticeId');
    } catch (_) {}
  }

  void _handleNoticeTap(dynamic n) {
    final type = (n['type'] ?? '').toString().toLowerCase();
    final actionUrl = (n['action_url'] ?? '').toString().toLowerCase();
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
    final auth = Provider.of<AuthProvider>(context, listen: false);

    if (type.contains('recharge') || type.contains('wallet') || type.contains('package') || actionUrl.contains('wallet')) {
      Navigator.pop(context);
      auth.fetchProfile();
      nav.clearSubPages();
      nav.pushSubPage(const WalletScreen(), title: 'ওয়ালেট ও রিচার্জ');
    } else if (type.contains('exam') || actionUrl.contains('exam')) {
      Navigator.pop(context);
      auth.fetchProfile();
      nav.clearSubPages();
      nav.switchTab(1);
    } else if (type.contains('batch') || type.contains('zoom') || type.contains('vault') || actionUrl.contains('batch')) {
      Navigator.pop(context);
      auth.fetchProfile();
      nav.clearSubPages();
      Provider.of<BatchProvider>(context, listen: false).fetchMyBatches();
      nav.switchTab(3);
    } else {
      _showNoticeDetail(context, n);
    }
  }

  void _showNoticeDetail(BuildContext context, dynamic n) {
    final themeProv = Provider.of<ThemeProvider>(context, listen: false);
    final isDark = themeProv.isDarkMode;
    final title = (n['title'] ?? 'জরুরি নোটিশ').toString();
    final body = (n['body'] ?? n['content'] ?? n['description'] ?? '').toString();
    final dateRaw = (n['created_at'] ?? '').toString();
    final date = dateRaw.isNotEmpty ? BnFormatter.toBnDate(dateRaw) : '';

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: MediaQuery.of(ctx).size.height * 0.78,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.campaign_rounded, color: AppColors.primary, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: AppTheme.bnStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                            ),
                          ),
                          if (date.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              date,
                              style: AppTheme.bnStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(18),
                  child: SelectableText(
                    body.isNotEmpty ? body : 'বিস্তারিত তথ্য নেই।',
                    style: AppTheme.bnStyle(
                      fontSize: 13.5,
                      height: 1.6,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(
                      'বন্ধ করুন',
                      style: AppTheme.bnStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProv = Provider.of<ThemeProvider>(context);
    final isDark = themeProv.isDarkMode;
    final isGlass = themeProv.isGlassmorphic;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 600,
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(
              top: BorderSide(
                color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                width: 0.8,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            children: [
              // Drag handle
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(Icons.notifications_active_rounded, color: AppColors.primary, size: 19),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'নোটিশ ও নোটিফিকেশন',
                              style: AppTheme.bnStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                              ),
                            ),
                            Text(
                              'গুরুত্বপূর্ণ আপডেট ও ঘোষণা',
                              style: AppTheme.bnStyle(
                                fontSize: 10.5,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // Body Content
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                        ? AppEmptyState(
                            defaultMessage: _error!,
                            icon: Icons.notifications_off_outlined,
                            onRetry: _fetchNotices,
                          )
                        : _notices.isEmpty
                            ? AppEmptyState(
                                defaultMessage: 'বর্তমানে কোনো নতুন নোটিশ বা নোটিফিকেশন নেই।',
                                icon: Icons.mark_email_read_outlined,
                                onRetry: _fetchNotices,
                              )
                            : RefreshIndicator(
                                onRefresh: _fetchNotices,
                                child: ListView.separated(
                                  padding: const EdgeInsets.all(14),
                                  itemCount: _notices.length,
                                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                                  itemBuilder: (ctx, i) {
                                    final n = _notices[i];
                                    final noticeId = (n['id'] ?? '').toString();
                                    final type = (n['type'] ?? '').toString().toLowerCase();
                                    final title = (n['title'] ?? 'জরুরি নোটিশ').toString();
                                    final body = (n['body'] ?? n['content'] ?? n['description'] ?? '').toString();
                                    final dateRaw = (n['created_at'] ?? '').toString();
                                    final date = dateRaw.isNotEmpty ? BnFormatter.toBnDate(dateRaw) : '';

                                    final IconData typeIcon;
                                    final Color typeColor;
                                    if (type.contains('exam')) {
                                      typeIcon = Icons.assignment_rounded;
                                      typeColor = const Color(0xFFDC2626);
                                    } else if (type.contains('wallet') || type.contains('recharge') || type.contains('package')) {
                                      typeIcon = Icons.account_balance_wallet_rounded;
                                      typeColor = const Color(0xFF00C369);
                                    } else if (type.contains('batch') || type.contains('zoom') || type.contains('vault')) {
                                      typeIcon = Icons.school_rounded;
                                      typeColor = const Color(0xFF7C3AED);
                                    } else {
                                      typeIcon = Icons.campaign_rounded;
                                      typeColor = AppColors.primary;
                                    }

                                    return InkWell(
                                      onTap: () => _handleNoticeTap(n),
                                      borderRadius: BorderRadius.circular(16),
                                      child: Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: AppColors.glassCardDecoration(
                                          isDark: isDark,
                                          isGlass: isGlass,
                                          radius: 16,
                                        ),
                                        child: Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(8),
                                              decoration: BoxDecoration(
                                                color: typeColor.withValues(alpha: 0.12),
                                                borderRadius: BorderRadius.circular(11),
                                              ),
                                              child: Icon(typeIcon, color: typeColor, size: 19),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          title,
                                                          style: AppTheme.bnStyle(
                                                            fontSize: 13.5,
                                                            fontWeight: FontWeight.bold,
                                                            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                                                          ),
                                                        ),
                                                      ),
                                                      if (date.isNotEmpty)
                                                        Container(
                                                          margin: const EdgeInsets.only(left: 6),
                                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                          decoration: BoxDecoration(
                                                            color: AppColors.primary.withValues(alpha: 0.1),
                                                            borderRadius: BorderRadius.circular(6),
                                                          ),
                                                          child: Text(
                                                            date,
                                                            style: AppTheme.bnStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.primary),
                                                          ),
                                                        ),
                                                      if (noticeId.isNotEmpty)
                                                        InkWell(
                                                          onTap: () => _dismissNotice(noticeId, i),
                                                          borderRadius: BorderRadius.circular(12),
                                                          child: const Padding(
                                                            padding: EdgeInsets.only(left: 6),
                                                            child: Icon(Icons.close_rounded, size: 17, color: Colors.grey),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                  if (body.isNotEmpty) ...[
                                                    const SizedBox(height: 5),
                                                    Text(
                                                      body,
                                                      maxLines: 3,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: AppTheme.bnStyle(
                                                        fontSize: 12,
                                                        color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                                        height: 1.4,
                                                      ),
                                                    ),
                                                    if (!type.contains('exam') &&
                                                        !type.contains('wallet') &&
                                                        !type.contains('recharge') &&
                                                        !type.contains('package') &&
                                                        !type.contains('batch') &&
                                                        !type.contains('zoom') &&
                                                        !type.contains('vault')) ...[
                                                      const SizedBox(height: 4),
                                                      Text(
                                                        'বিস্তারিত পড়ুন →',
                                                        style: AppTheme.bnStyle(
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.w600,
                                                          color: AppColors.primary,
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ],
                                              ),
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
        ),
      ),
    );
  }
}
