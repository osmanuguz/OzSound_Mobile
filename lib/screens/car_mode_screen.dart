import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../utils/timed_lyrics.dart';
import '../widgets/apple_lyrics_line.dart';

class CarModeScreen extends StatefulWidget {
  const CarModeScreen({super.key});

  @override
  State<CarModeScreen> createState() => _CarModeScreenState();
}

class _CarModeScreenState extends State<CarModeScreen> {
  final _lyricsScrollCtrl = ScrollController();
  int _lastScrolledIdx = -1;

  @override
  void dispose() {
    _lyricsScrollCtrl.dispose();
    super.dispose();
  }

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
          title: Text(AppStrings.of(music.lang, 'carMode')),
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

    if (activeIdx >= 0 && activeIdx != _lastScrolledIdx) {
      _lastScrolledIdx = activeIdx;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_lyricsScrollCtrl.hasClients) return;
        final target =
            (activeIdx * 48.0 - 110.0).clamp(0.0, _lyricsScrollCtrl.position.maxScrollExtent);
        _lyricsScrollCtrl.animateTo(
          target,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      });
    }

    final coverImg = decodeDataUrlImage(track.coverImageUrl);

    Widget buildLeftControls({required bool compact}) {
      final coverSize = compact ? 148.0 : 210.0;
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Ambiyanslı Albüm Kapağı
          SizedBox(
            width: coverSize + 24,
            height: coverSize + 24,
            child: Stack(
              alignment: Alignment.center,
              children: [
                ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: Opacity(
                    opacity: 0.5,
                    child: Container(
                      width: coverSize,
                      height: coverSize,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: coverImg == null
                            ? const RadialGradient(
                                colors: [Color(0x88FF5500), Color(0x221C1C1C)],
                              )
                            : null,
                        image: coverImg != null
                            ? DecorationImage(image: coverImg, fit: BoxFit.cover)
                            : null,
                      ),
                    ),
                  ),
                ),
                Container(
                  width: coverSize,
                  height: coverSize,
                  decoration: BoxDecoration(
                    color: const Color(0xFF171717),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                    image: coverImg != null
                        ? DecorationImage(image: coverImg, fit: BoxFit.cover)
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: coverImg == null
                      ? Text(
                          track.title.length >= 2
                              ? track.title.substring(0, 2).toUpperCase()
                              : track.title.toUpperCase(),
                          style: TextStyle(
                            color: const Color(0xFFA3A3A3),
                            fontSize: compact ? 32 : 44,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
          SizedBox(height: compact ? 10 : 14),
          Text(
            track.title,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 20 : 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            track.artist,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: const Color(0xFFA3A3A3),
              fontSize: compact ? 13 : 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: compact ? 12 : 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: const Color(0xFF262626),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFF5500)),
            ),
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatTime(currentSec),
                style: const TextStyle(color: Color(0xFFA3A3A3), fontSize: 11),
              ),
              Text(
                formatTime(totalSec),
                style: const TextStyle(color: Color(0xFFA3A3A3), fontSize: 11),
              ),
            ],
          ),
          SizedBox(height: compact ? 12 : 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _BigControlButton(
                icon: Icons.skip_previous_rounded,
                size: compact ? 54 : 62,
                iconSize: compact ? 28 : 32,
                onTap: music.playPrev,
              ),
              const SizedBox(width: 16),
              InkWell(
                onTap: music.togglePlayPause,
                borderRadius: BorderRadius.circular(42),
                child: Container(
                  width: compact ? 66 : 74,
                  height: compact ? 66 : 74,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFF5500),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    music.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: compact ? 36 : 42,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              _BigControlButton(
                icon: Icons.skip_next_rounded,
                size: compact ? 54 : 62,
                iconSize: compact ? 28 : 32,
                onTap: music.playNext,
              ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => music.toggleLike(track.id),
            icon: Icon(
              track.likedByMe ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: track.likedByMe ? const Color(0xFFFF5500) : Colors.white,
              size: 18,
            ),
            label: Text(
              track.likedByMe
                  ? AppStrings.of(music.lang, 'liked')
                  : AppStrings.of(music.lang, 'like'),
              style: TextStyle(
                color: track.likedByMe ? const Color(0xFFFF5500) : Colors.white,
                fontSize: 13,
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
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      );
    }

    Widget buildLyricsBox() {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF121212),
          border: Border.all(color: const Color(0xFF262626)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.of(music.lang, 'timedLyrics'),
              style: const TextStyle(
                color: Color(0xFF737373),
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: timedLines.isEmpty
                  ? Center(
                      child: Text(
                        AppStrings.of(music.lang, 'noLyrics'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xFF737373), fontSize: 13),
                      ),
                    )
                  : ListView.builder(
                      controller: _lyricsScrollCtrl,
                      itemCount: timedLines.length,
                      itemBuilder: (_, idx) {
                        final line = timedLines[idx];
                        final isActive = idx == activeIdx;
                        final isPast = activeIdx >= 0 && idx < activeIdx;
                        final lineProgress = isActive
                            ? ((currentDouble - line.timeSec) /
                                    ((line.endSec - line.timeSec).clamp(0.4, 9999.0)))
                                .clamp(0.0, 1.0)
                            : (isPast ? 1.0 : 0.0);

                        if (line.isInterlude) {
                          return InkWell(
                            onTap: () => music.seek(
                              Duration(milliseconds: (line.timeSec * 1000).round()),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: InterludeDots(
                                isActive: isActive,
                                progress: lineProgress,
                                color: Colors.white,
                                dotSize: 10,
                              ),
                            ),
                          );
                        }

                        return InkWell(
                          onTap: () => music.seek(
                            Duration(milliseconds: (line.timeSec * 1000).round()),
                          ),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: isActive
                                ? AppleLyricText(
                                    text: line.text,
                                    progress: lineProgress,
                                    color: Colors.white,
                                    fontSize: 20,
                                  )
                                : Text(
                                    line.text,
                                    style: TextStyle(
                                      fontSize: 17,
                                      height: 1.4,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white.withValues(alpha: isPast ? 0.28 : 0.4),
                                    ),
                                  ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF080808),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
          child: Column(
            children: [
              // Üst Bar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.directions_car_rounded, color: Color(0xFFFF5500), size: 20),
                      const SizedBox(width: 8),
                      Text(
                        AppStrings.of(music.lang, 'carMode'),
                        style: const TextStyle(
                          color: Color(0xFFFF5500),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 18, color: Colors.white),
                    label: Text(
                      AppStrings.of(music.lang, 'exit'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFF333333)),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Yatayda (genişlik >= 640) 2 sütun CarPlay, dikeyde üstte kapak+kontroller altta sözler kutusu
              Expanded(
                child: LayoutBuilder(
                  builder: (_, constraints) {
                    final isWide = constraints.maxWidth >= 640;
                    if (isWide) {
                      return Row(
                        children: [
                          Expanded(flex: 5, child: buildLeftControls(compact: false)),
                          const SizedBox(width: 20),
                          Expanded(flex: 7, child: buildLyricsBox()),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        buildLeftControls(compact: true),
                        const SizedBox(height: 14),
                        Expanded(child: buildLyricsBox()),
                      ],
                    );
                  },
                ),
              ),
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
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFF171717),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF2E2E2E)),
        ),
        child: Icon(icon, color: Colors.white, size: iconSize),
      ),
    );
  }
}
