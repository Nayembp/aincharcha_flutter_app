import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Reusable search TextField with built-in Bengali/English Voice Search
/// and a sound-reactive animated microphone icon (without "listening" text).
class VoiceSearchField extends StatefulWidget {
  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;
  final bool isDark;
  final EdgeInsetsGeometry? contentPadding;

  const VoiceSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.onClear,
    required this.isDark,
    this.contentPadding,
  });

  @override
  State<VoiceSearchField> createState() => _VoiceSearchFieldState();
}

class _VoiceSearchFieldState extends State<VoiceSearchField> with SingleTickerProviderStateMixin {
  final SpeechToText _speech = SpeechToText();
  bool _speechReady = false;
  bool _isListening = false;
  double _soundLevel = 0.0;
  Timer? _silenceTimer;
  late final AnimationController _shakeCtrl;

  @override
  void initState() {
    super.initState();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _initSpeech();
  }

  Future<void> _initSpeech() async {
    try {
      _speechReady = await _speech.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            _silenceTimer?.cancel();
            if (mounted) {
              setState(() {
                _isListening = false;
                _soundLevel = 0.0;
              });
            }
            _shakeCtrl.stop();
          }
        },
        onError: (_) {
          _silenceTimer?.cancel();
          if (mounted) {
            setState(() {
              _isListening = false;
              _soundLevel = 0.0;
            });
          }
          _shakeCtrl.stop();
        },
      );
    } catch (_) {
      _speechReady = false;
    }
  }

  @override
  void dispose() {
    _silenceTimer?.cancel();
    _speech.stop();
    _shakeCtrl.dispose();
    super.dispose();
  }

  void _resetSilenceTimer({int seconds = 5}) {
    _silenceTimer?.cancel();
    _silenceTimer = Timer(Duration(seconds: seconds), () {
      if (_isListening) {
        _stopVoice();
      }
    });
  }

  Future<void> _stopVoice() async {
    _silenceTimer?.cancel();
    await _speech.stop();
    if (mounted) {
      setState(() {
        _isListening = false;
        _soundLevel = 0.0;
      });
    }
    _shakeCtrl.stop();
  }

  Future<void> _toggleVoice() async {
    if (_isListening) {
      await _stopVoice();
      return;
    }

    if (!_speechReady) {
      await _initSpeech();
    }

    if (!_speechReady || !mounted) return;
    setState(() => _isListening = true);
    _shakeCtrl.repeat(reverse: true);
    _resetSilenceTimer(seconds: 5);

    await _speech.listen(
      localeId: 'bn_BD',
      pauseFor: const Duration(seconds: 3),
      listenFor: const Duration(seconds: 15),
      listenOptions: SpeechListenOptions(
        listenMode: ListenMode.dictation,
        partialResults: true,
        cancelOnError: false,
      ),
      onSoundLevelChange: (level) {
        if (!mounted) return;
        // Typical speech_to_text level ranges roughly -2..10 or 0..10
        final normalized = ((level + 2.0) / 12.0).clamp(0.0, 1.0);
        if (normalized > 0.30) {
          _resetSilenceTimer(seconds: 4);
        }
        setState(() => _soundLevel = normalized);
      },
      onResult: (result) {
        if (!mounted) return;
        final text = result.recognizedWords;
        if (text.trim().isNotEmpty) {
          _resetSilenceTimer(seconds: 4);
        }
        widget.controller.text = text;
        widget.controller.selection = TextSelection.fromPosition(TextPosition(offset: text.length));
        widget.onChanged(text.trim());
        if (result.finalResult) {
          _stopVoice();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasText = widget.controller.text.isNotEmpty;
    return TextField(
      controller: widget.controller,
      onChanged: (v) {
        setState(() {});
        widget.onChanged(v.trim());
      },
      style: AppTheme.bnStyle(fontSize: 13.0),
      decoration: InputDecoration(
        hintText: widget.hintText,
        hintStyle: AppTheme.bnStyle(fontSize: 12.5, color: Colors.grey),
        prefixIcon: const Icon(Icons.search_rounded, size: 19),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasText)
              IconButton(
                icon: const Icon(Icons.clear_rounded, size: 17),
                onPressed: () {
                  widget.controller.clear();
                  setState(() {});
                  if (widget.onClear != null) {
                    widget.onClear!();
                  } else {
                    widget.onChanged('');
                  }
                },
              ),
            AnimatedBuilder(
              animation: _shakeCtrl,
              builder: (_, _) {
                final activeBoost = _isListening ? (1.0 + 0.16 + (_soundLevel * 0.28)) : 1.0;
                final shakeAngle = _isListening
                    ? math.sin(_shakeCtrl.value * math.pi * 2) * (0.06 + _soundLevel * 0.18)
                    : 0.0;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    onTap: _toggleVoice,
                    borderRadius: BorderRadius.circular(20),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isListening
                            ? Colors.redAccent.withValues(alpha: 0.16 + _soundLevel * 0.18)
                            : AppColors.primary.withValues(alpha: 0.08),
                        boxShadow: _isListening
                            ? [
                                BoxShadow(
                                  color: Colors.redAccent.withValues(alpha: 0.25 + _soundLevel * 0.35),
                                  blurRadius: 6 + (_soundLevel * 8),
                                  spreadRadius: _soundLevel * 2.5,
                                ),
                              ]
                            : null,
                      ),
                      child: Transform.rotate(
                        angle: shakeAngle,
                        child: Transform.scale(
                          scale: activeBoost,
                          child: Icon(
                            _isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                            size: 19,
                            color: _isListening ? Colors.redAccent : AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        filled: true,
        fillColor: widget.isDark ? AppColors.darkSurface : Colors.white,
        contentPadding: widget.contentPadding ?? const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: widget.isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: widget.isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder,
          ),
        ),
      ),
    );
  }
}
