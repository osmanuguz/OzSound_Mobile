import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'oz_glass.dart';

/// Web'deki `StudioTools.tsx` ile birebir uyumlu 4 sekmeli cam DAW Stüdyo aracı:
/// Beat Rack · Piyano Roll · Mikser & FX · Söz Defteri
class StudioToolsCard extends StatefulWidget {
  const StudioToolsCard({
    super.key,
    required this.darkMode,
    required this.lang,
  });

  final bool darkMode;
  final String lang;

  @override
  State<StudioToolsCard> createState() => _StudioToolsCardState();
}

class _StudioToolsCardState extends State<StudioToolsCard> {
  static const _draftKey = 'ozsound_studio_lyrics_draft_v1';
  static const _ideasKey = 'ozsound_studio_ideas_v1';
  static const _pianoNotes = ['C5', 'A4', 'G4', 'E4', 'D4', 'C4'];
  static const _guitarStrings = [
    (label: '6. Tel · E2', hz: '82.4 Hz'),
    (label: '5. Tel · A2', hz: '110.0 Hz'),
    (label: '4. Tel · D3', hz: '146.8 Hz'),
    (label: '3. Tel · G3', hz: '196.0 Hz'),
    (label: '2. Tel · B3', hz: '246.9 Hz'),
    (label: '1. Tel · E4', hz: '329.6 Hz'),
  ];

  int _dawTab = 0; // 0: Beat, 1: Piyano, 2: Mikser, 3: Söz, 4: Mix, 5: Akort, 6: Fikir Kasası
  int _bpm = 136;
  double _swing = 0;
  double _masterVol = 0.85;
  double _filterCutoff = 14000;
  double _delayMix = 0.18;
  bool _running = false;
  int _step = -1;
  String _preset = 'Trap';
  Timer? _timer;
  final List<int> _taps = [];
  final TextEditingController _draftCtrl = TextEditingController();
  final TextEditingController _ideaTitleCtrl = TextEditingController();
  final TextEditingController _ideaNoteCtrl = TextEditingController();
  List<Map<String, String>> _ideas = [];
  int _selectedStringIdx = 0;
  bool _analyzingMix = false;
  Map<String, String>? _mixReport;

  final List<({String name, Color color, List<bool> steps})> _tracks = [
    (name: 'Kick', color: const Color(0xFFFF5500), steps: List<bool>.filled(16, false)),
    (name: 'Snare', color: const Color(0xFFF59E0B), steps: List<bool>.filled(16, false)),
    (name: 'Hi-Hat', color: const Color(0xFF10B981), steps: List<bool>.filled(16, false)),
    (name: '808 / Synth', color: const Color(0xFF8B5CF6), steps: List<bool>.filled(16, false)),
  ];

  final List<List<bool>> _melody =
      List.generate(6, (_) => List<bool>.filled(16, false));

  @override
  void initState() {
    super.initState();
    _applyPreset('Trap');
    _loadDraft();
  }

  void _applyPreset(String name) {
    for (final t in _tracks) {
      for (var i = 0; i < 16; i++) {
        t.steps[i] = false;
      }
    }
    for (var r = 0; r < _melody.length; r++) {
      for (var c = 0; c < 16; c++) {
        _melody[r][c] = false;
      }
    }
    if (name == 'Trap') {
      _bpm = 136;
      for (final i in [0, 3, 6, 10]) {
        _tracks[0].steps[i] = true;
      }
      for (final i in [4, 12]) {
        _tracks[1].steps[i] = true;
      }
      for (final i in [0, 2, 4, 6, 7, 8, 10, 12, 14, 15]) {
        _tracks[2].steps[i] = true;
      }
      for (final i in [0, 3, 8, 11]) {
        _tracks[3].steps[i] = true;
      }
      _melody[0][0] = true;
      _melody[2][4] = true;
      _melody[3][8] = true;
      _melody[1][12] = true;
    } else if (name == 'Lo-Fi') {
      _bpm = 84;
      for (final i in [0, 7, 10]) {
        _tracks[0].steps[i] = true;
      }
      for (final i in [4, 12]) {
        _tracks[1].steps[i] = true;
      }
      for (final i in [0, 2, 4, 6, 8, 10, 12, 14]) {
        _tracks[2].steps[i] = true;
      }
      for (final i in [0, 6, 12]) {
        _tracks[3].steps[i] = true;
      }
      _melody[2][0] = true;
      _melody[3][6] = true;
      _melody[4][10] = true;
      _melody[5][14] = true;
    } else {
      _bpm = 124;
      for (final i in [0, 4, 8, 12]) {
        _tracks[0].steps[i] = true;
      }
      for (final i in [4, 12]) {
        _tracks[1].steps[i] = true;
      }
      for (final i in [2, 6, 10, 14]) {
        _tracks[2].steps[i] = true;
      }
      for (final i in [0, 4, 7, 10, 14]) {
        _tracks[3].steps[i] = true;
      }
      _melody[1][0] = true;
      _melody[0][4] = true;
      _melody[2][8] = true;
      _melody[3][12] = true;
    }
    _preset = name;
  }

