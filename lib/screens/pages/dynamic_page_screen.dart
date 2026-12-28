import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_empty_state.dart';
import '../../core/widgets/app_html_view.dart';
import '../../providers/theme_provider.dart';

class DynamicPageScreen extends StatefulWidget {
  final String slug;
  final String title;
  final bool showAppBar;

  const DynamicPageScreen({
    super.key,
    required this.slug,
    required this.title,
    this.showAppBar = false,
  });

  @override
  State<DynamicPageScreen> createState() => _DynamicPageScreenState();
}

class _DynamicPageScreenState extends State<DynamicPageScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  String _pageTitle = '';
  String _content = '';
  String? _updatedAt;

  @override
  void initState() {
    super.initState();
    _pageTitle = widget.title;
    _loadFromCacheAndFetch();
  }

  Future<void> _loadFromCacheAndFetch() async {
    // 1. Try local cache first for instant 0ms display
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedStr = prefs.getString('cached_dynamic_page_${widget.slug}');
      if (cachedStr != null) {
        final data = jsonDecode(cachedStr) as Map<String, dynamic>;
        setState(() {
          _pageTitle = data['title'] ?? widget.title;
          _content = data['content'] ?? '';
          _updatedAt = data['updated_at'];
          _isLoading = false;
        });
      }
    } catch (_) {}

    // 2. Fetch fresh update from server if online
    if (!ApiClient.isOffline) {
      await _fetchFromServer();
    } else if (_content.isEmpty) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'ইন্টারনেট সংযোগ বিচ্ছিন্ন। অফলাইনে এই পেইজটির সংরক্ষিত তথ্য পাওয়া যায়নি।';
      });
    } else {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchFromServer() async {
    try {
      final res = await ApiClient.dio.get(
        ApiEndpoints.dynamicPage(widget.slug),
        queryParameters: {'refresh': '1', 't': DateTime.now().millisecondsSinceEpoch},
      );
      if (res.data['success'] == true) {
        final pageData = res.data['page'] as Map<String, dynamic>;
        final title = pageData['title'] ?? widget.title;
        final content = pageData['content'] ?? '';
        final updated = pageData['updated_at']?.toString();

        setState(() {
          _pageTitle = title;
          _content = content;
          _updatedAt = updated;
          _errorMessage = null;
          _isLoading = false;
        });

        // Save to cache for offline viewing
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('cached_dynamic_page_${widget.slug}', jsonEncode(pageData));
      } else {
        if (_content.isEmpty) {
          setState(() {
            _errorMessage = res.data['message'] ?? 'পেইজ লোড করা যায়নি।';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (_content.isEmpty) {
        setState(() {
          _errorMessage = 'পেইজ লোড করতে সমস্যা হয়েছে। ইন্টারনেট সংযোগ পরীক্ষা করুন।';
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: widget.showAppBar
          ? AppBar(
              title: Text(
                _pageTitle,
                style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                  onPressed: () {
                    setState(() => _isLoading = true);
                    _fetchFromServer();
                  },
                ),
              ],
            )
          : null,
      body: _isLoading && _content.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null && _content.isEmpty
              ? AppEmptyState(
                  defaultMessage: _errorMessage!,
                  onRetry: _fetchFromServer,
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 80),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Document Metadata Bar (No duplicate title)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.verified_user_rounded, color: AppColors.primary, size: 18),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _updatedAt != null
                                    ? 'আইনচর্চা অফিসিয়াল ডকুমেন্টেশন • হালনাগাদ: $_updatedAt'
                                    : 'আইনচর্চা অফিসিয়াল ডকুমেন্টেশন ও পলিসি',
                                style: AppTheme.bnStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.black54),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.refresh_rounded, size: 20),
                              tooltip: 'রিফ্রেশ করুন',
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                setState(() => _isLoading = true);
                                _fetchFromServer();
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // HTML Body
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurface : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                            width: 0.8,
                          ),
                        ),
                        child: AppHtmlView(
                          html: _content.isNotEmpty ? _content : '<p>কোনো তথ্য পাওয়া যায়নি।</p>',
                          isDark: isDark,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
