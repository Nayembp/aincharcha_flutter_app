import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/api_client.dart';
import '../utils/bn_formatter.dart';

class OfflineSyncService extends ChangeNotifier {
  static const String _syncBundleKey = 'aincharcha_offline_bundle_v3';
  static const String _syncVersionKey = 'aincharcha_offline_version';
  static const String _lastSyncedKey = 'aincharcha_last_synced';
  static const String _lovedClausesKey = 'aincharcha_loved_clauses';
  static const String _lovedMcqsKey = 'aincharcha_loved_mcqs';

  bool _isSyncing = false;
  String? _lastSyncedAt;
  bool _isOfflineMode = false;

  Map<String, dynamic> _bundle = {
    'subjects': [],
    'chapters': [],
    'clauses': [],
    'tikas': [],
    'comparisons': [],
    'broad_questions': [],
    'practice_mcqs': [],
    'loved_clause_ids': [],
    'loved_mcq_ids': [],
  };

  final Set<int> _lovedClauseIds = {};
  final Set<int> _lovedMcqIds = {};

  bool get isSyncing => _isSyncing;
  String? get lastSyncedAt => _lastSyncedAt;
  bool get isOfflineMode => _isOfflineMode;
  String get lastSyncTimeFormatted => _lastSyncedAt ?? 'সম্প্রতি';

  List<dynamic> get subjects => _bundle['subjects'] ?? [];
  List<dynamic> get chapters => _bundle['chapters'] ?? [];
  List<dynamic> get clauses => _bundle['clauses'] ?? [];
  List<dynamic> get tikas => _bundle['tikas'] ?? [];
  List<dynamic> get comparisons => _bundle['comparisons'] ?? [];
  List<dynamic> get broadQuestions => _bundle['broad_questions'] ?? [];
  List<dynamic> get practiceMcqs => _bundle['practice_mcqs'] ?? [];
  List<dynamic> get cachedClauses => clauses;
  List<dynamic> get cachedTikas => tikas;
  List<dynamic> get cachedComparisons => comparisons;
  List<dynamic> get cachedBroadQuestions => broadQuestions;
  List<dynamic> get cachedMcqs => practiceMcqs;

  Set<int> get lovedClauseIds => _lovedClauseIds;
  Set<int> get lovedMcqIds => _lovedMcqIds;

  bool isClauseLoved(int id) => _lovedClauseIds.contains(id);
  bool isMcqLoved(int id) => _lovedMcqIds.contains(id);

  OfflineSyncService() {
    _loadLocalCache();
  }

  Future<void> _loadLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _lastSyncedAt = prefs.getString(_lastSyncedKey);
      final raw = prefs.getString(_syncBundleKey);
      if (raw != null) {
        _bundle = jsonDecode(raw);
      }

      // Load loved items
      final savedLovedClauses = prefs.getStringList(_lovedClausesKey);
      if (savedLovedClauses != null) {
        _lovedClauseIds.clear();
        _lovedClauseIds.addAll(savedLovedClauses.map((e) => int.tryParse(e) ?? 0).where((e) => e > 0));
      } else if (_bundle['loved_clause_ids'] is List) {
        _lovedClauseIds.addAll((_bundle['loved_clause_ids'] as List).map((e) => int.tryParse(e.toString()) ?? 0).where((e) => e > 0));
      }

      final savedLovedMcqs = prefs.getStringList(_lovedMcqsKey);
      if (savedLovedMcqs != null) {
        _lovedMcqIds.clear();
        _lovedMcqIds.addAll(savedLovedMcqs.map((e) => int.tryParse(e) ?? 0).where((e) => e > 0));
      } else if (_bundle['loved_mcq_ids'] is List) {
        _lovedMcqIds.addAll((_bundle['loved_mcq_ids'] as List).map((e) => int.tryParse(e.toString()) ?? 0).where((e) => e > 0));
      }

