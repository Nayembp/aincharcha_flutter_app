import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/services/audio_lecture_player_service.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/bn_formatter.dart';
import '../providers/shell_navigation_provider.dart';
import '../providers/theme_provider.dart';
import '../screens/study/audio_lectures_screen.dart';

/// Persistent in-app floating audio player docked on the middle-right edge.
/// Tapping expands it to a full-width player with controls and direct link to AudioLecturesScreen.
class FloatingAudioPlayer extends StatefulWidget {
  const FloatingAudioPlayer({super.key});

  @override
  State<FloatingAudioPlayer> createState() => _FloatingAudioPlayerState();
}

class _FloatingAudioPlayerState extends State<FloatingAudioPlayer> {
  bool _expanded = false;

  String _formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(d.inMinutes.remainder(60));
    final seconds = twoDigits(d.inSeconds.remainder(60));
    return '${BnFormatter.toBn(minutes)}:${BnFormatter.toBn(seconds)}';
  }

  @override
  Widget build(BuildContext context) {
    final nav = Provider.of<ShellNavigationProvider>(context);
    final isDark = Provider.of<ThemeProvider>(context).isDarkMode;
    final playerService = AudioLecturePlayerService.instance;
    final screenHeight = MediaQuery.of(context).size.height;

    return ListenableBuilder(
      listenable: playerService,
      builder: (context, _) {
        final audio = playerService.currentAudio;
        if (audio == null) {
          _expanded = false;
          return const SizedBox.shrink();
        }
        if (nav.subPage is AudioLecturesScreen) {
          return const SizedBox.shrink();
        }

        final isPlaying = playerService.isPlaying;
        final pos = playerService.position;
        final dur = playerService.duration;
        final progress = dur.inMilliseconds > 0
            ? (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0)
            : 0.0;

        if (!_expanded) {
          // Compact Middle-Right Floating Docked Pill
          return Positioned(
            right: 0,
            top: (screenHeight * 0.40).clamp(120.0, 420.0),
            child: Material(
              color: Colors.transparent,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF022F97), Color(0xFF059669)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(24)),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 1.0),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 12,
                      offset: const Offset(-2, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () => setState(() => _expanded = true),
                      borderRadius: const BorderRadius.only(topLeft: Radius.circular(24)),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 10, 8, 6),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Stack(
                              alignment: Alignment.center,
                              children: [
                                SizedBox(
                                  width: 34,
                                  height: 34,
                                  child: CircularProgressIndicator(
                                    value: progress,
                                    strokeWidth: 2.5,
                                    backgroundColor: Colors.white24,
                                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                                  ),
                                ),
                                Icon(
                                  isPlaying ? Icons.graphic_eq_rounded : Icons.headphones_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'অডিও',
                              style: AppTheme.bnStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 1, thickness: 0.6, color: Colors.white24),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(
                            isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                          padding: const EdgeInsets.all(6),
                          constraints: const BoxConstraints(),
                          onPressed: isPlaying ? playerService.pause : playerService.resume,
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 17),
                          padding: const EdgeInsets.fromLTRB(2, 6, 8, 6),
                          constraints: const BoxConstraints(),
                          onPressed: playerService.stop,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // Expanded Full-Width Floating Player Card (Centered vertically on right/full width)
        return Positioned(
          left: 12,
          right: 12,
          top: (screenHeight * 0.32).clamp(90.0, 340.0),
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.4),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.22),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header: Icon + Title + Minimize/Close
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFF059669).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          isPlaying ? Icons.graphic_eq_rounded : Icons.headphones_rounded,
                          color: const Color(0xFF059669),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              audio.title,
                              style: AppTheme.bnStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${audio.subjectName} • ${_formatDuration(pos)} / ${_formatDuration(dur)}',
                              style: AppTheme.bnStyle(
                                fontSize: 11,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_fullscreen_rounded, size: 19, color: Colors.grey),
                        tooltip: 'মিনিমাইজ',
                        onPressed: () => setState(() => _expanded = false),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20, color: Colors.redAccent),
                        tooltip: 'বন্ধ করুন',
                        onPressed: () {
                          _expanded = false;
                          playerService.stop();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),

                  // Seek Slider
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 2.8,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                    ),
                    child: Slider(
                      value: pos.inSeconds.toDouble().clamp(
                            0.0,
                            dur.inSeconds.toDouble() > 0 ? dur.inSeconds.toDouble() : 100.0,
                          ),
                      min: 0.0,
                      max: dur.inSeconds.toDouble() > 0 ? dur.inSeconds.toDouble() : 100.0,
                      activeColor: const Color(0xFF059669),
                      inactiveColor: Colors.grey.withValues(alpha: 0.3),
                      onChanged: (val) => playerService.seek(Duration(seconds: val.toInt())),
                    ),
                  ),

                  // Controls Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.skip_previous_rounded,
                          size: 24,
                          color: playerService.hasPrevious ? null : Colors.grey.withValues(alpha: 0.4),
                        ),
                        onPressed: playerService.hasPrevious ? playerService.skipToPrevious : null,
                      ),
                      IconButton(
                        icon: const Icon(Icons.replay_10_rounded, size: 22),
                        onPressed: () {
                          final target = pos - const Duration(seconds: 10);
                          playerService.seek(target < Duration.zero ? Duration.zero : target);
                        },
                      ),
                      const SizedBox(width: 6),
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: const Color(0xFF059669),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                          onPressed: isPlaying ? playerService.pause : playerService.resume,
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        icon: const Icon(Icons.forward_10_rounded, size: 22),
                        onPressed: () {
                          final target = pos + const Duration(seconds: 10);
                          playerService.seek(target > dur ? dur : target);
                        },
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.skip_next_rounded,
                          size: 24,
                          color: playerService.hasNext ? null : Colors.grey.withValues(alpha: 0.4),
                        ),
                        onPressed: playerService.hasNext ? playerService.skipToNext : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  // Bottom Bar: Speed + Stop + Open Audio Screen
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      InkWell(
                        onTap: playerService.cyclePlaybackSpeed,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'স্পিড: ${playerService.playbackSpeed}x',
                            style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.primary),
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          setState(() => _expanded = false);
                          nav.pushSubPage(
                            AudioLecturesScreen(initialSubjectId: audio.subjectId),
                            title: 'অডিও লেকচার হাব',
                          );
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF059669).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'অডিও স্ক্রিনে যান →',
                            style: AppTheme.bnStyle(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF059669)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
