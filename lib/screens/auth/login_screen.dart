import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_dialog.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import 'forgot_password_screen.dart';
import '../main_shell.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  final _nameController = TextEditingController();
  final _newPinController = TextEditingController();
  final _pinController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _usePinMode = false;
  bool _obscurePin = true;
  bool _otpSent = false;
  bool _isNewUser = false;
  String? _otpStatusMessage;
  String? _debugOtp;
  int _expiresLeft = 0;
  int _resendLeft = 0;
  Timer? _countdownTimer;

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _phoneController.dispose();
    _otpController.dispose();
    _nameController.dispose();
    _newPinController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  void _startTimers({required int expiresIn, required int resendIn}) {
    _countdownTimer?.cancel();
    setState(() {
      _expiresLeft = expiresIn;
      _resendLeft = resendIn;
    });
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        if (_expiresLeft > 0) _expiresLeft--;
        if (_resendLeft > 0) _resendLeft--;
        if (_expiresLeft == 0 && _resendLeft == 0) t.cancel();
      });
    });
  }

  Future<void> _sendOtp() async {
    if (!_formKey.currentState!.validate()) return;
    final cleanPhone = BnFormatter.toEn(_phoneController.text.trim());
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final res = await auth.sendLoginOtp(phone: cleanPhone);
    if (!mounted) return;

    if (res['success'] == true) {
      setState(() {
        _otpSent = true;
        _isNewUser = res['is_new_user'] == true;
        _otpStatusMessage = (res['message'] ?? 'আপনার মোবাইলে ৬-ডিজিটের OTP পাঠানো হয়েছে।').toString();
        _debugOtp = res['debug_otp']?.toString();
      });
      _startTimers(
        expiresIn: (res['expires_in_seconds'] as int?) ?? 300,
        resendIn: (res['resend_in_seconds'] as int?) ?? 60,
      );
    } else {
      AppDialog.showError(
        context: context,
        title: 'OTP পাঠানো যায়নি',
        message: res['message'] ?? 'অনুগ্রহ করে সঠিক মোবাইল নম্বর দিন।',
      );
    }
  }

  Future<void> _verifyOtpLogin() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final ok = await auth.verifyLoginOtp(
      phone: _phoneController.text.trim(),
      otp: _otpController.text.trim(),
      name: _isNewUser ? _nameController.text.trim() : null,
      pin: _isNewUser ? _newPinController.text.trim() : null,
    );
    if (!mounted) return;

    if (ok) {
      TextInput.finishAutofillContext();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainShell()),
      );
    } else {
      AppDialog.showError(
        context: context,
        title: 'লগইন ব্যর্থ হয়েছে',
        message: auth.errorMessage ?? 'ভুল অথবা মেয়াদোত্তীর্ণ OTP।',
      );
    }
  }

  Future<void> _submitPinLogin() async {
    if (!_formKey.currentState!.validate()) return;
    final cleanLogin = BnFormatter.toEn(_phoneController.text.trim());
    final cleanPin = BnFormatter.toEn(_pinController.text.trim());

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final success = await auth.login(loginInput: cleanLogin, password: cleanPin);
    if (!mounted) return;

    if (success) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const MainShell()),
      );
    } else {
      AppDialog.showError(
        context: context,
        title: 'লগইন ব্যর্থ হয়েছে',
        message: auth.errorMessage ?? 'ভুল মোবাইল নম্বর অথবা পিন (PIN)।',
      );
    }
  }

  String _formatSec(int s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final rem = (s % 60).toString().padLeft(2, '0');
    return BnFormatter.toBn('$m:$rem');
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;

    if (auth.deviceMismatchWarning != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        AppDialog.showError(
          context: context,
          title: 'নিরাপত্তা সতর্কবার্তা',
          message: auth.deviceMismatchWarning!,
        );
        auth.clearDeviceMismatchWarning();
      });
    }

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: AutofillGroup(
              child: Form(
                key: _formKey,
                child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(8),
                      child: ClipOval(
                        child: Image.asset('assets/images/logo.png', fit: BoxFit.contain),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'আইনচর্চায় স্বাগতম',
                    textAlign: TextAlign.center,
                    style: AppTheme.bnStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _usePinMode
                        ? 'শিক্ষার্থী লগইন (মোবাইল নম্বর ও পিন)'
                        : 'আলাদা রেজিস্ট্রেশন ছাড়াই শুধু মোবাইল OTP দিয়ে প্রবেশ করুন',
                    textAlign: TextAlign.center,
                    style: AppTheme.bnStyle(
                      fontSize: 13,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    ),
                  ),
                  const SizedBox(height: 26),

                  TextFormField(
                    controller: _phoneController,
                    enabled: !_otpSent || _usePinMode,
                    keyboardType: TextInputType.phone,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    style: AppTheme.bnStyle(fontSize: 15),
                    decoration: InputDecoration(
                      labelText: 'মোবাইল নম্বর',
                      hintText: '01XXXXXXXXX',
                      prefixIcon: const Icon(Icons.phone_android_rounded, size: 19),
                      suffixIcon: (_otpSent && !_usePinMode)
                          ? TextButton(
                              onPressed: () {
                                _countdownTimer?.cancel();
                                setState(() {
                                  _otpSent = false;
                                  _otpStatusMessage = null;
                                  _debugOtp = null;
                                  _otpController.clear();
                                });
                              },
                              child: Text('পরিবর্তন', style: AppTheme.bnStyle(fontSize: 12, color: AppColors.primary)),
                            )
                          : null,
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) return 'মোবাইল নম্বর লিখুন';
                      return null;
                    },
                  ),

                  if (!_usePinMode) ...[
                    if (_otpSent) ...[
                      if (_isNewUser) ...[
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _nameController,
                          style: AppTheme.bnStyle(fontSize: 15),
                          decoration: InputDecoration(
                            labelText: 'আপনার পূর্ণ নাম',
                            hintText: 'যেমন: মো. করিম উদ্দিন',
                            prefixIcon: const Icon(Icons.person_outline_rounded, size: 19),
                            filled: true,
                            fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                          ),
                          validator: (val) {
                            if (_isNewUser && (val == null || val.trim().isEmpty)) {
                              return 'আপনার নাম লিখুন';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _newPinController,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          decoration: InputDecoration(
                            labelText: '৪-৬ ডিজিটের লগইন পিন সেট করুন (PIN)',
                            hintText: 'যেমন: 1234',
                            counterText: '',
                            prefixIcon: const Icon(Icons.pin_rounded, size: 19),
                            filled: true,
                            fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                          ),
                          validator: (val) {
                            if (_isNewUser) {
                              final clean = BnFormatter.toEn((val ?? '').trim());
                              if (clean.length < 4 || clean.length > 6) {
                                return '৪ থেকে ৬ ডিজিটের পিন দিন';
                              }
                            }
                            return null;
                          },
                        ),
                      ],
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _otpController,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        maxLength: 6,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        onFieldSubmitted: (_) => _verifyOtpLogin(),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        style: AppTheme.bnStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 4),
                        decoration: InputDecoration(
                          labelText: '৬-ডিজিটের OTP কোড',
                          hintText: '••••••',
                          counterText: '',
                          prefixIcon: const Icon(Icons.sms_outlined, size: 19),
                          filled: true,
                          fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        ),
                        validator: (val) {
                          if (_otpSent && (val == null || BnFormatter.toEn(val.trim()).length < 4)) {
                            return '৬-ডিজিটের OTP কোড লিখুন';
                          }
                          return null;
                        },
                      ),
                      if (_otpStatusMessage != null || (_debugOtp != null && _debugOtp!.isNotEmpty)) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: const Color(0xFF00C369).withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0xFF00C369).withValues(alpha: 0.35),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.verified_user_rounded, size: 15, color: Color(0xFF00C369)),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _otpStatusMessage ?? 'আপনার মোবাইলে ৬-ডিজিটের OTP পাঠানো হয়েছে।',
                                  style: AppTheme.bnStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: isDark ? Colors.white : const Color(0xFF065F46),
                                  ),
                                ),
                              ),
                              if (_debugOtp != null && _debugOtp!.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                InkWell(
                                  onTap: () {
                                    _otpController.text = _debugOtp!;
                                  },
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'কোড: $_debugOtp',
                                      style: AppTheme.bnStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _expiresLeft > 0 ? 'মেয়াদ: ${_formatSec(_expiresLeft)}' : 'OTP মেয়াদ শেষ হয়েছে',
                            style: AppTheme.bnStyle(
                              fontSize: 12,
                              color: _expiresLeft > 0 ? Colors.grey : Colors.red,
                            ),
                          ),
                          TextButton(
                            onPressed: (_resendLeft > 0 || auth.isLoading) ? null : _sendOtp,
                            child: Text(
                              _resendLeft > 0 ? 'পুনরায় পাঠান (${BnFormatter.toBn(_resendLeft)}s)' : 'পুনরায় OTP পাঠান',
                              style: AppTheme.bnStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: _resendLeft > 0 ? Colors.grey : AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: auth.isLoading ? null : (_otpSent ? _verifyOtpLogin : _sendOtp),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: auth.isLoading
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : Text(
                              _otpSent ? 'ভেরিফাই ও লগইন করুন' : 'OTP পাঠান',
                              style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                    ),
                  ] else ...[
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _pinController,
                      obscureText: _obscurePin,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      style: AppTheme.bnStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      decoration: InputDecoration(
                        labelText: '৪-৬ ডিজিটের গোপন পিন (PIN)',
                        hintText: '••••',
                        counterText: '',
                        prefixIcon: const Icon(Icons.pin_rounded, size: 19),
                        suffixIcon: IconButton(
                          icon: Icon(_obscurePin ? Icons.visibility_off : Icons.visibility, size: 19),
                          onPressed: () => setState(() => _obscurePin = !_obscurePin),
                        ),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) return '৪-৬ ডিজিটের গোপন পিন দিন';
                        final clean = BnFormatter.toEn(val.trim());
                        if (clean.length < 4 || clean.length > 6) return 'পিন ৪ থেকে ৬ ডিজিটের হতে হবে';
                        return null;
                      },
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotPasswordScreen())),
                        child: Text('পিন ভুলে গেছেন?', style: AppTheme.bnStyle(fontSize: 12.5, color: AppColors.primary)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ElevatedButton(
                      onPressed: auth.isLoading ? null : _submitPinLogin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: auth.isLoading
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : Text('পিন দিয়ে লগইন করুন', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
                    ),
                  ],

                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: () {
                      _countdownTimer?.cancel();
                      setState(() {
                        _usePinMode = !_usePinMode;
                        _otpSent = false;
                      });
                    },
                    icon: Icon(_usePinMode ? Icons.sms_outlined : Icons.pin_rounded, size: 17, color: AppColors.primary),
                    label: Text(
                      _usePinMode ? 'পিন ছাড়া OTP দিয়ে লগইন করুন' : 'পুরোনো পিন (PIN) দিয়ে লগইন করুন',
                      style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.primary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  }
}
