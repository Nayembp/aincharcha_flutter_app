import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/widgets/app_dialog.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import 'register_screen.dart';
import 'forgot_password_screen.dart';
import '../main_shell.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneOrEmailController = TextEditingController();
  final _pinController = TextEditingController();
  bool _obscurePin = true;
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _phoneOrEmailController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  void _submitLogin() async {
    if (!_formKey.currentState!.validate()) return;

    final cleanLogin = BnFormatter.toEn(_phoneOrEmailController.text.trim());
    final cleanPin = BnFormatter.toEn(_pinController.text.trim());

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final success = await auth.login(
      loginInput: cleanLogin,
      password: cleanPin,
    );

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
        message: auth.errorMessage ?? 'ভুল মোবাইল নম্বর অথবা ৪ ডিজিটের পিন (PIN)।',
      );
    }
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
                        child: Image.asset(
                          'assets/images/logo.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'আইনচর্চায় স্বাগতম',
                    textAlign: TextAlign.center,
                    style: AppTheme.bnStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'বাংলাদেশ পুলিশ পদোন্নতি ও আইন পরীক্ষার প্রস্তুতি',
                    textAlign: TextAlign.center,
                    style: AppTheme.bnStyle(
                      fontSize: 12,
                      color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Phone Input
                  TextFormField(
                    controller: _phoneOrEmailController,
                    keyboardType: TextInputType.phone,
                    style: AppTheme.bnStyle(fontSize: 13.5),
                    decoration: InputDecoration(
                      labelText: 'মোবাইল নম্বর',
                      hintText: '01XXXXXXXXX',
                      prefixIcon: const Icon(Icons.phone_android_rounded, size: 18),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'মোবাইল নম্বর লিখুন';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // 4-6 Digit Numeric PIN Input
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
                      labelText: '৪-৬ ডিজিটের গোপন পিন (PIN)',
                      hintText: '••••',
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
                      if (val == null || val.trim().isEmpty) {
                        return '৪-৬ ডিজিটের গোপন পিন দিন';
                      }
                      final clean = BnFormatter.toEn(val.trim());
                      if (clean.length < 4 || clean.length > 6) {
                        return 'পিন অবশ্যই ৪ থেকে ৬ ডিজিটের হতে হবে';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 6),

                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotPasswordScreen())),
                      child: Text('পিন ভুলে গেছেন?', style: AppTheme.bnStyle(fontSize: 11.5, color: AppColors.primary)),
                    ),
                  ),
                  const SizedBox(height: 12),

                  ElevatedButton(
                    onPressed: auth.isLoading ? null : _submitLogin,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: auth.isLoading
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : Text('লগইন করুন', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('নতুন শিক্ষার্থী?', style: AppTheme.bnStyle(fontSize: 12.5)),
                      TextButton(
                        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
                        child: Text('নিবন্ধন করুন', style: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.primary)),
                      ),
                    ],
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