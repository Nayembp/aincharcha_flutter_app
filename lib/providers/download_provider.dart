import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import '../core/services/download_service.dart';
import '../core/services/storage_service.dart';
import '../models/download_item.dart';

class _DownloadTask {
  final String url;
  final String title;
  final String fileType;
  final int? batchId;
  final Completer<bool> completer;

  _DownloadTask({
    required this.url,
    required this.title,
    required this.fileType,
    this.batchId,
    required this.completer,
  });
}

class DownloadProvider extends ChangeNotifier {
  List<DownloadItem> _items = [];
  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  String? _currentDownloadingTitle;
  final List<_DownloadTask> _queue = [];
  bool _isProcessingQueue = false;

  List<DownloadItem> get items => _items;
  List<DownloadItem> get downloads => _items;
  int get queuedCount => _queue.length;

  Future<bool> downloadFile({
    int? id,
    required String title,
    required String url,
    String fileType = 'pdf',
    int? batchId,
  }) => startDownload(url: url, title: title, fileType: fileType, batchId: batchId);

  bool get isDownloading => _isDownloading;
  double get downloadProgress => _downloadProgress;
  String? get currentDownloadingTitle => _currentDownloadingTitle;

  bool isQueued(String title) {
    return _queue.any((t) => t.title == title);
  }

  DownloadProvider() {
    loadItems();
  }

  void loadItems() {
    final rawList = StorageService.getDownloadsIndex();
    _items = rawList.map((m) => DownloadItem.fromJson(m)).toList();
    notifyListeners();
  }

  Future<bool> startDownload({
    required String url,
    required String title,
    required String fileType,
    int? batchId,
  }) {
    // Skip duplicate enqueue if already downloading or queued
    if (_currentDownloadingTitle == title || _queue.any((t) => t.title == title || t.url == url)) {
      return Future.value(true);
    }

    final completer = Completer<bool>();
    _queue.add(
      _DownloadTask(
        url: url,
        title: title,
        fileType: fileType,
        batchId: batchId,
        completer: completer,
      ),
    );
    notifyListeners();
    _processQueue();
    return completer.future;
  }

  Future<void> _processQueue() async {
    if (_isProcessingQueue) return;
    _isProcessingQueue = true;

    while (_queue.isNotEmpty) {
      final task = _queue.removeAt(0);
      _isDownloading = true;
      _downloadProgress = 0.0;
      _currentDownloadingTitle = task.title;
      notifyListeners();

      final item = await DownloadService.downloadFile(
        url: task.url,
        title: task.title,
        fileType: task.fileType,
        batchId: task.batchId,
        onProgress: (progress) {
          _downloadProgress = progress;
          notifyListeners();
        },
      );

      _isDownloading = false;
      _currentDownloadingTitle = null;
      if (item != null) {
        loadItems();
        task.completer.complete(true);
      } else {
        notifyListeners();
        task.completer.complete(false);
      }
    }

    _isProcessingQueue = false;
  }

  Future<void> deleteItem(DownloadItem item) async {
    await DownloadService.deleteDownloadedFile(item);
    loadItems();
  }

  DownloadItem? findDownload({String? url, String? title, int? batchId}) {
    for (final item in _items) {
      if (url != null && url.isNotEmpty && item.remoteUrl != null && item.remoteUrl == url) {
        return item;
      }
      if (title != null && title.isNotEmpty && item.title.trim().toLowerCase() == title.trim().toLowerCase()) {
        return item;
      }
    }
    return null;
  }

  bool isDownloaded({String? url, String? title, int? batchId}) {
    final item = findDownload(url: url, title: title, batchId: batchId);
    if (item == null) return false;
    try {
      final file = File(item.localPath);
      return file.existsSync();
    } catch (_) {
      return false;
    }
  }

  List<DownloadItem> getBatchDownloads(int batchId) {
    return _items.where((i) => i.batchId == batchId).toList();
  }

  Future<void> openFile(DownloadItem item) async {
    try {
      final file = File(item.localPath);
      if (await file.exists()) {
        await OpenFilex.open(item.localPath);
      } else {
        // File no longer exists on disk, clean up index
        await deleteItem(item);
      }
    } catch (_) {}
  }
}