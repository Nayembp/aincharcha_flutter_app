import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../services/storage_service.dart';
import '../services/device_service.dart';
import 'api_endpoints.dart';

class ApiClient {
  static late final Dio dio;
  static bool isOffline = false;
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
          debugPrint('🌐 [REQ] ${options.method} /${options.path}');
          return handler.next(options);
        },
        onResponse: (response, handler) {
          final start = response.requestOptions.extra['req_start'] as int?;
          final ms = start != null ? DateTime.now().millisecondsSinceEpoch - start : -1;
          final delayWarn = ms > 1200 ? ' ⚠️ DELAY (${ms}ms)' : ' (${ms}ms)';
          debugPrint('✅ [RES] ${response.statusCode} /${response.requestOptions.path}$delayWarn');

          if (isOffline) {
            isOffline = false;
            onConnectionRestored?.call('ইন্টারনেট সংযোগ পুনঃস্থাপিত হয়েছে।');
          }
          return handler.next(response);
        },
        onError: (DioException e, handler) {
          final start = e.requestOptions.extra['req_start'] as int?;
          final ms = start != null ? DateTime.now().millisecondsSinceEpoch - start : -1;
          debugPrint('❌ [ERR] ${e.response?.statusCode ?? e.type} /${e.requestOptions.path} (${ms}ms) -> ${e.response?.data ?? e.message}');

          // Check for Network Connection / Timeout errors
          if (e.type == DioExceptionType.connectionError ||
              e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.sendTimeout ||
              e.type == DioExceptionType.receiveTimeout) {
            if (!isOffline) {
              isOffline = true;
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