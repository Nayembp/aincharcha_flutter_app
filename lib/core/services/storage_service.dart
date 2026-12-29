import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'user_data';
  static const String _themeKey = 'dark_mode';
  static const String _downloadsKey = 'offline_downloads';

  static late SharedPreferences _prefs;

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // Token Management (Persistent Login - "ফরএভার লগইন")
  static Future<void> saveToken(String token) async {
    await _prefs.setString(_tokenKey, token);
  }

  static String? getToken() {
    return _prefs.getString(_tokenKey);
  }

  static Future<void> clearAuth() async {
    await _prefs.remove(_tokenKey);
    await _prefs.remove(_userKey);
  }

  // User Profile
  static Future<void> saveUser(Map<String, dynamic> userMap) async {
    await _prefs.setString(_userKey, jsonEncode(userMap));
  }

  static Map<String, dynamic>? getUser() {
    final str = _prefs.getString(_userKey);
    if (str == null) return null;
    try {
      return jsonDecode(str) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  // Theme Mode
  static const String _paletteKey = 'theme_palette';

  static Future<void> setDarkMode(bool isDark) async {
    await _prefs.setBool(_themeKey, isDark);
  }

  static bool isDarkMode() {
    return _prefs.getBool(_themeKey) ?? false;
  }

  static Future<void> setThemePalette(String paletteKey) async {
    await _prefs.setString(_paletteKey, paletteKey);
  }

  static String getThemePalette() {
    return _prefs.getString(_paletteKey) ?? 'aincharcha_brand';
  }

  // Glassmorphism & 3D Ambient Mode
  static const String _glassmorphicKey = 'is_glassmorphic';

  static Future<void> setGlassmorphic(bool isGlass) async {
    await _prefs.setBool(_glassmorphicKey, isGlass);
  }

  static bool isGlassmorphic() {
    return _prefs.getBool(_glassmorphicKey) ?? true;
  }

  // Offline Downloads Index
  static Future<void> saveDownloadsIndex(List<Map<String, dynamic>> items) async {
    await _prefs.setString(_downloadsKey, jsonEncode(items));
  }

  static List<Map<String, dynamic>> getDownloadsIndex() {
    final str = _prefs.getString(_downloadsKey);
    if (str == null) return [];
    try {
      final list = jsonDecode(str) as List;
      return list.cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }
  // Cached My Batches
  static const String _batchesKey = 'cached_my_batches';

  static Future<void> saveCachedMyBatches(List<dynamic> batches) async {
    await _prefs.setString(_batchesKey, jsonEncode(batches));
  }

  static List<dynamic> getCachedMyBatches() {
    final str = _prefs.getString(_batchesKey);
    if (str == null) return [];
    try {
      final list = jsonDecode(str) as List;
      return list;
    } catch (_) {
      return [];
    }
  }

  static int getModelTestCount() {
    return _prefs.getInt('local_model_test_count') ?? 0;
  }

  static Future<void> incrementModelTestCount() async {
    final count = getModelTestCount();
    await _prefs.setInt('local_model_test_count', count + 1);
  }

  // Batch Workspace Cache (0ms Instant Loading & Offline Access)
  static Future<void> saveBatchWorkspace(int batchId, Map<String, dynamic> data) async {
    await _prefs.setString('cached_batch_workspace_$batchId', jsonEncode(data));
  }

  static Map<String, dynamic>? getBatchWorkspace(int batchId) {
    final str = _prefs.getString('cached_batch_workspace_$batchId');
    if (str == null) return null;
    try {
      return jsonDecode(str) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearBatchWorkspace(int batchId) async {
    await _prefs.remove('cached_batch_workspace_$batchId');
  }

  // Wallet Cache for Seamless Offline Experience
  static Future<void> saveCachedBalance(double balance) async {
    await _prefs.setDouble('cached_wallet_balance', balance);
  }

  static double getCachedBalance() {
    return _prefs.getDouble('cached_wallet_balance') ?? 0.0;
  }

  // Audio Lectures Cache (0ms Instant Loading)
  static const String _audioLecturesKey = 'cached_audio_lectures_list';
  static Future<void> saveCachedAudioLectures(List<dynamic> audios) async {
    await _prefs.setString(_audioLecturesKey, jsonEncode(audios));
  }

  static List<dynamic> getCachedAudioLectures() {
    final str = _prefs.getString(_audioLecturesKey);
    if (str == null) return [];
    try {
      return (jsonDecode(str) as List).cast<dynamic>();
    } catch (_) {
      return [];
    }
  }

  // Video Lectures Cache (0ms Instant Loading)
  static const String _videoLecturesKey = 'cached_video_lectures_list';
  static Future<void> saveCachedVideoLectures(List<dynamic> videos) async {
    await _prefs.setString(_videoLecturesKey, jsonEncode(videos));
  }

  static List<dynamic> getCachedVideoLectures() {
    final str = _prefs.getString(_videoLecturesKey);
    if (str == null) return [];
    try {
      return (jsonDecode(str) as List).cast<dynamic>();
    } catch (_) {
      return [];
    }
  }
}
