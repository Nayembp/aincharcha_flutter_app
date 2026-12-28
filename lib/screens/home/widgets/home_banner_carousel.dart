import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/shell_navigation_provider.dart';
import '../../../widgets/app_network_image.dart';
import '../../batches/batch_workspace_screen.dart';

/// Isolated promotional banner carousel so auto-slide ticks only rebuild
/// this widget instead of the entire HomeScreen.
class HomeBannerCarousel extends StatefulWidget {
  final List<dynamic> banners;
  final bool isDark;
  final VoidCallback onFallbackTap;

  const HomeBannerCarousel({
    super.key,
    required this.banners,
    required this.isDark,
    required this.onFallbackTap,
  });

  @override
  State<HomeBannerCarousel> createState() => _HomeBannerCarouselState();
}

class _HomeBannerCarouselState extends State<HomeBannerCarousel> {
  final PageController _controller = PageController();
  Timer? _timer;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _startAutoSlide();
  }

  @override
  void didUpdateWidget(covariant HomeBannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.banners.length != widget.banners.length) {
      if (_currentIndex >= widget.banners.length) {
        _currentIndex = 0;
      }
      _startAutoSlide();
    }
  }

  void _startAutoSlide() {
    _timer?.cancel();
    if (widget.banners.length <= 1) return;
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_controller.hasClients || widget.banners.isEmpty) return;
      final next = (_currentIndex + 1) % widget.banners.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.banners.isEmpty) return const SizedBox.shrink();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 160,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.banners.length,
            onPageChanged: (idx) => setState(() => _currentIndex = idx),
            itemBuilder: (ctx, i) {
              final b = widget.banners[i];
              final title = (b['title'] ?? 'বিশেষ অফার').toString();
              final imageUrl = (b['image_url'] ?? '').toString();
              final linkUrl = (b['link_url'] ?? '').toString();
              final batchId = b['batch_id'] as int? ?? 0;
              final batchTitle = (b['batch_title'] ?? 'ওয়ার্কস্পেস').toString();

              return InkWell(
                onTap: () {
                  if (batchId > 0) {
                    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
                    nav.pushSubPage(
                      BatchWorkspaceScreen(batchId: batchId, batchTitle: batchTitle),
                      title: batchTitle,
                    );
                  } else if (linkUrl.isNotEmpty) {
                    launchUrl(Uri.parse(linkUrl), mode: LaunchMode.externalApplication);
                  } else {
                    widget.onFallbackTap();
                  }
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: AppNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: 160,
                      errorWidget: _buildFallbackBannerCard(title, b),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.banners.length, (i) {
            return Container(
              width: _currentIndex == i ? 14 : 5,
              height: 4,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: _currentIndex == i ? AppColors.primary : Colors.grey.shade400,
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildFallbackBannerCard(String title, dynamic b) {
    final sub = b['subtitle'] ?? b['body_text'] ?? '';
    final teacherName = b['teacher_name'];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1E3A8A), Color(0xFF2563EB)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (teacherName != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.amber,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      teacherName.toString(),
                      style: AppTheme.bnStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                  ),
                  const SizedBox(height: 4),
                ],
                Text(
                  title,
                  style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (sub.toString().isNotEmpty)
                  Text(
                    sub.toString(),
                    style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.white70),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const Icon(Icons.arrow_circle_right_rounded, color: Colors.white, size: 28),
        ],
      ),
    );
  }
}
