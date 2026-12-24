import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../utils/timed_lyrics.dart';
import '../widgets/apple_lyrics_line.dart';
import '../widgets/audio_spectrum.dart';
import '../widgets/oz_glass.dart';
import 'car_mode_screen.dart';
import 'lyric_quote_sheet.dart';
import 'story_share_sheet.dart';

class NowPlayingSheet extends StatefulWidget {
  const NowPlayingSheet({super.key});

  @override
  State<NowPlayingSheet> createState() => _NowPlayingSheetState();
}

class _NowPlayingSheetState extends State<NowPlayingSheet> {
  bool _showSpectrum = false;
  bool _karaokeMode = false;
  bool _syncMode = false;
  List<TimedLyricLine> _draftLines = [];
  int _stampCursor = 0;
  int _lastScrolledIdx = -1;
  String? _lastTrackId;
  final _lyricsScrollCtrl = ScrollController();

  @override
  void dispose() {
    _lyricsScrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final track = music.activeTrack;
    if (track == null) return const SizedBox.shrink();

    final dark = music.darkMode;
    final border = dark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE5E5E5);
    final pillBg = dark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.white.withValues(alpha: 0.85);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B6B6B);
    const accent = Color(0xFFFF5500);

    final coverImg = decodeDataUrlImage(track.coverImageUrl);
    final totalSec = music.duration.inSeconds > 0
        ? music.duration.inSeconds
        : track.durationSec;
    final currentSec = music.position.inSeconds.clamp(0, totalSec);
    final progress = totalSec > 0 ? currentSec / totalSec : 0.0;

    return OzAmbientBackground(
      darkMode: dark,
      coverImage: coverImg,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              // Web mobil görünümündeki gibi üst tutamaç + yüzen cam üst bar
              const SizedBox(height: 6),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: (dark ? Colors.white : Colors.black).withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                child: OzGlassBar(
                  darkMode: dark,
                  borderRadius: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.85),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${AppStrings.of(music.lang, 'nowPlaying').toUpperCase()} · ${track.genre}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            color: muted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => Navigator.of(context).pop(),
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: pillBg,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: fg),
                              const SizedBox(width: 2),
                              Text(
                                music.lang == 'en' ? 'Close' : 'Kapat',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: fg,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Ana Kaydırılabilir İçerik (Web Mobil Düzeni: 1. Kapak -> 2. Cam Kontroller -> 3. Altta Sözler -> 4. Detaylar)
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. BÜYÜK ALBÜM KAPAĞI (Her zaman üstte, ambiyans ışıklı)
                      Center(
                        child: SizedBox(
                          width: 268,
                          height: 268,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              ImageFiltered(
                                imageFilter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                                child: Opacity(
                                  opacity: 0.62,
                                  child: Container(
                                    width: 240,
                                    height: 240,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(30),
                                      gradient: coverImg == null
                                          ? const RadialGradient(
                                              colors: [Color(0x99FF5500), Color(0x221C1C1C)],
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
                                width: 244,
                                height: 244,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(24),
                                  gradient: coverImg == null
                                      ? LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: dark
                                              ? const [
                                                  Color(0xD9FF5500),
                                                  Color(0xFF3A1608),
                                                  Color(0xFF0E0E12),
                                                ]
                                              : const [
                                                  Color(0x33FF5500),
                                                  Color(0xFFE5E5E5),
                                                ],
                                        )
                                      : null,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: dark ? 0.16 : 0.35),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.50),
                                      blurRadius: 32,
                                      offset: const Offset(0, 16),
                                    ),
                                  ],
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
                                          color: dark ? Colors.white : const Color(0xFF262626),
                                          fontSize: 52,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -1,
                                        ),
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 18),

                      // 2. CAM KONTROL KARTI (oz-glass-card)
                      OzGlassCard(
                        darkMode: dark,
                        borderRadius: 24,
                        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        track.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.4,
                                          color: fg,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        track.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 13, color: muted),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // Beğen Cam Butonu
                                InkWell(
                                  onTap: () => music.toggleLike(track.id),
                                  borderRadius: BorderRadius.circular(99),
                                  child: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: track.likedByMe
                                          ? accent.withValues(alpha: 0.16)
                                          : pillBg,
                                      border: Border.all(
                                        color: track.likedByMe
                                            ? accent.withValues(alpha: 0.55)
                                            : border,
                                      ),
                                    ),
                                    child: Icon(
                                      track.likedByMe
                                          ? Icons.favorite_rounded
                                          : Icons.favorite_border_rounded,
                                      size: 19,
                                      color: track.likedByMe ? accent : fg,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // Daha Fazla Seçenek Cam Menüsü (Web'deki ... menüsü)
                                PopupMenuButton<String>(
                                  tooltip: music.lang == 'en'
                                      ? 'More options'
                                      : 'Daha fazla seçenek',
                                  color: dark ? const Color(0xFF14141A) : Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(color: border),
                                  ),
                                  onSelected: (value) {
                                    switch (value) {
                                      case 'karaoke':
                                        setState(() => _karaokeMode = !_karaokeMode);
                                        break;
                                      case 'spectrum':
                                        setState(() => _showSpectrum = !_showSpectrum);
                                        break;
                                      case 'radio':
                                        music.toggleRadioMode();
                                        break;
                                      case 'car':
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => const CarModeScreen(),
                                          ),
                                        );
                                        break;
                                      case 'story':
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => StoryShareSheet(track: track),
                                          ),
                                        );
                                        break;
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      value: 'karaoke',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.mic_none_rounded,
                                            size: 17,
                                            color: _karaokeMode ? accent : fg,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              'Karaoke',
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: _karaokeMode ? accent : fg,
                                              ),
                                            ),
                                          ),
                                          if (_karaokeMode)
                                            const Icon(Icons.check_rounded, size: 16, color: accent),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'spectrum',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.graphic_eq_rounded,
                                            size: 17,
                                            color: _showSpectrum ? accent : fg,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              music.lang == 'en' ? 'Spectrum' : 'Spektrum',
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: _showSpectrum ? accent : fg,
                                              ),
                                            ),
                                          ),
                                          if (_showSpectrum)
                                            const Icon(Icons.check_rounded, size: 16, color: accent),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'radio',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.radio_rounded,
                                            size: 17,
                                            color: music.radioMode ? accent : fg,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              music.lang == 'en'
                                                  ? 'Similar Tracks Radio'
                                                  : 'Benzer Şarkılar Radyosu',
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: music.radioMode ? accent : fg,
                                              ),
                                            ),
                                          ),
                                          if (music.radioMode)
                                            const Icon(Icons.check_rounded, size: 16, color: accent),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'car',
                                      child: Row(
                                        children: [
                                          const Icon(Icons.directions_car_outlined,
                                              size: 17, color: accent),
                                          const SizedBox(width: 10),
                                          Text(
                                            music.lang == 'en' ? 'Car Mode' : 'Sürüş Modu',
                                            style: TextStyle(fontSize: 13, color: fg),
                                          ),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
                                      value: 'story',
                                      child: Row(
                                        children: [
                                          const Icon(Icons.auto_awesome_motion_outlined,
                                              size: 17, color: accent),
                                          const SizedBox(width: 10),
                                          Text(
                                            music.lang == 'en'
                                                ? 'Share Story'
                                                : 'Story Paylaş',
                                            style: TextStyle(fontSize: 13, color: fg),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  child: Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: pillBg,
                                      border: Border.all(color: border),
                                    ),
                                    child: Icon(Icons.more_horiz_rounded, size: 20, color: fg),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 14),

                            // İlerleme Çubuğu
                            SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 6,
                                activeTrackColor: accent,
                                inactiveTrackColor:
                                    dark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE5E5E5),
                                thumbColor: accent,
                                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                              ),
                              child: Slider(
                                value: progress.clamp(0.0, 1.0),
                                onChanged: (frac) {
                                  music.seek(Duration(seconds: (frac * totalSec).round()));
                                },
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    formatTime(currentSec),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                      color: muted,
                                    ),
                                  ),
                                  Text(
                                    formatTime(totalSec),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                      color: muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            if (_showSpectrum) ...[
                              const SizedBox(height: 10),
                              AudioSpectrum(
                                isPlaying: music.isPlaying,
                                darkMode: dark,
                                peaks: track.waveform,
                                progress: progress,
                              ),
                            ],

                            const SizedBox(height: 12),

                            // Oynatma Kontrolleri
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                IconButton(
                                  onPressed: music.toggleShuffle,
                                  icon: Icon(
                                    Icons.shuffle_rounded,
                                    size: 20,
                                    color: music.shuffle ? accent : muted,
                                  ),
                                ),
                                IconButton(
                                  onPressed: music.playPrev,
                                  icon: Icon(Icons.skip_previous_rounded, size: 30, color: fg),
                                ),
                                InkWell(
                                  onTap: music.togglePlayPause,
                                  borderRadius: BorderRadius.circular(32),
                                  child: Container(
                                    width: 60,
                                    height: 60,
                                    decoration: BoxDecoration(
                                      color: accent,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: accent.withValues(alpha: 0.45),
                                          blurRadius: 20,
                                          offset: const Offset(0, 6),
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      music.isPlaying
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      color: Colors.white,
                                      size: 32,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: music.playNext,
                                  icon: Icon(Icons.skip_next_rounded, size: 30, color: fg),
                                ),
                                IconButton(
                                  onPressed: music.toggleRepeatOne,
                                  icon: Icon(
                                    Icons.repeat_one_rounded,
                                    size: 20,
                                    color: music.repeatOne ? accent : muted,
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 14),

                            // Anlık Emoji Tepkileri
                            Builder(
                              builder: (_) {
                                final nearby = track.reactions
                                    .where((r) => (r.timestampSec - currentSec).abs() <= 2)
                                    .toList();
                                final nearbyEmojis =
                                    nearby.map((r) => r.emoji).toSet().take(4).join(' ');
                                return Row(
                                  children: [
                                    Expanded(
                                      child: Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: ['🔥', '❤️', '🎧', '👏'].map((emoji) {
                                          final count = track.reactions
                                              .where((r) => r.emoji == emoji)
                                              .length;
                                          return InkWell(
                                            onTap: () =>
                                                music.addReaction(track.id, emoji, currentSec),
                                            borderRadius: BorderRadius.circular(16),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 9,
                                                vertical: 5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: pillBg,
                                                borderRadius: BorderRadius.circular(16),
                                                border: Border.all(color: border),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(emoji, style: const TextStyle(fontSize: 13)),
                                                  if (count > 0) ...[
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      '$count',
                                                      style: TextStyle(fontSize: 10, color: muted),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                    if (nearby.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: accent.withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(
                                            color: accent.withValues(alpha: 0.4),
                                          ),
                                        ),
                                        child: Text(
                                          '$nearbyEmojis ${nearby.length}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: accent,
                                          ),
                                        ),
                                      ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // 3. ŞARKI SÖZLERİ CAM KARTI (Web mobil görünümü gibi kontrollerin ALTINDA!)
                      Builder(
                        builder: (_) {
                          if (_lastTrackId != track.id) {
                            _lastTrackId = track.id;
                            _syncMode = false;
                            _draftLines = [];
                            _stampCursor = 0;
                            _lastScrolledIdx = -1;
                          }
                          final parsedRaw = parseRawTimedLyrics(track.lyrics, totalSec);
                          final parsedDisplay =
                              parseTimedLyricsWithInterludes(track.lyrics, totalSec);
                          final timedLines = _syncMode ? _draftLines : parsedDisplay;
                          final currentDouble = music.position.inMilliseconds / 1000.0;
                          final activeIdx = getActiveLyricIndex(timedLines, currentDouble);

                          if (!_syncMode && activeIdx >= 0 && activeIdx != _lastScrolledIdx) {
                            _lastScrolledIdx = activeIdx;
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (!_lyricsScrollCtrl.hasClients) return;
                              final target = (activeIdx * 38.0 - 90.0)
                                  .clamp(0.0, _lyricsScrollCtrl.position.maxScrollExtent);
                              _lyricsScrollCtrl.animateTo(
                                target,
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOut,
                              );
                            });
                          }

                          return OzGlassCard(
                            darkMode: dark,
                            borderRadius: 24,
                            padding: const EdgeInsets.all(16),
                            child: SizedBox(
                              height: _karaokeMode ? 400 : 300,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        AppStrings.of(music.lang, 'timedLyrics'),
                                        style: TextStyle(
                                          fontSize: 11,
                                          letterSpacing: 1.0,
                                          fontWeight: FontWeight.w700,
                                          color: muted,
                                        ),
                                      ),
                                      const Spacer(),
                                      if (timedLines.isNotEmpty && !_syncMode) ...[
                                        if (context
                                                .watch<CloudSyncService>()
                                                .syncingLyricTrackId ==
                                            track.id) ...[
                                          const Text(
                                            'Eşitleniyor...',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: accent,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                        ],
                                        if (parsedRaw.isNotEmpty) ...[
                                          OutlinedButton.icon(
                                            onPressed: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute<void>(
                                                  builder: (_) => LyricQuoteSheet(track: track),
                                                ),
                                              );
                                            },
                                            icon: Icon(
                                              Icons.format_quote_rounded,
                                              size: 13,
                                              color: muted,
                                            ),
                                            label: Text(
                                              music.lang == 'en' ? 'Card' : 'Kart',
                                              style: TextStyle(fontSize: 11, color: fg),
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              side: BorderSide(color: border),
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              minimumSize: Size.zero,
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                        ],
                                        OutlinedButton.icon(
                                          onPressed: () {
                                            setState(() {
                                              _draftLines =
                                                  List<TimedLyricLine>.from(parsedRaw);
                                              _stampCursor = 0;
                                              _syncMode = true;
                                            });
                                          },
                                          icon: Icon(
                                            Icons.schedule_rounded,
                                            size: 13,
                                            color: muted,
                                          ),
                                          label: Text(
                                            music.lang == 'en' ? 'Sync' : 'Elle',
                                            style: TextStyle(fontSize: 11, color: fg),
                                          ),
                                          style: OutlinedButton.styleFrom(
                                            side: BorderSide(color: border),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            minimumSize: Size.zero,
                                          ),
                                        ),
                                      ],
                                      if (_syncMode) ...[
                                        InkWell(
                                          onTap: () => setState(() {
                                            _draftLines = _draftLines
                                                .map((l) => TimedLyricLine(
                                                      timeSec: (l.timeSec - 1).clamp(
                                                        0.0,
                                                        totalSec > 0
                                                            ? (totalSec - 1).toDouble()
                                                            : 0.0,
                                                      ),
                                                      endSec: l.endSec,
                                                      text: l.text,
                                                    ))
                                                .toList();
                                          }),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                              vertical: 2,
                                            ),
                                            child: Text(
                                              '-1s',
                                              style: TextStyle(fontSize: 11, color: fg),
                                            ),
                                          ),
                                        ),
                                        InkWell(
                                          onTap: () => setState(() {
                                            _draftLines = _draftLines
                                                .map((l) => TimedLyricLine(
                                                      timeSec: (l.timeSec + 1).clamp(
                                                        0.0,
                                                        totalSec > 0
                                                            ? (totalSec - 1).toDouble()
                                                            : 0.0,
                                                      ),
                                                      endSec: l.endSec,
                                                      text: l.text,
                                                    ))
                                                .toList();
                                          }),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                              vertical: 2,
                                            ),
                                            child: Text(
                                              '+1s',
                                              style: TextStyle(fontSize: 11, color: fg),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        FilledButton(
                                          onPressed: () {
                                            final formatted = _draftLines
                                                .map((l) => '${formatLrcTag(l.timeSec)} ${l.text}')
                                                .join('\n');
                                            music.updateTrackLyrics(track.id, formatted);
                                            context
                                                .read<CloudSyncService>()
                                                .updateCommunityTrackLyrics(track.id, formatted);
                                            setState(() => _syncMode = false);
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Şarkı sözleri zamanlandı ve buluta senkronize edildi',
                                                ),
                                                duration: Duration(seconds: 2),
                                              ),
                                            );
                                          },
                                          style: FilledButton.styleFrom(
                                            backgroundColor: accent,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            minimumSize: Size.zero,
                                          ),
                                          child: const Text('Kaydet', style: TextStyle(fontSize: 11)),
                                        ),
                                        const SizedBox(width: 4),
                                        InkWell(
                                          onTap: () => setState(() => _syncMode = false),
                                          child: Icon(Icons.close_rounded, size: 16, color: muted),
                                        ),
                                      ],
                                    ],
                                  ),
                                  if (_syncMode && timedLines.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              'Satır #${_stampCursor + 1}: ${timedLines[_stampCursor].text}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(fontSize: 11, color: fg),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          FilledButton(
                                            onPressed: () {
                                              setState(() {
                                                _draftLines[_stampCursor] = TimedLyricLine(
                                                  timeSec: currentDouble,
                                                  endSec: _draftLines[_stampCursor].endSec,
                                                  text: _draftLines[_stampCursor].text,
                                                );
                                                if (_stampCursor < _draftLines.length - 1) {
                                                  _stampCursor++;
                                                }
                                              });
                                            },
                                            style: FilledButton.styleFrom(
                                              backgroundColor: accent,
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 4,
                                              ),
                                              minimumSize: Size.zero,
                                            ),
                                            child: Text(
                                              'Damgala (${formatTime(currentSec)})',
                                              style: const TextStyle(fontSize: 10),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 10),
                                  Expanded(
                                    child: timedLines.isEmpty
                                        ? Center(
                                            child: Text(
                                              AppStrings.of(music.lang, 'noLyrics'),
                                              textAlign: TextAlign.center,
                                              style: TextStyle(fontSize: 14, color: muted),
                                            ),
                                          )
                                        : ListView.builder(
                                            controller: _lyricsScrollCtrl,
                                            itemCount: timedLines.length,
                                            itemBuilder: (_, idx) {
                                              final line = timedLines[idx];
                                              final isActive = _syncMode
                                                  ? idx == _stampCursor
                                                  : idx == activeIdx;
                                              final isPast = !_syncMode &&
                                                  activeIdx >= 0 &&
                                                  idx < activeIdx;
                                              final lineProgress = isActive
                                                  ? ((currentDouble - line.timeSec) /
                                                          ((line.endSec - line.timeSec)
                                                              .clamp(0.4, 9999.0)))
                                                      .clamp(0.0, 1.0)
                                                  : (isPast ? 1.0 : 0.0);

                                              if (line.isInterlude && !_syncMode) {
                                                return InkWell(
                                                  onTap: () => music.seek(
                                                    Duration(
                                                      milliseconds: (line.timeSec * 1000).round(),
                                                    ),
                                                  ),
                                                  child: Padding(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 10,
                                                    ),
                                                    child: InterludeDots(
                                                      isActive: isActive,
                                                      progress: lineProgress,
                                                      color: fg,
                                                    ),
                                                  ),
                                                );
                                              }

                                              return InkWell(
                                                onTap: () {
                                                  if (_syncMode) {
                                                    setState(() {
                                                      _draftLines[idx] = TimedLyricLine(
                                                        timeSec: currentDouble,
                                                        endSec: line.endSec,
                                                        text: line.text,
                                                      );
                                                      _stampCursor = (idx + 1)
                                                          .clamp(0, _draftLines.length - 1);
                                                    });
                                                  } else {
                                                    music.seek(
                                                      Duration(
                                                        milliseconds:
                                                            (line.timeSec * 1000).round(),
                                                      ),
                                                    );
                                                  }
                                                },
                                                borderRadius: BorderRadius.circular(10),
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 8,
                                                  ),
                                                  margin: const EdgeInsets.only(bottom: 4),
                                                  decoration: BoxDecoration(
                                                    color: (_syncMode && isActive)
                                                        ? accent.withValues(alpha: 0.14)
                                                        : Colors.transparent,
                                                    border: (_syncMode && isActive)
                                                        ? const Border(
                                                            left: BorderSide(
                                                              color: accent,
                                                              width: 2.5,
                                                            ),
                                                          )
                                                        : null,
                                                  ),
                                                  child: Row(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.baseline,
                                                    textBaseline: TextBaseline.alphabetic,
                                                    children: [
                                                      if (_syncMode) ...[
                                                        Text(
                                                          formatTime(line.timeSec.floor()),
                                                          style: TextStyle(
                                                            fontSize: 11,
                                                            fontFamily: 'monospace',
                                                            color: isActive ? accent : muted,
                                                          ),
                                                        ),
                                                        const SizedBox(width: 10),
                                                      ],
                                                      Expanded(
                                                        child: (isActive && !_syncMode)
                                                            ? AppleLyricText(
                                                                text: line.text,
                                                                progress: lineProgress,
                                                                color: fg,
                                                                fontSize: _karaokeMode ? 24 : 18,
                                                              )
                                                            : Text(
                                                                line.text,
                                                                style: TextStyle(
                                                                  fontSize:
                                                                      _karaokeMode ? 19 : 16,
                                                                  height: 1.4,
                                                                  fontWeight: FontWeight.w600,
                                                                  color: (_syncMode && isActive)
                                                                      ? accent
                                                                      : fg.withValues(
                                                                          alpha: _syncMode
                                                                              ? 0.85
                                                                              : (isPast
                                                                                  ? 0.34
                                                                                  : 0.42),
                                                                        ),
                                                                ),
                                                              ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 16),

                      // 4. HİKAYE & NOTLAR CAM KARTI
                      if ((track.story != null && track.story!.trim().isNotEmpty) ||
                          (track.musicalKey != null && track.musicalKey!.trim().isNotEmpty) ||
                          track.bpm != null ||
                          (track.chords != null && track.chords!.trim().isNotEmpty)) ...[
                        OzGlassCard(
                          darkMode: dark,
                          borderRadius: 22,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                music.lang == 'en'
                                    ? 'BEHIND THE TRACK'
                                    : 'ŞARKININ HİKAYESİ & NOTLAR',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  if (track.musicalKey != null &&
                                      track.musicalKey!.trim().isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: pillBg,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: border),
                                      ),
                                      child: Text(
                                        'Ton: ${track.musicalKey}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: fg,
                                        ),
                                      ),
                                    ),
                                  if (track.bpm != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: pillBg,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: border),
                                      ),
                                      child: Text(
                                        '${track.bpm} BPM',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: fg,
                                        ),
                                      ),
                                    ),
                                  if (track.chords != null && track.chords!.trim().isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: accent.withValues(alpha: 0.4),
                                        ),
                                      ),
                                      child: Text(
                                        track.chords!,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontFamily: 'monospace',
                                          color: accent,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              if (track.story != null && track.story!.trim().isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  track.story!,
                                  style: TextStyle(fontSize: 12, height: 1.5, color: muted),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // 5. A-B TEKRAR, SES PROFİLİ, HIZ VE UYKU ZAMANLAYICISI CAM KARTI
                      OzGlassCard(
                        darkMode: dark,
                        borderRadius: 22,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: music.setLoopA,
                                  icon: Icon(
                                    Icons.repeat_rounded,
                                    size: 14,
                                    color: music.loopASec != null ? accent : muted,
                                  ),
                                  label: Text(
                                    music.loopASec != null
                                        ? 'A: ${formatTime(music.loopASec!)}'
                                        : AppStrings.of(music.lang, 'pointA'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: music.loopASec != null ? accent : fg,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(
                                      color: music.loopASec != null ? accent : border,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    minimumSize: Size.zero,
                                  ),
                                ),
                                OutlinedButton(
                                  onPressed: music.loopASec == null ? null : music.setLoopB,
                                  style: OutlinedButton.styleFrom(
                                    backgroundColor:
                                        music.loopBSec != null ? accent : pillBg,
                                    side: BorderSide(
                                      color: music.loopBSec != null ? accent : border,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    minimumSize: Size.zero,
                                  ),
                                  child: Text(
                                    music.loopBSec != null
                                        ? 'B: ${formatTime(music.loopBSec!)}'
                                        : AppStrings.of(music.lang, 'pointB'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: music.loopBSec != null ? Colors.white : fg,
                                    ),
                                  ),
                                ),
                                if (music.loopASec != null || music.loopBSec != null)
                                  TextButton(
                                    onPressed: music.clearLoop,
                                    child: Text(
                                      AppStrings.of(music.lang, 'clear'),
                                      style: TextStyle(fontSize: 11, color: muted),
                                    ),
                                  ),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    final url =
                                        'https://ozsound.com/?track=${Uri.encodeComponent(track.id)}&t=$currentSec';
                                    Clipboard.setData(ClipboardData(text: url));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          '${formatTime(currentSec)} anından link kopyalandı',
                                        ),
                                        duration: const Duration(seconds: 2),
                                      ),
                                    );
                                  },
                                  icon: Icon(Icons.link_rounded, size: 14, color: muted),
                                  label: Text(
                                    '${formatTime(currentSec)} paylaş',
                                    style: TextStyle(fontSize: 11, color: fg),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: border),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    minimumSize: Size.zero,
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 18),

                            Text(
                              music.lang == 'en' ? 'SOUND PROFILE' : 'SES PROFİLİ',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: muted,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: SpatialMode.values.map((mode) {
                                final active = music.spatialMode == mode;
                                return ChoiceChip(
                                  label: Text(mode.label),
                                  selected: active,
                                  onSelected: (_) => music.setSpatialMode(mode),
                                  selectedColor: accent,
                                  backgroundColor: pillBg,
                                  side: BorderSide(color: active ? accent : border),
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: active ? Colors.white : fg,
                                  ),
                                );
                              }).toList(),
                            ),

                            const SizedBox(height: 18),

                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        music.lang == 'en' ? 'PLAYBACK SPEED' : 'ÇALMA HIZI',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.8,
                                          color: muted,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 6,
                                        children: [0.85, 1.0, 1.25].map((rate) {
                                          final active =
                                              (music.playbackRate - rate).abs() < 0.01;
                                          final label = rate == 0.85
                                              ? '0.85x'
                                              : rate == 1.0
                                                  ? '1x'
                                                  : '1.25x';
                                          return OutlinedButton(
                                            onPressed: () => music.setPlaybackRate(rate),
                                            style: OutlinedButton.styleFrom(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 6,
                                              ),
                                              minimumSize: Size.zero,
                                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                              side: BorderSide(
                                                color: active ? accent : border,
                                              ),
                                              backgroundColor: active ? accent : pillBg,
                                            ),
                                            child: Text(
                                              label,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: active ? Colors.white : fg,
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      music.lang == 'en'
                                          ? 'SLEEP TIMER'
                                          : 'UYKU ZAMANLAYICISI',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                        color: muted,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    PopupMenuButton<int?>(
                                      onSelected: (val) =>
                                          music.setSleepTimer(val == 0 ? null : val),
                                      itemBuilder: (_) => [
                                        PopupMenuItem(
                                          value: 0,
                                          child: Text(music.lang == 'en' ? 'Off' : 'Kapalı'),
                                        ),
                                        PopupMenuItem(
                                          value: 15,
                                          child: Text(
                                            music.lang == 'en' ? '15 min' : '15 dakika',
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 30,
                                          child: Text(
                                            music.lang == 'en' ? '30 min' : '30 dakika',
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 60,
                                          child: Text(
                                            music.lang == 'en' ? '60 min' : '60 dakika',
                                          ),
                                        ),
                                      ],
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          color: pillBg,
                                          border: Border.all(
                                            color: music.sleepMinutesLeft != null
                                                ? accent
                                                : border,
                                          ),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.timer_outlined,
                                              size: 15,
                                              color: music.sleepMinutesLeft != null
                                                  ? accent
                                                  : muted,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              music.sleepMinutesLeft != null
                                                  ? '${music.sleepMinutesLeft} ${music.lang == 'en' ? 'min' : 'dk'}'
                                                  : (music.lang == 'en' ? 'Off' : 'Kapalı'),
                                              style: TextStyle(fontSize: 12, color: fg),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
