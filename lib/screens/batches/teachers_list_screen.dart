import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../widgets/app_network_image.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../providers/shell_navigation_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/app_top_bar.dart';
import 'teacher_batches_screen.dart';

class TeachersListScreen extends StatefulWidget {
  const TeachersListScreen({super.key});

  @override
  State<TeachersListScreen> createState() => _TeachersListScreenState();
}

class _TeachersListScreenState extends State<TeachersListScreen> {
  bool _isLoading = true;
  List<dynamic> _teachers = [];
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchTeachers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchTeachers() async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiClient.dio.get('/teachers');
      if (res.data['success'] == true && mounted) {
        setState(() {
          _teachers = res.data['teachers'] as List? ?? [];
          _isLoading = false;
        });
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _launchCall(String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final number = cleanPhone.isEmpty ? '01742201187' : cleanPhone;
    final uri = Uri.parse('tel:$number');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      }
    } catch (_) {}
  }

  Future<void> _launchWhatsApp(String phone, String teacherName) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final number = cleanPhone.isEmpty ? '8801742201187' : (cleanPhone.startsWith('88') ? cleanPhone : '88$cleanPhone');
    final text = Uri.encodeComponent('হ্যালো, আমি আইনচর্চা অ্যাপ থেকে $teacherName এর ব্যাচে ভর্তি সংক্রান্ত তথ্য জানতে আগ্রহী।');
    final uri = Uri.parse('https://wa.me/$number?text=$text');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);

    final filteredTeachers = _teachers.where((t) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      final name = (t['name'] ?? '').toString().toLowerCase();
      final academy = (t['institution_name'] ?? t['institution'] ?? t['academy_name'] ?? '').toString().toLowerCase();
      final desig = (t['designation'] ?? '').toString().toLowerCase();
      return name.contains(q) || academy.contains(q) || desig.contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: Provider.of<ShellNavigationProvider>(context).hasSubPage
          ? null
          : const AppTopBar(title: 'শিক্ষকবৃন্দ', showBackButton: true),
      body: Column(
        children: [
          // Header Search Box & Counts
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            color: isDark ? AppColors.darkSurface : Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'সকল শিক্ষক ও একাডেমি',
                      style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${BnFormatter.toBnNumber(filteredTeachers.length)} জন শিক্ষক',
                        style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Search Input
                Container(
                  height: 38,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'শিক্ষকের নাম, একাডেমি বা পদবী দিয়ে খুঁজুন...',
                      hintStyle: AppTheme.bnStyle(fontSize: 11.5, color: Colors.grey),
                      prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Colors.grey),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 16, color: Colors.grey),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                    onChanged: (val) => setState(() => _searchQuery = val.trim()),
                  ),
                ),
              ],
            ),
          ),

          // Teachers List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
                : RefreshIndicator(
                    onRefresh: _fetchTeachers,
                    child: filteredTeachers.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.school_outlined, size: 48, color: Colors.grey),
                                  const SizedBox(height: 10),
                                  Text(
                                    _searchQuery.isNotEmpty ? 'কোন শিক্ষক পাওয়া যায়নি' : 'বর্তমানে কোনো শিক্ষকের প্রোফাইল সক্রিয় নেই',
                                    style: AppTheme.bnStyle(fontSize: 13, color: Colors.grey),
                                  ),
                                  const SizedBox(height: 12),
                                  ElevatedButton(
                                    onPressed: _fetchTeachers,
                                    child: const Text('রিফ্রেশ করুন'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 80),
                            itemCount: filteredTeachers.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (ctx, idx) {
                              final t = filteredTeachers[idx];
                              final teacherName = (t['name'] ?? 'শিক্ষক').toString();
                              final academyName = (t['institution_name'] ?? t['institution'] ?? t['academy_name'] ?? '').toString().trim();
                              final designation = (t['designation'] ?? '').toString().trim();
                              final phone = (t['phone'] ?? '01742201187').toString();
                              final avatarUrl = (t['avatar_url'] ?? '').toString();
                              final batches = (t['batches'] as List?) ?? [];
                              final batchesCount = (t['batches_count'] as int?) ?? batches.length;

                              final isFeatured = (t['is_featured'] == true) || (t['is_featured'] == 1);

                              return InkWell(
                                onTap: () {
                                  nav.pushSubPage(
                                    TeacherBatchesScreen(teacher: t),
                                    title: '$teacherName - এর ব্যাচসমূহ',
                                  );
                                },
                                borderRadius: BorderRadius.circular(16),
                                child: Container(
                                  height: 155,
                                  decoration: BoxDecoration(
                                    color: isDark ? AppColors.darkSurface : Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isFeatured ? const Color(0xFFF59E0B) : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
                                      width: isFeatured ? 1.4 : 0.8,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: isFeatured
                                            ? const Color(0xFFF59E0B).withValues(alpha: 0.1)
                                            : Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: Row(
                                      children: [
                                        // Left side: Large Portrait Photo
                                        SizedBox(
                                          width: 115,
                                          height: double.infinity,
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              AppNetworkImage(
                                                imageUrl: avatarUrl,
                                                fit: BoxFit.cover,
                                                fallbackInitials: teacherName.isNotEmpty ? teacherName[0] : 'শ',
                                                fallbackIcon: Icons.person,
                                              ),

                                              // Featured Gold Badge
                                              if (isFeatured)
                                                Positioned(
                                                  top: 6,
                                                  left: 6,
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFFD97706),
                                                      borderRadius: BorderRadius.circular(4),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        const Icon(Icons.star_rounded, size: 10, color: Colors.white),
                                                        const SizedBox(width: 2),
                                                        Text('প্রিমিয়াম', style: AppTheme.bnStyle(fontSize: 8.5, fontWeight: FontWeight.bold, color: Colors.white)),
                                                      ],
                                                    ),
                                                  ),
                                                ),

                                              // Batch count pill
                                              Positioned(
                                                bottom: 6,
                                                left: 6,
                                                right: 6,
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black.withValues(alpha: 0.65),
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: Center(
                                                    child: Text(
                                                      '${BnFormatter.toBn(batchesCount)} টি ব্যাচ',
                                                      style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.white),
                                                      maxLines: 1,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),

                                        // Right side: Details
                                        Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        Icon(Icons.account_balance_rounded, size: 11, color: AppColors.primary),
                                                        const SizedBox(width: 4),
                                                        Expanded(
                                                          child: Text(
                                                            academyName.isNotEmpty ? academyName : 'আইনচর্চা একাডেমি',
                                                            style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.primary),
                                                            maxLines: 1,
                                                            overflow: TextOverflow.ellipsis,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      teacherName,
                                                      style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                    Text(
                                                      designation.isNotEmpty ? designation : 'আইন প্রশিক্ষক',
                                                      style: AppTheme.bnStyle(fontSize: 11, color: isDark ? Colors.white60 : Colors.black54),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ],
                                                ),

                                                Row(
                                                  children: [
                                                    InkWell(
                                                      onTap: () => _launchCall(phone),
                                                      borderRadius: BorderRadius.circular(6),
                                                      child: Container(
                                                        padding: const EdgeInsets.all(6),
                                                        decoration: BoxDecoration(
                                                          color: AppColors.primary.withValues(alpha: 0.08),
                                                          borderRadius: BorderRadius.circular(6),
                                                        ),
                                                        child: Icon(Icons.phone_rounded, size: 14, color: AppColors.primary),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    InkWell(
                                                      onTap: () => _launchWhatsApp(phone, teacherName),
                                                      borderRadius: BorderRadius.circular(6),
                                                      child: Container(
                                                        padding: const EdgeInsets.all(6),
                                                        decoration: BoxDecoration(
                                                          color: const Color(0xFF059669).withValues(alpha: 0.1),
                                                          borderRadius: BorderRadius.circular(6),
                                                        ),
                                                        child: const Icon(Icons.chat_bubble_outline_rounded, size: 14, color: Color(0xFF059669)),
                                                      ),
                                                    ),
                                                    const Spacer(),
                                                    ElevatedButton.icon(
                                                      onPressed: () {
                                                        nav.pushSubPage(
                                                          TeacherBatchesScreen(teacher: t),
                                                          title: '$teacherName - এর ব্যাচসমূহ',
                                                        );
                                                      },
                                                      icon: const Icon(Icons.arrow_forward_rounded, size: 12),
                                                      label: Text('ব্যাচসমূহ', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor: isFeatured ? const Color(0xFFD97706) : AppColors.primary,
                                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                                        elevation: 0,
                                                      ),
                                                    ),
                                                  ],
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
          ),
        ],
      ),
    );
  }
}