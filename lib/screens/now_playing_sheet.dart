import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../services/lyric_sync_service.dart';
import '../widgets/waveform_bars.dart';
import 'car_mode_screen.dart';
import 'story_share_sheet.dart';

class _TimedLyricLine {
  const _TimedLyricLine(this.timeSec, this.text);
  final int timeSec;
  final String text;
}

String _formatLrcTag(int sec) {
  final s = sec < 0 ? 0 : sec;
  final mm = (s ~/ 60).toString().padLeft(2, '0');
  final ss = (s % 60).toString().padLeft(2, '0');
  return '[$mm:$ss]';
}

List<_TimedLyricLine> _parseTimedLyrics(String? raw, int durationSec) {
  if (raw == null || raw.trim().isEmpty) return const [];
  final rawLines = raw
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  if (rawLines.isEmpty) return const [];

  final tsRegex = RegExp(r'^\[(\d{1,2}):(\d{2})(?:\.\d+)?\]\s*(.*)$');
  final hasTs = rawLines.any((l) => tsRegex.hasMatch(l));

  if (hasTs) {
    final result = <_TimedLyricLine>[];
    var lastSec = 0;
    for (final line in rawLines) {
      final m = tsRegex.firstMatch(line);
      if (m != null) {
        lastSec = int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
        final text = (m.group(3) ?? '').trim();
        if (text.isNotEmpty) result.add(_TimedLyricLine(lastSec, text));
      } else {
        result.add(_TimedLyricLine(lastSec, line));
      }
    }
    return result;
  }

  // Intro/outro payı + satır uzunluğu ağırlıklı akıllı dağılım
  final totalDur = durationSec > rawLines.length * 3 ? durationSec : rawLines.length * 3;
  final introSec = (totalDur * 0.06).floor().clamp(0, 12);
  final outroSec = (totalDur * 0.05).floor().clamp(0, 10);
  final usableDur = (totalDur - introSec - outroSec).clamp(rawLines.length * 2, totalDur);
  final weights = rawLines.map((l) => l.length < 8 ? 8 : l.length).toList();
  final totalWeight = weights.fold<int>(0, (a, b) => a + b);

  double acc = introSec.toDouble();
  final result = <_TimedLyricLine>[];
  for (var i = 0; i < rawLines.length; i++) {
    final sec = acc.round().clamp(0, durationSec > 0 ? durationSec - 1 : acc.round());
    result.add(_TimedLyricLine(sec, rawLines[i]));
    acc += (weights[i] / totalWeight) * usableDur;
  }
  return result;
}

class NowPlayingSheet extends StatefulWidget {
  const NowPlayingSheet({super.key});

  @override
  State<NowPlayingSheet> createState() => _NowPlayingSheetState();
}