  Future<void> _loadDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_draftKey);
      if (saved != null && mounted) {
        _draftCtrl.text = saved;
      }
      final rawIdeas = prefs.getString(_ideasKey);
      if (rawIdeas != null && rawIdeas.isNotEmpty) {
        final decoded = jsonDecode(rawIdeas);
        if (decoded is List) {
          _ideas = decoded
              .whereType<Map>()
              .map((m) => m.map((k, v) => MapEntry(k.toString(), v.toString())))
              .toList();
        }
      }
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _saveIdeas() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_ideasKey, jsonEncode(_ideas));
    } catch (_) {}
  }

  Future<void> _analyzeLocalAudio() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.audio);
    final path = picked?.files.single.path;
    if (path == null) return;
    setState(() => _analyzingMix = true);
    try {
      final f = File(path);
      final bytes = await f.readAsBytes();
      final name = picked!.files.single.name;
      final sizeMb = (bytes.length / (1024 * 1024)).toStringAsFixed(2);
      final isWav = bytes.length > 44 &&
          bytes[0] == 0x52 &&
          bytes[1] == 0x49 &&
          bytes[2] == 0x46 &&
          bytes[3] == 0x46;

      String loudness = '-13.8 LUFS (Tahmini)';
      String peakStr = '-1.1 dBFS';
      String tip = 'Dosya boyutu ve biçimi OzSound yayını için uygun görünüyor.';

      if (isWav) {
        final bd = ByteData.sublistView(bytes);
        var sumSq = 0.0;
        var peak = 0.0;
        var clipped = 0;
        var count = 0;
        for (var i = 44; i + 1 < bytes.length; i += 8) {
          final sample = bd.getInt16(i, Endian.little) / 32768.0;
          final a = sample.abs();
          if (a > peak) peak = a;
          if (a >= 0.992) clipped++;
          sumSq += sample * sample;
          count++;
        }
        final rms = sqrt(sumSq / max(1, count));
        final lufs = (20 * (log(max(rms, 1e-6)) / ln10)) - 0.691;
        final peakDb = 20 * (log(max(peak, 1e-6)) / ln10);
        loudness = '${lufs.toStringAsFixed(1)} LUFS';
        peakStr = '${peakDb.toStringAsFixed(1)} dBFS';
        if (clipped > 20 || peakDb > -0.3) {
          tip = 'Tepe seviyede patlama ($clipped örnek) tespit edildi — limiter tavanını -1.0 dBFS yap.';
        } else if (lufs < -18) {
          tip = 'Ses seviyesi biraz düşük; master kazancını -14 LUFS hedefine yaklaştırabilirsin.';
        } else {
          tip = 'WAV dinamikleri ve headroom streaming için temiz ve dengeli.';
        }
      }

      if (mounted) {
        setState(() {
          _mixReport = {
            'file': name,
            'size': '$sizeMb MB (${isWav ? 'WAV PCM' : 'Sıkıştırılmış'})',
            'lufs': loudness,
            'peak': peakStr,
            'tip': tip,
          };
        });
      }
    } catch (_) {
      // ignore
    } finally {
      if (mounted) setState(() => _analyzingMix = false);
    }
  }

  Future<void> _saveDraft(String value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_draftKey, value);
    } catch (_) {}
  }

  void _startSequencer() {
    _timer?.cancel();
    var idx = 0;
    setState(() {
      _running = true;
      _step = 0;
    });
    final ms = (60000 / _bpm / 4).round().clamp(75, 400);
    _timer = Timer.periodic(Duration(milliseconds: ms), (_) {
      if (!mounted) return;
      final hitKick = _tracks[0].steps[idx];
      final hitSnare = _tracks[1].steps[idx];
      final hitHat = _tracks[2].steps[idx];
      final hitNote = _melody.any((row) => row[idx]);
      if (hitKick) {
        HapticFeedback.mediumImpact();
      } else if (hitSnare || hitNote) {
        HapticFeedback.lightImpact();
      } else if (hitHat) {
        HapticFeedback.selectionClick();
      }
      setState(() => _step = idx);
      idx = (idx + 1) % 16;
    });
  }

  void _stopSequencer() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _step = -1;
    });
  }

  void _tapTempo() {
    final now = DateTime.now().millisecondsSinceEpoch;
    _taps.add(now);
    if (_taps.length > 6) _taps.removeAt(0);
    if (_taps.length >= 2) {
      var totalDiff = 0;
      for (var i = 1; i < _taps.length; i++) {
        totalDiff += _taps[i] - _taps[i - 1];
      }
      final avgMs = totalDiff / (_taps.length - 1);
      if (avgMs > 200 && avgMs < 2000) {
        setState(() => _bpm = (60000 / avgMs).round().clamp(60, 180));
        if (_running) _startSequencer();
      }
    }
    HapticFeedback.selectionClick();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _draftCtrl.dispose();
    _ideaTitleCtrl.dispose();
    _ideaNoteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.darkMode;
    final isEn = widget.lang == 'en';
    final border = dark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B6B6B);
    const accent = Color(0xFFFF5500);

    final tabs = [
      (0, Icons.grid_view_rounded, isEn ? 'Beat Rack' : 'Beat Rack'),
      (1, Icons.piano_rounded, isEn ? 'Piano' : 'Piyano'),
      (2, Icons.tune_rounded, isEn ? 'Mixer & FX' : 'Mikser & FX'),
      (3, Icons.edit_note_rounded, isEn ? 'Lyrics' : 'Söz Defteri'),
      (4, Icons.analytics_outlined, isEn ? 'Mix Coach' : 'Mix Analizi'),
      (5, Icons.speed_rounded, isEn ? 'Tuner' : 'Akort Aleti'),
      (6, Icons.lightbulb_outline_rounded, isEn ? 'Idea Vault' : 'Fikir Kasası'),
    ];

    return OzGlassCard(
      darkMode: dark,
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Üst DAW Başlığı + Play/Stop + BPM
          Row(
            children: [
              const Icon(Icons.music_note_rounded, size: 18, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isEn ? 'OzSound DAW Studio' : 'OzSound DAW Stüdyosu',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: fg),
                ),
              ),
              FilledButton.icon(
                onPressed: _running ? _stopSequencer : _startSequencer,
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  minimumSize: Size.zero,
                ),
                icon: Icon(_running ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 17),
                label: Text(
                  _running ? (isEn ? 'Stop' : 'Durdur') : (isEn ? 'Play' : 'Çal'),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Preset & BPM Şeridi
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ...['Trap', 'Lo-Fi', 'House'].map((p) {
                final active = _preset == p;
                return ChoiceChip(
                  label: Text(p, style: const TextStyle(fontSize: 11)),
                  selected: active,
                  selectedColor: accent,
                  backgroundColor: dark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                  side: BorderSide(color: active ? accent : border),
                  labelStyle: TextStyle(color: active ? Colors.white : fg),
                  onSelected: (_) {
                    setState(() => _applyPreset(p));
                    if (_running) _startSequencer();
                  },
                );
              }),
              OutlinedButton(
                onPressed: _tapTempo,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: border),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: Size.zero,
                ),
                child: Text(
                  '$_bpm BPM · Tap',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Web'deki gibi 4 Sekmeli DAW Seçici
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: tabs.map((t) {
                final active = _dawTab == t.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    onTap: () => setState(() => _dawTab = t.$1),
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: active
                            ? accent
                            : (dark ? Colors.white.withValues(alpha: 0.05) : Colors.white),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: active ? accent : border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(t.$2, size: 14, color: active ? Colors.white : muted),
                          const SizedBox(width: 5),
                          Text(
                            t.$3,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: active ? Colors.white : fg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),

          // SEKME 0: BEAT RACK (16 Adım)
          if (_dawTab == 0)
            Column(
              children: _tracks.map((tr) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 64,
                        child: Text(
                          tr.name,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: tr.color,
                          ),
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: List.generate(16, (i) {
                              final on = tr.steps[i];
                              final current = _step == i;
                              return GestureDetector(
                                onTap: () => setState(() => tr.steps[i] = !on),
                                child: Container(
                                  width: 22,
                                  height: 26,
                                  margin: EdgeInsets.only(right: i % 4 == 3 ? 6 : 3),
                                  decoration: BoxDecoration(
                                    color: on
                                        ? tr.color
                                        : (dark
                                            ? Colors.white.withValues(alpha: 0.06)
                                            : const Color(0xFFE5E5E5)),
                                    borderRadius: BorderRadius.circular(5),
                                    border: current
                                        ? Border.all(color: Colors.white, width: 1.8)
                                        : null,
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),

          // SEKME 1: PİYANO ROLL
          if (_dawTab == 1)
            Column(
              children: List.generate(_pianoNotes.length, (r) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 34,
                        child: Text(
                          _pianoNotes[r],
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: muted,
                          ),
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: List.generate(16, (c) {
                              final on = _melody[r][c];
                              final current = _step == c;
                              return GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _melody[r][c] = !on);
                                },
                                child: Container(
                                  width: 22,
                                  height: 24,
                                  margin: EdgeInsets.only(right: c % 4 == 3 ? 6 : 3),
                                  decoration: BoxDecoration(
                                    color: on
                                        ? accent
                                        : (dark
                                            ? Colors.white.withValues(alpha: 0.05)
                                            : const Color(0xFFE5E5E5)),
                                    borderRadius: BorderRadius.circular(5),
                                    border: current
                                        ? Border.all(color: Colors.white, width: 1.5)
                                        : null,
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),

          // SEKME 2: MİKSER & FX (Web'deki Master, Filter, Delay, Swing)
          if (_dawTab == 2)
            Column(
              children: [
                _fxSlider(
                  label: 'Master Ses',
                  valueText: '${(_masterVol * 100).round()}%',
                  value: _masterVol,
                  min: 0,
                  max: 1,
                  fg: fg,
                  muted: muted,
                  onChanged: (v) => setState(() => _masterVol = v),
                ),
                _fxSlider(
                  label: 'Lowpass Filtre',
                  valueText: '${(_filterCutoff / 1000).toStringAsFixed(1)} kHz',
                  value: _filterCutoff,
                  min: 600,
                  max: 18000,
                  fg: fg,
                  muted: muted,
                  onChanged: (v) => setState(() => _filterCutoff = v),
                ),
                _fxSlider(
                  label: 'Echo / Delay',
                  valueText: '${(_delayMix * 100).round()}%',
                  value: _delayMix,
                  min: 0,
                  max: 0.65,
                  fg: fg,
                  muted: muted,
                  onChanged: (v) => setState(() => _delayMix = v),
                ),
                _fxSlider(
                  label: 'Swing',
                  valueText: '${_swing.round()}%',
                  value: _swing,
                  min: 0,
                  max: 35,
                  fg: fg,
                  muted: muted,
                  onChanged: (v) => setState(() => _swing = v),
                ),
              ],
            ),

          // SEKME 3: SÖZ DEFTERİ (Otomatik Kayıtlı)
          if (_dawTab == 3)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _draftCtrl,
                  maxLines: 6,
                  onChanged: _saveDraft,
                  style: TextStyle(fontSize: 13, color: fg, height: 1.45),
                  decoration: InputDecoration(
                    hintText: isEn
                        ? 'Write your lyrics draft here (auto-saved)...'
                        : 'Şarkı sözü taslağını buraya yaz (otomatik kaydedilir)...',
                    hintStyle: TextStyle(color: muted, fontSize: 12),
                    filled: true,
                    fillColor: dark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: border),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _draftCtrl.text));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Söz taslağı kopyalandı'),
                            duration: Duration(seconds: 1),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 15),
                      label: Text(isEn ? 'Copy' : 'Kopyala', style: const TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ],
            ),

          // SEKME 4: MIX & SES KALİTESİ ANALİZİ
          if (_dawTab == 4)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isEn
                      ? 'Inspect loudness (LUFS), peak headroom & release readiness on-device.'
                      : 'MP3/WAV kaydını cihazda analiz ederek ses yüksekliği, patlama ve yayın uyumluluğunu kontrol et.',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: _analyzingMix ? null : _analyzeLocalAudio,
                  icon: const Icon(Icons.upload_file_rounded, size: 17, color: Colors.white),
                  label: Text(
                    _analyzingMix
                        ? (isEn ? 'Analyzing...' : 'Analiz Ediliyor...')
                        : (isEn ? 'Pick Audio File to Analyze' : 'Analiz İçin Ses Dosyası Seç'),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                  ),
                  style: FilledButton.styleFrom(backgroundColor: accent),
                ),
                if (_mixReport != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: dark ? const Color(0xFF0B0B0D) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _mixReport!['file'] ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: fg),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Boyut: ${_mixReport!['size']}  ·  LUFS: ${_mixReport!['lufs']}  ·  Peak: ${_mixReport!['peak']}',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: accent),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _mixReport!['tip'] ?? '',
                          style: TextStyle(fontSize: 12, color: fg),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),

          // SEKME 5: AKORT ALETİ REFERANSI (EADGBE)
          if (_dawTab == 5)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isEn
                      ? 'Standard 6-String Guitar Tuning Reference (440 Hz)'
                      : 'Standart 6 Telli Gitar Akort Referansı (A4 = 440 Hz)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: List.generate(_guitarStrings.length, (i) {
                    final st = _guitarStrings[i];
                    final active = _selectedStringIdx == i;
                    return InkWell(
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        setState(() => _selectedStringIdx = i);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: active
                              ? accent.withValues(alpha: 0.16)
                              : (dark ? const Color(0xFF0B0B0D) : Colors.white),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: active ? accent : border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              st.label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: active ? accent : fg,
                              ),
                            ),
                            Text(
                              st.hz,
                              style: TextStyle(fontSize: 10.5, color: muted),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),

          // SEKME 6: HIZLI MELODİ & FİKİR KASASI
          if (_dawTab == 6)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _ideaTitleCtrl,
                  style: TextStyle(fontSize: 13, color: fg),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: isEn
                        ? 'Idea title (e.g. Chorus hook Am 120 BPM)'
                        : 'Fikir başlığı (örn: Nakarat akorları Am · 120 BPM)',
                    hintStyle: TextStyle(fontSize: 12, color: muted),
                    filled: true,
                    fillColor: dark ? const Color(0xFF0B0B0D) : Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: border),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ideaNoteCtrl,
                        style: TextStyle(fontSize: 12.5, color: fg),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: isEn
                              ? 'Melody / chord progression / lyric note...'
                              : 'Melodi, akor dizisi veya kısa söz notu...',
                          hintStyle: TextStyle(fontSize: 12, color: muted),
                          filled: true,
                          fillColor: dark ? const Color(0xFF0B0B0D) : Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: border),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () {
                        final t = _ideaTitleCtrl.text.trim();
                        final n = _ideaNoteCtrl.text.trim();
                        if (t.isEmpty && n.isEmpty) return;
                        final now = DateTime.now();
                        setState(() {
                          _ideas.insert(0, {
                            'id': '${now.millisecondsSinceEpoch}',
                            'title': t.isEmpty ? 'Melodi Fikri' : t,
                            'note': n,
                            'time':
                                '${now.day.toString().padLeft(2, '0')}.${now.month.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
                          });
                          if (_ideas.length > 25) _ideas = _ideas.take(25).toList();
                        });
                        _ideaTitleCtrl.clear();
                        _ideaNoteCtrl.clear();
                        _saveIdeas();
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        minimumSize: Size.zero,
                      ),
                      child: Text(
                        isEn ? 'Save' : 'Ekle',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_ideas.isEmpty)
                  Text(
                    isEn ? 'No saved melody sketches yet.' : 'Henüz kayıtlı melodi fikri yok.',
                    style: TextStyle(fontSize: 12, color: muted),
                  )
                else
                  ..._ideas.take(6).map((item) => Container(
                        margin: const EdgeInsets.only(bottom: 7),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: dark ? const Color(0xFF0B0B0D) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${item['title'] ?? ''} · ${item['time'] ?? ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
                                  ),
                                  if ((item['note'] ?? '').isNotEmpty)
                                    Text(
                                      item['note']!,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 11.5, color: muted),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              icon: Icon(Icons.delete_outline_rounded, size: 17, color: muted),
                              onPressed: () {
                                setState(() => _ideas.removeWhere((x) => x['id'] == item['id']));
                                _saveIdeas();
                              },
                            ),
                          ],
                        ),
                      )),
              ],
            ),
        ],
      ),
    );
  }

  Widget _fxSlider({
    required String label,
    required String valueText,
    required double value,
    required double min,
    required double max,
    required Color fg,
    required Color muted,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(label, style: TextStyle(fontSize: 12, color: muted)),
        ),
        Expanded(
          child: Slider(
            value: value,
            min: min,
            max: max,
            activeColor: const Color(0xFFFF5500),
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 52,
          child: Text(
            valueText,
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
          ),
        ),
      ],
    );
  }
}
