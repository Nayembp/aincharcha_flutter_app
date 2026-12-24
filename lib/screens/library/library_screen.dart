import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/download_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/app_top_bar.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<dynamic> _onlineNotes = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fetchLibraryNotes();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _fetchLibraryNotes() async {
    setState(() => _isLoading = true);
    try {
      final response = await ApiClient.dio.get('/student/library');
      if (response.data['success'] == true) {
        setState(() {
          _onlineNotes = response.data['notes'] ?? [];
        });
      }
    } catch (_) {}
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final downloadProvider = Provider.of<DownloadProvider>(context);
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;

    return Scaffold(
      appBar: const AppTopBar(title: 'ডিজিটাল লাইব্রেরি ও হ্যান্ডনোটস', showBackButton: true),
      body: Column(
        children: [
          // Tab Header
          Container(
            color: isDark ? AppColors.darkSurface : Colors.white,
            child: TabBar(
              controller: _tabController,
              indicatorColor: AppColors.primary,
              labelColor: AppColors.primary,
              unselectedLabelColor: Colors.grey,
              indicatorWeight: 2.5,
              labelStyle: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
              tabs: const [
                Tab(text: 'শিক্ষকের ডিজিটাল হ্যান্ডনোটস'),
                Tab(text: 'অফলাইন ডাউনলোডকৃত'),
              ],
            ),
          ),
          const Divider(height: 1),

          // Tab Views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Tab 1: Real Live Online Notes
                _buildOnlineLibrary(isDark),
                // Tab 2: Offline Downloads
                _buildOfflineDownloads(downloadProvider, isDark),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOnlineLibrary(bool isDark) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_onlineNotes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.folder_open_rounded, size: 52, color: Colors.grey.withValues(alpha: 0.5)),
              const SizedBox(height: 12),
              const Text(
                'কোনো ডিজিটাল হ্যান্ডনোট পাওয়া যায়নি।',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'আপনার ব্যাচের শিক্ষক কোনো হ্যান্ডনোট বা পিডিএফ আপলোড করলে তা এখানে দেখতে পাবেন।',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _onlineNotes.length,
      itemBuilder: (ctx, idx) {
        final note = _onlineNotes[idx];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
          ),
          child: ListTile(
            dense: true,
            leading: const Icon(Icons.picture_as_pdf_rounded, color: AppColors.error, size: 28),
            title: Text(note['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            subtitle: Text(
              '${note['teacher_name'] ?? 'শিক্ষক'} • ${note['file_size'] ?? 'PDF'}',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
            trailing: IconButton(
              icon: Icon(Icons.download_for_offline_rounded, color: AppColors.primary, size: 22),
              onPressed: () {
                final fileUrl = note['file_url'] ?? '';
                if (fileUrl.isNotEmpty) {
                  Provider.of<DownloadProvider>(context, listen: false).downloadFile(
                    id: note['id'] ?? idx,
                    title: note['title'] ?? 'হ্যান্ডনোট',
                    url: fileUrl,
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${note['title']} ডাউনলোড তালিকায় যুক্ত হয়েছে।'),
                      backgroundColor: AppColors.success,
                    ),
                  );
                }
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildOfflineDownloads(DownloadProvider provider, bool isDark) {
    final items = provider.downloads;

    if (items.isEmpty) {
      return const Center(
        child: Text('অফলাইনে সংরক্ষিত কোনো হ্যান্ডনোট নেই।', style: TextStyle(color: Colors.grey, fontSize: 12.5)),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      itemBuilder: (ctx, idx) {
        final item = items[idx];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
          ),
          child: ListTile(
            dense: true,
            onTap: () => provider.openFile(item),
            leading: const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 24),
            title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            subtitle: Text('${item.fileType.toUpperCase()} সংরক্ষিত (ট্যাপ করে পড়ুন)', style: const TextStyle(fontSize: 11, color: Colors.grey)),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
              onPressed: () => provider.deleteItem(item),
            ),
          ),
        );
      },
    );
  }
}