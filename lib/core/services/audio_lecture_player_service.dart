import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import '../../models/audio_lecture_model.dart';
import '../../models/download_item.dart';
import '../api/api_endpoints.dart';
import 'storage_service.dart';

/// Singleton background audio player + Android/iOS notification media controls
/// with automatic sequential playback (auto-play next lecture).
class AudioLecturePlayerService extends ChangeNotifier {
  AudioLecturePlayerService._();
  static final AudioLecturePlayerService instance = AudioLecturePlayerService._();

  _LectureAudioHandler? _handler;
  final AudioPlayer _fallbackPlayer = AudioPlayer();
  Future<void>? _initFuture;
  bool _listenersAttached = false;

  List<AudioLectureModel> _playlist = [];
  int _currentIndex = -1;
  AudioLectureModel? _currentAudio;
  bool _isPlaying = false;
  bool _autoPlayEnabled = true;
  double _playbackSpeed = 1.0;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  bool _isAdvancing = false;

  static const List<double> speedOptions = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

  AudioLectureModel? get currentAudio => _currentAudio;
  bool get isPlaying => _isPlaying;
  bool get autoPlayEnabled => _autoPlayEnabled;
  double get playbackSpeed => _playbackSpeed;
  Duration get duration => _duration;
  Duration get position => _position;
  bool get hasNext => _nextPlayableIndex(_currentIndex + 1, step: 1) != -1;
  bool get hasPrevious => _nextPlayableIndex(_currentIndex - 1, step: -1) != -1;

  int _nextPlayableIndex(int startIndex, {required int step}) {
    if (_playlist.isEmpty) return -1;
    int i = startIndex;
    while (i >= 0 && i < _playlist.length) {
      if (kIsWeb || _findLocalPath(_playlist[i]).isNotEmpty) {
        return i;
      }
      i += step;
    }
    return -1;
  }

  Future<void> init() {
    return _initFuture ??= _doInit();
  }

  Future<void> _doInit() async {
    if (!kIsWeb) {
      try {
        _handler = await AudioService.init(
          builder: () => _LectureAudioHandler(this),
          config: const AudioServiceConfig(
            androidNotificationChannelId: 'com.Ain.charcha.audio',
            androidNotificationChannelName: 'অডিও লেকচার প্লেয়ার',
            androidNotificationOngoing: false,
            androidStopForegroundOnPause: true,
            androidShowNotificationBadge: false,
            notificationColor: Color(0xFF022F97),
            fastForwardInterval: Duration(seconds: 10),
            rewindInterval: Duration(seconds: 10),
            androidNotificationIcon: 'mipmap/ic_launcher',
          ),
        );
      } catch (e) {
        debugPrint('AudioService init fallback: $e');
      }
    }

    try {
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: true,
            contentType: AndroidContentType.music,
            usageType: AndroidUsageType.media,
            audioFocus: AndroidAudioFocus.gain,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: const {},
          ),
        ),
      );
    } catch (_) {}

    _attachPlayerListeners();
  }

  AudioPlayer get _player => _handler?._player ?? _fallbackPlayer;

  void _attachPlayerListeners() {
    if (_listenersAttached) return;
    _listenersAttached = true;

    final player = _player;
    player.onDurationChanged.listen((d) {
      _duration = d;
      _handler?.updateCurrentDuration(d);
      notifyListeners();
    });

    player.onPositionChanged.listen((p) {
      _position = p;
      _handler?.syncPlaybackState();
      notifyListeners();
    });

    player.onPlayerStateChanged.listen((state) {
      _isPlaying = state == PlayerState.playing;
      _handler?.syncPlaybackState();
      notifyListeners();
    });

    player.onPlayerComplete.listen((_) async {
      await _handleTrackCompletion();
    });
  }

  Future<void> _handleTrackCompletion() async {
    if (_isAdvancing) return;
    _isAdvancing = true;
    try {
      _isPlaying = false;
      _position = Duration.zero;
      if (_autoPlayEnabled && hasNext) {
        await Future.delayed(const Duration(milliseconds: 80));
        await skipToNext(fromCompletion: true);
      } else {
        _handler?.syncPlaybackState();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Auto-play next error: $e');
      _handler?.syncPlaybackState();
      notifyListeners();
    } finally {
      _isAdvancing = false;
    }
  }

  void toggleAutoPlay() {
    _autoPlayEnabled = !_autoPlayEnabled;
    notifyListeners();
  }

  Future<void> setPlaybackSpeed(double speed) async {
    _playbackSpeed = speed;
    try {
      await _player.setPlaybackRate(speed);
    } catch (_) {}
    _handler?.syncPlaybackState();
    notifyListeners();
  }

  Future<void> cyclePlaybackSpeed() async {
    final idx = speedOptions.indexOf(_playbackSpeed);
    final next = speedOptions[(idx + 1) % speedOptions.length];
    await setPlaybackSpeed(next);
  }

  Future<void> toggleOrPlay(
    AudioLectureModel audio, {
    required List<AudioLectureModel> playlist,
  }) async {
    await init();
    _playlist = List<AudioLectureModel>.from(playlist);

    if (_currentAudio?.id == audio.id) {
      if (_isPlaying) {
        await pause();
      } else {
        await resume();
      }
      return;
    }

    final idx = _playlist.indexWhere((e) => e.id == audio.id);
    _currentIndex = idx >= 0 ? idx : 0;
    await _playAtCurrentIndex(audioOverride: audio);
  }

  String _findLocalPath(AudioLectureModel audio) {
    if (kIsWeb) return '';
    try {
      final key = '${audio.subjectName}_${audio.title}'.trim().toLowerCase();
      final resolvedUrl = ApiEndpoints.resolveImageUrl(audio.fileUrl);
      final rawList = StorageService.getDownloadsIndex();
      for (final raw in rawList) {
        final item = DownloadItem.fromJson(raw);
        final matchesUrl = item.remoteUrl != null &&
            (item.remoteUrl == audio.fileUrl || item.remoteUrl == resolvedUrl);
        final matchesTitle = item.title.trim().toLowerCase() == key;
        if ((matchesUrl || matchesTitle) && File(item.localPath).existsSync()) {
          return item.localPath;
        }
      }
    } catch (_) {}
    return '';
  }

  Future<void> _playAtCurrentIndex({
    AudioLectureModel? audioOverride,
    bool skipStop = false,
  }) async {
    final audio = audioOverride ??
        ((_currentIndex >= 0 && _currentIndex < _playlist.length) ? _playlist[_currentIndex] : null);
    if (audio == null) return;

    try {
      await _player.stop();
    } catch (_) {}
    _currentAudio = audio;
    _isPlaying = false;
    _position = Duration.zero;
    _duration = Duration.zero;
    notifyListeners();

    _handler?.setMediaItem(audio);

    final resolvedUrl = ApiEndpoints.resolveImageUrl(audio.fileUrl);
    final localPath = _findLocalPath(audio);

    try {
      if (!kIsWeb) {
        if (localPath.isEmpty) {
          // Strict offline-only playback on mobile: never stream from server
          debugPrint('Skipped undownloaded audio (no server streaming): ${audio.title}');
          if (skipStop && _autoPlayEnabled && hasNext) {
            await skipToNext(fromCompletion: true);
          } else {
            await stop();
          }
          return;
        }
        final file = File(localPath);
        if (await file.exists() && await file.length() > 0) {
          await _player.play(DeviceFileSource(localPath));
          if (_playbackSpeed != 1.0) {
            await _player.setPlaybackRate(_playbackSpeed);
          }
          return;
        }
        await stop();
        return;
      }

      // Web fallback only
      await _player.play(UrlSource(resolvedUrl));
      if (_playbackSpeed != 1.0) {
        await _player.setPlaybackRate(_playbackSpeed);
      }
    } catch (e) {
      debugPrint('Playback failed for ${audio.title}: $e');
      if (skipStop && _autoPlayEnabled && hasNext) {
        await skipToNext(fromCompletion: true);
      } else {
        rethrow;
      }
    }
  }

  Future<void> pause() async {
    await _player.pause();
  }

  Future<void> resume() async {
    await _player.resume();
  }

  Future<void> seek(Duration target) async {
    await _player.seek(target);
  }

  Future<void> skipToNext({bool fromCompletion = false}) async {
    final nextIdx = _nextPlayableIndex(_currentIndex + 1, step: 1);
    if (nextIdx == -1) return;
    _currentIndex = nextIdx;
    await _playAtCurrentIndex(skipStop: fromCompletion);
  }

  Future<void> skipToPrevious() async {
    final prevIdx = _nextPlayableIndex(_currentIndex - 1, step: -1);
    if (prevIdx == -1) return;
    _currentIndex = prevIdx;
    await _playAtCurrentIndex();
  }

  Future<void> stop() async {
    await _player.stop();
    _currentAudio = null;
    _currentIndex = -1;
    _isPlaying = false;
    _position = Duration.zero;
    _duration = Duration.zero;
    _handler?.markStopped();
    notifyListeners();
  }
}

