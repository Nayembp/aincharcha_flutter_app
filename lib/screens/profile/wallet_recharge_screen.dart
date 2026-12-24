import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../../core/api/api_client.dart';
import '../../core/api/api_endpoints.dart';
import '../../core/theme/app_colors.dart';

class WalletRechargeScreen extends StatefulWidget {
  const WalletRechargeScreen({super.key});

  @override
  State<WalletRechargeScreen> createState() => _WalletRechargeScreenState();
}

class _WalletRechargeScreenState extends State<WalletRechargeScreen> {
  final _amountController = TextEditingController();
  final _senderNumberController = TextEditingController();
  final _txIdController = TextEditingController();
  String _selectedMethod = 'bkash';
  bool _isSubmitting = false;

  @override
  void dispose() {
    _amountController.dispose();
    _senderNumberController.dispose();
    _txIdController.dispose();
    super.dispose();
  }

  void _submitRecharge() async {
    final amount = double.tryParse(_amountController.text.trim()) ?? 0;
    if (amount < 10) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('কমপক্ষে ১০ টাকা রিচার্জ করতে হবে')));
      return;
    }
    if (_txIdController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ট্রানজেকশন আইডি লিখুন')));
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final res = await ApiClient.dio.post(
        ApiEndpoints.walletRecharge,
        data: {
          'amount': amount,
          'payment_method': _selectedMethod,
          'sender_number': _senderNumberController.text.trim(),
          'transaction_id': _txIdController.text.trim(),
        },
      );

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      if (res.data['success'] == true) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('আবেদন সফল'),
            content: Text(res.data['message']),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('ঠিক আছে'),
              ),
            ],
          ),
        );
      }
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      final msg = e.response?.data['message'] ?? 'রিচার্জ ব্যর্থ হয়েছে।';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: AppColors.error));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ওয়ালেট রিচার্জ আবেদন')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: AppColors.primary.withValues(alpha: 0.08),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('পেমেন্ট নির্দেশনা (Send Money)', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('বিকাশ / নগদ / রকেট পার্সোনাল নম্বর: 01700-000000', style: TextStyle(fontSize: 13, color: AppColors.primary)),
                    const SizedBox(height: 4),
                    const Text('টাকা সেন্ড মানি করে ট্রানজেকশন আইডি নিচে দিয়ে সাবমিট করুন।', style: TextStyle(fontSize: 11, color: Colors.grey)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            const Text('রিচার্জ পরিমাণ (টাকা) *', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 6),
            TextField(controller: _amountController, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'যেমন: 500')),
            const SizedBox(height: 14),

            const Text('পেমেন্ট মেথড *', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: _selectedMethod,
              items: const [
                DropdownMenuItem(value: 'bkash', child: Text('bKash (বিকাশ)')),
                DropdownMenuItem(value: 'nagad', child: Text('Nagad (নগদ)')),
                DropdownMenuItem(value: 'rocket', child: Text('Rocket (রকেট)')),
                DropdownMenuItem(value: 'bank', child: Text('Bank Transfer')),
              ],
              onChanged: (val) => setState(() => _selectedMethod = val!),
            ),
            const SizedBox(height: 14),

            const Text('যে নম্বর থেকে পাঠিয়েছেন', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 6),
            TextField(controller: _senderNumberController, keyboardType: TextInputType.phone, decoration: const InputDecoration(hintText: 'যেমন: 01712345678')),
            const SizedBox(height: 14),

            const Text('ট্রানজেকশন আইডি (TxID) *', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            const SizedBox(height: 6),
            TextField(controller: _txIdController, decoration: const InputDecoration(hintText: 'যেমন: 9J87X1K2')),
            const SizedBox(height: 24),

            ElevatedButton(
              onPressed: _isSubmitting ? null : _submitRecharge,
              child: _isSubmitting
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text('রিচার্জ রিকোয়েস্ট পাঠান'),
            ),
          ],
        ),
      ),
    );
  }
}