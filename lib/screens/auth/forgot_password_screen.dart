import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  // Step tracking: 1 = Phone/Email Input, 2 = OTP Input, 3 = New PIN Input, 4 = Success
  int _currentStep = 1;

  final _identifierController = TextEditingController();
  final _otpController = TextEditingController();
  final _newPinController = TextEditingController();
  final _confirmPinController = TextEditingController();

  final _formKeyStep1 = GlobalKey<FormState>();
  final _formKeyStep2 = GlobalKey<FormState>();
  final _formKeyStep3 = GlobalKey<FormState>();

  bool _obscureNewPin = true;
  bool _obscureConfirmPin = true;
  bool _isSubmitting = false;
  String? _stepError;

  // Stored state from backend
  int? _userId;
  String? _maskedTarget;
  String? _resetToken;

  // Resend OTP Countdown timer
  Timer? _resendTimer;
  int _resendCountdown = 60;
  bool _canResend = false;

  @override
  void dispose() {
    _identifierController.dispose();
    _otpController.dispose();
    _newPinController.dispose();
    _confirmPinController.dispose();
    _resendTimer?.cancel();
    super.dispose();
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() {
      _resendCountdown = 60;
      _canResend = false;
    });
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendCountdown <= 1) {
        timer.cancel();
        if (mounted) setState(() => _canResend = true);
      } else {
        if (mounted) setState(() => _resendCountdown--);
      }
    });
  }

  // Step 1: Send OTP
  Future<void> _handleSendOtp() async {
    if (!_formKeyStep1.currentState!.validate()) return;
    setState(() {
      _isSubmitting = true;
      _stepError = null;
    });

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final res = await auth.forgotPin(phoneOrEmail: _identifierController.text.trim());

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (res['success'] == true) {
      setState(() {
        _userId = res['user_id'] is int ? res['user_id'] : int.tryParse(res['user_id'].toString());
        _maskedTarget = res['target']?.toString() ?? _identifierController.text.trim();
        _currentStep = 2;
      });
      _startResendTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['message'] ?? 'ওটিপি কোড পাঠানো হয়েছে।', style: AppTheme.bnStyle(color: Colors.white)),
          backgroundColor: AppColors.success,
        ),
      );
    } else {
      setState(() => _stepError = res['message'] ?? 'অ্যাকাউন্ট ভেরিফিকেশন ব্যর্থ হয়েছে।');
    }
  }

  // Step 2: Verify OTP
  Future<void> _handleVerifyOtp() async {
    if (!_formKeyStep2.currentState!.validate()) return;
    if (_userId == null) {
      setState(() => _stepError = 'ইউজার আইডি পাওয়া যায়নি। অনুগ্রহ করে আবার শুরু থেকে চেষ্টা করুন।');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _stepError = null;
    });

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final res = await auth.verifyPinOtp(userId: _userId!, otp: _otpController.text.trim());

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (res['success'] == true) {
      setState(() {
        _resetToken = res['reset_token']?.toString();
        _currentStep = 3;
      });
    } else {
      setState(() => _stepError = res['message'] ?? 'ভুল অথবা মেয়াদোত্তীর্ণ ওটিপি কোড।');
    }
  }

  // Step 3: Save New PIN
  Future<void> _handleSaveNewPin() async {
    if (!_formKeyStep3.currentState!.validate()) return;
    final newP = _newPinController.text.trim();
    final confP = _confirmPinController.text.trim();

    if (newP != confP) {
      setState(() => _stepError = 'নতুন পিন দুটি মেলেনি। পুনরায় পরীক্ষা করুন।');
      return;
    }

    if (_userId == null || _resetToken == null) {
      setState(() => _stepError = 'সেশন মেয়াদোত্তীর্ণ। আবার শুরু থেকে চেষ্টা করুন।');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _stepError = null;
    });

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final res = await auth.resetForgottenPin(
      userId: _userId!,
      resetToken: _resetToken!,
      newPin: newP,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (res['success'] == true) {
      setState(() => _currentStep = 4);
    } else {
      setState(() => _stepError = res['message'] ?? 'পিন পরিবর্তন করা যায়নি।');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      appBar: AppBar(
        title: Text('পিন ও পাসওয়ার্ড রিসেট', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Indicator
              if (_currentStep < 4) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildStepDot(1, 'তথ্য', _currentStep >= 1, isDark),
                    _buildStepLine(_currentStep >= 2, isDark),
                    _buildStepDot(2, 'ওটিপি', _currentStep >= 2, isDark),
                    _buildStepLine(_currentStep >= 3, isDark),
                    _buildStepDot(3, 'নতুন পিন', _currentStep >= 3, isDark),
                  ],
                ),
                const SizedBox(height: 24),
              ],

              // Inline Error Banner
              if (_stepError != null) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded, color: Colors.red, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _stepError!,
                          style: AppTheme.bnStyle(fontSize: 12, color: Colors.red.shade900),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Step View
              if (_currentStep == 1) _buildStep1(isDark),
              if (_currentStep == 2) _buildStep2(isDark),
              if (_currentStep == 3) _buildStep3(isDark),
              if (_currentStep == 4) _buildStepSuccess(isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepDot(int step, String label, bool active, bool isDark) {
    return Column(
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: active ? AppColors.primary : (isDark ? Colors.grey.shade800 : Colors.grey.shade300),
          child: Text(
            BnFormatter.toBn(step),
            style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: active ? Colors.white : Colors.grey),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: AppTheme.bnStyle(fontSize: 10, color: active ? AppColors.primary : Colors.grey, fontWeight: active ? FontWeight.bold : FontWeight.normal),
        ),
      ],
    );
  }

  Widget _buildStepLine(bool active, bool isDark) {
    return Container(
      width: 40,
      height: 2,
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
      color: active ? AppColors.primary : (isDark ? Colors.grey.shade800 : Colors.grey.shade300),
    );
  }

  // STEP 1
  Widget _buildStep1(bool isDark) {
    return Form(
      key: _formKeyStep1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, color: AppColors.primary, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'আপনার অ্যাকাউন্টে নিবন্ধিত মোবাইল নম্বর অথবা ইমেইল ঠিকানা লিখুন। ভেরিফিকেশনের জন্য ওটিপি কোড পাঠানো হবে।',
                    style: AppTheme.bnStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.black87),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Text('মোবাইল নম্বর অথবা ইমেইল *', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          TextFormField(
            controller: _identifierController,
            keyboardType: TextInputType.emailAddress,
            style: AppTheme.bnStyle(fontSize: 13.5),
            decoration: InputDecoration(
              hintText: 'উদা: 017XXXXXXXX বা yourname@email.com',
              hintStyle: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
              prefixIcon: const Icon(Icons.person_outline_rounded, size: 20),
              filled: true,
              fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'মোবাইল নম্বর অথবা ইমেইল লিখুন';
              return null;
            },
          ),
          const SizedBox(height: 24),

          ElevatedButton(
            onPressed: _isSubmitting ? null : _handleSendOtp,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: _isSubmitting
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : Text('ওটিপি কোড পাঠান', style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // STEP 2
  Widget _buildStep2(bool isDark) {
    return Form(
      key: _formKeyStep2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF059669).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.mark_email_read_rounded, color: Color(0xFF059669), size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '$_maskedTarget ঠিকানায় ৬ ডিজিটের ভেরিফিকেশন ওটিপি পাঠানো হয়েছে। নিচে কোডটি লিখুন।',
                    style: AppTheme.bnStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.black87),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Text('৬ ডিজিটের ওটিপি (OTP) কোড *', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          TextFormField(
            controller: _otpController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 8),
            decoration: InputDecoration(
              counterText: '',
              hintText: '------',
              hintStyle: const TextStyle(letterSpacing: 8, color: Colors.grey),
              filled: true,
              fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
            ),
            validator: (v) {
              if (v == null || v.trim().length != 6) return '৬ ডিজিটের ওটিপি লিখুন';
              return null;
            },
          ),
          const SizedBox(height: 12),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: () => setState(() => _currentStep = 1),
                child: Text('নম্বর পরিবর্তন', style: AppTheme.bnStyle(fontSize: 12)),
              ),
              _canResend
                  ? TextButton.icon(
                      onPressed: _handleSendOtp,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: Text('পুনরায় কোড পাঠান', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    )
                  : Text(
                      'পুনরায় পাঠান: ${BnFormatter.toBn(_resendCountdown)} সে.',
                      style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
                    ),
            ],
          ),
          const SizedBox(height: 16),

          ElevatedButton(
            onPressed: _isSubmitting ? null : _handleVerifyOtp,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: _isSubmitting
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : Text('ওটিপি যাচাই করুন', style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // STEP 3
  Widget _buildStep3(bool isDark) {
    return Form(
      key: _formKeyStep3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.lock_rounded, color: Color(0xFF2563EB), size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'আপনার অ্যাকাউন্টের জন্য নতুন ৪ থেকে ৬ ডিজিটের গোপন পিন (PIN) নির্ধারণ করুন।',
                    style: AppTheme.bnStyle(fontSize: 12, color: isDark ? Colors.white70 : Colors.black87),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Text('নতুন পিন (কমপক্ষে ৪ অক্ষর/ডিজিট) *', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          TextFormField(
            controller: _newPinController,
            obscureText: _obscureNewPin,
            maxLength: 20,
            keyboardType: TextInputType.number,
            style: AppTheme.bnStyle(fontSize: 14),
            decoration: InputDecoration(
              counterText: '',
              hintText: '৪-৬ ডিজিটের পিন লিখুন',
              hintStyle: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
              suffixIcon: IconButton(
                icon: Icon(_obscureNewPin ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
                onPressed: () => setState(() => _obscureNewPin = !_obscureNewPin),
              ),
              filled: true,
              fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
            ),
            validator: (v) {
              if (v == null || v.trim().length < 4) return 'পিন কমপক্ষে ৪ ডিজিটের হতে হবে';
              return null;
            },
          ),
          const SizedBox(height: 14),

          Text('নতুন পিন নিশ্চিত করুন *', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          TextFormField(
            controller: _confirmPinController,
            obscureText: _obscureConfirmPin,
            maxLength: 20,
            keyboardType: TextInputType.number,
            style: AppTheme.bnStyle(fontSize: 14),
            decoration: InputDecoration(
              counterText: '',
              hintText: 'পুনরায় পিন লিখুন',
              hintStyle: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
              suffixIcon: IconButton(
                icon: Icon(_obscureConfirmPin ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
                onPressed: () => setState(() => _obscureConfirmPin = !_obscureConfirmPin),
              ),
              filled: true,
              fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'পিন নিশ্চিত করুন';
              return null;
            },
          ),
          const SizedBox(height: 24),

          ElevatedButton(
            onPressed: _isSubmitting ? null : _handleSaveNewPin,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF059669),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: _isSubmitting
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : Text('পিন সংরক্ষণ ও লগইন', style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // STEP 4 - SUCCESS
  Widget _buildStepSuccess(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 30),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Color(0xFFDCFCE7),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_circle_rounded, color: Color(0xFF059669), size: 54),
          ),
          const SizedBox(height: 20),
          Text(
            'পিন সফলভাবে পরিবর্তন হয়েছে!',
            style: AppTheme.bnStyle(fontSize: 16, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
          ),
          const SizedBox(height: 8),
          Text(
            'আপনার নতুন পিন সক্রিয় করা হয়েছে এবং স্বয়ংক্রিয়ভাবে লগইন সম্পন্ন হয়েছে।',
            textAlign: TextAlign.center,
            style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 30),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: Text('অ্যাপে প্রবেশ করুন', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
