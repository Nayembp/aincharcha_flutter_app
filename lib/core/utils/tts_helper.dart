import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Shared Text-to-Speech (TTS) helper for reading Broad Questions and Tikas aloud.
class TtsHelper extends ChangeNotifier {
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  bool _voiceModeEnabled = false;
  int? _speakingId;
  bool _isSpeaking = false;

  bool get voiceModeEnabled => _voiceModeEnabled;
  int? get speakingId => _speakingId;
  bool get isSpeaking => _isSpeaking;

  Future<void> _ensureInit() async {
    if (_initialized) return;
    _initialized = true;
    try {
      await _tts.setLanguage('bn-BD');
    } catch (_) {
      try {
        await _tts.setLanguage('bn-IN');
      } catch (_) {}
    }
    await _tts.setSpeechRate(0.46);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    _tts.setCompletionHandler(() {
      _isSpeaking = false;
      _speakingId = null;
      notifyListeners();
    });
    _tts.setCancelHandler(() {
      _isSpeaking = false;
      _speakingId = null;
      notifyListeners();
    });
    _tts.setErrorHandler((_) {
      _isSpeaking = false;
      _speakingId = null;
      notifyListeners();
    });
  }

  /// Toggle Voice Mode On/Off; turning it off immediately stops playback.
  Future<void> toggleVoiceMode() async {
    _voiceModeEnabled = !_voiceModeEnabled;
    if (!_voiceModeEnabled) {
      await stop();
    } else {
      await _ensureInit();
    }
    notifyListeners();
  }

  /// Speak or stop reading an item's title + HTML body.
  Future<void> toggleSpeak(int id, String title, String html) async {
    await _ensureInit();
    if (_isSpeaking && _speakingId == id) {
      await stop();
      return;
    }
    await _tts.stop();
    final plainText = _stripHtml('$title। $html');
    if (plainText.isEmpty) return;

    _speakingId = id;
    _isSpeaking = true;
    notifyListeners();

    // Android TTS engines have a ~3900-char single-utterance limit.
    final clipped = plainText.length > 3600 ? plainText.substring(0, 3600) : plainText;
    await _tts.speak(clipped);
  }

  Future<void> stop() async {
    _isSpeaking = false;
    _speakingId = null;
    try {
      await _tts.stop();
    } catch (_) {}
    notifyListeners();
  }

  static String _stripHtml(String input) {
    return input
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '। ')
        .replaceAll(RegExp(r'</(p|li|div|h[1-6])>', caseSensitive: false), '। ')
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', ' এবং ')
        .replaceAll('&quot;', '"')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }
}
