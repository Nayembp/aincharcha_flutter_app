import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_dialog.dart';
import '../../providers/theme_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/shell_navigation_provider.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _isLoadingMore = false;
  double _balance = 0.0;
  int? _lastSyncedTab;
  double _lockedBalance = 0.0;
  List<dynamic> _history = [];
  Map<String, dynamic>? _paymentSettings;
  int _selectedFilter = 0; // 0: All, 1: In (+), 2: Out (-)
  int _currentPage = 1;
  bool _hasMore = false;

  @override
  void initState() {
    super.initState();
    // 1. Immediately load last cached balance so offline students never see ৳0
    _balance = StorageService.getCachedBalance();
    _fetchWalletData();
    _fetchPaymentSettings();
  }

  Future<void> _fetchWalletData({bool isRefresh = false}) async {
    if (isRefresh) {
      setState(() => _isRefreshing = true);
    } else {
      setState(() => _isLoading = true);
    }
    _currentPage = 1;

    try {
      final res = await ApiClient.dio.get(ApiEndpoints.walletStatus);
      if (res.data['success'] == true) {
        final balRaw = res.data['balance'] ?? res.data['wallet']?['balance'];
        final bal = balRaw is num
            ? balRaw.toDouble()
            : (double.tryParse(balRaw?.toString() ?? '0') ?? 0.0);

        final lockedRaw = res.data['locked_balance'] ?? res.data['wallet']?['locked_balance'];
        final lockedBal = lockedRaw is num
            ? lockedRaw.toDouble()
            : (double.tryParse(lockedRaw?.toString() ?? '0') ?? 0.0);

        final list = (res.data['transactions'] ??
                res.data['history'] ??
                res.data['recharge_requests'] ??
                res.data['recharges']) as List? ??
            [];

        final hasMore = res.data['has_more'] == true;

        await StorageService.saveCachedBalance(bal);

        if (mounted) {
          setState(() {
            _balance = bal;
            _lockedBalance = lockedBal;
            _history = list;
            _hasMore = hasMore;
          });
          Provider.of<AuthProvider>(context, listen: false).fetchProfile();

          if (isRefresh) {
            AppDialog.showTopNotification(
              context: context,
              title: 'ওয়ালেট রিফ্রেশ সম্পন্ন',
              message: 'ব্যালেন্স ও ট্রানজেকশন ডাটা অনলাইন সার্ভার থেকে সফলভাবে সিঙ্ক হয়েছে!',
              isSuccess: true,
            );
          }
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _balance = StorageService.getCachedBalance();
        });

        if (isRefresh) {
          AppDialog.showTopNotification(
            context: context,
            title: 'অফলাইন ক্যাশ',
            message: 'ইন্টারনেট সংযোগ নেই। সংগৃহীত অফলাইন ব্যালেন্স প্রদর্শন করা হচ্ছে।',
            isWarning: true,
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isRefreshing = false;
        });
      }
    }
  }

  Future<void> _loadMoreTransactions() async {
    if (_isLoadingMore || !_hasMore) return;
    setState(() => _isLoadingMore = true);

    try {
      final nextPage = _currentPage + 1;
      final res = await ApiClient.dio.get('${ApiEndpoints.walletStatus}?page=$nextPage');
      if (res.data['success'] == true) {
        final list = (res.data['transactions'] ?? res.data['history']) as List? ?? [];
        final hasMore = res.data['has_more'] == true;

        if (mounted) {
          setState(() {
            _history.addAll(list);
            _currentPage = nextPage;
            _hasMore = hasMore;
          });
        }
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _fetchPaymentSettings() async {
    try {
      final res = await ApiClient.dio.get('/settings/payment-info');
      if (res.data['success'] == true && mounted) {
        setState(() {
          _paymentSettings = res.data['settings'];
        });
      }
    } catch (_) {}
  }

  Future<void> _showRechargeModal() async {
    if (ApiClient.isOffline) {
      AppDialog.showError(
        context: context,
        title: 'ইন্টারনেট প্রয়োজন',
        message: 'ওয়ালেট রিচার্জের জন্য সক্রিয় ইন্টারনেট সংযোগ প্রয়োজন। ইন্টারনেট সংযুক্ত করে পুনরায় চেষ্টা করুন।',
      );
      return;
    }

    await _fetchPaymentSettings();
    if (!mounted) return;

    final amountCtrl = TextEditingController();
    final senderCtrl = TextEditingController();
    final trxCtrl = TextEditingController();
    String selectedMethod = 'bkash';
    bool isSubmitting = false;

    final bkashNo = (_paymentSettings?['payment_bkash'] ?? '').toString().trim();
    final nagadNo = (_paymentSettings?['payment_nagad'] ?? '').toString().trim();
    final rocketNo = (_paymentSettings?['payment_rocket'] ?? '').toString().trim();
    final bankName = (_paymentSettings?['payment_bank_name'] ?? '').toString().trim();
    final bankAccount = (_paymentSettings?['payment_bank_account'] ?? '').toString().trim();
    final bankBranch = (_paymentSettings?['payment_bank_branch'] ?? '').toString().trim();
    final bankInfo = (_paymentSettings?['payment_bank'] ?? '').toString().trim();
    final paymentInstructions = (_paymentSettings?['payment_instructions'] ?? '').toString().trim();

    final hasBank = bankAccount.isNotEmpty || bankInfo.isNotEmpty;
    final pureBankAcc = bankAccount.isNotEmpty ? bankAccount : bankInfo;
    final displayBankName = bankName.isNotEmpty ? bankName : 'অফিশিয়াল ব্যাংক ডিপোজিট';

    if (bkashNo.isEmpty && nagadNo.isNotEmpty) {
      selectedMethod = 'nagad';
    } else if (bkashNo.isEmpty && nagadNo.isEmpty && rocketNo.isNotEmpty) {
      selectedMethod = 'rocket';
    } else if (bkashNo.isEmpty && nagadNo.isEmpty && rocketNo.isEmpty && hasBank) {
      selectedMethod = 'bank';
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final isDark = Provider.of<ThemeProvider>(modalCtx, listen: false).isDarkMode;

          return Container(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 16,
            ),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'ওয়ালেট ব্যালেন্স রিচার্জ করুন',
                        style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20),
                        onPressed: () => Navigator.pop(modalCtx),
                      ),
                    ],
                  ),
                  const Divider(height: 12),

                  Text(
                    'অফিশিয়াল পেমেন্ট নম্বর ও ব্যাংক একাউন্ট:',
                    style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),

                  if (paymentInstructions.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: isDark ? 0.14 : 0.07),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.25),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline_rounded, size: 16, color: AppColors.primaryFor(isDark)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              paymentInstructions,
                              style: AppTheme.bnStyle(
                                fontSize: 11.5,
                                height: 1.45,
                                color: isDark ? Colors.white.withValues(alpha: 0.9) : Colors.black87,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  if (bkashNo.isNotEmpty) _buildCopyNumberTile('বিকাশ', bkashNo, const Color(0xFFE2136E), isDark),
                  if (nagadNo.isNotEmpty) _buildCopyNumberTile('নগদ', nagadNo, const Color(0xFFF7931E), isDark),
                  if (rocketNo.isNotEmpty) _buildCopyNumberTile('রকেট', rocketNo, const Color(0xFF0284C7), isDark),
                  if (hasBank)
                    _buildBankCopyTile(
                      bankName: displayBankName,
                      accountNumber: pureBankAcc,
                      branch: bankBranch,
                      accentColor: const Color(0xFF0F766E),
                      isDark: isDark,
                    ),
                  if (bkashNo.isEmpty && nagadNo.isEmpty && rocketNo.isEmpty && !hasBank)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'বর্তমানে অনলাইন ডিপোজিট চ্যানেল আপডেট করা হচ্ছে। হেল্পলাইনে যোগাযোগ করুন।',
                        style: AppTheme.bnStyle(fontSize: 11, color: Colors.amber.shade900),
                      ),
                    ),

                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0284C7).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.3), width: 0.8),
                    ),
                    child: Text(
                      'নিয়ম: উপরের নম্বরে "Send Money" করে প্রাপ্ত TrxID এবং টাকার পরিমাণ নিচে দিয়ে আবেদন জমা দিন। অ্যাডমিন যাচাই করে ব্যালেন্স যোগ করবেন।',
                      style: AppTheme.bnStyle(fontSize: 11, color: const Color(0xFF0369A1), height: 1.35),
                    ),
                  ),
                  const SizedBox(height: 12),

                  Text('পেমেন্ট মাধ্যম বেছে নিন:', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _buildMethodPill('bkash', 'বিকাশ', selectedMethod, () => setModalState(() => selectedMethod = 'bkash')),
                      const SizedBox(width: 6),
                      _buildMethodPill('nagad', 'নগদ', selectedMethod, () => setModalState(() => selectedMethod = 'nagad')),
                      const SizedBox(width: 6),
                      _buildMethodPill('rocket', 'রকেট', selectedMethod, () => setModalState(() => selectedMethod = 'rocket')),
                      const SizedBox(width: 6),
                      _buildMethodPill('bank', 'ব্যাংক', selectedMethod, () => setModalState(() => selectedMethod = 'bank')),
                    ],
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    style: AppTheme.bnStyle(fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'টাকার পরিমাণ (৳)',
                      hintText: 'যেমন: ৫০০',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(height: 10),

                  TextField(
                    controller: senderCtrl,
                    keyboardType: TextInputType.phone,
                    style: AppTheme.bnStyle(fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'প্রেরক নম্বর / অ্যাকাউন্ট নাম (ঐচ্ছিক)',
                      hintText: 'যে নম্বর থেকে টাকা পাঠিয়েছেন',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(height: 10),

                  TextField(
                    controller: trxCtrl,
                    style: AppTheme.bnStyle(fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'ট্রানজেকশন আইডি (TrxID) *',
                      hintText: 'টাকা পাঠানোর পর প্রাপ্ত TrxID লিখুন',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(height: 16),

                  ElevatedButton(
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
                            final trx = trxCtrl.text.trim();

                            if (ApiClient.isOffline) {
                              AppDialog.showError(
                                context: context,
                                title: 'ইন্টারনেট প্রয়োজন',
                                message: 'ওয়ালেট রিচার্জের জন্য সক্রিয় ইন্টারনেট সংযোগ প্রয়োজন। ইন্টারনেট আসলে জমা দিন।',
                              );
                              return;
                            }

                            if (amt < 10) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('কমপক্ষে ১০ টাকা রিচার্জ করতে হবে')),
                              );
                              return;
                            }
                            if (trx.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('ট্রানজেকশন আইডি (TrxID) লিখুন')),
                              );
                              return;
                            }

                            setModalState(() => isSubmitting = true);
                            try {
                              final res = await ApiClient.dio.post(
                                ApiEndpoints.walletRecharge,
                                data: {
                                  'amount': amt,
                                  'payment_method': selectedMethod,
                                  'sender_number': senderCtrl.text.trim(),
                                  'transaction_id': trx,
                                },
                              );
                              if (!mounted) return;
                              if (res.data['success'] == true) {
                                if (modalCtx.mounted) {
                                  Navigator.pop(modalCtx);
                                }
                                await _fetchWalletData();
                                if (!mounted) return;
                                final authProvider = Provider.of<AuthProvider>(context, listen: false);
                                await authProvider.fetchProfile();
                                if (!mounted) return;
                                AppDialog.showSuccess(
                                  context: context,
                                  title: 'আবেদন সফল',
                                  message: res.data['message'] ?? 'টাকা রিচার্জের আবেদন সফলভাবে জমা হয়েছে। অ্যাডমিন ভেরিফাইয়ের পর ব্যালেন্স যোগ হবে।',
                                );
                              }
                            } on DioException catch (e) {
                              if (modalCtx.mounted) {
                                setModalState(() => isSubmitting = false);
                              }
                              if (!mounted) return;

                              // Accurate network offline detection
                              if (e.type == DioExceptionType.connectionError ||
                                  e.type == DioExceptionType.connectionTimeout ||
                                  e.response == null) {
                                AppDialog.showError(
                                  context: context,
                                  title: 'ইন্টারনেট সংযোগ বিচ্ছিন্ন',
                                  message: 'ইন্টারনেট সংযোগ নেই। রিচার্জের জন্য ইন্টারনেট সংযোগ প্রয়োজন। আপনার TrxID সংরক্ষিত রাখুন।',
                                );
                              } else {
                                final msg = e.response?.data['message'] ?? 'রিচার্জ ব্যর্থ হয়েছে। অনুগ্রহ করে সঠিক তথ্য দিন।';
                                AppDialog.showError(context: context, title: 'ব্যর্থ হয়েছে', message: msg);
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: isSubmitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                          )
                        : Text(
                            'আবেদন জমা দিন',
                            style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMethodPill(String id, String label, String current, VoidCallback onTap) {
    final isSelected = id == current;
    Color activeColor = const Color(0xFFD97706);
    if (id == 'bkash') activeColor = const Color(0xFFE2136E);
    if (id == 'nagad') activeColor = const Color(0xFFF7931E);
    if (id == 'rocket') activeColor = const Color(0xFF0284C7);
    if (id == 'bank') activeColor = const Color(0xFF0F766E);

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? activeColor.withValues(alpha: 0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? activeColor : Colors.grey.shade400,
              width: isSelected ? 1.5 : 0.8,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: AppTheme.bnStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? activeColor : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCopyNumberTile(String method, String details, Color accentColor, bool isDark) {
    final cleanNum = details.replaceAll(RegExp(r'\s*\([^)]*\)'), '').trim();
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accentColor.withValues(alpha: 0.3), width: 0.8),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              method,
              style: AppTheme.bnStyle(fontSize: 10, fontWeight: FontWeight.bold, color: accentColor),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              details,
              style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          _CopyBadgeButton(
            textToCopy: cleanNum,
            accentColor: accentColor,
            snackMessage: '$method নম্বর ($cleanNum) কপি করা হয়েছে',
          ),
        ],
      ),
    );
  }

  Widget _buildBankCopyTile({
    required String bankName,
    required String accountNumber,
    required String branch,
    required Color accentColor,
    required bool isDark,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accentColor.withValues(alpha: 0.3), width: 0.8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              'Bank',
              style: AppTheme.bnStyle(fontSize: 10, fontWeight: FontWeight.bold, color: accentColor),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  bankName,
                  style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text('হিসাব নং: ', style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey)),
                    Expanded(
                      child: Text(
                        accountNumber,
                        style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: accentColor),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                if (branch.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'শাখা / বিবরণ: $branch',
                    style: AppTheme.bnStyle(fontSize: 10, color: isDark ? Colors.white60 : Colors.black54),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          _CopyBadgeButton(
            textToCopy: accountNumber,
            accentColor: accentColor,
            snackMessage: 'ব্যাংক একাউন্ট নম্বর ($accountNumber) কপি করা হয়েছে',
          ),
        ],
      ),
    );
  }

  List<dynamic> get _filteredTransactions {
    if (_selectedFilter == 1) {
      // In (Credits / Deposits)
      return _history.where((tx) {
        final sign = tx['sign']?.toString();
        final isCredit = tx['is_credit'] == true;
        final type = (tx['type'] ?? '').toString();
        return sign == '+' || isCredit || type == 'deposit';
      }).toList();
    } else if (_selectedFilter == 2) {
      // Out (Debits / Expenses / Batch Fees)
      return _history.where((tx) {
        final sign = tx['sign']?.toString();
        final isCredit = tx['is_credit'] == true;
        final type = (tx['type'] ?? '').toString();
        return sign == '-' || (!isCredit && sign != '+') || type == 'withdraw' || type == 'deduct';
      }).toList();
    }
    return _history;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final nav = Provider.of<ShellNavigationProvider>(context);
    final auth = Provider.of<AuthProvider>(context);
    if (auth.user != null && auth.user!.walletBalance != _balance && !_isLoading) {
      _balance = auth.user!.walletBalance;
    }
    if (nav.currentTabIndex == 2 && _lastSyncedTab != 2) {
      _lastSyncedTab = 2;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_isRefreshing) _fetchWalletData();
      });
    } else if (nav.currentTabIndex != 2) {
      _lastSyncedTab = nav.currentTabIndex;
    }
    final isOffline = ApiClient.isOffline;

    final content = RefreshIndicator(
      onRefresh: () => _fetchWalletData(isRefresh: true),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 90),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Radiant Solar Wallet Card (Theme Solar but 100% visible and sharp)
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFD97706), // Solar Amber
                    Color(0xFFB45309), // Solar Deep Bronze
                    Color(0xFF78350F), // Solar Sunset
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFD97706).withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  // Decorative Solar Glass Rings
                  Positioned(
                    right: -25,
                    top: -25,
                    child: Container(
                      width: 130,
                      height: 130,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 40,
                    bottom: -30,
                    child: Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.05),
                      ),
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.wb_sunny_rounded, color: Colors.white, size: 18),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'আইনচর্চা সোলার ওয়ালেট ব্যালেন্স',
                                  style: AppTheme.bnStyle(
                                    fontSize: 13,
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            IconButton(
                              icon: _isRefreshing
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              onPressed: _isRefreshing ? null : () => _fetchWalletData(isRefresh: true),
                            ),
                          ],
                        ),

                        // Offline Badge if disconnected
                        if (isOffline) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.3), width: 0.5),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.cloud_off_rounded, color: Colors.white, size: 12),
                                const SizedBox(width: 5),
                                Text(
                                  'অফলাইন মোড (সংরক্ষিত ব্যালেন্স)',
                                  style: AppTheme.bnStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ],

                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '৳ ${BnFormatter.toBn(_balance)}',
                              style: AppTheme.bnStyle(
                                fontSize: 34,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'টাকা',
                              style: AppTheme.bnStyle(fontSize: 13.5, color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),

                        if (_lockedBalance > 0) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.amber.shade300.withValues(alpha: 0.6), width: 0.8),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.lock_clock_rounded, color: Colors.amberAccent, size: 14),
                                    const SizedBox(width: 5),
                                    Text(
                                      'লককৃত ব্যালেন্স: ৳ ${BnFormatter.toBn(_lockedBalance)}',
                                      style: AppTheme.bnStyle(fontSize: 11, color: Colors.amber.shade200, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'ব্যাচ ভর্তির আবেদন শিক্ষক অনুমোদনের অপেক্ষায় থাকায় এই টাকা সাময়িক হোল্ড রয়েছে (মোট জমা: ৳ ${BnFormatter.toBn(_balance + _lockedBalance)})',
                                  style: AppTheme.bnStyle(fontSize: 9.5, color: Colors.white.withValues(alpha: 0.85)),
                                ),
                              ],
                            ),
                          ),
                        ],

                        if (isOffline) ...[
                          const SizedBox(height: 6),
                          Text(
                            '* ব্যালেন্স হালনাগাদ ও লেনদেনের জন্য ইন্টারনেট সংযোগ প্রয়োজন।',
                            style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.white.withValues(alpha: 0.85)),
                          ),
                        ],

                        const SizedBox(height: 14),
                        Row(
                          children: [
                            ElevatedButton.icon(
                              onPressed: _showRechargeModal,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFFB45309),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                elevation: 0,
                              ),
                              icon: const Icon(Icons.add_card_rounded, size: 18, color: Color(0xFFB45309)),
                              label: Text(
                                'টাকা রিচার্জ করুন',
                                style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFFB45309)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            OutlinedButton.icon(
                              onPressed: _isRefreshing
                                  ? null
                                  : () {
                                      final auth = Provider.of<AuthProvider>(context, listen: false);
                                      auth.fetchProfile();
                                      _fetchWalletData(isRefresh: true);
                                    },
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Colors.white70),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              icon: _isRefreshing
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.sync_rounded, size: 16, color: Colors.white),
                              label: Text(
                                _isRefreshing ? 'যাচাই হচ্ছে...' : 'যাচাই করুন',
                                style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // 2. Info Card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
                  width: 0.8,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD97706).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.security_rounded, size: 18, color: Color(0xFFD97706)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'নিরাপদ ট্রানজেকশন ও ওয়ালেট ব্যবহারের সুবিধা',
                          style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'ওয়ালেটের ব্যালেন্স দিয়ে টিচারদের ব্যাচ ফি, প্রিমিয়াম প্রমোশন এবং অল-এক্সেস প্যাকেজ তাৎক্ষণিক ০ সেকেন্ডে পরিশোধ করা যায়। আপনার প্রতিটি ট্রানজেকশন ব্যাংকিং লেভেলে সুরক্ষিত।',
                          style: AppTheme.bnStyle(
                            fontSize: 11,
                            color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 3. Unified Transaction History Header with Filter Pills
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'লেনদেনের ইতিহাস (In & Out)',
                  style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                ),
                Text(
                  'মোট: ${BnFormatter.toBn(_filteredTransactions.length)} টি',
                  style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // 3 Filter Tabs: সব, জমা (+), খরচ (-)
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  _buildFilterTab(0, 'সকল লেনদেন (${_history.length})'),
                  _buildFilterTab(1, 'জমা (+)'),
                  _buildFilterTab(2, 'খরচ (-)'),
                ],
              ),
            ),
            const SizedBox(height: 10),

            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_filteredTransactions.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
                ),
                child: Center(
                  child: Column(
                    children: [
                      const Icon(Icons.receipt_long_rounded, size: 36, color: Colors.grey),
                      const SizedBox(height: 6),
                      Text(
                        _selectedFilter == 1
                            ? 'কোনো জমার ইতিহাস নেই'
                            : (_selectedFilter == 2 ? 'কোনো ব্যয়ের ইতিহাস নেই' : 'এখনো কোনো লেনদেনের ইতিহাস নেই'),
                        style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              ..._filteredTransactions.map((tx) {
                final amt = tx['amount'] is num
                    ? (tx['amount'] as num).toDouble()
                    : (double.tryParse(tx['amount']?.toString() ?? '0') ?? 0.0);

                final isCredit = tx['is_credit'] == true || tx['sign'] == '+' || tx['type'] == 'deposit';
                final status = (tx['status'] ?? 'completed').toString().toLowerCase();
                final rawDesc = tx['description'];
                final method = (tx['payment_method'] ?? '').toString().toUpperCase();
                final trxId = (tx['transaction_id'] ?? '').toString();

                final desc = (rawDesc != null && rawDesc.toString().isNotEmpty)
                    ? rawDesc.toString()
                    : (isCredit
                        ? (method.isNotEmpty ? 'রিচার্জ আবেদন ($method TrxID: $trxId)' : 'ওয়ালেটে টাকা জমা')
                        : 'ফি / সাবস্ক্রিপশন বাবদ কর্তন');

                final rawDate = tx['date_formatted'] ?? tx['created_at']?.toString() ?? '';
                final date = rawDate.contains('T')
                    ? rawDate.split('T').first
                    : (rawDate.contains(' ') ? rawDate.split(' ').first : rawDate);

                Color statusColor = const Color(0xFF059669);
                String statusText = 'সফল';

                if (status == 'pending') {
                  statusColor = Colors.orange;
                  statusText = 'যাচাই চলছে (Pending)';
                } else if (status == 'rejected' || status == 'failed') {
                  statusColor = const Color(0xFFDC2626);
                  statusText = 'বাতিল (Rejected)';
                }

                final itemColor = isCredit ? const Color(0xFF059669) : const Color(0xFFDC2626);

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: itemColor.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isCredit ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                          size: 18,
                          color: itemColor,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              desc,
                              style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Text(date, style: AppTheme.bnStyle(fontSize: 10, color: Colors.grey)),
                                if (status == 'pending' || status == 'rejected') ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: statusColor.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      statusText,
                                      style: AppTheme.bnStyle(fontSize: 9, fontWeight: FontWeight.bold, color: statusColor),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${isCredit ? '+' : '-'} ৳ ${BnFormatter.toBn(amt)}',
                        style: AppTheme.bnStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: itemColor,
                        ),
                      ),
                    ],
                  ),
                );
              }),

              // Load Older Transactions Button (Pagination)
              if (_hasMore) ...[
                const SizedBox(height: 8),
                Center(
                  child: OutlinedButton.icon(
                    onPressed: _isLoadingMore ? null : _loadMoreTransactions,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: _isLoadingMore
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.5))
                        : const Icon(Icons.history_rounded, size: 16),
                    label: Text(
                      _isLoadingMore ? 'লোড হচ্ছে...' : 'পূর্বের পুরাতন লেনদেন দেখুন',
                      style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );

    if (ModalRoute.of(context)?.canPop == true && nav.hasSubPage) {
      return Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
        appBar: AppBar(
          title: Text('আমার ওয়ালেট ও লেনদেন', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          elevation: 0,
        ),
        body: content,
      );
    }

    return content;
  }

  Widget _buildFilterTab(int index, String label) {
    final isSelected = _selectedFilter == index;
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;

    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedFilter = index),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? (isDark ? AppColors.darkSurface : Colors.white) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: Text(
              label,
              style: AppTheme.bnStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected
                    ? (index == 1 ? const Color(0xFF059669) : (index == 2 ? const Color(0xFFDC2626) : const Color(0xFFD97706)))
                    : Colors.grey,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CopyBadgeButton extends StatefulWidget {
  final String textToCopy;
  final Color accentColor;
  final String snackMessage;

  const _CopyBadgeButton({
    required this.textToCopy,
    required this.accentColor,
    required this.snackMessage,
  });

  @override
  State<_CopyBadgeButton> createState() => _CopyBadgeButtonState();
}

class _CopyBadgeButtonState extends State<_CopyBadgeButton> {
  bool _copied = false;

  Future<void> _handleCopy() async {
    await Clipboard.setData(ClipboardData(text: widget.textToCopy));
    if (!mounted) return;
    setState(() => _copied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(widget.snackMessage),
        duration: const Duration(seconds: 1),
        backgroundColor: widget.accentColor,
      ),
    );
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) {
      setState(() => _copied = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _copied ? const Color(0xFF059669) : widget.accentColor;
    return InkWell(
      onTap: _handleCopy,
      borderRadius: BorderRadius.circular(4),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: color.withValues(alpha: 0.3), width: 0.6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _copied ? Icons.check_rounded : Icons.copy_rounded,
              size: 13,
              color: color,
            ),
            const SizedBox(width: 4),
            Text(
              _copied ? 'কপিড!' : 'কপি',
              style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
      ),
    );
  }
}