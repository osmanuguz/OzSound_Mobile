import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/music_models.dart';
import '../utils/timed_lyrics.dart';

class LyricQuoteSheet extends StatefulWidget {
  const LyricQuoteSheet({super.key, required this.track});

  final Track track;

  @override
  State<LyricQuoteSheet> createState() => _LyricQuoteSheetState();
}

class _LyricQuoteSheetState extends State<LyricQuoteSheet> {
  final _cardKey = GlobalKey();
  late final List<String> _lines;
  final List<int> _selected = [];
  int _themeIdx = 0;
  bool _storyRatio = false;
  bool _sharing = false;

  static const _themes = [
    (label: 'Obsidyen', bg1: Color(0xFF141418), bg2: Color(0xFF09090B), fg: Colors.white, muted: Color(0xFFA1A1AA)),
    (label: 'Turuncu', bg1: Color(0xFF351508), bg2: Color(0xFF0E0907), fg: Colors.white, muted: Color(0xFFD6A894)),
    (label: 'Kağıt', bg1: Color(0xFFFAFAFA), bg2: Color(0xFFE5E5E5), fg: Color(0xFF171717), muted: Color(0xFF52525B)),
    (label: 'Gece', bg1: Color(0xFF111827), bg2: Color(0xFF070A12), fg: Color(0xFFF8FAFC), muted: Color(0xFF94A3B8)),
  ];

  @override
  void initState() {
    super.initState();
    _lines = parseRawTimedLyrics(widget.track.lyrics, widget.track.durationSec)
        .map((l) => l.text)
        .toList();
    if (_lines.isNotEmpty) _selected.add(0);
    if (_lines.length > 1) _selected.add(1);
  }

  void _toggleLine(int idx) {
    setState(() {
      if (_selected.contains(idx)) {
        if (_selected.length > 1) _selected.remove(idx);
      } else {
        if (_selected.length >= 4) _selected.removeAt(0);
        _selected.add(idx);
      }
      _selected.sort();
    });
  }

  Future<void> _shareCard() async {
    setState(() => _sharing = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary = _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}ozsound_soz_karti.png');
      await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
      final text = _selected.map((i) => _lines[i]).join('\n');
      await Share.shareXFiles(
        [XFile(file.path)],
        text: '$text\n— ${widget.track.title} · ${widget.track.artist} (OzSound)',
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = _themes[_themeIdx];
    final coverImg = decodeDataUrlImage(widget.track.coverImageUrl);
    final activeLines = _selected.isEmpty
        ? _lines.take(2).toList()
        : _selected.map((i) => _lines[i]).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF0C0C0C),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0C0C0C),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Söz Kartı Paylaş (1–4 satır)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _sharing ? null : _shareCard,
              icon: const Icon(Icons.share_rounded, size: 16),
              label: Text(_sharing ? '...' : 'Paylaş', style: const TextStyle(fontSize: 12)),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF5500)),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Tema seçici
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_themes.length, (i) {
                final active = _themeIdx == i;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(_themes[i].label),
                    selected: active,
                    onSelected: (_) => setState(() => _themeIdx = i),
                    selectedColor: const Color(0xFFFF5500),
                    backgroundColor: const Color(0xFF171717),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      color: active ? Colors.white : const Color(0xFFA3A3A3),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ChoiceChip(
                  label: const Text('4:5 Post', style: TextStyle(fontSize: 11)),
                  selected: !_storyRatio,
                  onSelected: (_) => setState(() => _storyRatio = false),
                  selectedColor: const Color(0xFFFF5500),
                  backgroundColor: const Color(0xFF171717),
                  labelStyle: TextStyle(color: !_storyRatio ? Colors.white : const Color(0xFFA3A3A3)),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('9:16 Story', style: TextStyle(fontSize: 11)),
                  selected: _storyRatio,
                  onSelected: (_) => setState(() => _storyRatio = true),
                  selectedColor: const Color(0xFFFF5500),
                  backgroundColor: const Color(0xFF171717),
                  labelStyle: TextStyle(color: _storyRatio ? Colors.white : const Color(0xFFA3A3A3)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Yakalanabilir 4:5 veya 9:16 Kart
            RepaintBoundary(
              key: _cardKey,
              child: Container(
                width: 300,
                constraints: BoxConstraints(minHeight: _storyRatio ? 460 : 340),
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [theme.bg1, theme.bg2],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFF262626),
                            borderRadius: BorderRadius.circular(8),
                            image: coverImg != null
                                ? DecorationImage(image: coverImg, fit: BoxFit.cover)
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: coverImg == null
                              ? Text(
                                  widget.track.title.substring(0, widget.track.title.length >= 2 ? 2 : 1).toUpperCase(),
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                                )
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: theme.fg),
                              ),
                              Text(
                                widget.track.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11, color: theme.muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      '“',
                      style: TextStyle(
                        fontSize: 36,
                        height: 0.8,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFF5500),
                      ),
                    ),
                    const SizedBox(height: 6),
                    ...activeLines.map(
                      (l) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          l,
                          style: TextStyle(
                            fontSize: 18,
                            height: 1.3,
                            fontWeight: FontWeight.w700,
                            color: theme.fg,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFF5500),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'OzSound',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: theme.fg),
                        ),
                        const Spacer(),
                        Text(
                          'ozsound.com',
                          style: TextStyle(fontSize: 10.5, color: theme.muted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            // Satır seçici liste
            ...List.generate(_lines.length, (i) {
              final picked = _selected.contains(i);
              return InkWell(
                onTap: () => _toggleLine(i),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: picked
                        ? const Color(0xFFFF5500).withValues(alpha: 0.14)
                        : const Color(0xFF141414),
                    border: Border.all(
                      color: picked ? const Color(0xFFFF5500) : const Color(0xFF262626),
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _lines[i],
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: picked ? FontWeight.w600 : FontWeight.w400,
                            color: picked ? const Color(0xFFFF5500) : Colors.white70,
                          ),
                        ),
                      ),
                      if (picked)
                        const Icon(Icons.check_rounded, size: 16, color: Color(0xFFFF5500)),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
