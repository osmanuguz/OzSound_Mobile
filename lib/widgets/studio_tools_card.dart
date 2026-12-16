import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  int _bpm = 124;
  bool _running = false;
  int _step = -1;
  String _preset = 'Trap';
  Timer? _timer;
  final List<int> _taps = [];
  final TextEditingController _draftCtrl = TextEditingController();

  final List<({String name, Color color, List<bool> steps})> _tracks = [
    (name: 'Kick', color: const Color(0xFFFF5500), steps: List<bool>.filled(16, false)),
    (name: 'Snare', color: const Color(0xFFF59E0B), steps: List<bool>.filled(16, false)),
    (name: 'Hi-Hat', color: const Color(0xFF10B981), steps: List<bool>.filled(16, false)),
    (name: 'Synth', color: const Color(0xFF8B5CF6), steps: List<bool>.filled(16, false)),
  ];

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
    if (name == 'Trap') {
      _bpm = 136;
      for (final i in [0, 3, 6, 10]) _tracks[0].steps[i] = true;
      for (final i in [4, 12]) _tracks[1].steps[i] = true;
      for (final i in [0, 2, 4, 6, 7, 8, 10, 12, 14, 15]) _tracks[2].steps[i] = true;
      for (final i in [0, 3, 8, 11]) _tracks[3].steps[i] = true;
    } else if (name == 'Lo-Fi') {
      _bpm = 84;
      for (final i in [0, 7, 10]) _tracks[0].steps[i] = true;
      for (final i in [4, 12]) _tracks[1].steps[i] = true;
      for (final i in [0, 2, 4, 6, 8, 10, 12, 14]) _tracks[2].steps[i] = true;
      for (final i in [0, 6, 12]) _tracks[3].steps[i] = true;
    } else {
      _bpm = 124;
      for (final i in [0, 4, 8, 12]) _tracks[0].steps[i] = true;
      for (final i in [4, 12]) _tracks[1].steps[i] = true;
      for (final i in [2, 6, 10, 14]) _tracks[2].steps[i] = true;
      for (final i in [0, 4, 7, 10, 14]) _tracks[3].steps[i] = true;
    }
    _preset = name;
  }

  Future<void> _loadDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_draftKey);
      if (saved != null && mounted) {
        _draftCtrl.text = saved;
        setState(() {});
      }
    } catch (_) {}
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
      idx = (idx + 1) % 16;
      setState(() => _step = idx);
      if (_tracks[0].steps[idx]) {
        HapticFeedback.mediumImpact();
      } else if (_tracks[1].steps[idx]) {
        HapticFeedback.lightImpact();
      } else if (_tracks[2].steps[idx]) {
        HapticFeedback.selectionClick();
      }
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
    _taps.removeWhere((t) => now - t > 2500);
    _taps.add(now);
    if (_taps.length > 6) _taps.removeAt(0);
    if (_taps.length >= 2) {
      var sum = 0;
      for (var i = 1; i < _taps.length; i++) {
        sum += _taps[i] - _taps[i - 1];
      }
      final computed = (60000 / (sum / (_taps.length - 1))).round();
      if (computed >= 60 && computed <= 190) {
        setState(() => _bpm = computed);
        if (_running) _startSequencer();
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _draftCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.darkMode;
    final isEn = widget.lang == 'en';
    final surface = dark ? const Color(0xFF141418) : Colors.white;
    final border = dark ? Colors.white.withValues(alpha: 0.09) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);

    final words = _draftCtrl.text.trim().isEmpty
        ? 0
        : _draftCtrl.text.trim().split(RegExp(r'\s+')).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. OzSound DAW — 16-Step Channel Rack
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surface,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.grid_view_rounded, size: 16, color: Color(0xFFFF5500)),
                      const SizedBox(width: 6),
                      Text(
                        'OzSound DAW · Channel Rack',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg),
                      ),
                    ],
                  ),
                  Text(
                    '$_bpm BPM',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFFF5500),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: _running ? _stopSequencer : _startSequencer,
                    icon: Icon(
                      _running ? Icons.stop_rounded : Icons.play_arrow_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                    label: Text(
                      _running ? (isEn ? 'Stop' : 'Durdur') : (isEn ? 'Play' : 'Çal'),
                      style: const TextStyle(fontSize: 11, color: Colors.white),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: _running ? Colors.redAccent : const Color(0xFFFF5500),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                    ),
                  ),
                  OutlinedButton(
                    onPressed: _tapTempo,
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: border),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                    ),
                    child: Text('TAP', style: TextStyle(fontSize: 11, color: fg)),
                  ),
                  ...['Trap', 'Lo-Fi', 'House'].map((p) {
                    final active = _preset == p;
                    return ChoiceChip(
                      label: Text(p, style: const TextStyle(fontSize: 10)),
                      selected: active,
                      selectedColor: const Color(0xFFFF5500),
                      labelStyle: TextStyle(color: active ? Colors.white : fg),
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) {
                        setState(() => _applyPreset(p));
                        if (_running) _startSequencer();
                      },
                    );
                  }),
                ],
              ),
              const SizedBox(height: 10),
              // 16-Step Pads
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _tracks.map((tr) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 48,
                            child: Text(
                              tr.name,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: tr.color,
                              ),
                            ),
                          ),
                          ...List.generate(16, (idx) {
                            final on = tr.steps[idx];
                            final isHead = _step == idx;
                            final isAlt = (idx ~/ 4) % 2 == 1;
                            return GestureDetector(
                              onTap: () => setState(() => tr.steps[idx] = !tr.steps[idx]),
                              child: Container(
                                width: 22,
                                height: 26,
                                margin: const EdgeInsets.only(right: 3),
                                decoration: BoxDecoration(
                                  color: on
                                      ? tr.color
                                      : (isHead
                                          ? const Color(0xFFFF5500).withValues(alpha: 0.25)
                                          : (isAlt
                                              ? (dark
                                                  ? const Color(0xFF222222)
                                                  : const Color(0xFFEAEAEA))
                                              : (dark
                                                  ? const Color(0xFF101010)
                                                  : const Color(0xFFF6F6F6)))),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: isHead
                                        ? const Color(0xFFFF5500)
                                        : (on ? tr.color : border),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // 2. Şarkı Sözü Taslak Defteri
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surface,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.edit_note_rounded, size: 18, color: Color(0xFFFF5500)),
                      const SizedBox(width: 6),
                      Text(
                        isEn ? 'Lyric Draft Notepad' : 'Şarkı Sözü Taslak Defteri',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Text(
                        '$words ${isEn ? 'words' : 'kelime'}',
                        style: TextStyle(fontSize: 11, color: muted),
                      ),
                      if (_draftCtrl.text.trim().isNotEmpty) ...[
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: _draftCtrl.text));
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(isEn ? 'Draft copied.' : 'Taslak kopyalandı.'),
                              ),
                            );
                          },
                          child: const Icon(Icons.copy_rounded, size: 15, color: Color(0xFFFF5500)),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _draftCtrl,
                maxLines: 5,
                onChanged: (v) {
                  setState(() {});
                  _saveDraft(v);
                },
                style: TextStyle(fontSize: 13, color: fg, height: 1.45),
                decoration: InputDecoration(
                  hintText: isEn
                      ? 'Write lyric ideas, chorus drafts or chords here (auto-saved)...'
                      : 'Yeni şarkı sözlerini, nakarat fikirlerini veya akorlarını buraya yaz (otomatik kaydedilir)...',
                  hintStyle: TextStyle(fontSize: 12, color: muted),
                  enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFFFF5500)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
