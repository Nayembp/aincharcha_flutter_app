import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/bn_formatter.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';

class NoticesBottomSheet extends StatefulWidget {
  const NoticesBottomSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const NoticesBottomSheet(),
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

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 600,
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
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
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(Icons.notifications_active_rounded, color: AppColors.primary, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'নোটিশ ও জরুরি ঘোষণা',
                          style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold),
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
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.error_outline_rounded, size: 40, color: Colors.grey),
                                  const SizedBox(height: 8),
                                  Text(_error!, style: AppTheme.bnStyle(fontSize: 12.5, color: Colors.grey)),
                                  const SizedBox(height: 12),
                                  ElevatedButton(
                                    onPressed: _fetchNotices,
                                    child: const Text('আবার চেষ্টা করুন'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : _notices.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(30),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.mark_email_read_outlined, size: 44, color: Colors.grey.shade400),
                                      const SizedBox(height: 10),
                                      Text(
                                        'বর্তমানে কোনো নতুন নোটিশ নেই',
                                        style: AppTheme.bnStyle(fontSize: 13, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : RefreshIndicator(
                                onRefresh: _fetchNotices,
                                child: ListView.separated(
                                  padding: const EdgeInsets.all(14),
                                  itemCount: _notices.length,
                                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                                  itemBuilder: (ctx, i) {
                                    final n = _notices[i];
                                    final title = (n['title'] ?? 'জরুরি নোটিশ').toString();
                                    final body = (n['body'] ?? n['content'] ?? n['description'] ?? '').toString();
                                    final dateRaw = (n['created_at'] ?? '').toString().split('T').first;
                                    final date = dateRaw.isNotEmpty ? BnFormatter.toBnDate(dateRaw) : '';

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
                                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: AppColors.primary.withValues(alpha: 0.1),
                                                    borderRadius: BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    date,
                                                    style: AppTheme.bnStyle(fontSize: 10, color: AppColors.primary),
                                                  ),
                                                ),
                                            ],
                                          ),
                                          if (body.isNotEmpty) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                              body,
                                              style: AppTheme.bnStyle(
                                                fontSize: 12,
                                                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                                                height: 1.4,
                                              ),
                                            ),
                                          ],
                                        ],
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
