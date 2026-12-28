import 'package:flutter/material.dart';
import '../api/api_client.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'app_dialog.dart';

class ReportSheet {
  static Future<void> show(
    BuildContext context, {
    required String moduleType,
    int? itemId,
    String? itemTitle,
  }) async {
    final ctrl = TextEditingController();
    bool isSending = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                16,
                18,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.flag_rounded, color: AppColors.error, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'ভুল বা সমস্যার রিপোর্ট করুন',
                          style: AppTheme.bnStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  if (itemTitle != null && itemTitle.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      itemTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bnStyle(fontSize: 12.5, color: Colors.grey.shade600),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: ctrl,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: 'কোথায় ভুল আছে (যেমন: ধারা, বানান, উত্তর বা অ্যাপের সমস্যা) তা বিস্তারিত লিখুন...',
                      hintStyle: AppTheme.bnStyle(fontSize: 13, color: Colors.grey),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: isSending
                        ? null
                        : () async {
                            final msg = ctrl.text.trim();
                            if (msg.isEmpty) return;
                            setModalState(() => isSending = true);
                            try {
                              final res = await ApiClient.dio.post('/reports', data: {
                                'module_type': moduleType,
                                'item_id': itemId,
                                'item_title': itemTitle,
                                'message': msg,
                              });
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (context.mounted) {
                                AppDialog.showTopNotification(
                                  context: context,
                                  title: 'রিপোর্ট গৃহীত',
                                  message: res.data['message'] ?? 'আপনার রিপোর্টটি অ্যাডমিনের কাছে পাঠানো হয়েছে।',
                                  isSuccess: true,
                                );
                              }
                            } catch (_) {
                              setModalState(() => isSending = false);
                              if (context.mounted) {
                                AppDialog.showTopNotification(
                                  context: context,
                                  title: 'ত্রুটি',
                                  message: 'রিপোর্ট পাঠানো যায়নি। ইন্টারনেট সংযোগ পরীক্ষা করুন।',
                                  isSuccess: false,
                                );
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.error,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: isSending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                    label: Text(
                      isSending ? 'পাঠানো হচ্ছে...' : 'রিপোর্ট পাঠান',
                      style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
