import 'package:image_picker/image_picker.dart';
import '../../widgets/app_network_image.dart';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../core/services/device_service.dart';
import '../../core/widgets/app_dialog.dart';
import '../../providers/auth_provider.dart';
import '../../providers/shell_navigation_provider.dart';
import '../../providers/theme_provider.dart';
import '../auth/login_screen.dart';
import '../settings/theme_settings_sheet.dart';
import '../wallet/wallet_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  void _showEditProfileModal(BuildContext context, dynamic user) {
    final nameCtrl = TextEditingController(text: user?.name ?? '');
    final phoneCtrl = TextEditingController(text: user?.phone ?? '');
    final emailCtrl = TextEditingController(text: user?.email ?? '');
    XFile? pickedImage;
    Uint8List? imageBytes;
    bool isSaving = false;
    double uploadProgress = 0.0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final isDark = Provider.of<ThemeProvider>(modalCtx, listen: false).isDarkMode;
          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(modalCtx).size.height * 0.88,
            ),
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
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
                      Text('প্রোফাইল তথ্য ও ছবি পরিবর্তন', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      IconButton(icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => Navigator.pop(modalCtx)),
                    ],
                  ),
                  const Divider(height: 12),

                  // Avatar Pick Section
                  Center(
                    child: Stack(
                      children: [
                        CircleAvatar(
                          radius: 40,
                          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                          child: imageBytes != null
                              ? ClipOval(
                                  child: Image.memory(imageBytes!, width: 80, height: 80, fit: BoxFit.cover),
                                )
                              : (user?.imageUrl != null &&
                                      user!.imageUrl!.isNotEmpty &&
                                      !user.imageUrl!.contains('avatar/user-profile.png'))
                                  ? AppNetworkImage(
                                      imageUrl: user.imageUrl,
                                      width: 80,
                                      height: 80,
                                      isCircle: true,
                                      placeholder: Icon(Icons.person_rounded, size: 42, color: AppColors.primary),
                                      errorWidget: Icon(Icons.person_rounded, size: 42, color: AppColors.primary),
                                    )
                                  : Icon(Icons.person_rounded, size: 42, color: AppColors.primary),
                        ),
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: InkWell(
                            onTap: () async {
                              final picker = ImagePicker();
                              final source = await showDialog<ImageSource>(
                                context: modalCtx,
                                builder: (dlgCtx) => AlertDialog(
                                  title: Text('ছবি নির্বাচন করুন', style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                                  content: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ListTile(
                                        leading: Icon(Icons.photo_library_rounded, color: AppColors.primary),
                                        title: Text('গ্যালারি থেকে বেছে নিন', style: AppTheme.bnStyle(fontSize: 13)),
                                        onTap: () => Navigator.pop(dlgCtx, ImageSource.gallery),
                                      ),
                                      ListTile(
                                        leading: Icon(Icons.camera_alt_rounded, color: AppColors.primary),
                                        title: Text('ক্যামেরা দিয়ে তুলুন', style: AppTheme.bnStyle(fontSize: 13)),
                                        onTap: () => Navigator.pop(dlgCtx, ImageSource.camera),
                                      ),
                                    ],
                                  ),
                                ),
                              );

                              if (source != null) {
                                final photo = await picker.pickImage(source: source, maxWidth: 800, maxHeight: 800, imageQuality: 85);
                                if (photo != null) {
                                  final bytes = await photo.readAsBytes();
                                  setModalState(() {
                                    pickedImage = photo;
                                    imageBytes = bytes;
                                  });
                                }
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.camera_alt_rounded, size: 16, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Name Field
                  TextField(
                    controller: nameCtrl,
                    style: AppTheme.bnStyle(fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'আপনার পূর্ণ নাম',
                      prefixIcon: const Icon(Icons.person_outline_rounded, size: 18),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Phone Field
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    style: AppTheme.bnStyle(fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'মোবাইল নম্বর',
                      prefixIcon: const Icon(Icons.phone_outlined, size: 18),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Email Field
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    style: AppTheme.bnStyle(fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'ইমেইল অ্যাড্রেস (ঐচ্ছিক)',
                      prefixIcon: const Icon(Icons.email_outlined, size: 18),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Submit Button
                  ElevatedButton(
                    onPressed: isSaving
                        ? null
                        : () async {
                            final name = nameCtrl.text.trim();
                            final phone = phoneCtrl.text.trim();
                            if (name.isEmpty || phone.isEmpty) {
                              ScaffoldMessenger.of(modalCtx).showSnackBar(
                                const SnackBar(content: Text('নাম ও মোবাইল নম্বর আবশ্যক')),
                              );
                              return;
                            }
                            setModalState(() {
                              isSaving = true;
                              uploadProgress = 0.0;
                            });
                            try {
                              Response res;
                              if (pickedImage != null && imageBytes != null) {
                                final rawName = pickedImage!.name.trim();
                                final extMatch = RegExp(r'\.(jpe?g|png|webp)$', caseSensitive: false).firstMatch(rawName);
                                final ext = extMatch != null ? extMatch.group(1)!.toLowerCase() : 'jpg';
                                final fileName = rawName.isNotEmpty && extMatch != null ? rawName : 'avatar.$ext';
                                final subType = ext == 'png' ? 'png' : (ext == 'webp' ? 'webp' : 'jpeg');
                                final formData = FormData.fromMap({
                                  'name': name,
                                  'phone': phone,
                                  'email': emailCtrl.text.trim(),
                                  'image': MultipartFile.fromBytes(
                                    imageBytes!,
                                    filename: fileName,
                                    contentType: DioMediaType('image', subType),
                                  ),
                                });
                                res = await ApiClient.dio.post(
                                  '/auth/update-profile',
                                  data: formData,
                                  options: Options(contentType: 'multipart/form-data'),
                                  onSendProgress: (sent, total) {
                                    if (total > 0 && modalCtx.mounted) {
                                      setModalState(() {
                                        uploadProgress = (sent / total).clamp(0.0, 1.0);
                                      });
                                    }
                                  },
                                );
                              } else {
                                res = await ApiClient.dio.post(
                                  '/auth/update-profile',
                                  data: {
                                    'name': name,
                                    'phone': phone,
                                    'email': emailCtrl.text.trim(),
                                  },
                                );
                              }

                              if (res.data['success'] == true) {
                                if (modalCtx.mounted) Navigator.pop(modalCtx);
                                if (context.mounted) {
                                  await Provider.of<AuthProvider>(context, listen: false).fetchProfile();
                                  if (context.mounted) {
                                    AppDialog.showSuccess(context: context, title: 'সফল', message: 'প্রোফাইল তথ্য সফলভাবে আপডেট হয়েছে।');
                                  }
                                }
                              } else {
                                if (modalCtx.mounted) setModalState(() => isSaving = false);
                                if (context.mounted) AppDialog.showError(context: context, title: 'ব্যর্থ হয়েছে', message: res.data['message'] ?? 'প্রোফাইল আপডেট করা যায়নি।');
                              }
                            } on DioException catch (e) {
                              if (modalCtx.mounted) setModalState(() => isSaving = false);
                              String errorMsg = 'প্রোফাইল আপডেট করা যায়নি। তথ্য যাচাই করুন।';
                              if (e.response?.data is Map) {
                                final d = e.response!.data as Map;
                                if (d['errors'] is Map) {
                                  final errMap = d['errors'] as Map;
                                  final firstVal = errMap.values.firstOrNull;
                                  if (firstVal is List && firstVal.isNotEmpty) {
                                    errorMsg = firstVal.first.toString();
                                  } else if (firstVal != null) {
                                    errorMsg = firstVal.toString();
                                  }
                                } else if (d['message'] != null && d['message'].toString().isNotEmpty) {
                                  errorMsg = d['message'].toString();
                                }
                              }
                              if (context.mounted) {
                                AppDialog.showError(context: context, title: 'ব্যর্থ হয়েছে', message: errorMsg);
                              }
                            } catch (e) {
                              if (modalCtx.mounted) setModalState(() => isSaving = false);
                              if (context.mounted) AppDialog.showError(context: context, title: 'ব্যর্থ হয়েছে', message: 'প্রোফাইল আপডেট করা যায়নি।');
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    child: Text(
                      isSaving
                          ? (uploadProgress > 0 && uploadProgress < 1.0
                              ? 'আপলোড হচ্ছে ${(uploadProgress * 100).toInt()}%...'
                              : 'সংরক্ষণ হচ্ছে...')
                          : 'তথ্য সংরক্ষণ করুন',
                      style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  ),
                  if (isSaving && uploadProgress > 0) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: uploadProgress,
                        backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                        valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                        minHeight: 4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showChangePasswordModal(BuildContext context) {
    final oldPassCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();
    bool isSaving = false;
    bool obscureOld = true;
    bool obscureNew = true;
    bool obscureConfirm = true;
    String? modalError;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final isDark = Provider.of<ThemeProvider>(modalCtx, listen: false).isDarkMode;
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 550,
                maxHeight: MediaQuery.of(modalCtx).size.height * 0.90,
              ),
              child: Container(
                padding: EdgeInsets.only(
                  left: 20,
                  right: 20,
                  top: 18,
                  bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
                ),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.25),
                      blurRadius: 20,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF059669).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.lock_reset_rounded, color: Color(0xFF059669), size: 20),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                "পাসওয়ার্ড বা পিন পরিবর্তন",
                                style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 20),
                            onPressed: () => Navigator.pop(modalCtx),
                          ),
                        ],
                      ),
                      const Divider(height: 16),
                      const SizedBox(height: 4),

                      if (modalError != null) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline_rounded, color: Colors.red, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  modalError!,
                                  style: AppTheme.bnStyle(fontSize: 12, color: Colors.red.shade900),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      TextField(
                        controller: oldPassCtrl,
                        obscureText: obscureOld,
                        maxLength: 32,
                        style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        decoration: InputDecoration(
                          counterText: "",
                          labelText: "বর্তমান পাসওয়ার্ড বা পিন *",
                          labelStyle: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569)),
                          hintText: "বর্তমান পাসওয়ার্ড বা পিন লিখুন",
                          hintStyle: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
                          filled: true,
                          fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          suffixIcon: IconButton(
                            icon: Icon(obscureOld ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
                            onPressed: () => setModalState(() => obscureOld = !obscureOld),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1), width: 1.2),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Color(0xFF059669), width: 1.8),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      TextField(
                        controller: newPassCtrl,
                        obscureText: obscureNew,
                        maxLength: 32,
                        style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        decoration: InputDecoration(
                          counterText: "",
                          labelText: "নতুন পাসওয়ার্ড বা পিন (কমপক্ষে ৪ অক্ষর/ডিজিট) *",
                          labelStyle: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569)),
                          hintText: "নতুন পাসওয়ার্ড বা পিন লিখুন",
                          hintStyle: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
                          filled: true,
                          fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          suffixIcon: IconButton(
                            icon: Icon(obscureNew ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
                            onPressed: () => setModalState(() => obscureNew = !obscureNew),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1), width: 1.2),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Color(0xFF059669), width: 1.8),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      TextField(
                        controller: confirmPassCtrl,
                        obscureText: obscureConfirm,
                        maxLength: 32,
                        style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        decoration: InputDecoration(
                          counterText: "",
                          labelText: "নতুন পাসওয়ার্ড বা পিন নিশ্চিত করুন *",
                          labelStyle: AppTheme.bnStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569)),
                          hintText: "নতুন পাসওয়ার্ড পুনরায় লিখুন",
                          hintStyle: AppTheme.bnStyle(fontSize: 12, color: Colors.grey),
                          filled: true,
                          fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          suffixIcon: IconButton(
                            icon: Icon(obscureConfirm ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
                            onPressed: () => setModalState(() => obscureConfirm = !obscureConfirm),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1), width: 1.2),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(color: Color(0xFF059669), width: 1.8),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      ElevatedButton(
                        onPressed: isSaving
                            ? null
                            : () async {
                                final oldP = oldPassCtrl.text.trim();
                                final newP = newPassCtrl.text.trim();
                                final confP = confirmPassCtrl.text.trim();

                                if (oldP.isEmpty) {
                                  setModalState(() => modalError = "বর্তমান পাসওয়ার্ড বা পিন প্রদান করুন");
                                  return;
                                }
                                if (newP.length < 4) {
                                  setModalState(() => modalError = "নতুন পাসওয়ার্ড বা পিন কমপক্ষে ৪ অক্ষরের হতে হবে");
                                  return;
                                }
                                if (newP != confP) {
                                  setModalState(() => modalError = "নতুন পাসওয়ার্ড দুটি মেলেনি");
                                  return;
                                }

                                setModalState(() {
                                  isSaving = true;
                                  modalError = null;
                                });
                                try {
                                  final res = await ApiClient.dio.post(
                                    "/auth/reset-password",
                                    data: {
                                      "current_password": oldP,
                                      "current_pin": oldP,
                                      "old_password": oldP,
                                      "new_password": newP,
                                      "new_pin": newP,
                                      "password": newP,
                                      "password_confirmation": confP,
                                    },
                                  );
                                  if (res.data["success"] == true) {
                                    if (modalCtx.mounted) Navigator.pop(modalCtx);
                                    if (context.mounted) {
                                      AppDialog.showSuccess(context: context, title: "সফল", message: "পাসওয়ার্ড বা পিন সফলভাবে পরিবর্তন হয়েছে।");
                                    }
                                  } else {
                                    final msg = res.data["message"] ?? "পাসওয়ার্ড পরিবর্তন ব্যর্থ হয়েছে।";
                                    if (modalCtx.mounted) setModalState(() { isSaving = false; modalError = msg; });
                                  }
                                } on DioException catch (e) {
                                  final msg = e.response?.data["message"] ?? "পাসওয়ার্ড পরিবর্তন ব্যর্থ হয়েছে। বর্তমান পাসওয়ার্ড বা পিন সঠিক কিনা পরীক্ষা করুন।";
                                  if (modalCtx.mounted) setModalState(() { isSaving = false; modalError = msg; });
                                } catch (_) {
                                  if (modalCtx.mounted) setModalState(() { isSaving = false; modalError = "পাসওয়ার্ড পরিবর্তন ব্যর্থ হয়েছে।"; });
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text(
                          isSaving ? "পরিবর্তন হচ্ছে..." : "পাসওয়ার্ড বা পিন পরিবর্তন করুন",
                          style: AppTheme.bnStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final nav = Provider.of<ShellNavigationProvider>(context, listen: false);
    final isDark = themeProvider.isDarkMode;
    final user = auth.user;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        children: [
          // User Profile Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.primary,
                  child: (user?.imageUrl != null &&
                          user!.imageUrl!.isNotEmpty &&
                          !user.imageUrl!.contains('avatar/user-profile.png'))
                      ? AppNetworkImage(
                          imageUrl: user.imageUrl,
                          width: 52,
                          height: 52,
                          isCircle: true,
                          placeholder: const Icon(Icons.person_rounded, size: 30, color: Colors.white),
                          errorWidget: const Icon(Icons.person_rounded, size: 30, color: Colors.white),
                        )
                      : const Icon(Icons.person_rounded, size: 30, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                        Text(user?.name ?? 'শিক্ষার্থী', style: AppTheme.bnStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 2),
                      Text(user?.phone ?? '', style: AppTheme.bnStyle(fontSize: 12, color: Colors.grey)),
                      if (user?.email != null && user!.email!.isNotEmpty)
                        Text(user.email!, style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.edit_note_rounded, size: 24, color: AppColors.primary),
                        tooltip: 'প্রোফাইল এডিট',
                  onPressed: () => _showEditProfileModal(context, user),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Wallet Card (Clickable to Tab 2 canonical WalletScreen)
          InkWell(
            onTap: () => nav.pushSubPage(const WalletScreen(), title: 'ওয়ালেট ও রিচার্জ'),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F766E), Color(0xFF042F2E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(color: const Color(0xFF0F766E).withValues(alpha: 0.25), blurRadius: 8, offset: const Offset(0, 3)),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('আমার ওয়ালেট ব্যালেন্স (হিস্টোরি দেখতে ট্যাপ করুন)', style: AppTheme.bnStyle(fontSize: 11.5, color: Colors.white70)),
                        const SizedBox(height: 2),
                        Text(
                          '৳ ${BnFormatter.toBn(user?.walletBalance ?? 0)}',
                          style: AppTheme.bnStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => nav.pushSubPage(const WalletScreen(), title: 'ওয়ালেট ও রিচার্জ'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF0F766E),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.account_balance_wallet_rounded, size: 16, color: Color(0xFF0F766E)),
                    label: Text('ওয়ালেটে যান', style: AppTheme.bnStyle(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF0F766E))),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Settings Section
          Material(
            color: isDark ? AppColors.darkSurface : Colors.white,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.edit_note_rounded, size: 22, color: AppColors.primary),
                  title: Text('প্রোফাইল তথ্য এডিট করুন', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => _showEditProfileModal(context, user),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.palette_rounded, size: 22, color: AppColors.primary),
                  title: Text('অ্যাপ সেটিংস ও থিম কালার', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  subtitle: Text('১ ক্লিকে অ্যাপের রঙ পরিবর্তন', style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey)),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => ThemeSettingsSheet.show(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.lock_reset_rounded, size: 22, color: Color(0xFF059669)),
                  title: Text('পাসওয়ার্ড বা পিন পরিবর্তন', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  subtitle: Text('পাসওয়ার্ড বা ৪-৬ ডিজিট পিন পরিবর্তন করুন', style: AppTheme.bnStyle(fontSize: 10.5, color: Colors.grey)),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => _showChangePasswordModal(context),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined, size: 22),
                  title: Text('ডার্ক মোড', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  value: isDark,
                  onChanged: (val) => themeProvider.toggleTheme(),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.phonelink_lock_rounded, size: 22, color: AppColors.primary),
                  title: Text('ডিভাইস বাইন্ডিং স্ট্যাটাস', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  subtitle: FutureBuilder<String>(
                    future: DeviceService.getDeviceModel(),
                    builder: (ctx, snap) => Text(snap.data ?? 'লোড হচ্ছে...', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                  ),
                  trailing: const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 18),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.logout_rounded, color: AppColors.error, size: 22),
                  title: Text('লগআউট', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.error)),
                  onTap: () async {
                    await auth.logout();
                    if (context.mounted) {
                      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_forever_rounded, color: Colors.redAccent, size: 22),
                  title: Text('অ্যাকাউন্ট ডিলিট করুন', style: AppTheme.bnStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.redAccent)),
                  subtitle: Text('স্থায়ীভাবে আপনার অ্যাকাউন্ট ও তথ্য মুছে ফেলুন', style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey)),
                  onTap: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (dCtx) => AlertDialog(
                        title: Text('অ্যাকাউন্ট ডিলিট নিশ্চিতকরণ', style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        content: Text(
                          'আপনি কি নিশ্চিতভাবে আপনার অ্যাকাউন্ট স্থায়ীভাবে ডিলিট করতে চান? নিরাপত্তার জন্য আপনার মোবাইল নম্বরে একটি ৬-ডিজিটের OTP পাঠানো হবে।',
                          style: AppTheme.bnStyle(fontSize: 13),
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(dCtx, false), child: Text('বাতিল', style: AppTheme.bnStyle())),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(dCtx, true),
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                            child: Text('OTP পাঠান', style: AppTheme.bnStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    );
                    if (confirm != true || !context.mounted) return;

                    final otpRes = await auth.sendDeleteAccountOtp();
                    if (!context.mounted) return;
                    if (otpRes['success'] != true) {
                      AppDialog.showError(
                        context: context,
                        title: 'OTP পাঠানো যায়নি',
                        message: otpRes['message']?.toString() ?? 'পুনরায় চেষ্টা করুন।',
                      );
                      return;
                    }

                    final otpCtrl = TextEditingController();
                    bool isSubmitting = false;
                    String? inlineErr;
                    String? statusMsg = otpRes['message']?.toString();
                    String? debugOtp = otpRes['debug_otp']?.toString();

                    final deleted = await showDialog<bool>(
                      context: context,
                      barrierDismissible: false,
                      builder: (dCtx) => StatefulBuilder(
                        builder: (sCtx, setDState) => AlertDialog(
                          title: Text('OTP যাচাই করুন', style: AppTheme.bnStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                          content: AutofillGroup(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextField(
                                  controller: otpCtrl,
                                  keyboardType: TextInputType.number,
                                  maxLength: 6,
                                  autofillHints: const [AutofillHints.oneTimeCode],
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
                                    errorText: inlineErr,
                                  ),
                                ),
                                if (statusMsg != null || (debugOtp != null && debugOtp!.isNotEmpty)) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF00C369).withValues(alpha: 0.10),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: const Color(0xFF00C369).withValues(alpha: 0.35), width: 0.8),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.verified_user_rounded, size: 14, color: Color(0xFF00C369)),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            statusMsg ?? 'আপনার মোবাইলে OTP পাঠানো হয়েছে।',
                                            style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                          ),
                                        ),
                                        if (debugOtp != null && debugOtp!.isNotEmpty)
                                          InkWell(
                                            onTap: () => otpCtrl.text = debugOtp!,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: AppColors.primary,
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                'কোড: $debugOtp',
                                                style: AppTheme.bnStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: isSubmitting
                                        ? null
                                        : () async {
                                            final r = await auth.sendDeleteAccountOtp();
                                            if (sCtx.mounted) {
                                              setDState(() {
                                                statusMsg = r['message']?.toString();
                                                debugOtp = r['debug_otp']?.toString();
                                                inlineErr = r['success'] == true ? null : r['message']?.toString();
                                              });
                                            }
                                          },
                                    child: Text('পুনরায় OTP পাঠান', style: AppTheme.bnStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.primary)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: isSubmitting ? null : () => Navigator.pop(dCtx, false),
                              child: Text('বাতিল', style: AppTheme.bnStyle()),
                            ),
                            ElevatedButton(
                              onPressed: isSubmitting
                                  ? null
                                  : () async {
                                      final clean = BnFormatter.toEn(otpCtrl.text.trim());
                                      if (clean.length < 4) {
                                        setDState(() => inlineErr = '৬-ডিজিটের OTP কোড লিখুন');
                                        return;
                                      }
                                      setDState(() {
                                        isSubmitting = true;
                                        inlineErr = null;
                                      });
                                      final res = await auth.deleteAccount(otp: clean);
                                      if (!dCtx.mounted) return;
                                      if (res['success'] == true) {
                                        TextInput.finishAutofillContext();
                                        Navigator.pop(dCtx, true);
                                      } else {
                                        setDState(() {
                                          isSubmitting = false;
                                          inlineErr = res['message']?.toString() ?? 'ভুল OTP কোড।';
                                        });
                                      }
                                    },
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                              child: isSubmitting
                                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                  : Text('ভেরিফাই ও ডিলিট', style: AppTheme.bnStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                      ),
                    );
                    otpCtrl.dispose();

                    if (deleted == true && context.mounted) {
                      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const LoginScreen()), (route) => false);
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
