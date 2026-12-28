import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../services/storage_service.dart';
import '../services/device_service.dart';
import 'api_endpoints.dart';

class ApiClient {
  static late final Dio dio;
  static bool isOffline = false;
  static DateTime? _offlineSince;
  static DateTime? _lastOfflineNoticeAt;
  static int _consecutiveNetErrors = 0;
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

          _consecutiveNetErrors = 0;
          if (isOffline) {
            final offlineDuration = _offlineSince != null
                ? DateTime.now().difference(_offlineSince!)
                : Duration.zero;
            isOffline = false;
            _offlineSince = null;
            if (offlineDuration.inSeconds >= 3) {
              onConnectionRestored?.call('ইন্টারনেট সংযোগ পুনঃস্থাপিত হয়েছে।');
            }
          }
          return handler.next(response);
        },
        onError: (DioException e, handler) {
          final start = e.requestOptions.extra['req_start'] as int?;
          final ms = start != null ? DateTime.now().millisecondsSinceEpoch - start : -1;
          debugPrint('❌ [ERR] ${e.response?.statusCode ?? e.type} /${e.requestOptions.path} (${ms}ms) -> ${e.response?.data ?? e.message}');

          // Check for genuine Network Connection errors (ignore single transient timeouts)
          final isConnectionDrop = e.type == DioExceptionType.connectionError ||
              e.type == DioExceptionType.connectionTimeout;
          final isTimeout = e.type == DioExceptionType.sendTimeout ||
              e.type == DioExceptionType.receiveTimeout;

          if (isConnectionDrop || isTimeout) {
            _consecutiveNetErrors++;
            final shouldNotifyOffline = isConnectionDrop || _consecutiveNetErrors >= 2;
            final now = DateTime.now();
            final cooldownOk = _lastOfflineNoticeAt == null ||
                now.difference(_lastOfflineNoticeAt!).inSeconds >= 10;

            if (shouldNotifyOffline && !isOffline && cooldownOk) {
              isOffline = true;
              _offlineSince = now;
              _lastOfflineNoticeAt = now;
              onNetworkOffline?.call('ইন্টারনেট সংযোগ বিচ্ছিন্ন অথবা ধীরগতির। অফলাইন মোড চালু হয়েছে।');
            }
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
  }
}