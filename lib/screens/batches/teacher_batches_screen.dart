import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../widgets/app_network_image.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_dialog.dart';
import '../../providers/auth_provider.dart';
import '../../providers/batch_provider.dart';
import '../../providers/shell_navigation_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/app_top_bar.dart';
import 'batch_workspace_screen.dart';
import '../wallet/wallet_screen.dart';

class TeacherBatchesScreen extends StatefulWidget {
  final Map<String, dynamic> teacher;

  const TeacherBatchesScreen({
    super.key,
    required this.teacher,
  });

  @override
  State<TeacherBatchesScreen> createState() => _TeacherBatchesScreenState();
}

class _TeacherBatchesScreenState extends State<TeacherBatchesScreen> {
  bool _isLoading = false;
  late Map<String, dynamic> _teacher;
  List<dynamic> _batches = [];

  @override
  void initState() {
    super.initState();
    _teacher = Map<String, dynamic>.from(widget.teacher);
    final rawBatches = _teacher['batches'];
    if (rawBatches is List && rawBatches.isNotEmpty) {
      _batches = rawBatches;
    }
    // Always fetch live batches & payment settings in background
    _fetchBatches();
  }

  Future<void> _fetchBatches() async {
    final tId = _teacher['id'];
    if (tId == null) return;
    setState(() => _isLoading = true);
    try {
      final res = await ApiClient.dio.get('/teachers/$tId/batches');
      if (res.data['success'] == true && mounted) {
        setState(() {
          if (res.data['teacher'] is Map) {
            _teacher = Map<String, dynamic>.from(res.data['teacher']);
          }
          _batches = res.data['batches'] as List? ?? [];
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

  void _showWalletEnrollModal(dynamic batch) {
    final batchId = batch['id'] as int;
    final batchTitle = batch['title'] ?? 'ব্যাচ';
    final fee = BnFormatter.parseDouble(batch['monthly_fee']);
    final feeBreakdown = (batch['fee_breakdown'] is Map) ? batch['fee_breakdown'] as Map<String, dynamic> : null;
    final baseFee = feeBreakdown != null ? BnFormatter.parseDouble(feeBreakdown['base_fee'] ?? fee) : fee;
    final platformCharge = feeBreakdown != null ? BnFormatter.parseDouble(feeBreakdown['platform_fee'] ?? 0) : 0;
    final totalPayable = feeBreakdown != null && feeBreakdown['total_student_payable'] != null
        ? BnFormatter.parseDouble(feeBreakdown['total_student_payable'])
        : BnFormatter.parseDouble(batch['total_payable'] ?? fee);
    final hasCommission = platformCharge > 0;
    final commissionType = (feeBreakdown?['type'] ?? 'percent').toString();
    final commissionRate = feeBreakdown?['rate'] != null ? feeBreakdown!['rate'].toString() : '5';
    final chargeLabel = commissionType == 'fixed' ? 'নির্ধারিত' : '$commissionRate%';

    final teacherName = _teacher['name'] ?? 'শিক্ষক';
    final phone = (_teacher['phone'] ?? '01742201187').toString();

    final profile = (_teacher['teacher_profile'] is Map) ? _teacher['teacher_profile'] : null;
    final preferredMode = (_teacher['preferred_payment_mode'] ?? profile?['preferred_payment_mode'] ?? 'app_wallet').toString();
    final isDirectTeacherPay = preferredMode == 'manual_account';
    final bkash = (_teacher['bkash'] ?? profile?['bkash_number'] ?? '').toString();
    final nagad = (_teacher['nagad'] ?? profile?['nagad_number'] ?? '').toString();
    final rocket = (_teacher['rocket'] ?? '').toString();
    final bank = (_teacher['bank'] ?? '').toString();

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final userBalance = auth.user?.walletBalance ?? 0.0;
    final requiredWalletAmount = isDirectTeacherPay ? baseFee : totalPayable;
    final hasEnoughBalance = userBalance >= requiredWalletAmount;

    final senderPhoneCtrl = TextEditingController(text: auth.user?.phone ?? '');
    final trxIdCtrl = TextEditingController();
    String selectedMethod = bkash.isNotEmpty ? 'bkash' : (nagad.isNotEmpty ? 'nagad' : 'bkash');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        final isDark = Provider.of<ThemeProvider>(modalCtx, listen: false).isDarkMode;
        bool isSubmitting = false;

        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 550, maxHeight: MediaQuery.of(modalCtx).size.height * 0.90),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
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
                              child: Text(
                                isDirectTeacherPay ? 'শিক্ষকের ফি পরিশোধ ও ভর্তি' : 'ব্যাচে ভর্তি নিশ্চিতকরণ',
                                style: AppTheme.bnStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close_rounded, size: 20),
                              onPressed: () => Navigator.pop(modalCtx),
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        Text(batchTitle, style: AppTheme.bnStyle(fontSize: 14.5, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text(
                          'শিক্ষক: $teacherName',
                          style: AppTheme.bnStyle(fontSize: 12.5, color: isDark ? Colors.white70 : Colors.black87),
                        ),
                        const SizedBox(height: 12),

                        // Fee info
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('মাসিক কোর্স ফি', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                                      Text('৳ ${BnFormatter.toBn(baseFee)}', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.primary)),
                                    ],
                                  ),
                                  if (!isDirectTeacherPay)
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text('আপনার ওয়ালেট ব্যালেন্স', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                                        Text(
                                          '৳ ${BnFormatter.toBn(userBalance)}',
                                          style: AppTheme.bnStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            color: hasEnoughBalance ? const Color(0xFF059669) : AppColors.error,
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                              if (!isDirectTeacherPay && hasCommission) ...[
                                const SizedBox(height: 8),
                                const Divider(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('প্ল্যাটফর্ম প্রসেসিং চার্জ ($chargeLabel):', style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.orange.shade800)),
                                    Text('+ ৳ ${BnFormatter.toBn(platformCharge)}', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.orange.shade800)),
                                  ],
                                ),
                                const Divider(height: 8),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('সর্বমোট প্রদেয় (ওয়ালেট):', style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                                    Text('৳ ${BnFormatter.toBn(totalPayable)}', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold, color: const Color(0xFF059669))),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        if (isDirectTeacherPay) ...[
                          // Direct Teacher Pay Card
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.amber.withValues(alpha: 0.35), width: 0.8),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.info_outline_rounded, color: Colors.amber, size: 18),
                                    const SizedBox(width: 6),
                                    Text(
                                      'ব্যক্তিগত অ্যাকাউন্ট (ম্যানুয়াল TrxID এপ্রুভাল)',
                                      style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.amber.shade900),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'এই শিক্ষক নিজস্ব বিকাশ/নগদে ফি গ্রহণ করেন। নিচের নম্বরে ৳${BnFormatter.toBn(fee)} পাঠিয়ে Transaction ID (TrxID) নিচে সাবমিট করুন। শিক্ষক যাচাই করে দ্রুত অনুমোদন করবেন।',
                                  style: AppTheme.bnStyle(fontSize: 11.5, height: 1.35),
                                ),
                                const SizedBox(height: 10),
                                if (bkash.isNotEmpty)
                                  _buildCopyableNumber('বিকাশ (পার্সোনাল)', bkash, isDark),
                                if (nagad.isNotEmpty)
                                  _buildCopyableNumber('নগদ (পার্সোনাল)', nagad, isDark),
                                if (rocket.isNotEmpty)
                                  _buildCopyableNumber('রকেট', rocket, isDark),
                                if (bank.isNotEmpty)
                                  _buildCopyableNumber('ব্যাংক', bank, isDark),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Method Choice Chips
                          Text('পেমেন্ট মাধ্যম বেছে নিন:', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            children: [
                              if (bkash.isNotEmpty || (nagad.isEmpty && rocket.isEmpty))
                                ChoiceChip(
                                  label: const Text('বিকাশ'),
                                  selected: selectedMethod == 'bkash',
                                  onSelected: (val) => setModalState(() => selectedMethod = 'bkash'),
                                ),
                              if (nagad.isNotEmpty)
                                ChoiceChip(
                                  label: const Text('নগদ'),
                                  selected: selectedMethod == 'nagad',
                                  onSelected: (val) => setModalState(() => selectedMethod = 'nagad'),
                                ),
                              if (rocket.isNotEmpty)
                                ChoiceChip(
                                  label: const Text('রকেট'),
                                  selected: selectedMethod == 'rocket',
                                  onSelected: (val) => setModalState(() => selectedMethod = 'rocket'),
                                ),
                              if (bank.isNotEmpty)
                                ChoiceChip(
                                  label: const Text('ব্যাংক'),
                                  selected: selectedMethod == 'bank',
                                  onSelected: (val) => setModalState(() => selectedMethod = 'bank'),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          TextField(
                            controller: senderPhoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: InputDecoration(
                              labelText: 'প্রেরক মোবাইল নম্বর',
                              hintText: 'যে নম্বর থেকে টাকা পাঠিয়েছেন',
                              isDense: true,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                          const SizedBox(height: 10),

                          TextField(
                            controller: trxIdCtrl,
                            decoration: InputDecoration(
                              labelText: 'ট্রানজেকশন আইডি (TrxID)',
                              hintText: 'যেমন: 9J7K3L2M',
                              isDense: true,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                          const SizedBox(height: 14),

                          ElevatedButton(
                            onPressed: isSubmitting
                                ? null
                                : () async {
                                    final trx = trxIdCtrl.text.trim();
                                    final sender = senderPhoneCtrl.text.trim();
                                    if (trx.isEmpty) {
                                      ScaffoldMessenger.of(modalCtx).showSnackBar(
                                        const SnackBar(content: Text('অনুগ্রহ করে ট্রানজেকশন আইডি (TrxID) লিখুন')),
                                      );
                                      return;
                                    }
                                    setModalState(() => isSubmitting = true);
                                    try {
                                      final res = await ApiClient.dio.post(
                                        ApiEndpoints.enrollBatch(batchId),
                                        data: {
                                          'payment_method': selectedMethod,
                                          'transaction_id': trx,
                                          'sender_number': sender,
                                          'amount': fee,
                                        },
                                      );

                                      if (res.data['success'] == true && modalCtx.mounted) {
                                        Navigator.pop(modalCtx);
                                        if (mounted) {
                                          Provider.of<BatchProvider>(context, listen: false).fetchMyBatches();
                                          AppDialog.showSuccess(
                                            context: context,
                                            title: 'আবেদন জমা হয়েছে!',
                                            message: res.data['message'] ?? 'পেমেন্ট ট্রানজেকশন জমা হয়েছে। শিক্ষক যাচাই করে দ্রুত অনুমোদন করবেন।',
                                          );
                                          _fetchBatches();
                                        }
                                      } else {
                                        setModalState(() => isSubmitting = false);
                                        if (mounted) {
                                          AppDialog.showError(
                                            context: context,
                                            title: 'আবেদন ব্যর্থ হয়েছে',
                                            message: res.data['message'] ?? 'অনুরোধ সম্পন্ন করা যায়নি।',
                                          );
                                        }
                                      }
                                    } catch (e) {
                                      setModalState(() => isSubmitting = false);
                                      if (mounted) {
                                        AppDialog.showError(
                                          context: context,
                                          title: 'ত্রুটি',
                                          message: 'সার্ভারে সংযোগ করা সম্ভব হয়নি। অনুগ্রহ করে আবার চেষ্টা করুন।',
                                        );
                                      }
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFD97706),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            child: Text(
                              isSubmitting ? 'জমা হচ্ছে...' : 'ভর্তির আবেদন ও TrxID সাবমিট করুন',
                              style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ),
                        ] else ...[
                          // App Wallet Branch
                          if (hasEnoughBalance) ...[
                            Text(
                              'আপনার ওয়ালেট থেকে কোর্স ফি ৳${BnFormatter.toBn(baseFee)}${hasCommission ? " এবং প্ল্যাটফর্ম প্রসেসিং চার্জ ৳${BnFormatter.toBn(platformCharge)} মিলিয়ে মোট ৳${BnFormatter.toBn(totalPayable)}" : ""} কেটে স্বয়ংক্রিয়ভাবে এই ব্যাচে ভর্তি সম্পন্ন করা হবে।',
                              style: AppTheme.bnStyle(fontSize: 11.5, color: const Color(0xFF059669)),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton(
                              onPressed: isSubmitting
                                  ? null
                                  : () async {
                                      setModalState(() => isSubmitting = true);
                                      try {
                                        final res = await ApiClient.dio.post(
                                          ApiEndpoints.enrollBatch(batchId),
                                          data: {
                                            'payment_method': 'wallet',
                                            'pay_via_wallet': true,
                                            'amount': totalPayable,
                                            'transaction_id': 'WALLET-${DateTime.now().millisecondsSinceEpoch}',
                                          },
                                        );

                                        if (res.data['success'] == true && modalCtx.mounted) {
                                          Navigator.pop(modalCtx);
                                          if (mounted) {
                                            Provider.of<AuthProvider>(context, listen: false).checkAuth();
                                            Provider.of<BatchProvider>(context, listen: false).fetchMyBatches();
                                            AppDialog.showSuccess(
                                              context: context,
                                              title: 'ভর্তি সফল!',
                                              message: res.data['message'] ?? 'ওয়ালেট থেকে কোর্স ফি পরিশোধ করে ব্যাচে সফলভাবে ভর্তি সম্পন্ন হয়েছে।',
                                            );
                                            final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
                                            nav.pushSubPage(
                                              BatchWorkspaceScreen(batchId: batchId, batchTitle: batchTitle),
                                              title: batchTitle,
                                            );
                                          }
                                        } else {
                                          setModalState(() => isSubmitting = false);
                                          if (mounted) {
                                            AppDialog.showError(
                                              context: context,
                                              title: 'ভর্তি ব্যর্থ হয়েছে',
                                              message: res.data['message'] ?? 'অনুরোধ সম্পন্ন করা যায়নি।',
                                            );
                                          }
                                        }
                                      } catch (e) {
                                        setModalState(() => isSubmitting = false);
                                        if (mounted) {
                                          AppDialog.showError(
                                            context: context,
                                            title: 'ত্রুটি',
                                            message: 'সার্ভারে সংযোগ করা সম্ভব হয়নি। অনুগ্রহ করে আবার চেষ্টা করুন।',
                                          );
                                        }
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF059669),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              child: Text(
                                isSubmitting ? 'প্রসেসিং হচ্ছে...' : 'ওয়ালেট থেকে ভর্তি হোন',
                                style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                            ),
                          ] else ...[
                            Text(
                              'আপনার ওয়ালেটে পর্যাপ্ত ব্যালেন্স নেই। অনুগ্রহ করে ওয়ালেট রিচার্জ করুন অথবা শিক্ষকের সাথে যোগাযোগ করুন।',
                              style: AppTheme.bnStyle(fontSize: 11.5, color: AppColors.error),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(modalCtx);
                                final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
                                nav.pushSubPage(const WalletScreen(), title: 'ওয়ালেট ও রিচার্জ');
                              },
                              icon: const Icon(Icons.account_balance_wallet_rounded, size: 16, color: Colors.white),
                              label: Text('ওয়ালেট রিচার্জ করুন', style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.white)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                padding: const EdgeInsets.symmetric(vertical: 11),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ],

                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pop(modalCtx);
                                  _launchCall(phone);
                                },
                                icon: Icon(Icons.phone_rounded, size: 15, color: AppColors.primary),
                                label: Text('কল করুন', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 9),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pop(modalCtx);
                                  _launchWhatsApp(phone, teacherName);
                                },
                                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 15, color: Color(0xFF059669)),
                                label: Text('WhatsApp', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 9),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCopyableNumber(String label, String number, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('$label: $number', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: number));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$label নম্বর কপি হয়েছে: $number'), duration: const Duration(seconds: 1)),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text('কপি', style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.brown.shade800)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
    final batchProv = Provider.of<BatchProvider>(context);

    final teacherName = (_teacher['name'] ?? 'শিক্ষক').toString();
    final academyName = (_teacher['institution_name'] ?? _teacher['institution'] ?? _teacher['academy_name'] ?? '').toString().trim();
    final designation = (_teacher['designation'] ?? '').toString().trim();
    final phone = (_teacher['phone'] ?? '01742201187').toString();
    final avatarUrl = (_teacher['avatar_url'] ?? '').toString();
    final bio = (_teacher['bio'] ?? '').toString().trim();

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: Provider.of<ShellNavigationProvider>(context).hasSubPage
          ? null
          : AppTopBar(title: '$teacherName - এর ব্যাচসমূহ', showBackButton: true),
      body: RefreshIndicator(
        onRefresh: _fetchBatches,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Teacher Header Profile Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Academy Badge (if non-empty)
                    if (academyName.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.account_balance_rounded, size: 13, color: AppColors.primary),
                            const SizedBox(width: 4),
                            Text(
                              academyName,
                              style: AppTheme.bnStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                          backgroundImage: AppNetworkImage.provider(avatarUrl),
                          child: avatarUrl.isEmpty
                              ? Text(
                                  teacherName.isNotEmpty ? teacherName[0] : 'T',
                                  style: AppTheme.bnStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.primary),
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(teacherName, style: AppTheme.bnStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                              if (designation.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  designation,
                                  style: AppTheme.bnStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.black87),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),

                    if (bio.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        bio,
                        style: AppTheme.bnStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.black54),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],

                    const SizedBox(height: 12),
                    const Divider(height: 1),
                    const SizedBox(height: 10),

                    // Contact Actions Row
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _launchCall(phone),
                            icon: const Icon(Icons.phone_rounded, size: 14),
                            label: Text('কল করুন', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              side: BorderSide(color: AppColors.primary.withValues(alpha: 0.5)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _launchWhatsApp(phone, teacherName),
                            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 14),
                            label: Text('হোয়াটসঅ্যাপ', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF059669),
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              side: const BorderSide(color: Color(0xFF059669)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 2. Batches Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'শিক্ষকের সক্রিয় ব্যাচসমূহ',
                    style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF059669).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${BnFormatter.toBn(_batches.length)} টি ব্যাচ',
                      style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // 3. Batches List
              if (_isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                )
              else if (_batches.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
                  ),
                  child: Center(
                    child: Column(
                      children: [
                        const Icon(Icons.school_outlined, size: 40, color: Colors.grey),
                        const SizedBox(height: 8),
                        Text(
                          'বর্তমানে এই শিক্ষকের কোনো সক্রিয় ব্যাচ নেই।',
                          style: AppTheme.bnStyle(fontSize: 13, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _batches.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (ctx, i) {
                    final b = _batches[i];
                    final bId = b['id'] as int? ?? 0;
                    final fee = BnFormatter.parseDouble(b['monthly_fee']);
                    final isEnrolled = batchProv.isEnrolled(bId) || b['is_enrolled'] == true;
                    final desc = (b['description'] ?? '').toString().trim();
                    final studentCount = b['students_count'] as int? ?? 0;

                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkSurface : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isEnrolled ? const Color(0xFF059669).withValues(alpha: 0.5) : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
                          width: isEnrolled ? 1.2 : 0.8,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  b['title'] ?? 'ব্যাচ',
                                  style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '৳ ${BnFormatter.toBn(fee)}/মাস',
                                  style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.primary),
                                ),
                              ),
                            ],
                          ),

                          if (desc.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              desc,
                              style: AppTheme.bnStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.black54),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],

                          const SizedBox(height: 10),
                          Row(
                            children: [
                              if (studentCount > 0) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    '${BnFormatter.toBn(studentCount)} জন শিক্ষার্থী',
                                    style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey),
                                  ),
                                ),
                              ],
                              const Spacer(),
                              if (isEnrolled) ...[
                                Container(
                                  margin: const EdgeInsets.only(right: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF059669).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text('ভর্তি আছেন', style: AppTheme.bnStyle(fontSize: 10, color: const Color(0xFF059669), fontWeight: FontWeight.bold)),
                                ),
                                ElevatedButton.icon(
                                  onPressed: () {
                                    nav.pushSubPage(
                                      BatchWorkspaceScreen(batchId: bId, batchTitle: b['title'] ?? 'ওয়ার্কস্পেস'),
                                      title: b['title'] ?? 'ওয়ার্কস্পেস',
                                    );
                                  },
                                  icon: const Icon(Icons.arrow_forward_rounded, size: 14),
                                  label: Text('প্রবেশ করুন', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF059669),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    elevation: 0,
                                  ),
                                ),
                              ] else ...[
                                ElevatedButton.icon(
                                  onPressed: () => _showWalletEnrollModal(b),
                                  icon: const Icon(Icons.login_rounded, size: 14),
                                  label: Text('ভর্তি হন', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.white)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primary,
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    elevation: 0,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}