import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../api/api_endpoints.dart';
import 'storage_service.dart';
import '../../models/download_item.dart';

class DownloadService {
  static String? lastErrorMessage;

  static Future<DownloadItem?> downloadFile({
    required String url,
    required String title,
    required String fileType,
    int? batchId,
    Function(double progress)? onProgress,
  }) async {
    lastErrorMessage = null;
    try {
      final resolvedUrl = ApiEndpoints.resolveImageUrl(url);

      if (kIsWeb) {
        // Download audio file bytes with real progress percentage on Web
        int fileSize = 1024;
        try {
          final dio = Dio();
          final res = await dio.get(
            resolvedUrl,
            options: Options(responseType: ResponseType.bytes),
            onReceiveProgress: (received, total) {
              if (onProgress != null && total > 0) {
                onProgress(received / total);
              }
            },
          );
          if (res.data is List<int>) {
            fileSize = (res.data as List<int>).length;
          }
        } catch (_) {
          if (onProgress != null) onProgress(1.0);
        }

        final item = DownloadItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          title: title,
          fileName: title,
          localPath: resolvedUrl,
          fileSize: fileSize,
          downloadedAt: DateTime.now().toIso8601String(),
          fileType: fileType,
          batchId: batchId,
          remoteUrl: url,
        );

        final currentList = StorageService.getDownloadsIndex();
        currentList.removeWhere((x) => x['title'] == title || (x['remote_url'] != null && x['remote_url'] == url));
        currentList.insert(0, item.toJson());
        await StorageService.saveDownloadsIndex(currentList);

        debugPrint('✅ [DownloadService] Web download registered: $title ($fileSize bytes)');
        return item;
      }

      final appDir = await getApplicationDocumentsDirectory();
      final downloadsDir = Directory('${appDir.path}/aincharcha_downloads');
      if (!await downloadsDir.exists()) {
        await downloadsDir.create(recursive: true);
      }

      // Preserve Bangla and alphanumeric letters in cleanTitle
      final cleanTitle = title.replaceAll(RegExp(r'[^\w\u0980-\u09FF\s\.-]'), '_').trim();

      // Extract accurate file extension from remote URL or fallback to fileType
      String ext = '';
      try {
        final cleanUrl = url.split('?').first;
        final parts = cleanUrl.split('.');
        if (parts.length > 1) {
          final possibleExt = parts.last.toLowerCase().trim();
          if (possibleExt.length <= 5 && RegExp(r'^[a-z0-9]+$').hasMatch(possibleExt)) {
            ext = possibleExt;
          }
        }
      } catch (_) {}

      if (ext.isEmpty) {
        if (fileType == 'audio' || fileType.contains('audio')) {
          ext = 'mp3';
        } else if (fileType == 'video' || fileType.contains('video')) {
          ext = 'mp4';
        } else {
          ext = fileType.isNotEmpty ? fileType.replaceAll('.', '') : 'pdf';
        }
      }

      final fileName = '${DateTime.now().millisecondsSinceEpoch}_$cleanTitle.$ext';
      final localFilePath = '${downloadsDir.path}/$fileName';

      debugPrint('📥 [DownloadService] Starting download: $resolvedUrl -> $localFilePath');

      final dio = Dio(
        BaseOptions(
          connectTimeout: const Duration(seconds: 45),
          receiveTimeout: const Duration(minutes: 5),
          followRedirects: true,
          validateStatus: (status) => status != null && status >= 200 && status < 300,
          headers: {
            'User-Agent': 'AincharchaApp/1.0.0 (Android; Mobile; com.aincharcha.app)',
          },
        ),
      );

      await dio.download(
        resolvedUrl,
        localFilePath,
        onReceiveProgress: (received, total) {
          if (onProgress != null) {
            if (total > 0) {
              onProgress(received / total);
            } else if (received > 0) {
              // Indeterminate stream: show ongoing activity
              onProgress(0.65);
            }
          }
        },
      );

      final file = File(localFilePath);
      if (!await file.exists() || await file.length() == 0) {
        throw Exception('ডাউনলোডকৃত ফাইলটি খালি বা নষ্ট হয়েছে।');
      }
      final fileSize = await file.length();

      final item = DownloadItem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        title: title,
        fileName: fileName,
        localPath: localFilePath,
        fileSize: fileSize,
        downloadedAt: DateTime.now().toIso8601String(),
        fileType: ext,
        batchId: batchId,
        remoteUrl: url,
      );

      // Save to Offline Index (Deduplicate prior records with same title or url)
      final currentList = StorageService.getDownloadsIndex();
      currentList.removeWhere((x) => x['title'] == title || (x['remote_url'] != null && x['remote_url'] == url));
      currentList.insert(0, item.toJson());
      await StorageService.saveDownloadsIndex(currentList);

      debugPrint('✅ [DownloadService] Download successful: ${item.fileName} ($fileSize bytes)');
      return item;
    } catch (e) {
      lastErrorMessage = e.toString();
      debugPrint('❌ [DownloadService] Download failed for $url: $e');
      return null;
    }
  }

  static Future<bool> deleteDownloadedFile(DownloadItem item) async {
    try {
      final file = File(item.localPath);
      if (await file.exists()) {
        await file.delete();
      }
      final currentList = StorageService.getDownloadsIndex();
      currentList.removeWhere((x) => x['id'] == item.id || x['local_path'] == item.localPath);
      await StorageService.saveDownloadsIndex(currentList);
      return true;
    } catch (_) {
      return false;
    }
  }
}