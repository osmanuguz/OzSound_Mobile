import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import 'now_playing_sheet.dart';

class MusicQuizScreen extends StatefulWidget {
  const MusicQuizScreen({super.key});

  @override
  State<MusicQuizScreen> createState() => _MusicQuizScreenState();
}

class _MusicQuizScreenState extends State<MusicQuizScreen> {
  static const _bestKey = 'ozsound_quiz_best_streak_v1';
  static const _clipMs = 5000;

  Track? _answer;
  List<Track> _options = const [];
  int _startSec = 10;
  String? _selectedId;
  int _streak = 0;
  int _score = 0;
  int _played = 0;
  int _bestStreak = 0;
  int _leftMs = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _loadBest();
    WidgetsBinding.instance.addPostFrameCallback((_) => _setupRound());
  }

  Future<void> _loadBest() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() => _bestStreak = prefs.getInt(_bestKey) ?? 0);
      }
    } catch (_) {}
  }

  Future<void> _saveBest(int val) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_bestKey, val);
    } catch (_) {}
  }

  void _stopClip({bool pauseAudio = false}) {
    _timer?.cancel();
    _timer = null;
    if (mounted) setState(() => _leftMs = 0);
    if (pauseAudio && mounted) {
      context.read<MusicProvider>().pausePlayback();
    }
  }

  void _setupRound({bool autoPlay = false}) {
    final pool = context
        .read<MusicProvider>()
        .tracks
        .where((t) => !t.isUnlistedDemo)
        .toList();
    if (pool.length < 4) return;
    final rng = Random();
    final candidates =
        _answer == null ? pool : pool.where((t) => t.id != _answer!.id).toList();
    final ans = candidates[rng.nextInt(candidates.length)];
    final others = pool.where((t) => t.id != ans.id).toList()..shuffle(rng);
    final opts = [ans, ...others.take(3)]..shuffle(rng);
    final dur = ans.durationSec > 25 ? ans.durationSec : 120;
    final start = (dur * 0.35).floor().clamp(5, (dur - 12).clamp(6, 180));
    setState(() {
      _answer = ans;
      _options = opts;
      _startSec = start;
      _selectedId = null;
    });
    if (autoPlay) _playClip();
  }

  Future<void> _playClip() async {
    final ans = _answer;
    if (ans == null) return;
    _stopClip();
    final music = context.read<MusicProvider>();
    if (music.activeTrackId != ans.id) {
      await music.playTrack(ans.id);
    }
    await music.seek(Duration(seconds: _startSec));
    if (!music.isPlaying) {
      await music.togglePlayPause();
    }
    final endsAt = DateTime.now().millisecondsSinceEpoch + _clipMs;
    if (mounted) setState(() => _leftMs = _clipMs);
    _timer = Timer.periodic(const Duration(milliseconds: 80), (_) {
      final rem = endsAt - DateTime.now().millisecondsSinceEpoch;
      if (rem <= 0) {
        _stopClip(pauseAudio: true);
      } else if (mounted) {
        setState(() => _leftMs = rem);
      }
    });
  }

  void _pickOption(Track opt) {
    if (_answer == null || _selectedId != null) return;
    _stopClip(pauseAudio: true);
    final ok = opt.id == _answer!.id;
    setState(() {
      _selectedId = opt.id;
      _played += 1;
      if (ok) {
        _score += 1;
        _streak += 1;
        if (_streak > _bestStreak) {
          _bestStreak = _streak;
          _saveBest(_bestStreak);
        }
      } else {
        _streak = 0;
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final dark = music.darkMode;
    final isEn = music.lang == 'en';
    final bg = dark ? const Color(0xFF0B0B0D) : const Color(0xFFFAFAFA);
    final card = dark ? const Color(0xFF131316) : Colors.white;
    final sub = dark ? const Color(0xFF0B0B0D) : const Color(0xFFF5F5F5);
    final border = dark ? const Color(0xFF242429) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);
    const accent = Color(0xFFFF5500);

    final isListening = _leftMs > 0;
    final progress = isListening ? ((_clipMs - _leftMs) / _clipMs).clamp(0.0, 1.0) : 0.0;
    final revealed = _selectedId != null && _answer != null;
    final isCorrect = revealed && _selectedId == _answer!.id;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        title: Row(
          children: [
            const Icon(Icons.headphones_rounded, color: accent, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isEn ? 'Guess in 5 Seconds' : '5 Saniyede Bil',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fg),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.local_fire_department_rounded, size: 14, color: accent),
                  const SizedBox(width: 3),
                  Text(
                    '$_streak',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: fg),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.emoji_events_rounded, size: 14, color: accent),
                  const SizedBox(width: 3),
                  Text(
                    '$_bestStreak',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: fg),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: _answer == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  isEn
                      ? 'At least 4 tracks are required for the 5-Second Quiz.'
                      : '5 Saniyede Bil oyunu için en az 4 parça gerekiyor.',
                  style: TextStyle(fontSize: 13, color: muted),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: border),
                  ),
                  child: Column(
                    children: [
                      if (revealed) ...[
                        Builder(builder: (_) {
                          final cover = decodeDataUrlImage(_answer!.coverImageUrl);
                          return Container(
                            width: 92,
                            height: 92,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: border),
                              color: sub,
                              image: cover != null
                                  ? DecorationImage(image: cover, fit: BoxFit.cover)
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: cover == null
                                ? Text(
                                    _answer!.title.isNotEmpty
                                        ? _answer!.title[0].toUpperCase()
                                        : 'O',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  )
                                : null,
                          );
                        }),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: (isCorrect ? Colors.green : Colors.redAccent)
                                .withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isCorrect ? Icons.check_rounded : Icons.close_rounded,
                                size: 15,
                                color: isCorrect ? Colors.greenAccent : Colors.redAccent,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isCorrect
                                    ? (isEn ? 'Correct!' : 'Doğru Bildin!')
                                    : (isEn ? 'Wrong Answer' : 'Yanlış Cevap'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: isCorrect ? Colors.greenAccent : Colors.redAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _answer!.title,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: fg),
                        ),
                        Text(
                          '${_answer!.artist} · ${_answer!.genre}',
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ] else ...[
                        InkWell(
                          onTap: _playClip,
                          borderRadius: BorderRadius.circular(99),
                          child: Container(
                            width: 78,
                            height: 78,
                            decoration: const BoxDecoration(
                              color: accent,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isListening
                                  ? Icons.graphic_eq_rounded
                                  : Icons.play_arrow_rounded,
                              size: 38,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          isListening
                              ? (isEn
                                  ? 'Listening... ${(_leftMs / 1000).toStringAsFixed(1)}s'
                                  : 'Dinleniyor... ${(_leftMs / 1000).toStringAsFixed(1)} sn')
                              : (isEn
                                  ? 'Tap to Play 5-Second Clip'
                                  : '5 Saniyelik Kesiti Dinlemek İçin Bas'),
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: fg),
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 6,
                            backgroundColor: border,
                            valueColor: const AlwaysStoppedAnimation<Color>(accent),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                ...List.generate(_options.length, (i) {
                  final opt = _options[i];
                  final isAns = opt.id == _answer!.id;
                  final isPicked = opt.id == _selectedId;
                  Color tileBorder = border;
                  Color tileBg = card;
                  if (revealed) {
                    if (isAns) {
                      tileBorder = Colors.greenAccent;
                      tileBg = Colors.green.withValues(alpha: 0.14);
                    } else if (isPicked) {
                      tileBorder = Colors.redAccent;
                      tileBg = Colors.redAccent.withValues(alpha: 0.14);
                    }
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      onTap: revealed ? null : () => _pickOption(opt),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: tileBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: tileBorder),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: revealed && isAns
                                    ? Colors.green
                                    : revealed && isPicked
                                        ? Colors.redAccent
                                        : sub,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                String.fromCharCode(65 + i),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: revealed && (isAns || isPicked)
                                      ? Colors.white
                                      : fg,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    opt.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: fg,
                                    ),
                                  ),
                                  Text(
                                    opt.artist,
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
                    ),
                  );
                }),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      '${isEn ? 'Score' : 'Skor'}: $_score/$_played',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: muted),
                    ),
                    const Spacer(),
                    if (!revealed)
                      OutlinedButton.icon(
                        onPressed: _playClip,
                        icon: const Icon(Icons.replay_rounded, size: 16, color: accent),
                        label: Text(
                          isEn ? 'Replay' : 'Tekrar Dinle',
                          style: TextStyle(fontSize: 12, color: fg),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: border),
                          shape: const StadiumBorder(),
                        ),
                      )
                    else ...[
                      OutlinedButton.icon(
                        onPressed: () {
                          music.playTrack(_answer!.id);
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              fullscreenDialog: true,
                              builder: (_) => const NowPlayingSheet(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.play_arrow_rounded, size: 16, color: accent),
                        label: Text(
                          isEn ? 'Full Track' : 'Tam Dinle',
                          style: TextStyle(fontSize: 12, color: fg),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: border),
                          shape: const StadiumBorder(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: () => _setupRound(autoPlay: true),
                        icon: const Icon(Icons.skip_next_rounded, size: 16, color: Colors.white),
                        label: Text(
                          isEn ? 'Next' : 'Sonraki',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
    );
  }
}
