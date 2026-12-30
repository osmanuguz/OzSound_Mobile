import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../utils/timed_lyrics.dart';

class CarModeScreen extends StatefulWidget {
  const CarModeScreen({super.key});

  @override
  State<CarModeScreen> createState() => _CarModeScreenState();
}

class _CarModeScreenState extends State<CarModeScreen> {
  final _lyricsScrollCtrl = ScrollController();
  int _lastScrolledIdx = -1;
  String _rightPane = 'lyrics'; // 'lyrics' | 'queue'
  late Timer _clockTimer;
  String _clock = '';

  String _formatNow() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    _clock = _formatNow();
    _clockTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() => _clock = _formatNow());
    });
  }

  @override
  void dispose() {
    _clockTimer.cancel();
    _lyricsScrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final track = music.activeTrack;
    final dark = music.darkMode;
    final isEn = music.lang == 'en';
    const accent = Color(0xFFFF5500);
    final bg = dark ? const Color(0xFF0B0B0D) : const Color(0xFFFAFAFA);
    final card = dark ? const Color(0xFF131316) : Colors.white;
    final border = dark ? const Color(0xFF242429) : const Color(0xFFE5E5E5);
    final divider = dark ? const Color(0xFF1E1E22) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);

    if (track == null) {
      return Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: bg,
          foregroundColor: fg,
          elevation: 0,
          title: Text(AppStrings.of(music.lang, 'carMode')),
        ),
        body: Center(
          child: Text(
            isEn ? 'No track playing' : 'Çalan parça yok',
            style: TextStyle(color: muted),
          ),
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
    final activeLyricText =
        (activeIdx >= 0 && activeIdx < timedLines.length && !timedLines[activeIdx].isInterlude)
            ? timedLines[activeIdx].text
            : '';

    if (_rightPane == 'lyrics' && activeIdx >= 0 && activeIdx != _lastScrolledIdx) {
      _lastScrolledIdx = activeIdx;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_lyricsScrollCtrl.hasClients) return;
        final target = (activeIdx * 48.0 - 110.0)
            .clamp(0.0, _lyricsScrollCtrl.position.maxScrollExtent);
        _lyricsScrollCtrl.animateTo(
          target,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      });
    }

    final upNextTracks = <Track>[
      ...music.upNextTracks,
      ...music.tracks.where((t) => !music.upNextIds.contains(t.id)),
    ].take(12).toList();

    final coverImg = decodeDataUrlImage(track.coverImageUrl);
    final size = MediaQuery.sizeOf(context);
    final isLandscape = size.width >= 680;

    Widget dockButton({
      required IconData icon,
      required bool active,
      required VoidCallback onTap,
      required String tooltip,
    }) {
      return Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: active ? accent.withValues(alpha: 0.16) : bg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: active ? accent : border),
            ),
            child: Icon(icon, size: 21, color: active ? accent : muted),
          ),
        ),
      );
    }

    Widget toggleCircleBtn({
      required IconData icon,
      required bool active,
      required VoidCallback onTap,
      required String tooltip,
    }) {
      return Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(99),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: active ? accent.withValues(alpha: 0.15) : bg,
              shape: BoxShape.circle,
              border: Border.all(color: active ? accent : border),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, size: 19, color: active ? accent : muted),
                if (active)
                  Positioned(
                    bottom: 5,
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    // Apple CarPlay Sabit Dock (Yatayda sol şerit, dikeyde kompakt üst şerit)
    Widget buildCarPlayDock() {
      if (isLandscape) {
        return Container(
          width: 78,
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: card,
            border: Border(right: BorderSide(color: divider)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                children: [
                  Text(
                    _clock,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.signal_cellular_alt_rounded,
                          size: 13, color: Colors.green),
                      SizedBox(width: 2),
                      Text(
                        '5G',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Column(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Text(
                      'OZ',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  dockButton(
                    icon: Icons.mic_none_rounded,
                    active: _rightPane == 'lyrics',
                    onTap: () => setState(() => _rightPane = 'lyrics'),
                    tooltip: isEn ? 'Lyrics' : 'Canlı Sözler',
                  ),
                  const SizedBox(height: 10),
                  dockButton(
                    icon: Icons.queue_music_rounded,
                    active: _rightPane == 'queue',
                    onTap: () => setState(() => _rightPane = 'queue'),
                    tooltip: isEn ? 'Up Next' : 'Sıradaki',
                  ),
                ],
              ),
              dockButton(
                icon: Icons.grid_view_rounded,
                active: false,
                onTap: () => Navigator.of(context).pop(),
                tooltip: AppStrings.of(music.lang, 'exit'),
              ),
            ],
          ),
        );
      }
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: card,
          border: Border(bottom: BorderSide(color: divider)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'OZ',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  _clock,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                dockButton(
                  icon: Icons.mic_none_rounded,
                  active: _rightPane == 'lyrics',
                  onTap: () => setState(() => _rightPane = 'lyrics'),
                  tooltip: isEn ? 'Lyrics' : 'Canlı Sözler',
                ),
                const SizedBox(width: 8),
                dockButton(
                  icon: Icons.queue_music_rounded,
                  active: _rightPane == 'queue',
                  onTap: () => setState(() => _rightPane = 'queue'),
                  tooltip: isEn ? 'Up Next' : 'Sıradaki',
                ),
                const SizedBox(width: 8),
                dockButton(
                  icon: Icons.close_rounded,
                  active: false,
                  onTap: () => Navigator.of(context).pop(),
                  tooltip: AppStrings.of(music.lang, 'exit'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    Widget buildMainPlayerCard() {
      return Container(
        padding: EdgeInsets.all(isLandscape ? 20 : 16),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: isLandscape ? 104 : 84,
                  height: isLandscape ? 104 : 84,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border),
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
                          style: const TextStyle(
                            color: accent,
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.genre.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isLandscape ? 24 : 20,
                          fontWeight: FontWeight.w900,
                          color: fg,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        track.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Kalın dokunmatik ilerleme çubuğu
            Column(
              children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 8,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                    activeTrackColor: accent,
                    inactiveTrackColor: border,
                    thumbColor: accent,
                  ),
                  child: Slider(
                    value: progress.clamp(0.0, 1.0),
                    onChanged: (v) =>
                        music.seek(Duration(seconds: (v * totalSec).round())),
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
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: muted,
                        ),
                      ),
                      Text(
                        formatTime(totalSec),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Dev 3'lü CarPlay Dokunmatik Kontrol Tuşları
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: music.playPrev,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      height: isLandscape ? 82 : 70,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: border),
                      ),
                      child: Icon(Icons.skip_previous_rounded, size: 36, color: fg),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: music.togglePlayPause,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      height: isLandscape ? 82 : 70,
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(
                        music.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 42,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: music.playNext,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      height: isLandscape ? 82 : 70,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: border),
                      ),
                      child: Icon(Icons.skip_next_rounded, size: 36, color: fg),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    Widget buildRightPanel() {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                InkWell(
                  onTap: () => setState(() => _rightPane = 'lyrics'),
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: _rightPane == 'lyrics' ? accent : bg,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: _rightPane == 'lyrics' ? accent : border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.mic_none_rounded,
                          size: 14,
                          color: _rightPane == 'lyrics' ? Colors.white : muted,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isEn ? 'Lyrics' : 'Canlı Sözler',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _rightPane == 'lyrics' ? Colors.white : fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => setState(() => _rightPane = 'queue'),
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: _rightPane == 'queue' ? accent : bg,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: _rightPane == 'queue' ? accent : border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.queue_music_rounded,
                          size: 14,
                          color: _rightPane == 'queue' ? Colors.white : muted,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isEn ? 'Up Next' : 'Sıradaki',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _rightPane == 'queue' ? Colors.white : fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: divider),
            const SizedBox(height: 10),
            Expanded(
              child: _rightPane == 'queue'
                  ? ListView.separated(
                      itemCount: upNextTracks.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final item = upNextTracks[idx];
                        final isCurrent = item.id == track.id;
                        final itemImg = decodeDataUrlImage(item.coverImageUrl);
                        return InkWell(
                          onTap: () => music.playTrack(item.id),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: isCurrent
                                  ? accent.withValues(alpha: 0.14)
                                  : bg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isCurrent ? accent : border,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: card,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: border),
                                    image: itemImg != null
                                        ? DecorationImage(
                                            image: itemImg,
                                            fit: BoxFit.cover,
                                          )
                                        : null,
                                  ),
                                  alignment: Alignment.center,
                                  child: itemImg == null
                                      ? Text(
                                          item.title.length >= 2
                                              ? item.title.substring(0, 2).toUpperCase()
                                              : item.title.toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: fg,
                                          ),
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: isCurrent ? accent : fg,
                                        ),
                                      ),
                                      Text(
                                        item.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 11.5, color: muted),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    )
                  : (timedLines.isEmpty
                      ? Center(
                          child: Text(
                            AppStrings.of(music.lang, 'noLyrics'),
                            style: TextStyle(color: muted, fontSize: 13),
                          ),
                        )
                      : ListView.builder(
                          controller: _lyricsScrollCtrl,
                          itemCount: timedLines.length,
                          itemBuilder: (_, idx) {
                            final line = timedLines[idx];
                            final isActive = idx == activeIdx;
                            final isPast = activeIdx >= 0 && idx < activeIdx;
                            if (line.isInterlude) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Row(
                                  children: List.generate(
                                    3,
                                    (_) => Container(
                                      width: 8,
                                      height: 8,
                                      margin: const EdgeInsets.only(right: 6),
                                      decoration: BoxDecoration(
                                        color: isActive ? accent : muted.withValues(alpha: 0.3),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }
                            return InkWell(
                              onTap: () => music.seek(
                                Duration(milliseconds: (line.timeSec * 1000).round()),
                              ),
                              borderRadius: BorderRadius.circular(10),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                                child: Text(
                                  line.text,
                                  style: TextStyle(
                                    fontSize: isActive ? 20 : 15,
                                    fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                                    color: isActive
                                        ? accent
                                        : muted.withValues(alpha: isPast ? 0.38 : 0.65),
                                  ),
                                ),
                              ),
                            );
                          },
                        )),
            ),
            if (_rightPane == 'queue' && activeLyricText.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: border),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.music_note_rounded, size: 15, color: accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        activeLyricText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    }

    Widget buildTopControlsBar() {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            if (isLandscape) ...[
              InkWell(
                onTap: () => Navigator.of(context).pop(),
                borderRadius: BorderRadius.circular(99),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.arrow_back_rounded, size: 16, color: fg),
                      const SizedBox(width: 6),
                      Text(
                        AppStrings.of(music.lang, 'exit'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: fg,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            const Icon(Icons.directions_car_rounded, size: 17, color: accent),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                AppStrings.of(music.lang, 'carMode').toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: accent,
                ),
              ),
            ),
            toggleCircleBtn(
              icon: Icons.shuffle_rounded,
              active: music.shuffle,
              onTap: music.toggleShuffle,
              tooltip: isEn ? 'Shuffle' : 'Karıştır',
            ),
            const SizedBox(width: 8),
            toggleCircleBtn(
              icon: music.repeatOne ? Icons.repeat_one_rounded : Icons.repeat_rounded,
              active: music.repeatOne,
              onTap: music.toggleRepeatOne,
              tooltip: isEn ? 'Repeat Track' : 'Tek Parça Tekrarla',
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => music.toggleLike(track.id),
              borderRadius: BorderRadius.circular(99),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: track.likedByMe ? accent.withValues(alpha: 0.15) : card,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: track.likedByMe ? accent : border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      track.likedByMe
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 16,
                      color: track.likedByMe ? accent : fg,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      track.likedByMe
                          ? AppStrings.of(music.lang, 'liked')
                          : AppStrings.of(music.lang, 'like'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: track.likedByMe ? accent : fg,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: isLandscape
            ? Row(
                children: [
                  buildCarPlayDock(),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          buildTopControlsBar(),
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(flex: 6, child: buildMainPlayerCard()),
                                const SizedBox(width: 14),
                                Expanded(flex: 5, child: buildRightPanel()),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  buildCarPlayDock(),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                      child: Column(
                        children: [
                          buildTopControlsBar(),
                          buildMainPlayerCard(),
                          const SizedBox(height: 12),
                          Expanded(child: buildRightPanel()),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
