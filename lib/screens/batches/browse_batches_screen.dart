import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_dialog.dart';
import '../../providers/auth_provider.dart';
import '../../providers/batch_provider.dart';
import '../../providers/shell_navigation_provider.dart';
import '../../providers/theme_provider.dart';
import '../wallet/wallet_screen.dart';
import 'batch_workspace_screen.dart';

class BrowseBatchesScreen extends StatefulWidget {
  const BrowseBatchesScreen({super.key});

  @override
  State<BrowseBatchesScreen> createState() => _BrowseBatchesScreenState();
}

class _BrowseBatchesScreenState extends State<BrowseBatchesScreen> {
  bool _isLoading = true;
  List<dynamic> _batches = [];
  List<dynamic> _teachers = [];
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchBatchesAndTeachers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchBatchesAndTeachers() async {
    setState(() => _isLoading = true);
    try {
      // 1. Fetch browse batches
      final batchRes = await ApiClient.dio.get('/batches/browse');
      List<dynamic> loadedBatches = [];
      if (batchRes.data['success'] == true) {
        final bData = batchRes.data['batches'];
        loadedBatches = (bData is Map && bData['data'] is List)
            ? bData['data']
            : (bData is List ? bData : []);
      }

      // 2. Fetch teachers list
      final teacherRes = await ApiClient.dio.get('/teachers');
      List<dynamic> loadedTeachers = [];
      if (teacherRes.data['success'] == true) {
        loadedTeachers = teacherRes.data['teachers'] as List? ?? [];
      }

      if (mounted) {
        setState(() {
          _batches = loadedBatches;
          _teachers = loadedTeachers;
          _isLoading = false;
        });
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

    final teacher = (batch['teacher'] is Map) ? batch['teacher'] : null;
    final teacherName = teacher?['name'] ?? 'শিক্ষক';
    final phone = (teacher?['phone'] ?? '01742201187').toString();
    final profile = (teacher?['teacher_profile'] is Map) ? teacher['teacher_profile'] : null;
    final preferredMode = (teacher?['preferred_payment_mode'] ?? profile?['preferred_payment_mode'] ?? 'app_wallet').toString();
    final isDirectTeacherPay = preferredMode == 'manual_account';
    final bkash = (teacher?['bkash'] ?? profile?['bkash_number'] ?? '').toString();
    final nagad = (teacher?['nagad'] ?? profile?['nagad_number'] ?? '').toString();
    final rocket = (teacher?['rocket'] ?? '').toString();
    final bank = (teacher?['bank'] ?? '').toString();

    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
    final user = Provider.of<AuthProvider>(context, listen: false).user;
    final walletBalance = user?.walletBalance ?? 0.0;
    final canAfford = walletBalance >= totalPayable;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        final isDark = Provider.of<ThemeProvider>(modalCtx, listen: false).isDarkMode;

        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 550, maxHeight: MediaQuery.of(modalCtx).size.height * 0.85),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.school_rounded, color: AppColors.primary, size: 22),
                          const SizedBox(width: 8),
                          Text('ব্যাচ ভর্তি ও ফি পরিশোধ', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      IconButton(icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => Navigator.pop(modalCtx)),
                    ],
                  ),
                  const Divider(height: 14),

