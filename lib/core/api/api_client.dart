import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../services/storage_service.dart';
import '../services/device_service.dart';
import 'api_endpoints.dart';

class ApiClient {
  static late final Dio dio;
  static bool isOffline = false;
  static bool isAppForeground = true;
  static bool _isCheckingConnectivity = false;
  static DateTime? _lastOfflineNoticeAt;
  static DateTime? _lastOnlineActivityAt;
  static Timer? _recoveryTimer;
  static Timer? _idleProbeTimer;
  static Function(String reason)? onDeviceMismatch;
  static Function(String message)? onNetworkOffline;
  static Function(String message)? onConnectionRestored;

  static void init() {
    dio = Dio(
      BaseOptions(
        baseUrl: ApiEndpoints.baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'User-Agent': 'AincharchaApp/1.0.0 (Android; Mobile; com.aincharcha.app)',
          'X-Requested-With': 'com.aincharcha.app',
          'X-App-Platform': 'Android',
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.data is FormData) {
            options.headers.remove('Content-Type');
            options.contentType = null;
          }
          options.extra['req_start'] = DateTime.now().millisecondsSinceEpoch;
          final base = ApiEndpoints.baseUrl.endsWith('/')
              ? ApiEndpoints.baseUrl
              : '${ApiEndpoints.baseUrl}/';
          options.baseUrl = base;
          if (options.path.startsWith('/')) {
            options.path = options.path.substring(1);
          }
          final token = StorageService.getToken();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          // Attach Single Device UUID header
          options.headers['X-Device-UUID'] = DeviceService.deviceUuid;
          if (options.data is FormData) {
            options.headers.remove('Content-Type');
            options.contentType = 'multipart/form-data';
          }
          debugPrint('🌐 [REQ] ${options.method} /${options.path}');
          return handler.next(options);
        },
        onResponse: (response, handler) {
          final start = response.requestOptions.extra['req_start'] as int?;
          final ms = start != null ? DateTime.now().millisecondsSinceEpoch - start : -1;
          final delayWarn = ms > 1200 ? ' ⚠️ DELAY (${ms}ms)' : ' (${ms}ms)';
          debugPrint('✅ [RES] ${response.statusCode} /${response.requestOptions.path}$delayWarn');

          _lastOnlineActivityAt = DateTime.now();
          if (isOffline) {
            _markOnline();
          }
          return handler.next(response);
        },
        onError: (DioException e, handler) {
          final start = e.requestOptions.extra['req_start'] as int?;
          final ms = start != null ? DateTime.now().millisecondsSinceEpoch - start : -1;
          debugPrint('❌ [ERR] ${e.response?.statusCode ?? e.type} /${e.requestOptions.path} (${ms}ms) -> ${e.response?.data ?? e.message}');

          final isNetworkFailure =
              e.type == DioExceptionType.connectionError ||
              e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.sendTimeout ||
              e.type == DioExceptionType.receiveTimeout ||
              (e.type == DioExceptionType.unknown &&
                  (e.error is SocketException ||
                      e.error is HandshakeException ||
                      e.error is HttpException));

          if (isNetworkFailure && !isOffline && !_isCheckingConnectivity) {
            checkConnectivityNow();
          }

          // Check for Single Device Mismatch / Invalidated Session (401 Unauthorized)
          if (e.response?.statusCode == 401) {
            final path = e.requestOptions.path;
            final isAuthRoute = path.contains('/auth/login') ||
                                path.contains('/auth/register') ||
                                path.contains('/auth/logout');
            if (!isAuthRoute) {
              final data = e.response?.data;
              if (data is Map && data['code'] == 'DEVICE_MISMATCH') {
                final reason = data['message']?.toString() ?? 'অন্য ডিভাইসে লগইন করার কারণে এই ডিভাইস থেকে লগআউট করা হয়েছে। পুনরায় লগইন করুন।';
                StorageService.clearAuth();
                onDeviceMismatch?.call(reason);
              }
            }
          }
          return handler.next(e);
        },
      ),
    );

    if (!kIsWeb) {
      _idleProbeTimer?.cancel();
      _idleProbeTimer = Timer.periodic(const Duration(seconds: 8), (_) {
        if (!isAppForeground || isOffline || _isCheckingConnectivity) return;
        final last = _lastOnlineActivityAt;
        if (last == null || DateTime.now().difference(last).inSeconds >= 8) {
          checkConnectivityNow();
        }
      });
    }
  }

  static void setAppForeground(bool inForeground) {
    isAppForeground = inForeground;
    if (inForeground) {
      checkConnectivityNow().then((online) {
        if (!online && isAppForeground && isOffline && (_recoveryTimer == null || !_recoveryTimer!.isActive)) {
          _startRecoveryPolling();
        }
      });
    } else {
      _recoveryTimer?.cancel();
      _recoveryTimer = null;
    }
  }

  /// Real TCP reachability check (bypasses stale OS DNS cache on Android).
  static Future<bool> hasInternetAccess() async {
    if (kIsWeb) return !isOffline;
    try {
      final socket = await Socket.connect(
        'aincharcha.com',
        443,
        timeout: const Duration(seconds: 3),
      );
      socket.destroy();
      return true;
    } catch (_) {
      // Fallback check to distinguish server-only issue from total offline
      try {
        final fallback = await Socket.connect(
          '1.1.1.1',
          53,
          timeout: const Duration(seconds: 2),
        );
        fallback.destroy();
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  /// Immediately verifies connectivity and updates online/offline state.
  static Future<bool> checkConnectivityNow() async {
    if (_isCheckingConnectivity) return !isOffline;
    _isCheckingConnectivity = true;
    try {
      final online = await hasInternetAccess();
      if (online) {
        _lastOnlineActivityAt = DateTime.now();
        if (isOffline) {
          _markOnline();
        }
      } else {
        if (!isOffline) {
          _markOffline();
        }
      }
      return online;
    } finally {
      _isCheckingConnectivity = false;
    }
  }

  static void _markOffline() {
    if (isOffline) return;
    final now = DateTime.now();
    final cooldownOk = _lastOfflineNoticeAt == null ||
        now.difference(_lastOfflineNoticeAt!).inSeconds >= 10;
    isOffline = true;
    _startRecoveryPolling();
    if (cooldownOk) {
      _lastOfflineNoticeAt = now;
      onNetworkOffline?.call('ইন্টারনেট সংযোগ বিচ্ছিন্ন। অফলাইন মোড চালু হয়েছে।');
    }
  }

  static void _markOnline() {
    if (!isOffline) return;
    _recoveryTimer?.cancel();
    _recoveryTimer = null;
    isOffline = false;
    _lastOnlineActivityAt = DateTime.now();
    onConnectionRestored?.call('ইন্টারনেট সংযোগ পুনঃস্থাপিত হয়েছে।');
  }

  static void _startRecoveryPolling() {
    if (kIsWeb) return;
    _recoveryTimer?.cancel();
    _recoveryTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (!isOffline) {
        _recoveryTimer?.cancel();
        _recoveryTimer = null;
        return;
      }
      await checkConnectivityNow();
    });
  }
}