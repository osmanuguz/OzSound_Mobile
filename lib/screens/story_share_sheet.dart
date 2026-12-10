import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';

enum _StoryTheme {
  dark('Koyu', Color(0xFF0C0C0C), Color(0xFF181818), Color(0xFFF5F5F5), Color(0xFF9A9A9A), Color(0xFFFF5500)),
  light('Açık', Color(0xFFF5F5F5), Color(0xFF171717), Color(0xFF141414), Color(0xFF666666), Color(0xFFFF5500)),
  orange('Turuncu', Color(0xFFFF5500), Color(0xFF141414), Color(0xFFFFFFFF), Color(0xFFFFE3D4), Color(0xFFFFFFFF));

  const _StoryTheme(this.label, this.bg, this.cardBg, this.fg, this.muted, this.accent);
  final String label;
  final Color bg;
  final Color cardBg;
  final Color fg;
  final Color muted;
  final Color accent;
}

class StoryShareSheet extends StatefulWidget {
  const StoryShareSheet({super.key, required this.track});

  final Track track;

  @override
  State<StoryShareSheet> createState() => _StoryShareSheetState();
}

class _StoryShareSheetState extends State<StoryShareSheet> {
  final GlobalKey _cardKey = GlobalKey();
  _StoryTheme _theme = _StoryTheme.dark;
  late final List<String> _lyricLines;
  late List<int> _selectedIndices;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _lyricLines = (widget.track.lyrics ?? '')
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    _selectedIndices = List<int>.generate(
      _lyricLines.length > 4 ? 4 : _lyricLines.length,
      (i) => i,
    );
  }

  void _toggleLine(int idx) {
    setState(() {
      if (_selectedIndices.contains(idx)) {
        _selectedIndices.remove(idx);
      } else {
        if (_selectedIndices.length >= 4) {
          _selectedIndices.removeAt(0);
        }
        _selectedIndices.add(idx);
      }
    });
  }

  Future<void> _shareStory() async {
    setState(() => _busy = true);
    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final bytes = byteData.buffer.asUint8List();

      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}${Platform.pathSeparator}ozsound_story_${widget.track.id}.png',
      );
      await file.writeAsBytes(bytes, flush: true);

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text: '${widget.track.title} — ${widget.track.artist} | OzSound',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Story paylaşım hatası: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.watch<MusicProvider>().darkMode;
    final bg = dark ? const Color(0xFF0C0C0C) : const Color(0xFFFAFAFA);
    final border = dark ? const Color(0xFF262626) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);

    final sortedIdx = List<int>.from(_selectedIndices)..sort();
    final chosenLines = sortedIdx.map((i) => _lyricLines[i]).toList();
    final displayLines = chosenLines.isNotEmpty
        ? chosenLines
        : [
            widget.track.description.isNotEmpty
                ? widget.track.description
                : '${widget.track.artist} — ${widget.track.title}',
          ];

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        title: const Text(
          'Instagram Story Kartı',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: border),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // 9:16 Story Önizleme Kartı
            Center(
              child: RepaintBoundary(
                key: _cardKey,
                child: AspectRatio(
                  aspectRatio: 9 / 16,
                  child: Container(
                    width: 240,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: _theme.bg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: _theme.accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'OzSound',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _theme.fg,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: _theme.cardBg,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    widget.track.artist.length >= 2
                                        ? widget.track.artist.substring(0, 2).toUpperCase()
                                        : widget.track.artist.toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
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
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: _theme.fg,
                                        ),
                                      ),
                                      Text(
                                        widget.track.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 11, color: _theme.muted),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            ...displayLines.map(
                              (line) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(
                                  line,
                                  style: TextStyle(
                                    fontSize: 15,
                                    height: 1.35,
                                    fontWeight: FontWeight.w700,
                                    color: _theme.fg,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              height: 22,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: List.generate(
                                  widget.track.waveform.take(28).length,
                                  (i) => Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 0.7),
                                      child: FractionallySizedBox(
                                        heightFactor: widget.track.waveform[i].clamp(0.2, 1.0),
                                        alignment: Alignment.bottomCenter,
                                        child: Container(
                                          color: i < 12
                                              ? _theme.accent
                                              : _theme.muted.withValues(alpha: 0.35),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'osmanuguz.github.io/OzSound',
                              style: TextStyle(fontSize: 9, color: _theme.muted),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            // Tema seçimi
            Text(
              'KART TEMASI',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: muted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: _StoryTheme.values.map((t) {
                final active = _theme == t;
                return ChoiceChip(
                  label: Text(t.label),
                  selected: active,
                  selectedColor: const Color(0xFFFF5500),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    color: active ? Colors.white : fg,
                  ),
                  onSelected: (_) => setState(() => _theme = t),
                );
              }).toList(),
            ),
            if (_lyricLines.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'SÖZ SATIRLARI (EN FAZLA 4 SATIR)',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: muted),
              ),
              const SizedBox(height: 8),
              ...List.generate(_lyricLines.length, (i) {
                final selected = _selectedIndices.contains(i);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    onTap: () => _toggleLine(i),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: selected ? const Color(0xFFFF5500) : border,
                        ),
                        color: selected
                            ? const Color(0xFFFF5500).withValues(alpha: 0.12)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        _lyricLines[i],
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                          color: selected ? fg : muted,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _busy ? null : _shareStory,
              icon: const Icon(Icons.share_rounded, size: 18),
              label: Text(
                _busy ? 'Hazırlanıyor...' : 'Instagram Story’de Paylaş',
                style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFF5500),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