                  // Batch Info Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(batchTitle, style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text('শিক্ষক: $teacherName', style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('মাসিক কোর্স ফি:', style: AppTheme.bnStyle(fontSize: 12.5)),
                            Text('৳ ${BnFormatter.toBn(baseFee)}', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primary)),
                          ],
                        ),
                        if (hasCommission) ...[
                          const SizedBox(height: 4),
                          Builder(builder: (_) {
                            final cType = (feeBreakdown?['type'] ?? 'percent').toString();
                            final cRate = feeBreakdown?['rate'] != null ? feeBreakdown!['rate'].toString() : '5';
                            final label = cType == 'fixed' ? 'নির্ধারিত' : '$cRate%';
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('প্ল্যাটফর্ম প্রসেসিং চার্জ ($label):', style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.orange.shade800)),
                                Text('+ ৳ ${BnFormatter.toBn(platformCharge)}', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.orange.shade800)),
                              ],
                            );
                          }),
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
                  const SizedBox(height: 12),

                  if (isDirectTeacherPay) ...[
                    // Teacher Direct Payment Notice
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
                                'শিক্ষকের নিজস্ব ফি গ্রহণ মাধ্যম',
                                style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.amber.shade900),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'এই শিক্ষক সরাসরি তাঁর নিজস্ব বিকাশ/নগদ মাধ্যমে ফি গ্রহণ করেন। নিচের নম্বরে ৳${BnFormatter.toBn(fee)} পাঠিয়ে শিক্ষককে কল বা WhatsApp-এ জানান। শিক্ষক যাচাই করে ম্যানুয়ালি অনুমোদন করবেন।',
                            style: AppTheme.bnStyle(fontSize: 11.5, height: 1.35),
                          ),
                          const SizedBox(height: 8),
                          if (bkash.isNotEmpty)
                            Text('বিকাশ: $bkash', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          if (nagad.isNotEmpty)
                            Text('নগদ: $nagad', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          if (rocket.isNotEmpty)
                            Text('রকেট: $rocket', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                          if (bank.isNotEmpty)
                            Text('ব্যাংক: $bank', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ] else ...[
                    // Wallet Balance Status
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: canAfford ? const Color(0xFF059669).withValues(alpha: 0.1) : const Color(0xFFDC2626).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: canAfford ? const Color(0xFF059669).withValues(alpha: 0.3) : const Color(0xFFDC2626).withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('আপনার ওয়ালেট ব্যালেন্স', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                              Text('৳ ${BnFormatter.toBn(walletBalance)}', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold, color: canAfford ? const Color(0xFF059669) : const Color(0xFFDC2626))),
                            ],
                          ),
                          if (!canAfford)
                            Text('(ব্যালেন্স অপর্যাপ্ত)', style: AppTheme.bnStyle(fontSize: 11, color: const Color(0xFFDC2626), fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Wallet Action Buttons
                    if (canAfford) ...[
                      ElevatedButton.icon(
                        onPressed: () async {
                          Navigator.pop(modalCtx);
                          try {
                            final res = await ApiClient.dio.post('/batches/$batchId/enroll', data: {
                              'payment_method': 'wallet',
                              'transaction_id': 'WALLET-${DateTime.now().millisecondsSinceEpoch}',
                              'amount': totalPayable,
                            });
                            if (!mounted) return;
                            if (res.data['success'] == true) {
                              final authProvider = Provider.of<AuthProvider>(context, listen: false);
                              final batchProvider = Provider.of<BatchProvider>(context, listen: false);
                              await authProvider.fetchProfile();
                              if (!mounted) return;
                              await batchProvider.fetchMyBatches();
                              if (!mounted) return;
                              AppDialog.showSuccess(
                                context: context,
                                title: 'ভর্তি সফল হয়েছে!',
                                message: res.data['message'] ?? 'ব্যাচে আপনার ভর্তি নিশ্চিত হয়েছে।',
                              );
                              _fetchBatchesAndTeachers();
                            }
                          } catch (e) {
                            if (mounted) {
                              AppDialog.showError(context: context, title: 'ভর্তি সম্পন্ন হয়নি', message: 'অনুরোধটি ব্যর্থ হয়েছে। আবার চেষ্টা করুন।');
                            }
                          }
                        },
                        icon: const Icon(Icons.check_circle_rounded, size: 18),
                        label: Text('ওয়ালেট থেকে ভর্তি নিশ্চিত করুন (৳ ${BnFormatter.toBn(totalPayable)})', style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.white)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ] else ...[
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(modalCtx);
                          nav.pushSubPage(const WalletScreen(), title: 'আমার ওয়ালেট ও রিচার্জ');
                        },
                        icon: const Icon(Icons.add_card_rounded, size: 18),
                        label: Text('ওয়ালেটে টাকা রিচার্জ করুন', style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: Colors.white)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ],
                  ],

                  const SizedBox(height: 8),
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
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);

    // Filter batches by search query
    final filteredBatches = _batches.where((b) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      final title = (b['title'] ?? '').toString().toLowerCase();
      final teacher = (b['teacher']?['name'] ?? '').toString().toLowerCase();
      return title.contains(q) || teacher.contains(q);
    }).toList();

    final bodyContent = Stack(
      children: [
        Column(
          children: [
            // Top Search & Stats Bar
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                border: Border(
                  bottom: BorderSide(
                    color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                    width: 0.8,
                  ),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'সকল শিক্ষক ও ব্যাচসমূহ',
                        style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          _teachers.isNotEmpty
                              ? '${BnFormatter.toBnNumber(filteredBatches.length)}টি ব্যাচ • ${BnFormatter.toBnNumber(_teachers.length)} জন শিক্ষক'
                              : '${BnFormatter.toBnNumber(filteredBatches.length)}টি ব্যাচ',
                          style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Search Box
                  Container(
                    height: 38,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'ব্যাচ বা শিক্ষকের নাম দিয়ে খুঁজুন...',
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
            // Batches List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(strokeWidth: 2.5))
                  : RefreshIndicator(
                      onRefresh: _fetchBatchesAndTeachers,
                      child: filteredBatches.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(32),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.school_outlined, size: 48, color: Colors.grey),
                                    const SizedBox(height: 10),
                                    Text(
                                      _searchQuery.isNotEmpty ? 'কোন ব্যাচ পাওয়া যায়নি' : 'বর্তমানে কোন সক্রিয় ব্যাচ নেই',
                                      style: AppTheme.bnStyle(fontSize: 13, color: Colors.grey),
                                    ),
                                    const SizedBox(height: 12),
                                    ElevatedButton(
                                      onPressed: _fetchBatchesAndTeachers,
                                      child: const Text('রিফ্রেশ করুন'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(14, 12, 14, 80),
                              itemCount: filteredBatches.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 10),
                              itemBuilder: (ctx, idx) {
                                final b = filteredBatches[idx];
                                final teacher = (b['teacher'] is Map) ? b['teacher'] : null;
                                final teacherName = teacher?['name'] ?? 'ইনস্ট্রাক্টর';
                                final designation = teacher?['teacher_profile']?['designation'] ?? 'আইনজীবী ও শিক্ষক';
                                final institution = teacher?['teacher_profile']?['institution'] ?? '';
                                final phone = (teacher?['phone'] ?? '01742201187').toString();
                                final fee = BnFormatter.parseDouble(b['monthly_fee']);

                                return Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: isDark ? AppColors.darkSurface : Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                                      width: 0.8,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.03),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      // Batch Title & Fee Badge
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              b['title'] ?? '',
                                              style: AppTheme.bnStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: AppColors.primary.withValues(alpha: 0.1),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              '৳ ${BnFormatter.toBn(fee)}/মাস',
                                              style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),

                                      // Teacher Info
                                      Row(
                                        children: [
                                          const Icon(Icons.person_rounded, size: 14, color: Colors.grey),
                                          const SizedBox(width: 4),
                                          Text(teacherName, style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : Colors.black87)),
                                          if (designation.isNotEmpty) ...[
                                            Text(' • $designation', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                                          ],
                                        ],
                                      ),

                                      if (institution.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            const Icon(Icons.account_balance_rounded, size: 13, color: Colors.grey),
                                            const SizedBox(width: 4),
                                            Text(institution, style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                                          ],
                                        ),
                                      ],

                                      if (b['description'] != null && b['description'].toString().isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          b['description'].toString(),
                                          style: AppTheme.bnStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.black54),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],

                                      const SizedBox(height: 12),
                                      const Divider(height: 1),
                                      const SizedBox(height: 10),

                                      // Actions: Contact buttons + Enroll Button
                                      Row(
                                        children: [
                                          InkWell(
                                            onTap: () => _launchCall(phone),
                                            borderRadius: BorderRadius.circular(8),
                                            child: Container(
                                              padding: const EdgeInsets.all(7),
                                              decoration: BoxDecoration(
                                                color: AppColors.primary.withValues(alpha: 0.08),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Icon(Icons.phone_rounded, size: 16, color: AppColors.primary),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          InkWell(
                                            onTap: () => _launchWhatsApp(phone, teacherName),
                                            borderRadius: BorderRadius.circular(8),
                                            child: Container(
                                              padding: const EdgeInsets.all(7),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF059669).withValues(alpha: 0.1),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: const Icon(Icons.chat_bubble_outline_rounded, size: 16, color: Color(0xFF059669)),
                                            ),
                                          ),
                                          const Spacer(),

                                          Builder(
  builder: (btnCtx) {
    final batchProv = Provider.of<BatchProvider>(btnCtx);
    final bId = b['id'] as int? ?? 0;
    final isEnrolled = batchProv.isEnrolled(bId);

    if (isEnrolled) {
      return ElevatedButton.icon(
        onPressed: () {
          final nav = Provider.of<ShellNavigationProvider>(btnCtx, listen: false);
          nav.pushSubPage(
            BatchWorkspaceScreen(
              batchId: bId,
              batchTitle: b['title'] ?? 'ওয়ার্কস্পেস',
            ),
            title: b['title'] ?? 'ওয়ার্কস্পেস',
          );
        },
        icon: const Icon(Icons.arrow_forward_rounded, size: 15),
        label: Text('প্রবেশ করুন', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF059669),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          elevation: 0,
        ),
      );
    }

    return ElevatedButton.icon(
      onPressed: () => _showWalletEnrollModal(b),
      icon: const Icon(Icons.login_rounded, size: 15),
      label: Text('ভর্তি হন', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        elevation: 0,
      ),
    );
  },
),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
            ),
          ],
        ),
      ],
    );

    if (!nav.hasSubPage) {
      return Scaffold(
        appBar: AppBar(
          title: Text('নতুন ব্যাচসমূহ ব্রাউজ করুন', style: AppTheme.bnStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          elevation: 0,
        ),
        body: bodyContent,
      );
    }

    return bodyContent;
  }
}