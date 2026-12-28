import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/api/api_client.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_dialog.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../main_shell.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _pinController = TextEditingController();
  final _confirmPinController = TextEditingController();
  final _humanAnswerController = TextEditingController();
  final _otpController = TextEditingController();

  final _formKey = GlobalKey<FormState>();
  bool _obscurePin = true;
  bool _otpSent = false;
  bool _isSendingOtp = false;
  int _otpExpireSeconds = 0;
  int _resendCooldownSeconds = 0;
  Timer? _otpTimer;

  late int _num1;
  late int _num2;
  late int _correctAnswer;

  @override
  void initState() {
    super.initState();
    _generateHumanChallenge();
  }

  void _generateHumanChallenge() {
    final rand = Random();
    _num1 = rand.nextInt(9) + 1;
    _num2 = rand.nextInt(9) + 1;
    _correctAnswer = _num1 + _num2;
    _humanAnswerController.clear();
  }

  @override
  void dispose() {
    _otpTimer?.cancel();
    _nameController.dispose();
    _phoneController.dispose();
    _pinController.dispose();
    _confirmPinController.dispose();
    _humanAnswerController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _startOtpTimers(int expiresSec, int resendSec) {
    _otpTimer?.cancel();
    setState(() {
      _otpExpireSeconds = expiresSec;
      _resendCooldownSeconds = resendSec;
    });
    _otpTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        if (_otpExpireSeconds > 0) _otpExpireSeconds--;
        if (_resendCooldownSeconds > 0) _resendCooldownSeconds--;
        if (_otpExpireSeconds == 0 && _resendCooldownSeconds == 0) {
          t.cancel();
        }
      });
    });
  }

  Future<void> _sendOtp() async {
    final cleanPhone = BnFormatter.toEn(_phoneController.text.trim());
    if (cleanPhone.length < 11) {
      AppDialog.showError(context: context, title: 'ত্রুটি', message: 'সঠিক ১১ ডিজিটের মোবাইল নম্বর দিন।');
      return;
    }
    setState(() => _isSendingOtp = true);
    try {
      final res = await ApiClient.dio.post('/auth/send-otp', data: {'phone': cleanPhone});
      if (!mounted) return;
      if (res.data['success'] == true) {
        setState(() => _otpSent = true);
        _startOtpTimers(
          int.tryParse(res.data['expires_in_seconds']?.toString() ?? '') ?? 300,
          int.tryParse(res.data['resend_in_seconds']?.toString() ?? '') ?? 60,
        );
        AppDialog.showTopNotification(
          context: context,
          title: 'OTP পাঠানো হয়েছে',
          message: res.data['message']?.toString() ?? 'আপনার মোবাইলে ৬-ডিজিটের OTP কোড পাঠানো হয়েছে।',
          isSuccess: true,
        );
      } else {
        AppDialog.showError(context: context, title: 'ব্যর্থ', message: res.data['message']?.toString() ?? 'OTP পাঠানো যায়নি।');
      }
    } catch (e) {
      if (mounted) AppDialog.showError(context: context, title: 'ব্যর্থ', message: 'OTP পাঠাতে সমস্যা হয়েছে।');
    } finally {
      if (mounted) setState(() => _isSendingOtp = false);
    }
  }

  void _submitRegister() async {
    if (!_formKey.currentState!.validate()) return;

    // Convert Bengali digits to English for evaluation
    final rawAnswer = _humanAnswerController.text.trim();
    final cleanAnswer = BnFormatter.toEn(rawAnswer);
    final userAnswer = int.tryParse(cleanAnswer);

    if (userAnswer != _correctAnswer) {
      AppDialog.showError(
        context: context,
        title: 'ভেরিফিকেশন ভুল হয়েছে',
        message: 'রোবট প্রতিরোধ প্রশ্নটির সঠিক যোগফল প্রদান করুন।',
      );
      _generateHumanChallenge();
      setState(() {});
      return;
    }

    final cleanPhone = BnFormatter.toEn(_phoneController.text.trim());
    final cleanPin = BnFormatter.toEn(_pinController.text.trim());
    final otpRequired = Provider.of<OfflineSyncService>(context, listen: false).platformInfo['otp_verification_enabled'] == true;

    if (otpRequired) {
      if (!_otpSent) {
        await _sendOtp();
        return;
      }
      final cleanOtp = BnFormatter.toEn(_otpController.text.trim());
      if (cleanOtp.length < 4) {
        AppDialog.showError(context: context, title: 'OTP প্রয়োজন', message: 'আপনার মোবাইলে পাঠানো ৬-ডিজিটের OTP কোডটি লিখুন।');
        return;
      }
      try {
        final vRes = await ApiClient.dio.post('/auth/verify-otp', data: {'phone': cleanPhone, 'otp': cleanOtp});
        if (vRes.data['success'] != true) {
          if (mounted) AppDialog.showError(context: context, title: 'ভুল OTP', message: vRes.data['message']?.toString() ?? 'সঠিক OTP কোড দিন।');
          return;
        }
      } catch (_) {
        if (mounted) AppDialog.showError(context: context, title: 'ভুল OTP', message: 'OTP যাচাই করা যায়নি বা মেয়াদ শেষ হয়েছে।');
        return;
      }
    }

    if (!mounted) return;
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final success = await auth.register(
      name: _nameController.text.trim(),
      phone: cleanPhone,
      password: cleanPin,
    );

    if (!mounted) return;

    if (success) {
      AppDialog.showSuccess(
        context: context,
        title: 'নিবন্ধন সম্পন্ন হয়েছে!',
        message: 'আইনচর্চা প্ল্যাটফর্মে আপনাকে স্বাগতম।',
        onConfirm: () {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const MainShell()),
            (route) => false,
          );
        },
      );
    } else {
      AppDialog.showError(
        context: context,
        title: 'নিবন্ধন ব্যর্থ হয়েছে',
        message: auth.errorMessage ?? 'অনুগ্রহ করে তথ্যগুলো সঠিকভাবে যাচাই করে পুনরায় চেষ্টা করুন।',
      );
      _generateHumanChallenge();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(title: Text('নতুন শিক্ষার্থী নিবন্ধন', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold))),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nameController,
                    style: AppTheme.bnStyle(fontSize: 13.5),
                    decoration: InputDecoration(
                      labelText: 'আপনার পূর্ণ নাম *',
                      prefixIcon: const Icon(Icons.person_rounded, size: 18),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                    ),
                    validator: (val) => val == null || val.trim().isEmpty ? 'নাম লিখুন' : null,
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    style: AppTheme.bnStyle(fontSize: 13.5),
                    decoration: InputDecoration(
                      labelText: 'সচল মোবাইল নম্বর *',
                      hintText: '01XXXXXXXXX',
                      prefixIcon: const Icon(Icons.phone_android_rounded, size: 18),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return 'মোবাইল নম্বর লিখুন';
                      final clean = BnFormatter.toEn(val.trim());
                      if (clean.length < 11) return 'সঠিক ১১ ডিজিটের নম্বর দিন';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  // 4 to 6-Digit Numeric PIN
                  TextFormField(
                    controller: _pinController,
                    obscureText: _obscurePin,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      labelText: '৪-৬ ডিজিটের গোপন পিন (PIN) *',
                      hintText: 'যেমন: ১২৩৪ অথবা ১২৩৪৫৬',
                      counterText: '',
                      prefixIcon: const Icon(Icons.pin_rounded, size: 18),
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePin ? Icons.visibility_off : Icons.visibility, size: 18),
                        onPressed: () => setState(() => _obscurePin = !_obscurePin),
                      ),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return '৪-৬ ডিজিটের পিন লিখুন';
                      final clean = BnFormatter.toEn(val.trim());
                      if (clean.length < 4 || clean.length > 6) return 'পিন অবশ্যই ৪ থেকে ৬ ডিজিটের হতে হবে';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  TextFormField(
                    controller: _confirmPinController,
                    obscureText: _obscurePin,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      labelText: 'পিন নিশ্চিত করুন *',
                      hintText: 'পুনরায় পিন লিখুন',
                      counterText: '',
                      prefixIcon: const Icon(Icons.lock_clock_rounded, size: 18),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return 'পিন পুনরায় লিখুন';
                      final c1 = BnFormatter.toEn(_pinController.text.trim());
                      final c2 = BnFormatter.toEn(val.trim());
                      if (c1 != c2) return 'উভয় পিন এক হতে হবে';
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Human challenge
                  if (Provider.of<OfflineSyncService>(context).platformInfo['otp_verification_enabled'] == true) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('মোবাইল OTP ভেরিফিকেশন', style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.primary)),
                              TextButton(
                                onPressed: (_isSendingOtp || _resendCooldownSeconds > 0) ? null : _sendOtp,
                                child: Text(
                                  _isSendingOtp
                                      ? 'পাঠানো হচ্ছে...'
                                      : (_resendCooldownSeconds > 0
                                          ? 'পুনরায় (${BnFormatter.toBn(_resendCooldownSeconds)}s)'
                                          : (_otpSent ? 'পুনরায় OTP পাঠান' : 'OTP পাঠান')),
                                  style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          if (_otpSent) ...[
                            TextFormField(
                              controller: _otpController,
                              keyboardType: TextInputType.number,
                              autofillHints: const [AutofillHints.oneTimeCode],
                              maxLength: 6,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              style: AppTheme.bnStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              decoration: InputDecoration(
                                labelText: '৬-ডিজিটের OTP কোড *',
                                counterText: '',
                                prefixIcon: const Icon(Icons.sms_rounded, size: 18),
                                filled: true,
                                fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                              ),
                            ),
                            if (_otpExpireSeconds > 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  'মেয়াদ বাকি: ${BnFormatter.toBn(_otpExpireSeconds ~/ 60)}:${BnFormatter.toBn((_otpExpireSeconds % 60).toString().padLeft(2, '0'))}',
                                  style: AppTheme.bnStyle(fontSize: 11, color: Colors.orange.shade800, fontWeight: FontWeight.w600),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ],

                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.security_rounded, size: 20, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Text(
                          'নিরাপত্তা প্রশ্ন: ${BnFormatter.toBn(_num1)} + ${BnFormatter.toBn(_num2)} = ?',
                          style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _humanAnswerController,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold),
                            decoration: InputDecoration(
                              hintText: 'উত্তর',
                              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              filled: true,
                              fillColor: isDark ? const Color(0xFF0F172A) : Colors.white,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
                            ),
                            validator: (val) => val == null || val.trim().isEmpty ? 'উত্তর দিন' : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  ElevatedButton(
                    onPressed: auth.isLoading ? null : _submitRegister,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: auth.isLoading
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : Text('নিবন্ধন সম্পন্ন করুন', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}