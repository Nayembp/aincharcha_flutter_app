import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

class UrlHelper {
  /// Robust launcher for Zoom, Google Meet & Live Class web links
  static Future<void> openLiveClassLink(BuildContext context, String? rawUrl) async {
    if (rawUrl == null || rawUrl.trim().isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('লাইভ ক্লাসের কোনো লিংক পাওয়া যায়নি।')),
        );
      }
      return;
    }

    String cleanUrl = rawUrl.trim();
    if (!cleanUrl.startsWith('http://') &&
        !cleanUrl.startsWith('https://') &&
        !cleanUrl.startsWith('zoomus://')) {
      cleanUrl = 'https://$cleanUrl';
    }

    final uri = Uri.parse(cleanUrl);

    try {
      // 1. Try launching in external application (e.g. Zoom app, Google Meet app, Chrome)
      bool launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        // 2. Fallback to platform default
        launched = await launchUrl(
          uri,
          mode: LaunchMode.platformDefault,
        );
      }

      if (!launched && context.mounted) {
        _showFallbackDialog(context, cleanUrl);
      }
    } catch (_) {
      try {
        // 3. Fallback try browser
        final ok = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
        if (!ok && context.mounted) {
          _showFallbackDialog(context, cleanUrl);
        }
      } catch (err) {
        if (context.mounted) {
          _showFallbackDialog(context, cleanUrl);
        }
      }
    }
  }

  /// Launch standard website or policy URL
  static Future<void> openUrl(BuildContext context, String rawUrl) async {
    if (rawUrl.trim().isEmpty) return;
    String cleanUrl = rawUrl.trim();
    if (!cleanUrl.startsWith('http://') && !cleanUrl.startsWith('https://')) {
      cleanUrl = 'https://$cleanUrl';
    }

    final uri = Uri.parse(cleanUrl);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      try {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      } catch (e) {
        if (context.mounted) {
          _showFallbackDialog(context, cleanUrl);
        }
      }
    }
  }

  static void _showFallbackDialog(BuildContext context, String url) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.video_call_rounded, color: AppColors.primary, size: 24),
            const SizedBox(width: 8),
            Text('লাইভ ক্লাস লিংক', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'সরাসরি অ্যাপ খুলতে না পারলে নিচের লিংকটি কপি করে আপনার ব্রাউজার বা Zoom/Meet অ্যাপে পেস্ট করুন:',
              style: AppTheme.bnStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: SelectableText(
                url,
                style: const TextStyle(fontSize: 11, color: Colors.blue),
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: url));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('লিংক ক্লিপবোর্ডে কপি করা হয়েছে!')),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('কপি করুন'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ঠিক আছে'),
          ),
        ],
      ),
    );
  }
}
