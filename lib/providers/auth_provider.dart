import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import '../core/api/api_client.dart';
import '../core/api/api_endpoints.dart';
import '../core/services/storage_service.dart';
import '../core/services/device_service.dart';
import '../models/user_model.dart';
import '../core/utils/bn_formatter.dart';
import '../core/services/notification_service.dart';

class AuthProvider extends ChangeNotifier {
  UserModel? _user;
  String? _token;
  bool _isLoading = false;
  String? _errorMessage;
  String? _deviceMismatchWarning;
  int _unreadNoticesCount = 0;

  UserModel? get user => _user;
  String? get token => _token;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _token != null && _user != null;
  String? get errorMessage => _errorMessage;
  String? get deviceMismatchWarning => _deviceMismatchWarning;
  int get unreadNoticesCount => _unreadNoticesCount;

  void clearUnreadNotices() {
    _unreadNoticesCount = 0;
    notifyListeners();
  }

  AuthProvider() {
    _initAuth();
  }

  Future<void> _initAuth() async {
    _token = StorageService.getToken();
    final userMap = StorageService.getUser();
    if (userMap != null) {
      _user = UserModel.fromJson(userMap);
    }

    // Set callback for single-device 401 interception
    ApiClient.onDeviceMismatch = (reason) {
      _deviceMismatchWarning = reason;
      _token = null;
      _user = null;
      notifyListeners();
    };

    if (_token != null) {
      // Validate session with server and check single-device status
      await fetchProfile();
    }

    notifyListeners();
  }

  void clearDeviceMismatchWarning() {
    _deviceMismatchWarning = null;
    notifyListeners();
  }

