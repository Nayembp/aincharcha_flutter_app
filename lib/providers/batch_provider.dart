import 'package:flutter/material.dart';
import '../core/api/api_client.dart';
import '../core/api/api_endpoints.dart';
import '../core/services/storage_service.dart';
import '../models/batch_model.dart';

class BatchProvider extends ChangeNotifier {
  List<BatchModel> _myBatches = [];
  List<BatchModel> _browseBatches = [];
  List<Map<String, dynamic>> _activeLiveClasses = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<BatchModel> get myBatches => _myBatches;
  List<BatchModel> get browseBatches => _browseBatches;
  List<Map<String, dynamic>> get activeLiveClasses => _activeLiveClasses;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  bool isEnrolled(int batchId) {
    return _myBatches.any((b) => b.id == batchId);
  }

  BatchProvider() {
    _loadCachedBatches();
    fetchMyBatches(silent: true);
  }

  void _loadCachedBatches() {
    try {
      final cached = StorageService.getCachedMyBatches();
      if (cached.isNotEmpty) {
        _myBatches = cached.map((b) => BatchModel.fromJson(b as Map<String, dynamic>)).toList();
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> fetchStudentDashboard() async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await ApiClient.dio.get(ApiEndpoints.studentDashboard);
      if (response.data['success'] == true) {
        final d = response.data['dashboard'];
        final liveClassesList = d['active_live_classes'] as List? ?? [];
        _activeLiveClasses = liveClassesList.cast<Map<String, dynamic>>();
      }
    } catch (_) {}

    await fetchMyBatches(silent: true);
    _isLoading = false;
    notifyListeners();
  }

  Future<void> fetchMyBatches({bool silent = false}) async {
    if (!silent && _myBatches.isEmpty) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      final response = await ApiClient.dio.get(ApiEndpoints.myBatches);
      if (response.data['success'] == true) {
        final list = response.data['batches'] as List? ?? [];
        _myBatches = list.map((b) => BatchModel.fromJson(b)).toList();
        await StorageService.saveCachedMyBatches(list);
      }
    } catch (_) {}

    _isLoading = false;
    notifyListeners();
  }

  Future<void> fetchBrowseBatches() async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await ApiClient.dio.get(ApiEndpoints.browseBatches);
      if (response.data['success'] == true) {
        final list = response.data['batches']['data'] as List? ?? [];
        _browseBatches = list.map((b) => BatchModel.fromJson(b)).toList();
      }
    } catch (_) {}

    _isLoading = false;
    notifyListeners();
  }

  Future<bool> enrollBatch({
    required int batchId,
    required String paymentMethod,
    required String transactionId,
    required double amount,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final response = await ApiClient.dio.post(
        ApiEndpoints.enrollBatch(batchId),
        data: {
          'payment_method': paymentMethod,
          'transaction_id': transactionId,
          'amount': amount,
        },
      );
      _isLoading = false;
      notifyListeners();
      await fetchMyBatches();
      return response.data['success'] == true;
    } catch (_) {
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
}