      notifyListeners();
    } catch (_) {}

    // On launch, trigger background sync
    if (_lastSyncedAt == null || subjects.isEmpty) {
      syncWithServer(force: true);
    } else {
      Future.delayed(const Duration(seconds: 3), () {
        final last = DateTime.tryParse(_lastSyncedAt!);
        if (last == null || DateTime.now().difference(last).inHours >= 4) {
          syncWithServer();
        }
      });
    }
  }

  Future<void> syncWithServer({bool force = false}) async {
    if (_isSyncing) return;
    if (!force && _lastSyncedAt != null) {
      final last = DateTime.tryParse(_lastSyncedAt!);
      if (last != null && DateTime.now().difference(last).inMinutes < 10) {
        return; // Don't re-download within 10 minutes unless forced
      }
    }
    _isSyncing = true;
    notifyListeners();

    try {
      final response = await ApiClient.dio.get(
        '/sync/bundle',
        queryParameters: force ? {'force': '1', 'refresh': '1'} : null,
      );
      if (response.data != null && response.data['success'] == true) {
        final serverBundle = response.data['bundle'] ?? {};
        final serverVersion = response.data['version'] ?? '';

        _bundle = Map<String, dynamic>.from(serverBundle);
        _isOfflineMode = false;
        _lastSyncedAt = DateTime.now().toIso8601String();

        // Update loved sets from server bundle
        if (serverBundle['loved_clause_ids'] is List) {
          _lovedClauseIds.addAll((serverBundle['loved_clause_ids'] as List).map((e) => int.tryParse(e.toString()) ?? 0).where((e) => e > 0));
        }
        if (serverBundle['loved_mcq_ids'] is List) {
          _lovedMcqIds.addAll((serverBundle['loved_mcq_ids'] as List).map((e) => int.tryParse(e.toString()) ?? 0).where((e) => e > 0));
        }

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_syncBundleKey, jsonEncode(_bundle));
        await prefs.setString(_syncVersionKey, serverVersion);
        await prefs.setString(_lastSyncedKey, _lastSyncedAt!);
        await _saveLovedItemsLocally();
      } else {
        _lastSyncedAt ??= DateTime.now().toIso8601String();
      }
    } catch (e) {
      _isOfflineMode = true;
      _lastSyncedAt ??= DateTime.now().toIso8601String();
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_lastSyncedKey, _lastSyncedAt!);
      } catch (_) {}
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  /// Live instant fetch of subjects and module item counts directly from server
  Future<void> refreshSubjectsLive() async {
    try {
      final res = await ApiClient.dio.get('/subjects', queryParameters: {'refresh': '1'});
      if (res.data != null && res.data['success'] == true) {
        final liveSubjects = res.data['subjects'];
        if (liveSubjects is List && liveSubjects.isNotEmpty) {
          _bundle['subjects'] = liveSubjects;
          notifyListeners();
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_syncBundleKey, jsonEncode(_bundle));
        }
      }
    } catch (_) {}
  }

  /// Update individual subject count immediately in-memory and persistent cache
  void updateSubjectCount(int subjectId, String countKey, int count) {
    final list = _bundle['subjects'];
    if (list is List) {
      for (var s in list) {
        if (s is Map && BnFormatter.parseInt(s['id']) == subjectId) {
          s[countKey] = count;
          break;
        }
      }
      notifyListeners();
      SharedPreferences.getInstance().then((prefs) {
        prefs.setString(_syncBundleKey, jsonEncode(_bundle));
      });
    }
  }

  /// Persist and merge fetched broad questions into offline bundle cache
  void upsertBroadQuestions(int subjectId, List<dynamic> questions) {
    var list = _bundle['broad_questions'];
    if (list is! List) {
      list = [];
      _bundle['broad_questions'] = list;
    }
    list.removeWhere((b) => BnFormatter.parseInt(b['category_id'] ?? b['subject_id']) == subjectId);
    list.addAll(questions);
    notifyListeners();
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString(_syncBundleKey, jsonEncode(_bundle));
      prefs.setString('broad_questions_$subjectId', jsonEncode(questions));
    });
  }

  /// Persist and merge fetched tikas into offline bundle cache
  void upsertTikas(int subjectId, List<dynamic> newTikas) {
    var list = _bundle['tikas'];
    if (list is! List) {
      list = [];
      _bundle['tikas'] = list;
    }
    list.removeWhere((t) => BnFormatter.parseInt(t['category_id'] ?? t['subject_id'] ?? t['topic_id']) == subjectId);
    list.addAll(newTikas);
    notifyListeners();
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString(_syncBundleKey, jsonEncode(_bundle));
      prefs.setString('tikas_$subjectId', jsonEncode(newTikas));
    });
  }

  /// Persist and merge fetched comparisons into offline bundle cache
  void upsertComparisons(int subjectId, List<dynamic> newComparisons) {
    var list = _bundle['comparisons'];
    if (list is! List) {
      list = [];
      _bundle['comparisons'] = list;
    }
    list.removeWhere((c) => BnFormatter.parseInt(c['category_id'] ?? c['subject_id'] ?? c['topic_id']) == subjectId);
    list.addAll(newComparisons);
    notifyListeners();
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString(_syncBundleKey, jsonEncode(_bundle));
      prefs.setString('comparisons_$subjectId', jsonEncode(newComparisons));
    });
  }

  /// Persist and merge fetched clauses into offline bundle cache
  void upsertClauses(int subjectId, List<dynamic> newClauses) {
    var list = _bundle['clauses'];
    if (list is! List) {
      list = [];
      _bundle['clauses'] = list;
    }
    list.removeWhere((c) => BnFormatter.parseInt(c['topic_id'] ?? c['category_id'] ?? c['subject_id']) == subjectId);
    list.addAll(newClauses);
    notifyListeners();
    SharedPreferences.getInstance().then((prefs) {
      prefs.setString(_syncBundleKey, jsonEncode(_bundle));
      prefs.setString('suchi_clauses_$subjectId', jsonEncode(newClauses));
    });
  }

  Future<bool> clearAppCacheAndSync() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_syncBundleKey);
      await prefs.remove(_syncVersionKey);
      await prefs.remove(_lastSyncedKey);
      _lastSyncedAt = null;
      _bundle = {};
      notifyListeners();

      await syncWithServer(force: true);
      return !_isOfflineMode;
    } catch (_) {
      _isOfflineMode = true;
      notifyListeners();
      return false;
    }
  }

  Future<void> _saveLovedItemsLocally() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_lovedClausesKey, _lovedClauseIds.map((e) => e.toString()).toList());
      await prefs.setStringList(_lovedMcqsKey, _lovedMcqIds.map((e) => e.toString()).toList());
    } catch (_) {}
  }

  // 0ms Instant Toggle Love with Background Server Sync
  Future<bool> toggleLoveClause(int id) async {
    final bool newLoved;
    if (_lovedClauseIds.contains(id)) {
      _lovedClauseIds.remove(id);
      newLoved = false;
    } else {
      _lovedClauseIds.add(id);
      newLoved = true;
    }
    notifyListeners();
    _saveLovedItemsLocally();

    try {
      await ApiClient.dio.post('/study/clauses/$id/toggle-love');
    } catch (_) {}

    return newLoved;
  }

  Future<bool> toggleLoveMcq(int id) async {
    final bool newLoved;
    if (_lovedMcqIds.contains(id)) {
      _lovedMcqIds.remove(id);
      newLoved = false;
    } else {
      _lovedMcqIds.add(id);
      newLoved = true;
    }
    notifyListeners();
    _saveLovedItemsLocally();

    try {
      await ApiClient.dio.post('/practice/mcqs/$id/toggle-love');
    } catch (_) {}

    return newLoved;
  }

  // Filtered Queries from Offline Local Storage (0ms instant)
  List<dynamic> getChaptersBySubject(int subjectId) {
    return chapters.where((ch) {
      final subId = BnFormatter.parseInt(ch['subject_id'] ?? ch['category_id'] ?? ch['topic_id']);
      return subId == subjectId;
    }).toList()
      ..sort((a, b) => BnFormatter.parseInt(a['serial_no']).compareTo(BnFormatter.parseInt(b['serial_no'])));
  }

  List<dynamic> getClausesBySubject({required int subjectId, int? chapterId, String? search}) {
    return clauses.where((c) {
      final topId = BnFormatter.parseInt(c['topic_id'] ?? c['category_id'] ?? c['subject_id']);
      final catId = BnFormatter.parseInt(c['category_id'] ?? c['topic_id'] ?? c['subject_id']);
      final matchTopic = topId == subjectId || catId == subjectId;
      final chapId = BnFormatter.parseInt(c['chapter_id']);
      final matchChapter = chapterId == null || chapId == chapterId;
      final matchSearch = search == null || search.isEmpty ||
          (c['clause']?.toString().toLowerCase().contains(search.toLowerCase()) ?? false) ||
          (c['brief']?.toString().toLowerCase().contains(search.toLowerCase()) ?? false) ||
          (c['description']?.toString().toLowerCase().contains(search.toLowerCase()) ?? false);
      return matchTopic && matchChapter && matchSearch;
    }).toList();
  }

  List<dynamic> getTikasBySubject({int? categoryId, int? chapterId, String? search}) {
    return tikas.where((t) {
      final catId = BnFormatter.parseInt(t['category_id'] ?? t['topic_id'] ?? t['subject_id']);
      final matchCategory = categoryId == null || catId == categoryId;
      final chapId = BnFormatter.parseInt(t['chapter_id']);
      final matchChapter = chapterId == null || chapId == chapterId;
      final matchSearch = search == null || search.isEmpty ||
          (t['question']?.toString().toLowerCase().contains(search.toLowerCase()) ?? false) ||
          (t['answer']?.toString().toLowerCase().contains(search.toLowerCase()) ?? false);
      return matchCategory && matchChapter && matchSearch;
    }).toList();
  }

  List<dynamic> getComparisonsBySubject({int? categoryId, int? chapterId, String? search}) {
    return comparisons.where((c) {
      final catId = BnFormatter.parseInt(c['category_id'] ?? c['topic_id'] ?? c['subject_id']);
      final matchCategory = categoryId == null || catId == categoryId;
      final chapId = BnFormatter.parseInt(c['chapter_id']);
      final matchChapter = chapterId == null || chapId == chapterId;
      final matchSearch = search == null || search.isEmpty ||
          (c['question']?.toString().toLowerCase().contains(search.toLowerCase()) ?? false);
      return matchCategory && matchChapter && matchSearch;
    }).toList();
  }

  List<dynamic> getBroadQuestionsBySubject({int? categoryId, int? chapterId, String? search}) {
    return broadQuestions.where((b) {
      final catId = BnFormatter.parseInt(b['category_id'] ?? b['topic_id'] ?? b['subject_id']);
      final matchCategory = categoryId == null || catId == categoryId;
      final chapId = BnFormatter.parseInt(b['chapter_id']);
      final matchChapter = chapterId == null || chapId == chapterId;
      final matchSearch = search == null || search.isEmpty ||
          (b['question']?.toString().toLowerCase().contains(search.toLowerCase()) ?? false) ||
          (b['answer']?.toString().toLowerCase().contains(search.toLowerCase()) ?? false);
      return matchCategory && matchChapter && matchSearch;
    }).toList();
  }

  List<dynamic> getPracticeMcqsBySubject({required int subjectId, int? chapterId, String? search}) {
    return practiceMcqs.where((m) {
      final catId = BnFormatter.parseInt(m['category_id'] ?? m['topic_id'] ?? m['subject_id']);
      final topId = BnFormatter.parseInt(m['topic_id'] ?? m['category_id'] ?? m['subject_id']);
      final matchSubject = catId == subjectId || topId == subjectId;
      final chapId = BnFormatter.parseInt(m['chapter_id']);
      final matchChapter = chapterId == null || chapId == chapterId;
      final matchSearch = search == null || search.isEmpty ||
          (m['question']?.toString().toLowerCase().contains(search.toLowerCase()) ?? false);
      return matchSubject && matchChapter && matchSearch;
    }).toList();
  }
}