import 'dart:async';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../core/api/api_client.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bn_formatter.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/app_network_image.dart';

class CommunityChatScreen extends StatefulWidget {
  const CommunityChatScreen({super.key});

  @override
  State<CommunityChatScreen> createState() => _CommunityChatScreenState();
}

class _CommunityChatScreenState extends State<CommunityChatScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final SpeechToText _speech = SpeechToText();

  List<Map<String, dynamic>> _messages = [];
  int _onlineCount = 1;
  bool _isLoading = true;
  bool _isLoadingOlder = false;
  bool _hasMore = true;
  bool _isSending = false;
  bool _isListening = false;
  bool _speechReady = false;
  double _soundLevel = 0.0;
  Timer? _silenceTimer;
  late final AnimationController _micAnimCtrl;
  Map<String, dynamic>? _replyTo;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _micAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _initSpeech();
    _loadInitial();
    _scrollCtrl.addListener(_onScroll);
    _pollTimer = Timer.periodic(const Duration(seconds: 6), (_) => _pollNewMessages());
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
            _micAnimCtrl.stop();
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
          _micAnimCtrl.stop();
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
    _micAnimCtrl.dispose();
    _pollTimer?.cancel();
    _scrollCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  void _resetSilenceTimer({int seconds = 5}) {
    _silenceTimer?.cancel();
    _silenceTimer = Timer(Duration(seconds: seconds), () {
      if (_isListening) _stopVoice();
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
    _micAnimCtrl.stop();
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
    final prefixText = _msgCtrl.text.trim();
    setState(() => _isListening = true);
    _micAnimCtrl.repeat(reverse: true);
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
        final normalized = ((level + 2.0) / 12.0).clamp(0.0, 1.0);
        if (normalized > 0.30) _resetSilenceTimer(seconds: 4);
        setState(() => _soundLevel = normalized);
      },
      onResult: (result) {
        if (!mounted) return;
        final spoken = result.recognizedWords.trim();
        if (spoken.isNotEmpty) _resetSilenceTimer(seconds: 4);
        final combined = prefixText.isEmpty ? spoken : (spoken.isEmpty ? prefixText : '$prefixText $spoken');
        _msgCtrl.text = combined;
        _msgCtrl.selection = TextSelection.fromPosition(TextPosition(offset: combined.length));
        if (result.finalResult) _stopVoice();
      },
    );
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels <= 80 && !_isLoadingOlder && _hasMore && _messages.isNotEmpty) {
      _loadOlderMessages();
    }
  }

  Future<void> _loadInitial() async {
    try {
      final res = await ApiClient.dio.get('/chat/messages', queryParameters: {'limit': 25});
      if (res.data['success'] == true && mounted) {
        final list = (res.data['messages'] as List? ?? []).cast<Map<String, dynamic>>();
        setState(() {
          _messages = list;
          _onlineCount = int.tryParse(res.data['online_count']?.toString() ?? '') ?? 1;
          _hasMore = res.data['has_more'] == true;
          _isLoading = false;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadOlderMessages() async {
    if (_messages.isEmpty) return;
    setState(() => _isLoadingOlder = true);
    final firstId = BnFormatter.parseInt(_messages.first['id']);
    try {
      final res = await ApiClient.dio.get('/chat/messages', queryParameters: {'before_id': firstId, 'limit': 25});
      if (res.data['success'] == true && mounted) {
        final older = (res.data['messages'] as List? ?? []).cast<Map<String, dynamic>>();
        setState(() {
          _messages.insertAll(0, older);
          _hasMore = res.data['has_more'] == true;
          _isLoadingOlder = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingOlder = false);
    }
  }

  Future<void> _pollNewMessages() async {
    if (!mounted) return;
    final lastId = _messages.isNotEmpty ? BnFormatter.parseInt(_messages.last['id']) : 0;
    try {
      final res = await ApiClient.dio.get('/chat/messages', queryParameters: {'after_id': lastId, 'limit': 25});
      if (res.data['success'] == true && mounted) {
        final newer = (res.data['messages'] as List? ?? []).cast<Map<String, dynamic>>();
        setState(() {
          _onlineCount = int.tryParse(res.data['online_count']?.toString() ?? '') ?? 1;
          if (newer.isNotEmpty) {
            final existingIds = _messages.map((m) => m['id']).toSet();
            for (final m in newer) {
              if (!existingIds.contains(m['id'])) _messages.add(m);
            }
          }
        });
        if (newer.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
        }
      }
    } catch (_) {}
  }

  void _scrollToBottom() {
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _sendMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    final replyId = _replyTo?['id'];

    try {
      final res = await ApiClient.dio.post('/chat/messages', data: {
        'message': text,
        'reply_to_id': ?replyId,
      });
      if (res.data is Map && res.data['success'] == true && mounted) {
        _msgCtrl.clear();
        setState(() => _replyTo = null);
        await _pollNewMessages();
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
      } else if (mounted) {
        final msg = (res.data is Map ? res.data['message'] : null)?.toString() ?? 'বার্তা পাঠানো যায়নি।';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } on DioException catch (e) {
      if (mounted) {
        final data = e.response?.data;
        final msg = (data is Map && data['message'] != null)
            ? data['message'].toString()
            : 'বার্তা পাঠানো যায়নি। ইন্টারনেট বা লগইন চেক করুন।';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('বার্তা পাঠানো যায়নি। আবার চেষ্টা করুন।')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final myId = Provider.of<AuthProvider>(context).user?.id ?? 0;

    return Column(
      children: [
        // Online Header Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            border: Border(
              bottom: BorderSide(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.forum_rounded, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'আইনচর্চা কমিউনিটি চ্যাট',
                  style: AppTheme.bnStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF059669).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(color: Color(0xFF059669), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'অনলাইন: ${BnFormatter.toBn(_onlineCount)} জন',
                      style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        if (_isLoadingOlder)
          const Padding(
            padding: EdgeInsets.all(6),
            child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          ),

        // Message List
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _messages.isEmpty
                  ? Center(
                      child: Text(
                        'প্রথম বার্তা পাঠিয়ে আলোচনা শুরু করুন!',
                        style: AppTheme.bnStyle(fontSize: 13.5, color: Colors.grey),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                      itemCount: _messages.length,
                      itemBuilder: (ctx, i) {
                        final m = _messages[i];
                        final isMe = BnFormatter.parseInt(m['user_id']) == myId;
                        final name = (m['user_name'] ?? 'শিক্ষার্থী').toString();
                        final role = (m['user_role'] ?? 'student').toString();
                        final avatar = m['user_avatar']?.toString();
                        final replyUser = m['reply_user_name']?.toString();
                        final replyMsg = m['reply_message']?.toString();

                        return Align(
                          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                          child: InkWell(
                            onLongPress: () => setState(() => _replyTo = m),
                            onTap: () => setState(() => _replyTo = m),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: isMe
                                    ? AppColors.primary.withValues(alpha: isDark ? 0.25 : 0.12)
                                    : (isDark ? AppColors.darkSurface : Colors.white),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isMe
                                      ? AppColors.primary.withValues(alpha: 0.35)
                                      : (isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder),
                                  width: 0.8,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (!isMe) ...[
                                        CircleAvatar(
                                          radius: 10,
                                          backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                                          child: (avatar != null && avatar.isNotEmpty && !avatar.contains('user-profile.png'))
                                              ? AppNetworkImage(imageUrl: avatar, width: 20, height: 20, isCircle: true)
                                              : Icon(Icons.person_rounded, size: 13, color: AppColors.primary),
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Flexible(
                                        child: Text(
                                          isMe ? 'আপনি' : name,
                                          style: AppTheme.bnStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.bold,
                                            color: isMe ? AppColors.primary : (isDark ? Colors.white : Colors.black87),
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (role == 'admin' || role == 'super-admin' || role == 'teacher') ...[
                                        const SizedBox(width: 5),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                          decoration: BoxDecoration(
                                            color: Colors.amber.withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            role == 'teacher' ? 'শিক্ষক' : 'অ্যাডমিন',
                                            style: AppTheme.bnStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.amber.shade800),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(width: 6),
                                      const Icon(Icons.reply_rounded, size: 13, color: Colors.grey),
                                    ],
                                  ),
                                  if (replyMsg != null && replyMsg.isNotEmpty)
                                    Container(
                                      margin: const EdgeInsets.only(top: 5, bottom: 4),
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border(left: BorderSide(color: AppColors.primary, width: 2.5)),
                                      ),
                                      child: Text(
                                        '${replyUser ?? ''}: $replyMsg',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTheme.bnStyle(fontSize: 11, color: Colors.grey),
                                      ),
                                    ),
                                  const SizedBox(height: 4),
                                  Text(
                                    (m['message'] ?? '').toString(),
                                    style: AppTheme.bnStyle(fontSize: 13.5),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
        ),

        // Reply Preview Bar
        if (_replyTo != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            color: AppColors.primary.withValues(alpha: 0.08),
            child: Row(
              children: [
                Icon(Icons.reply_rounded, size: 16, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'রিপ্লাই: ${_replyTo!['user_name'] ?? ''} — ${_replyTo!['message'] ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bnStyle(fontSize: 11.5),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 17),
                  onPressed: () => setState(() => _replyTo = null),
                ),
              ],
            ),
          ),

        // Input Bar
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            border: Border(top: BorderSide(color: isDark ? AppColors.darkCardBorder : AppColors.lightCardBorder, width: 0.8)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _msgCtrl,
                  style: AppTheme.bnStyle(fontSize: 14.5),
                  minLines: 1,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'আপনার বার্তা লিখুন বা মুখে বলুন...',
                    hintStyle: AppTheme.bnStyle(fontSize: 13.5, color: Colors.grey),
                    filled: true,
                    fillColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    suffixIcon: AnimatedBuilder(
                      animation: _micAnimCtrl,
                      builder: (_, _) {
                        final scale = _isListening ? (1.0 + 0.14 + (_soundLevel * 0.24)) : 1.0;
                        final angle = _isListening
                            ? math.sin(_micAnimCtrl.value * math.pi * 2) * (0.06 + _soundLevel * 0.16)
                            : 0.0;
                        return InkWell(
                          onTap: _toggleVoice,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            margin: const EdgeInsets.all(4),
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isListening
                                  ? Colors.redAccent.withValues(alpha: 0.16 + _soundLevel * 0.18)
                                  : Colors.transparent,
                            ),
                            child: Transform.rotate(
                              angle: angle,
                              child: Transform.scale(
                                scale: scale,
                                child: Icon(
                                  _isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                                  size: 20,
                                  color: _isListening ? Colors.redAccent : AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CircleAvatar(
                backgroundColor: AppColors.primary,
                child: IconButton(
                  icon: _isSending
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                  onPressed: _sendMessage,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