class _NowPlayingSheetState extends State<NowPlayingSheet> {
  bool _showLyrics = false;
  bool _syncMode = false;
  bool _geminiBusy = false;
  List<_TimedLyricLine> _draftLines = [];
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
    final bg = dark ? const Color(0xFF0C0C0C) : const Color(0xFFFAFAFA);
    final surface = dark ? const Color(0xFF141414) : Colors.white;
    final border = dark ? const Color(0xFF262626) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);

    final totalSec = music.duration.inSeconds > 0
        ? music.duration.inSeconds
        : track.durationSec;
    final currentSec = music.position.inSeconds.clamp(0, totalSec);
    final progress = totalSec > 0 ? currentSec / totalSec : 0.0;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 28),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Şu An Çalıyor',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: muted),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Sürüş Modu',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const CarModeScreen(),
                ),
              );
            },
            icon: Icon(Icons.directions_car_outlined, size: 20, color: fg),
          ),
          IconButton(
            tooltip: 'Instagram Story Paylaş',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => StoryShareSheet(track: track),
                ),
              );
            },
            icon: Icon(Icons.auto_awesome_motion_outlined, size: 20, color: fg),
          ),
          TextButton(
            onPressed: () => setState(() => _showLyrics = !_showLyrics),
            child: Text(
              _showLyrics ? 'Kapak' : 'Sözler',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _showLyrics ? const Color(0xFFFF5500) : fg,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_showLyrics)
                Builder(
                  builder: (_) {
                    if (_lastTrackId != track.id) {
                      _lastTrackId = track.id;
                      _syncMode = false;
                      _draftLines = [];
                      _stampCursor = 0;
                      _lastScrolledIdx = -1;
                    }
                    final parsed = _parseTimedLyrics(track.lyrics, totalSec);
                    final timedLines = _syncMode ? _draftLines : parsed;
                    var activeIdx = -1;
                    for (var i = 0; i < timedLines.length; i++) {
                      if (currentSec >= timedLines[i].timeSec) {
                        activeIdx = i;
                      } else {
                        break;
                      }
                    }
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
                    return Container(
                      height: 310,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surface,
                        border: Border.all(color: border),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'ZAMANLI SÖZLER',
                                style: TextStyle(
                                  fontSize: 11,
                                  letterSpacing: 1.0,
                                  fontWeight: FontWeight.w600,
                                  color: muted,
                                ),
                              ),
                              const Spacer(),
                              if (timedLines.isNotEmpty && !_syncMode) ...[
                                FilledButton(
                                  onPressed: _geminiBusy
                                      ? null
                                      : () async {
                                          setState(() => _geminiBusy = true);
                                          try {
                                            final lrc = await requestGeminiLyricSync(
                                              trackId: track.id,
                                              lyrics: track.lyrics,
                                            );
                                            if (!context.mounted) return;
                                            music.updateTrackLyrics(track.id, lrc);
                                            context
                                                .read<CloudSyncService>()
                                                .updateCommunityTrackLyrics(track.id, lrc);
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                content: Text('Gemini ile şarkı sözleri senkronize edildi'),
                                                duration: Duration(seconds: 2),
                                              ),
                                            );
                                          } catch (e) {
                                            if (!context.mounted) return;
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('Eşitleme hatası: $e'),
                                                duration: const Duration(seconds: 3),
                                              ),
                                            );
                                          } finally {
                                            if (mounted) setState(() => _geminiBusy = false);
                                          }
                                        },
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFFFF5500),
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    minimumSize: Size.zero,
                                  ),
                                  child: Text(
                                    _geminiBusy ? 'Dinliyor...' : 'Gemini Eşitle',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    setState(() {
                                      _draftLines = List<_TimedLyricLine>.from(parsed);
                                      _stampCursor = 0;
                                      _syncMode = true;
                                    });
                                  },
                                  icon: Icon(Icons.schedule_rounded, size: 13, color: muted),
                                  label: Text(
                                    'Elle',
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
                                        .map((l) => _TimedLyricLine(
                                              (l.timeSec - 1).clamp(0, totalSec > 0 ? totalSec - 1 : 0),
                                              l.text,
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
                                        .map((l) => _TimedLyricLine(
                                              (l.timeSec + 1).clamp(0, totalSec > 0 ? totalSec - 1 : 0),
                                              l.text,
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
                                        .map((l) => '${_formatLrcTag(l.timeSec)} ${l.text}')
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
                                    backgroundColor: const Color(0xFFFF5500),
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
                                color: const Color(0xFFFF5500).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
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
                                        _draftLines[_stampCursor] = _TimedLyricLine(
                                          currentSec,
                                          _draftLines[_stampCursor].text,
                                        );
                                        if (_stampCursor < _draftLines.length - 1) {
                                          _stampCursor++;
                                        }
                                      });
                                    },
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFFFF5500),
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
                          const SizedBox(height: 8),
                          Expanded(
                            child: timedLines.isEmpty
                                ? Text(
                                    'Bu parça enstrümantal veya henüz şarkı sözü eklenmemiş.',
                                    style: TextStyle(fontSize: 14, color: muted),
                                  )
                                : ListView.builder(
                                    controller: _lyricsScrollCtrl,
                                    itemCount: timedLines.length,
                                    itemBuilder: (_, idx) {
                                      final line = timedLines[idx];
                                      final isActive = _syncMode ? idx == _stampCursor : idx == activeIdx;
                                      return InkWell(
                                        onTap: () {
                                          if (_syncMode) {
                                            setState(() {
                                              _draftLines[idx] = _TimedLyricLine(currentSec, line.text);
                                              _stampCursor = (idx + 1).clamp(0, _draftLines.length - 1);
                                            });
                                          } else {
                                            music.seek(Duration(seconds: line.timeSec));
                                          }
                                        },
                                        borderRadius: BorderRadius.circular(6),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 6,
                                          ),
                                          margin: const EdgeInsets.only(bottom: 2),
                                          decoration: BoxDecoration(
                                            color: isActive
                                                ? const Color(0xFFFF5500).withValues(alpha: 0.12)
                                                : Colors.transparent,
                                            border: isActive
                                                ? const Border(
                                                    left: BorderSide(
                                                      color: Color(0xFFFF5500),
                                                      width: 2.5,
                                                    ),
                                                  )
                                                : null,
                                          ),
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.baseline,
                                            textBaseline: TextBaseline.alphabetic,
                                            children: [
                                              Text(
                                                formatTime(line.timeSec),
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontFamily: 'monospace',
                                                  color: isActive
                                                      ? const Color(0xFFFF5500)
                                                      : muted,
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Text(
                                                  line.text,
                                                  style: TextStyle(
                                                    fontSize: 15,
                                                    height: 1.4,
                                                    fontWeight: isActive
                                                        ? FontWeight.w700
                                                        : FontWeight.w400,
                                                    color: isActive
                                                        ? const Color(0xFFFF5500)
                                                        : fg,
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
                    );
                  },
                )
              else
                Center(
                  child: Builder(
                    builder: (_) {
                      final coverImg = decodeDataUrlImage(track.coverImageUrl);
                      return Container(
                        width: 240,
                        height: 240,
                        decoration: BoxDecoration(
                          color: dark ? const Color(0xFF1C1C1C) : const Color(0xFF262626),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: border),
                          image: coverImg != null
                              ? DecorationImage(image: coverImg, fit: BoxFit.cover)
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: coverImg == null
                            ? Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    track.artist.length >= 2
                                        ? track.artist.substring(0, 2).toUpperCase()
                                        : track.artist.toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 44,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 2,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    track.genre,
                                    style: const TextStyle(
                                      color: Color(0xFFA3A3A3),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              )
                            : null,
                      );
                    },
                  ),
                ),

              const SizedBox(height: 24),

              Row(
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
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: fg,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          track.artist,
                          style: TextStyle(fontSize: 13, color: muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => music.toggleLike(track.id),
                    icon: Icon(
                      track.likedByMe ? Icons.favorite : Icons.favorite_border,
                      color: track.likedByMe ? const Color(0xFFFF5500) : muted,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              WaveformBars(
                peaks: track.waveform,
                progress: progress,
                darkMode: dark,
                height: 44,
                onSeekFraction: (frac) {
                  music.seek(Duration(seconds: (frac * totalSec).round()));
                },
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(formatTime(currentSec), style: TextStyle(fontSize: 11, color: muted)),
                  Text(formatTime(totalSec), style: TextStyle(fontSize: 11, color: muted)),
                ],
              ),

              const SizedBox(height: 18),

              // Oynatma Kontrolleri
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  IconButton(
                    onPressed: music.toggleShuffle,
                    icon: Icon(
                      Icons.shuffle_rounded,
                      size: 20,
                      color: music.shuffle ? const Color(0xFFFF5500) : muted,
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
                      width: 58,
                      height: 58,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFF5500),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        music.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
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
                      color: music.repeatOne ? const Color(0xFFFF5500) : muted,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // A-B Bölüm Tekrarı & Saniyeden Paylaş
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
                      color: music.loopASec != null ? const Color(0xFFFF5500) : muted,
                    ),
                    label: Text(
                      music.loopASec != null ? 'A: ${formatTime(music.loopASec!)}' : 'A Noktası',
                      style: TextStyle(
                        fontSize: 11,
                        color: music.loopASec != null ? const Color(0xFFFF5500) : fg,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: music.loopASec != null ? const Color(0xFFFF5500) : border,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                    ),
                  ),
                  OutlinedButton(
                    onPressed: music.loopASec == null ? null : music.setLoopB,
                    style: OutlinedButton.styleFrom(
                      backgroundColor:
                          music.loopBSec != null ? const Color(0xFFFF5500) : surface,
                      side: BorderSide(
                        color: music.loopBSec != null ? const Color(0xFFFF5500) : border,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                    ),
                    child: Text(
                      music.loopBSec != null ? 'B: ${formatTime(music.loopBSec!)}' : 'B Noktası',
                      style: TextStyle(
                        fontSize: 11,
                        color: music.loopBSec != null ? Colors.white : fg,
                      ),
                    ),
                  ),
                  if (music.loopASec != null || music.loopBSec != null)
                    TextButton(
                      onPressed: music.clearLoop,
                      child: Text('Temizle', style: TextStyle(fontSize: 11, color: muted)),
                    ),
                  OutlinedButton.icon(
                    onPressed: () {
                      final url =
                          'https://osmanuguz.github.io/OzSound/?track=${Uri.encodeComponent(track.id)}&t=$currentSec';
                      Clipboard.setData(ClipboardData(text: url));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('${formatTime(currentSec)} anından link kopyalandı'),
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
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 22),

              // 3D Atmos / Uzamsal Ses Modu
              Text(
                'SES PROFİLİ',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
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
                    selectedColor: const Color(0xFFFF5500),
                    backgroundColor: surface,
                    side: BorderSide(color: active ? const Color(0xFFFF5500) : border),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: active ? Colors.white : fg,
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 18),

              // Çalma Hızı & Uyku Zamanlayıcısı
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ÇALMA HIZI',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.8,
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          children: [0.85, 1.0, 1.25].map((rate) {
                            final active = (music.playbackRate - rate).abs() < 0.01;
                            final label = rate == 0.85
                                ? '0.85x'
                                : rate == 1.0
                                    ? '1x'
                                    : '1.25x';
                            return OutlinedButton(
                              onPressed: () => music.setPlaybackRate(rate),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                side: BorderSide(
                                  color: active ? const Color(0xFFFF5500) : border,
                                ),
                                backgroundColor: active ? const Color(0xFFFF5500) : surface,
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
                        'UYKU ZAMANLAYICISI',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.8,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      PopupMenuButton<int?>(
                        onSelected: (val) => music.setSleepTimer(val == 0 ? null : val),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 0, child: Text('Kapalı')),
                          PopupMenuItem(value: 15, child: Text('15 dakika')),
                          PopupMenuItem(value: 30, child: Text('30 dakika')),
                          PopupMenuItem(value: 60, child: Text('60 dakika')),
                        ],
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: surface,
                            border: Border.all(
                              color: music.sleepMinutesLeft != null
                                  ? const Color(0xFFFF5500)
                                  : border,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.timer_outlined,
                                size: 15,
                                color: music.sleepMinutesLeft != null
                                    ? const Color(0xFFFF5500)
                                    : muted,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                music.sleepMinutesLeft != null
                                    ? '${music.sleepMinutesLeft} dk'
                                    : 'Kapalı',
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
      ),
    );
  }
}
