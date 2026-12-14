import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../utils/timed_lyrics.dart';
import '../widgets/apple_lyrics_line.dart';

class CarModeScreen extends StatelessWidget {
  const CarModeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final track = music.activeTrack;
    if (track == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF080808),
        appBar: AppBar(
          backgroundColor: const Color(0xFF080808),
          foregroundColor: Colors.white,
          title: const Text('Sürüş Modu'),
        ),
        body: const Center(
          child: Text('Çalan parça yok', style: TextStyle(color: Colors.white70)),
        ),
      );
    }

    final totalSec = music.duration.inSeconds > 0
        ? music.duration.inSeconds
        : track.durationSec;
    final currentDouble = music.position.inMilliseconds / 1000.0;
    final currentSec = music.position.inSeconds.clamp(0, totalSec);
    final progress = totalSec > 0 ? currentSec / totalSec : 0.0;
    final timedLines = parseTimedLyricsWithInterludes(track.lyrics, totalSec);
    final activeIdx = getActiveLyricIndex(timedLines, currentDouble);
    final activeLine = activeIdx >= 0 ? timedLines[activeIdx] : null;
    final nextLine =
        (activeIdx >= 0 && activeIdx + 1 < timedLines.length) ? timedLines[activeIdx + 1] : null;
    final lineProgress = activeLine == null
        ? 0.0
        : ((currentDouble - activeLine.timeSec) /
                ((activeLine.endSec - activeLine.timeSec).clamp(0.4, 9999.0)))
            .clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: const Color(0xFF080808),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              // Üst Bar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.directions_car_rounded, color: Color(0xFFFF5500), size: 22),
                      const SizedBox(width: 8),
                      Text(
                        AppStrings.of(music.lang, 'carMode'),
                        style: const TextStyle(
                          color: Color(0xFFFF5500),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20, color: Colors.white),
                    label: Text(
                      AppStrings.of(music.lang, 'exit'),
                      style: const TextStyle(
                          color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF333333)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                  ),
                ],
              ),

              const Spacer(),

              // Parça Bilgisi
              Text(
                track.genre.toUpperCase(),
                style: const TextStyle(
                  color: Color(0xFF737373),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                track.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                track.artist,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFFA3A3A3),
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                ),
              ),

              if (activeLine != null) ...[
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF141414),
                    border: Border.all(color: const Color(0xFF262626)),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      if (activeLine.isInterlude)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: InterludeDots(
                            isActive: true,
                            progress: lineProgress,
                            color: Colors.white,
                            dotSize: 10,
                            centered: true,
                          ),
                        )
                      else
                        AppleLyricText(
                          text: activeLine.text,
                          progress: lineProgress,
                          color: Colors.white,
                          fontSize: 20,
                          centered: true,
                        ),
                      if (nextLine != null && !nextLine.isInterlude) ...[
                        const SizedBox(height: 8),
                        Text(
                          nextLine.text,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF737373),
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // Kalın İlerleme Çubuğu
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: const Color(0xFF262626),
                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFF5500)),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    formatTime(currentSec),
                    style: const TextStyle(color: Color(0xFFA3A3A3), fontSize: 13),
                  ),
                  Text(
                    formatTime(totalSec),
                    style: const TextStyle(color: Color(0xFFA3A3A3), fontSize: 13),
                  ),
                ],
              ),

              const Spacer(),

              // Dev Dokunmatik Kontroller
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _BigControlButton(
                    icon: Icons.skip_previous_rounded,
                    size: 76,
                    iconSize: 40,
                    onTap: music.playPrev,
                  ),
                  InkWell(
                    onTap: music.togglePlayPause,
                    borderRadius: BorderRadius.circular(52),
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFF5500),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        music.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 52,
                      ),
                    ),
                  ),
                  _BigControlButton(
                    icon: Icons.skip_next_rounded,
                    size: 76,
                    iconSize: 40,
                    onTap: music.playNext,
                  ),
                ],
              ),

              const SizedBox(height: 28),

              // Beğen Butonu
              SizedBox(
                width: double.infinity,
                height: 56,
                child: OutlinedButton.icon(
                  onPressed: () => music.toggleLike(track.id),
                  icon: Icon(
                    track.likedByMe ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    color: track.likedByMe ? const Color(0xFFFF5500) : Colors.white,
                    size: 24,
                  ),
                  label: Text(
                    track.likedByMe
                        ? AppStrings.of(music.lang, 'liked')
                        : AppStrings.of(music.lang, 'like'),
                    style: TextStyle(
                      color: track.likedByMe ? const Color(0xFFFF5500) : Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: track.likedByMe
                        ? const Color(0xFFFF5500).withValues(alpha: 0.14)
                        : const Color(0xFF141414),
                    side: BorderSide(
                      color: track.likedByMe
                          ? const Color(0xFFFF5500)
                          : const Color(0xFF2E2E2E),
                    ),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _BigControlButton extends StatelessWidget {
  const _BigControlButton({
    required this.icon,
    required this.size,
    required this.iconSize,
    required this.onTap,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFF171717),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFF2E2E2E)),
        ),
        child: Icon(icon, color: Colors.white, size: iconSize),
      ),
    );
  }
}