class _LectureAudioHandler extends BaseAudioHandler with SeekHandler {
  final AudioLecturePlayerService _service;
  final AudioPlayer _player = AudioPlayer();

  _LectureAudioHandler(this._service);

  void setMediaItem(AudioLectureModel audio) {
    mediaItem.add(
      MediaItem(
        id: audio.id.toString(),
        album: audio.subjectName,
        title: audio.title,
        displayTitle: audio.title,
        displaySubtitle: audio.subjectName,
        artist: audio.topicName.isNotEmpty ? audio.topicName : 'আইনচর্চা অডিও লেকচার',
        duration: _service.duration > Duration.zero ? _service.duration : null,
      ),
    );
    syncPlaybackState();
  }

  void updateCurrentDuration(Duration d) {
    final current = mediaItem.value;
    if (current != null && d > Duration.zero) {
      mediaItem.add(current.copyWith(duration: d));
    }
  }

  void syncPlaybackState() {
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          _service.isPlaying ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.play,
          MediaAction.pause,
          MediaAction.playPause,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
          MediaAction.stop,
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: _service.currentAudio == null
            ? AudioProcessingState.idle
            : AudioProcessingState.ready,
        playing: _service.isPlaying,
        speed: _service.playbackSpeed,
        updatePosition: _service.position,
      ),
    );
  }

  void markStopped() {
    playbackState.add(
      PlaybackState(
        controls: const [],
        processingState: AudioProcessingState.idle,
        playing: false,
      ),
    );
  }

  @override
  Future<void> play() => _service.resume();

  @override
  Future<void> pause() => _service.pause();

  @override
  Future<void> seek(Duration position) => _service.seek(position);

  @override
  Future<void> skipToNext() => _service.skipToNext();

  @override
  Future<void> skipToPrevious() => _service.skipToPrevious();

  @override
  Future<void> stop() async {
    await _service.stop();
    await super.stop();
  }

  @override
  Future<void> onTaskRemoved() async {
    await _service.stop();
    await super.onTaskRemoved();
  }
}