  Future<bool> login({required String loginInput, required String password}) async {
    _isLoading = true;
    _errorMessage = null;
    _deviceMismatchWarning = null;
    notifyListeners();

    final cleanLogin = BnFormatter.toEn(loginInput.trim());
    final cleanPin = BnFormatter.toEn(password.trim());

    try {
      final response = await ApiClient.dio.post(
        ApiEndpoints.login,
        data: {
          'login': cleanLogin,
          'phone': cleanLogin,
          'password': cleanPin,
          'pin': cleanPin,
          'device_uuid': DeviceService.deviceUuid,
          'device_model': DeviceService.deviceModel,
        },
      );

      if (response.data['success'] == true) {
        final tempUser = UserModel.fromJson(response.data['user']);

        // Client-side Student Role Enforcement (legacy accounts may have role='user' or empty)
        if (tempUser.role == 'teacher' || tempUser.role == 'admin' || tempUser.role == 'super_admin') {
          String roleLabel = tempUser.role == 'teacher' ? 'শিক্ষক (Teacher)' : 'এডমিন (Admin)';
          _errorMessage = 'আপনি একজন $roleLabel। মোবাইল অ্যাপটি শুধুমাত্র শিক্ষার্থীদের (Students) ব্যবহারের জন্য।';
          _token = null;
          _user = null;
          _isLoading = false;
          notifyListeners();
          return false;
        }

        _token = response.data['token'];
        _user = tempUser;

        await StorageService.saveToken(_token!);
        await StorageService.saveUser(_user!.toJson());
        NotificationService.syncFcmTokenToServer();

        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _errorMessage = response.data['message'] ?? 'লগইন ব্যর্থ হয়েছে।';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } on DioException catch (e) {
      String msg = 'নেটওয়ার্ক সমস্যা অথবা ভুল তথ্য।';
      if (e.response?.data is Map) {
        final data = e.response!.data as Map;
        if (data['message'] != null && data['message'].toString().isNotEmpty) {
          msg = data['message'].toString();
        }
      }
      _errorMessage = msg;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'একটি অপ্রত্যাশিত সমস্যা দেখা দিয়েছে।';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String name,
    required String phone,
    String? email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final cleanPhone = BnFormatter.toEn(phone.trim());
    final cleanPin = BnFormatter.toEn(password.trim());

    try {
      final response = await ApiClient.dio.post(
        ApiEndpoints.register,
        data: {
          'name': name.trim(),
          'phone': cleanPhone,
          'email': (email != null && email.trim().isNotEmpty) ? email.trim() : null,
          'password': cleanPin,
          'pin': cleanPin,
          'device_uuid': DeviceService.deviceUuid,
          'device_model': DeviceService.deviceModel,
        },
      );

      if (response.data['success'] == true) {
        _token = response.data['token'];
        _user = UserModel.fromJson(response.data['user']);

        await StorageService.saveToken(_token!);
        await StorageService.saveUser(_user!.toJson());
        NotificationService.syncFcmTokenToServer();

        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _errorMessage = response.data['message'] ?? 'নিবন্ধন ব্যর্থ হয়েছে।';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } on DioException catch (e) {
      String msg = 'নিবন্ধন ব্যর্থ হয়েছে। তথ্য যাচাই করুন।';
      if (e.response?.data is Map) {
        final data = e.response!.data as Map;
        if (data['errors'] is Map) {
          final errors = data['errors'] as Map;
          final firstList = errors.values.firstOrNull;
          if (firstList is List && firstList.isNotEmpty) {
            msg = firstList.first.toString();
          } else if (data['message'] != null) {
            msg = data['message'].toString();
          }
        } else if (data['message'] != null && data['message'].toString().isNotEmpty) {
          msg = data['message'].toString();
        }
      } else if (e.message != null && e.message!.isNotEmpty) {
        msg = e.message!;
      }
      _errorMessage = msg;
      _isLoading = false;
      notifyListeners();
      return false;
    } catch (_) {
      _errorMessage = 'নিবন্ধন সম্পন্ন করা যায়নি।';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

    Future<void> checkAuth() => fetchProfile();

  Future<void> fetchProfile() async {
    try {
      final oldBalance = _user?.walletBalance ?? 0.0;
      final response = await ApiClient.dio.get(ApiEndpoints.user);
      if (response.data['success'] == true) {
        _user = UserModel.fromJson(response.data['user']);

        if (_user!.role != 'student') {
          await logout();
          return;
        }

        await StorageService.saveUser(_user!.toJson());
        notifyListeners();

        final newBalance = _user?.walletBalance ?? 0.0;
        if (newBalance > oldBalance && oldBalance > 0) {
          final diff = newBalance - oldBalance;
          NotificationService.showNotification(
            id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
            title: 'ওয়ালেট ব্যালেন্স রিচার্জ সফল!',
            body: 'আপনার ওয়ালেটে ৳${BnFormatter.toBn(diff)} যোগ করা হয়েছে। বর্তমান ব্যালেন্স ৳${BnFormatter.toBn(newBalance)}।',
          );
        }

        // Silently fetch unread notices count & sync FCM token
        fetchUnreadNoticesCount();
        NotificationService.syncFcmTokenToServer();
      }
    } catch (_) {
      // Handled by Dio interceptor if 401
    }
  }

  Future<void> fetchUnreadNoticesCount() async {
    try {
      final res = await ApiClient.dio.get('/student/unread-notices');
      if (res.data['success'] == true) {
        _unreadNoticesCount = (res.data['unread_count'] as num?)?.toInt() ?? 0;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<bool> resetPassword({String? currentPassword, required String newPassword}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await ApiClient.dio.post(
        ApiEndpoints.resetPassword,
        data: {
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );
      _isLoading = false;
      notifyListeners();
      return response.data['success'] == true;
    } on DioException catch (e) {
      _errorMessage = e.response?.data['message'] ?? 'পাসওয়ার্ড পরিবর্তন ব্যর্থ হয়েছে।';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<Map<String, dynamic>> forgotPin({required String phoneOrEmail}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final cleanInput = BnFormatter.toEn(phoneOrEmail.trim());
      final res = await ApiClient.dio.post(
        '/auth/forgot-pin',
        data: {'phone': cleanInput, 'email': cleanInput, 'login': cleanInput},
      );
      _isLoading = false;
      notifyListeners();
      return {
        'success': res.data['success'] == true,
        'message': res.data['message'] ?? 'ওটিপি কোড পাঠানো হয়েছে।',
        'user_id': res.data['user_id'],
        'target': res.data['target'] ?? cleanInput,
        'has_otp': res.data['has_otp'] == true,
      };
    } on DioException catch (e) {
      _isLoading = false;
      final msg = e.response?.data['message'] ?? 'অ্যাকাউন্ট ভেরিফিকেশন ব্যর্থ হয়েছে। নম্বর সঠিক কিনা যাচাই করুন।';
      _errorMessage = msg;
      notifyListeners();
      return {'success': false, 'message': msg};
    } catch (_) {
      _isLoading = false;
      _errorMessage = 'সার্ভারে সংযোগ করা সম্ভব হয়নি।';
      notifyListeners();
      return {'success': false, 'message': 'সার্ভারে সংযোগ করা সম্ভব হয়নি।'};
    }
  }

  Future<Map<String, dynamic>> verifyPinOtp({required int userId, required String otp}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final cleanOtp = BnFormatter.toEn(otp.trim());
      final res = await ApiClient.dio.post(
        '/auth/verify-otp',
        data: {'user_id': userId, 'otp': cleanOtp},
      );
      _isLoading = false;
      notifyListeners();
      return {
        'success': res.data['success'] == true,
        'message': res.data['message'] ?? 'ওটিপি যাচাই সফল হয়েছে!',
        'reset_token': res.data['reset_token'],
      };
    } on DioException catch (e) {
      _isLoading = false;
      final msg = e.response?.data['message'] ?? 'ভুল অথবা মেয়াদোত্তীর্ণ ওটিপি কোড।';
      _errorMessage = msg;
      notifyListeners();
      return {'success': false, 'message': msg};
    } catch (_) {
      _isLoading = false;
      _errorMessage = 'ওটিপি যাচাই সম্পন্ন করা যায়নি।';
      notifyListeners();
      return {'success': false, 'message': 'ওটিপি যাচাই সম্পন্ন করা যায়নি।'};
    }
  }

  Future<Map<String, dynamic>> resetForgottenPin({
    required int userId,
    required String resetToken,
    required String newPin,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final cleanPin = BnFormatter.toEn(newPin.trim());
      final res = await ApiClient.dio.post(
        '/auth/reset-forgotten-pin',
        data: {
          'user_id': userId,
          'reset_token': resetToken,
          'new_pin': cleanPin,
          'pin': cleanPin,
        },
      );

      if (res.data['success'] == true) {
        if (res.data['token'] != null && res.data['user'] != null) {
          _token = res.data['token'];
          _user = UserModel.fromJson(res.data['user']);
          await StorageService.saveToken(_token!);
          await StorageService.saveUser(_user!.toJson());
        }
        _isLoading = false;
        notifyListeners();
        return {'success': true, 'message': res.data['message'] ?? 'পিন সফলভাবে সংরক্ষিত হয়েছে!'};
      } else {
        _isLoading = false;
        final msg = res.data['message'] ?? 'পিন সংরক্ষণ ব্যর্থ হয়েছে।';
        _errorMessage = msg;
        notifyListeners();
        return {'success': false, 'message': msg};
      }
    } on DioException catch (e) {
      _isLoading = false;
      final msg = e.response?.data['message'] ?? 'পিন রিসেট ব্যর্থ হয়েছে।';
      _errorMessage = msg;
      notifyListeners();
      return {'success': false, 'message': msg};
    } catch (_) {
      _isLoading = false;
      _errorMessage = 'পিন পরিবর্তন সম্পন্ন করা যায়নি।';
      notifyListeners();
      return {'success': false, 'message': 'পিন পরিবর্তন সম্পন্ন করা যায়নি।'};
    }
  }

  Future<Map<String, dynamic>> sendLoginOtp({required String phone}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final cleanPhone = BnFormatter.toEn(phone.trim());
      final res = await ApiClient.dio.post(
        '/auth/send-login-otp',
        data: {'phone': cleanPhone},
      );
      _isLoading = false;
      notifyListeners();
      return {
        'success': res.data['success'] == true,
        'is_new_user': res.data['is_new_user'] == true,
        'message': res.data['message'] ?? 'OTP পাঠানো হয়েছে।',
        'expires_in_seconds': res.data['expires_in_seconds'] ?? 300,
        'resend_in_seconds': res.data['resend_in_seconds'] ?? 60,
        'debug_otp': res.data['debug_otp'],
      };
    } on DioException catch (e) {
      _isLoading = false;
      final data = e.response?.data;
      final msg = (data is Map && data['message'] != null)
          ? data['message'].toString()
          : 'OTP পাঠানো যায়নি। নম্বর যাচাই করুন।';
      _errorMessage = msg;
      notifyListeners();
      return {
        'success': false,
        'message': msg,
        'resend_in_seconds': (data is Map ? data['resend_in_seconds'] : null),
      };
    } catch (_) {
      _isLoading = false;
      _errorMessage = 'সার্ভারে সংযোগ করা যায়নি।';
      notifyListeners();
      return {'success': false, 'message': 'সার্ভারে সংযোগ করা যায়নি।'};
    }
  }

  Future<bool> verifyLoginOtp({
    required String phone,
    required String otp,
    String? name,
    String? pin,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _deviceMismatchWarning = null;
    notifyListeners();

    try {
      final cleanPhone = BnFormatter.toEn(phone.trim());
      final cleanOtp = BnFormatter.toEn(otp.trim());
      final res = await ApiClient.dio.post(
        '/auth/verify-login-otp',
        data: {
          'phone': cleanPhone,
          'otp': cleanOtp,
          if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
          if (pin != null && pin.trim().isNotEmpty) 'pin': BnFormatter.toEn(pin.trim()),
          'device_uuid': DeviceService.deviceUuid,
          'device_model': DeviceService.deviceModel,
        },
      );

      if (res.data['success'] == true) {
        final tempUser = UserModel.fromJson(res.data['user']);
        if (tempUser.role == 'teacher' || tempUser.role == 'admin' || tempUser.role == 'super_admin') {
          _errorMessage = 'আপনি একজন শিক্ষক/এডমিন। মোবাইল অ্যাপটি শুধুমাত্র শিক্ষার্থীদের ব্যবহারের জন্য।';
          _token = null;
          _user = null;
          _isLoading = false;
          notifyListeners();
          return false;
        }
        _token = res.data['token'];
        _user = tempUser;
        await StorageService.saveToken(_token!);
        await StorageService.saveUser(_user!.toJson());
        NotificationService.syncFcmTokenToServer();
        _isLoading = false;
        notifyListeners();
        return true;
      }
      _errorMessage = res.data['message'] ?? 'OTP যাচাই ব্যর্থ হয়েছে।';
      _isLoading = false;
      notifyListeners();
      return false;
    } on DioException catch (e) {
      _isLoading = false;
      final data = e.response?.data;
      _errorMessage = (data is Map && data['message'] != null)
          ? data['message'].toString()
          : 'ভুল অথবা মেয়াদোত্তীর্ণ ওটিপি কোড।';
      notifyListeners();
      return false;
    } catch (_) {
      _isLoading = false;
      _errorMessage = 'সার্ভারে সংযোগ করা যায়নি।';
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    _deviceMismatchWarning = null;
    try {
      await ApiClient.dio.post(ApiEndpoints.logout);
    } catch (_) {}

    await StorageService.clearAuth();
    _token = null;
    _user = null;
    _deviceMismatchWarning = null;
    notifyListeners();
  }

  Future<Map<String, dynamic>> sendDeleteAccountOtp() async {
    try {
      final res = await ApiClient.dio.post('/auth/delete-account/send-otp');
      if (res.data is Map) {
        return Map<String, dynamic>.from(res.data as Map);
      }
      return {'success': false, 'message': 'OTP পাঠানো যায়নি।'};
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is Map && data['message'] != null) {
        return {
          'success': false,
          'message': data['message'].toString(),
          'resend_in_seconds': data['resend_in_seconds'],
        };
      }
      return {'success': false, 'message': 'নেটওয়ার্ক সমস্যার কারণে OTP পাঠানো যায়নি।'};
    } catch (_) {
      return {'success': false, 'message': 'নেটওয়ার্ক সমস্যার কারণে OTP পাঠানো যায়নি।'};
    }
  }

  Future<Map<String, dynamic>> deleteAccount({required String otp}) async {
    try {
      final cleanOtp = BnFormatter.toEn(otp.trim());
      final res = await ApiClient.dio.post('/auth/delete-account', data: {'otp': cleanOtp});
      if (res.data is Map && res.data['success'] == true) {
        await StorageService.clearAuth();
        _token = null;
        _user = null;
        _deviceMismatchWarning = null;
        notifyListeners();
        return {'success': true, 'message': res.data['message'] ?? 'অ্যাকাউন্ট ডিলিট সম্পন্ন হয়েছে।'};
      }
      return {'success': false, 'message': res.data['message'] ?? 'অ্যাকাউন্ট ডিলিট করা যায়নি।'};
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is Map && data['message'] != null) {
        return {'success': false, 'message': data['message'].toString()};
      }
      return {'success': false, 'message': 'নেটওয়ার্ক সমস্যার কারণে অ্যাকাউন্ট ডিলিট করা যায়নি।'};
    } catch (e) {
      return {'success': false, 'message': 'নেটওয়ার্ক সমস্যার কারণে অ্যাকাউন্ট ডিলিট করা যায়নি।'};
    }
  }
}