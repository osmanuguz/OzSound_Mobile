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

  int _bpm = 110;
  bool _running = false;
  int _beat = 0;
  Timer? _timer;
  final List<int> _taps = [];
  final TextEditingController _draftCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadDraft();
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

  void _startMetronome() {
    _timer?.cancel();
    var current = 0;
    setState(() {
      _running = true;
      _beat = 1;
    });
    HapticFeedback.mediumImpact();
    final ms = (60000 / _bpm).round().clamp(250, 1500);
    _timer = Timer.periodic(Duration(milliseconds: ms), (_) {
      if (!mounted) return;
      current = (current + 1) % 4;
      setState(() => _beat = current + 1);
      if (current == 0) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.selectionClick();
      }
    });
  }

  void _stopMetronome() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _beat = 0;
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
      final avg = sum / (_taps.length - 1);
      final computed = (60000 / avg).round();
      if (computed >= 40 && computed <= 220) {
        setState(() => _bpm = computed);
        if (_running) _startMetronome();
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
    final surface = dark ? const Color(0xFF141414) : Colors.white;
    final border = dark ? const Color(0xFF242424) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);

    final words = _draftCtrl.text.trim().isEmpty
        ? 0
        : _draftCtrl.text.trim().split(RegExp(r'\s+')).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Metronom & BPM Bulucu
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
                      const Icon(Icons.timer_outlined, size: 16, color: Color(0xFFFF5500)),
                      const SizedBox(width: 6),
                      Text(
                        isEn ? 'Metronome & Tap Tempo' : 'Metronom & BPM Bulucu',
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
              Row(
                children: [
                  Expanded(
                    child: Slider(
                      value: _bpm.toDouble(),
                      min: 40,
                      max: 220,
                      activeColor: const Color(0xFFFF5500),
                      onChanged: (v) {
                        setState(() => _bpm = v.round());
                        if (_running) _startMetronome();
                      },
                    ),
                  ),
                  Row(
                    children: [1, 2, 3, 4].map((n) {
                      final active = _beat == n;
                      return Container(
                        width: 9,
                        height: 9,
                        margin: const EdgeInsets.only(left: 5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: active
                              ? (n == 1 ? const Color(0xFFFF5500) : fg)
                              : border,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
              Row(
                children: [
                  FilledButton.icon(
                    onPressed: _running ? _stopMetronome : _startMetronome,
                    icon: Icon(
                      _running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 16,
                      color: Colors.white,
                    ),
                    label: Text(
                      _running
                          ? (isEn ? 'Stop' : 'Durdur')
                          : (isEn ? 'Start' : 'Başlat'),
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFF5500),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _tapTempo,
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: border),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    child: Text('Tap Tempo', style: TextStyle(fontSize: 12, color: fg)),
                  ),
                ],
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
