import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../utils/timed_lyrics.dart';
import '../widgets/add_to_playlist_sheet.dart';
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
  final _bodyScrollCtrl = ScrollController();

  double _dragY = 0;
  bool _isDragging = false;
  double? _pointerStartY;

  @override
  void dispose() {
    _lyricsScrollCtrl.dispose();
    _bodyScrollCtrl.dispose();
    super.dispose();
  }

  void _onDragUpdate(double dy) {
    if (dy <= 0 && _dragY <= 0) return;
    setState(() {
      _isDragging = true;
      _dragY = (_dragY + dy).clamp(0.0, 340.0);
    });
  }

  void _onDragEnd({double velocity = 0}) {
    if (!_isDragging && _dragY == 0) return;
    final shouldClose = _dragY >= 90 || velocity > 650;
    if (shouldClose) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _isDragging = false;
      _dragY = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final track = music.activeTrack;
    if (track == null) return const SizedBox.shrink();

    final dark = music.darkMode;
    final bg = dark ? const Color(0xFF0B0B0D) : const Color(0xFFFAFAFA);
    final border = dark ? const Color(0xFF242429) : const Color(0xFFE5E5E5);
    final pillBg = dark ? const Color(0xFF131316) : Colors.white;
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);
    const accent = Color(0xFFFF5500);

    final coverImg = decodeDataUrlImage(track.coverImageUrl);
    final totalSec = music.duration.inSeconds > 0
        ? music.duration.inSeconds
        : track.durationSec;
    final currentSec = music.position.inSeconds.clamp(0, totalSec);
    final progress = totalSec > 0 ? currentSec / totalSec : 0.0;
    final isWideTablet = MediaQuery.sizeOf(context).width >= 760;

    final coverWidget = _buildCoverArt(
      track: track,
      coverImg: coverImg,
      dark: dark,
      size: isWideTablet ? 286 : 244,
    );

    final controlsCard = _buildControlsCard(
      music: music,
      track: track,
      dark: dark,
      border: border,
      pillBg: pillBg,
      fg: fg,
      muted: muted,
      accent: accent,
      totalSec: totalSec,
      currentSec: currentSec,
      progress: progress,
    );

    final lyricsCard = _buildLyricsCard(
      music: music,
      track: track,
      dark: dark,
      border: border,
      fg: fg,
      muted: muted,
      accent: accent,
      totalSec: totalSec,
      currentSec: currentSec,
      expandHeight: isWideTablet,
    );

    final extrasWidgets = _buildExtrasSection(
      music: music,
      track: track,
      dark: dark,
      border: border,
      pillBg: pillBg,
      fg: fg,
      muted: muted,
      accent: accent,
      currentSec: currentSec,
    );

    final dragOpacity = _dragY > 0 ? (1.0 - (_dragY / 440.0)).clamp(0.45, 1.0) : 1.0;

    return Listener(
      onPointerDown: (e) {
        final atTop = !_bodyScrollCtrl.hasClients || _bodyScrollCtrl.offset <= 2;
        if (atTop) {
          _pointerStartY = e.position.dy;
        } else {
          _pointerStartY = null;
        }
      },
      onPointerMove: (e) {
        if (_pointerStartY == null) return;
        final atTop = !_bodyScrollCtrl.hasClients || _bodyScrollCtrl.offset <= 2;
        if (!atTop && !_isDragging) {
          _pointerStartY = null;
          return;
        }
        final deltaFromStart = e.position.dy - _pointerStartY!;
        if (deltaFromStart > 14 || _isDragging) {
          _onDragUpdate(e.delta.dy);
        }
      },
      onPointerUp: (_) {
        _pointerStartY = null;
        _onDragEnd();
      },
      onPointerCancel: (_) {
        _pointerStartY = null;
        _onDragEnd();
      },
      child: AnimatedContainer(
        duration: _isDragging ? Duration.zero : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _dragY, 0),
        child: Opacity(
          opacity: dragOpacity,
          child: Scaffold(
            backgroundColor: bg,
            body: SafeArea(
                child: Column(
                  children: [
                    // Parmağınla aşağı sürükleyerek kapatabileceğin üst tutamaç + yüzen cam üst bar
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragUpdate: (d) => _onDragUpdate(d.delta.dy),
                      onVerticalDragEnd: (d) =>
                          _onDragEnd(velocity: d.primaryVelocity ?? 0),
                      child: Column(
                        children: [
                          const SizedBox(height: 6),
                          Container(
                            width: 44,
                            height: 4.5,
                            decoration: BoxDecoration(
                              color: (dark ? Colors.white : Colors.black)
                                  .withValues(alpha: 0.28),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
                            decoration: BoxDecoration(
                              color: dark ? const Color(0xFF0B0B0D) : Colors.white,
                              border: Border(
                                bottom: BorderSide(
                                  color: dark
                                      ? const Color(0xFF1E1E22)
                                      : const Color(0xFFE5E5E5),
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    color: accent,
                                    shape: BoxShape.circle,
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
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => const CarModeScreen(),
                                        ),
                                      );
                                    },
                                    borderRadius: BorderRadius.circular(99),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: accent,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.directions_car_rounded,
                                            size: 15,
                                            color: Colors.white,
                                          ),
                                          if (isWideTablet) ...[
                                            const SizedBox(width: 5),
                                            Text(
                                              AppStrings.of(music.lang, 'carMode'),
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  InkWell(
                                    onTap: () => Navigator.of(context).pop(),
                                    borderRadius: BorderRadius.circular(99),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: pillBg,
                                        borderRadius: BorderRadius.circular(99),
                                        border: Border.all(color: border),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.keyboard_arrow_down_rounded,
                                            size: 17,
                                            color: fg,
                                          ),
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
                        ],
                      ),
                    ),

                    // Responsive İçerik:
                    // - Tablet (>= 760px): Web bilgisayar gibi 2 sütun (Solda Kapak+Kontroller, Sağda Sözler)
                    // - Telefon (< 760px): Tek sütun (Üstte Kapak -> Ortada Kontroller -> Altta Sözler)
                    Expanded(
                      child: isWideTablet
                          ? Padding(
                              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: SingleChildScrollView(
                                      controller: _bodyScrollCtrl,
                                      padding: const EdgeInsets.only(right: 12, bottom: 16),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          coverWidget,
                                          const SizedBox(height: 18),
                                          controlsCard,
                                          const SizedBox(height: 16),
                                          ...extrasWidgets,
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    flex: 7,
                                    child: lyricsCard,
                                  ),
                                ],
                              ),
                            )
                          : SingleChildScrollView(
                              controller: _bodyScrollCtrl,
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  coverWidget,
                                  const SizedBox(height: 18),
                                  controlsCard,
                                  const SizedBox(height: 16),
                                  lyricsCard,
                                  const SizedBox(height: 16),
                                  ...extrasWidgets,
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoverArt({
    required Track track,
    required ImageProvider? coverImg,
    required bool dark,
    required double size,
  }) {
    return Center(
      child: SizedBox(
        width: size + 24,
        height: size + 24,
        child: Stack(
          alignment: Alignment.center,
          children: [
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
              child: Opacity(
                opacity: 0.62,
                child: Container(
                  width: size - 4,
                  height: size - 4,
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
              width: size,
              height: size,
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
                        color: dark ? Colors.white : const Color(0xFF242429),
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
    );
  }

  Widget _buildControlsCard({
    required MusicProvider music,
    required Track track,
    required bool dark,
    required Color border,
    required Color pillBg,
    required Color fg,
    required Color muted,
    required Color accent,
    required int totalSec,
    required int currentSec,
    required double progress,
  }) {
    return OzGlassCard(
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
              InkWell(
                onTap: () => music.toggleLike(track.id),
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: track.likedByMe ? accent.withValues(alpha: 0.16) : pillBg,
                    border: Border.all(
                      color: track.likedByMe ? accent.withValues(alpha: 0.55) : border,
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
              PopupMenuButton<String>(
                tooltip: music.lang == 'en' ? 'More options' : 'Daha fazla seçenek',
                color: dark ? const Color(0xFF131316) : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: border),
                ),
                onSelected: (value) {
                  switch (value) {
                    case 'add_to_playlist':
                      showAddToPlaylistSheet(context, track);
                      break;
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
                    case 'speed':
                      const rates = [0.85, 1.0, 1.25];
                      final currIdx = rates.indexWhere(
                        (r) => (music.playbackRate - r).abs() < 0.01,
                      );
                      music.setPlaybackRate(rates[(currIdx + 1) % rates.length]);
                      break;
                    case 'sleep':
                      const mins = [null, 15, 30, 60];
                      final sIdx = mins.indexOf(music.sleepMinutesLeft);
                      music.setSleepTimer(mins[(sIdx + 1) % mins.length]);
                      break;
                    case 'loop':
                      if (music.loopASec == null) {
                        music.setLoopA();
                      } else if (music.loopBSec == null) {
                        music.setLoopB();
                      } else {
                        music.clearLoop();
                      }
                      break;
                    case 'copy_ts_link':
                      final url =
                          'https://ozsound.com/?track=${Uri.encodeComponent(track.id)}&t=$currentSec';
                      Clipboard.setData(ClipboardData(text: url));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('${formatTime(currentSec)} anından link kopyalandı'),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                      break;
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'add_to_playlist',
                    child: Row(
                      children: [
                        Icon(
                          Icons.playlist_add_rounded,
                          size: 17,
                          color: accent,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            music.lang == 'en'
                                ? 'Add to Playlist'
                                : 'Çalma Listesine Ekle',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: fg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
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
                        if (_karaokeMode) Icon(Icons.check_rounded, size: 16, color: accent),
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
                        if (_showSpectrum) Icon(Icons.check_rounded, size: 16, color: accent),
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
                        if (music.radioMode) Icon(Icons.check_rounded, size: 16, color: accent),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'car',
                    child: Row(
                      children: [
                        Icon(Icons.directions_car_outlined, size: 17, color: accent),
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
                        Icon(Icons.auto_awesome_motion_outlined, size: 17, color: accent),
                        const SizedBox(width: 10),
                        Text(
                          music.lang == 'en' ? 'Share Story' : 'Story Paylaş',
                          style: TextStyle(fontSize: 13, color: fg),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'speed',
                    child: Row(
                      children: [
                        Icon(
                          Icons.speed_rounded,
                          size: 17,
                          color: (music.playbackRate - 1.0).abs() >= 0.01 ? accent : muted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            music.lang == 'en' ? 'Playback Speed' : 'Çalma Hızı',
                            style: TextStyle(fontSize: 13, color: fg),
                          ),
                        ),
                        Text(
                          music.playbackRate == 1.0 ? '1x' : '${music.playbackRate}x',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: (music.playbackRate - 1.0).abs() >= 0.01 ? accent : muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'sleep',
                    child: Row(
                      children: [
                        Icon(
                          Icons.timer_outlined,
                          size: 17,
                          color: music.sleepMinutesLeft != null ? accent : muted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            music.lang == 'en' ? 'Sleep Timer' : 'Uyku Zamanlayıcı',
                            style: TextStyle(fontSize: 13, color: fg),
                          ),
                        ),
                        Text(
                          music.sleepMinutesLeft != null
                              ? '${music.sleepMinutesLeft} ${music.lang == 'en' ? 'm' : 'dk'}'
                              : (music.lang == 'en' ? 'Off' : 'Kapalı'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: music.sleepMinutesLeft != null ? accent : muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'loop',
                    child: Row(
                      children: [
                        Icon(
                          Icons.repeat_rounded,
                          size: 17,
                          color: music.loopASec != null ? accent : muted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            music.loopASec == null
                                ? (music.lang == 'en' ? 'Set A-B Loop (A)' : 'A-B Tekrar (A Seç)')
                                : music.loopBSec == null
                                    ? (music.lang == 'en' ? 'Set B Point' : 'B Noktasını Seç')
                                    : (music.lang == 'en' ? 'Clear A-B Loop' : 'A-B Tekrarı Kapat'),
                            style: TextStyle(
                              fontSize: 13,
                              color: music.loopASec != null ? accent : fg,
                            ),
                          ),
                        ),
                        if (music.loopASec != null)
                          Text(
                            music.loopBSec != null
                                ? '${formatTime(music.loopASec!)}-${formatTime(music.loopBSec!)}'
                                : 'A ${formatTime(music.loopASec!)}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'copy_ts_link',
                    child: Row(
                      children: [
                        Icon(Icons.link_rounded, size: 17, color: muted),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            music.lang == 'en' ? 'Copy Link at Time' : 'Bu Saniyeden Link',
                            style: TextStyle(fontSize: 13, color: fg),
                          ),
                        ),
                        Text(
                          formatTime(currentSec),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: muted,
                          ),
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

          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 6,
              activeTrackColor: accent,
              inactiveTrackColor: dark
                  ? Colors.white.withValues(alpha: 0.12)
                  : const Color(0xFFE5E5E5),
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

          Row(
            children: [
              InkWell(
                onTap: music.toggleShuffle,
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: music.shuffle ? accent.withValues(alpha: 0.15) : pillBg,
                    border: Border.all(color: music.shuffle ? accent : border),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        Icons.shuffle_rounded,
                        size: 17,
                        color: music.shuffle ? accent : muted,
                      ),
                      if (music.shuffle)
                        Positioned(
                          bottom: 4,
                          child: Container(
                            width: 4,
                            height: 4,
                            decoration: BoxDecoration(
                              color: accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: music.playPrev,
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: pillBg,
                    border: Border.all(color: border),
                  ),
                  child: Icon(Icons.skip_previous_rounded, size: 22, color: fg),
                ),
              ),
              const SizedBox(width: 10),
              InkWell(
                onTap: music.togglePlayPause,
                borderRadius: BorderRadius.circular(32),
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    music.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              InkWell(
                onTap: music.playNext,
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: pillBg,
                    border: Border.all(color: border),
                  ),
                  child: Icon(Icons.skip_next_rounded, size: 22, color: fg),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: music.toggleRepeatOne,
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: music.repeatOne ? accent.withValues(alpha: 0.15) : pillBg,
                    border: Border.all(color: music.repeatOne ? accent : border),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        music.repeatOne
                            ? Icons.repeat_one_rounded
                            : Icons.repeat_rounded,
                        size: 17,
                        color: music.repeatOne ? accent : muted,
                      ),
                      if (music.repeatOne)
                        Positioned(
                          bottom: 4,
                          child: Container(
                            width: 4,
                            height: 4,
                            decoration: BoxDecoration(
                              color: accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              // Tek tıkla değişen HQ Ses Profili mat hapı
              InkWell(
                onTap: () {
                  final modes = SpatialMode.values;
                  final nextIdx = (modes.indexOf(music.spatialMode) + 1) % modes.length;
                  music.setSpatialMode(modes[nextIdx]);
                },
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: music.spatialMode != SpatialMode.standard
                        ? accent.withValues(alpha: 0.15)
                        : pillBg,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: music.spatialMode != SpatialMode.standard
                          ? accent
                          : border,
                    ),
                  ),
                  child: Text(
                    'HQ · ${music.spatialMode.label}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: music.spatialMode != SpatialMode.standard ? accent : fg,
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Builder(
            builder: (_) {
              final nearby = track.reactions
                  .where((r) => (r.timestampSec - currentSec).abs() <= 2)
                  .toList();
              const reactionItems = <({String key, IconData icon})>[
                (key: '🔥', icon: Icons.local_fire_department_rounded),
                (key: '❤️', icon: Icons.favorite_rounded),
                (key: '🎧', icon: Icons.headphones_rounded),
                (key: '👏', icon: Icons.auto_awesome_rounded),
              ];
              return Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: reactionItems.map((item) {
                        final count =
                            track.reactions.where((r) => r.emoji == item.key).length;
                        return InkWell(
                          onTap: () => music.addReaction(track.id, item.key, currentSec),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: pillBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(item.icon, size: 15, color: accent),
                                if (count > 0) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    '$count',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: muted,
                                    ),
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
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: accent.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.local_fire_department_rounded,
                            size: 13,
                            color: accent,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '${nearby.length}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLyricsCard({
    required MusicProvider music,
    required Track track,
    required bool dark,
    required Color border,
    required Color fg,
    required Color muted,
    required Color accent,
    required int totalSec,
    required int currentSec,
    required bool expandHeight,
  }) {
    if (_lastTrackId != track.id) {
      _lastTrackId = track.id;
      _syncMode = false;
      _draftLines = [];
      _stampCursor = 0;
      _lastScrolledIdx = -1;
    }
    final parsedRaw = parseRawTimedLyrics(track.lyrics, totalSec);
    final parsedDisplay = parseTimedLyricsWithInterludes(track.lyrics, totalSec);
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

    final innerColumn = Column(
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
              if (context.watch<CloudSyncService>().syncingLyricTrackId == track.id) ...[
                Text(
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
                  icon: Icon(Icons.format_quote_rounded, size: 13, color: muted),
                  label: Text(
                    music.lang == 'en' ? 'Card' : 'Kart',
                    style: TextStyle(fontSize: 11, color: fg),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: border),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    minimumSize: Size.zero,
                  ),
                ),
                const SizedBox(width: 5),
              ],
              OutlinedButton.icon(
                onPressed: () {
                  setState(() {
                    _draftLines = List<TimedLyricLine>.from(parsedRaw);
                    _stampCursor = 0;
                    _syncMode = true;
                  });
                },
                icon: Icon(Icons.schedule_rounded, size: 13, color: muted),
                label: Text(
                  music.lang == 'en' ? 'Sync' : 'Elle',
                  style: TextStyle(fontSize: 11, color: fg),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: border),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
                              totalSec > 0 ? (totalSec - 1).toDouble() : 0.0,
                            ),
                            endSec: l.endSec,
                            text: l.text,
                          ))
                      .toList();
                }),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  child: Text('-1s', style: TextStyle(fontSize: 11, color: fg)),
                ),
              ),
              InkWell(
                onTap: () => setState(() {
                  _draftLines = _draftLines
                      .map((l) => TimedLyricLine(
                            timeSec: (l.timeSec + 1).clamp(
                              0.0,
                              totalSec > 0 ? (totalSec - 1).toDouble() : 0.0,
                            ),
                            endSec: l.endSec,
                            text: l.text,
                          ))
                      .toList();
                }),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  child: Text('+1s', style: TextStyle(fontSize: 11, color: fg)),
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
                      content: Text('Şarkı sözleri zamanlandı ve buluta senkronize edildi'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                    final isActive = _syncMode ? idx == _stampCursor : idx == activeIdx;
                    final isPast = !_syncMode && activeIdx >= 0 && idx < activeIdx;
                    final lineProgress = isActive
                        ? ((currentDouble - line.timeSec) /
                                ((line.endSec - line.timeSec).clamp(0.4, 9999.0)))
                            .clamp(0.0, 1.0)
                        : (isPast ? 1.0 : 0.0);

                    if (line.isInterlude && !_syncMode) {
                      return InkWell(
                        onTap: () => music.seek(
                          Duration(milliseconds: (line.timeSec * 1000).round()),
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
                            _stampCursor = (idx + 1).clamp(0, _draftLines.length - 1);
                          });
                        } else {
                          music.seek(
                            Duration(milliseconds: (line.timeSec * 1000).round()),
                          );
                        }
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          color: (_syncMode && isActive)
                              ? accent.withValues(alpha: 0.14)
                              : Colors.transparent,
                          border: (_syncMode && isActive)
                              ? Border(left: BorderSide(color: accent, width: 2.5))
                              : null,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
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
                                      fontSize: _karaokeMode ? 24 : (expandHeight ? 21 : 18),
                                    )
                                  : Text(
                                      line.text,
                                      style: TextStyle(
                                        fontSize: _karaokeMode ? 19 : (expandHeight ? 18 : 16),
                                        height: 1.45,
                                        fontWeight: FontWeight.w600,
                                        color: (_syncMode && isActive)
                                            ? accent
                                            : fg.withValues(
                                                alpha: _syncMode
                                                    ? 0.85
                                                    : (isPast ? 0.34 : 0.42),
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
    );

    return OzGlassCard(
      darkMode: dark,
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: expandHeight
          ? innerColumn
          : SizedBox(height: _karaokeMode ? 400 : 300, child: innerColumn),
    );
  }

  List<Widget> _buildExtrasSection({
    required MusicProvider music,
    required Track track,
    required bool dark,
    required Color border,
    required Color pillBg,
    required Color fg,
    required Color muted,
    required Color accent,
    required int currentSec,
  }) {
    return [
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
                music.lang == 'en' ? 'BEHIND THE TRACK' : 'ŞARKININ HİKAYESİ & NOTLAR',
                style: TextStyle(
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
                  if (track.musicalKey != null && track.musicalKey!.trim().isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: accent.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        track.chords!,
                        style: TextStyle(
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
      ],
    ];
  }
}
