import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';

enum _StoryTheme {
  dark(
    'Koyu',
    Color(0xFF0C0C0C),
    Color(0xFF1C1C1C),
    Color(0xFF262626),
    Color(0xFFF5F5F5),
    Color(0xFF9A9A9A),
    Color(0xFFFF5500),
    Color(0xFFFF5500),
    Color(0xFFFFFFFF),
  ),
  light(
    'Açık',
    Color(0xFFF5F5F5),
    Color(0xFF1A1A1A),
    Color(0xFFE5E5E5),
    Color(0xFF141414),
    Color(0xFF666666),
    Color(0xFFFF5500),
    Color(0xFF141414),
    Color(0xFFFFFFFF),
  ),
  orange(
    'Turuncu',
    Color(0xFFFF5500),
    Color(0xFF141414),
    Color(0xFFFF7733),
    Color(0xFFFFFFFF),
    Color(0xFFFFE3D4),
    Color(0xFFFFFFFF),
    Color(0xFF141414),
    Color(0xFFFFFFFF),
  );

  const _StoryTheme(
    this.label,
    this.bg,
    this.coverBg,
    this.border,
    this.fg,
    this.muted,
    this.accent,
    this.pillBg,
    this.pillFg,
  );

  final String label;
  final Color bg;
  final Color coverBg;
  final Color border;
  final Color fg;
  final Color muted;
  final Color accent;
  final Color pillBg;
  final Color pillFg;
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
  bool _linkCopied = false;

  String get _trackUrl =>
      'https://osmanuguz.github.io/OzSound/?track=${Uri.encodeComponent(widget.track.id)}';

  @override
  void initState() {
    super.initState();
    _lyricLines = (widget.track.lyrics ?? '')
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    // Varsayılan: şarkı sözlerinin başından ilk 3 satır
    _selectedIndices = List<int>.generate(
      _lyricLines.length > 3 ? 3 : _lyricLines.length,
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

  Future<void> _copyTrackLink() async {
    await Clipboard.setData(ClipboardData(text: _trackUrl));
    if (!mounted) return;
    setState(() => _linkCopied = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _linkCopied = false);
    });
  }

  Future<void> _shareStory() async {
    setState(() => _busy = true);
    try {
      await _copyTrackLink();
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('Story kartı henüz hazır değil, lütfen tekrar dene.');
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('Story görseli oluşturulamadı.');
      }
      final bytes = byteData.buffer.asUint8List();

      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}${Platform.pathSeparator}ozsound_story_share.png',
      );
      await file.writeAsBytes(bytes, flush: true);

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png', name: 'ozsound_story.png')],
        subject: '${widget.track.title} — ${widget.track.artist}',
        text: '${widget.track.title} — ${widget.track.artist}\n$_trackUrl',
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
                : 'OzSound üzerinde dinle',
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            // 9:16 Story Kartı: Ortada Büyük Kapak → Şarkı Adı → Sanatçı → Şarkı Sözleri
            Center(
              child: RepaintBoundary(
                key: _cardKey,
                child: SizedBox(
                  width: 264,
                  child: AspectRatio(
                    aspectRatio: 9 / 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                      decoration: BoxDecoration(
                        color: _theme.bg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _theme.border),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Üst Marka
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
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

                          // Ortada Büyük Kapak + Şarkı Adı + Sanatçı + Sözlerin Başı
                          Expanded(
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: SizedBox(
                                  width: 224,
                                  child: Builder(
                                    builder: (_) {
                                      final coverImg =
                                          decodeDataUrlImage(widget.track.coverImageUrl);
                                      return Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 146,
                                            height: 146,
                                            decoration: BoxDecoration(
                                              color: _theme.coverBg,
                                              borderRadius: BorderRadius.circular(14),
                                              border:
                                                  Border.all(color: _theme.border, width: 1.5),
                                              image: coverImg != null
                                                  ? DecorationImage(
                                                      image: coverImg,
                                                      fit: BoxFit.cover,
                                                    )
                                                  : null,
                                            ),
                                            child: coverImg == null
                                                ? Stack(
                                                    alignment: Alignment.center,
                                                    children: [
                                                      Container(
                                                        width: 112,
                                                        height: 112,
                                                        decoration: BoxDecoration(
                                                          shape: BoxShape.circle,
                                                          border: Border.all(
                                                            color: Colors.white
                                                                .withValues(alpha: 0.08),
                                                          ),
                                                        ),
                                                      ),
                                                      Container(
                                                        width: 78,
                                                        height: 78,
                                                        decoration: BoxDecoration(
                                                          shape: BoxShape.circle,
                                                          border: Border.all(
                                                            color: Colors.white
                                                                .withValues(alpha: 0.08),
                                                          ),
                                                        ),
                                                      ),
                                                      Text(
                                                        widget.track.artist.length >= 2
                                                            ? widget.track.artist
                                                                .substring(0, 2)
                                                                .toUpperCase()
                                                            : widget.track.artist.toUpperCase(),
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 34,
                                                          fontWeight: FontWeight.w700,
                                                          letterSpacing: 1.5,
                                                        ),
                                                      ),
                                                    ],
                                                  )
                                                : null,
                                          ),
                                          const SizedBox(height: 14),
                                          Text(
                                            widget.track.title,
                                            maxLines: 2,
                                            textAlign: TextAlign.center,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              height: 1.2,
                                              color: _theme.fg,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            widget.track.artist,
                                            maxLines: 1,
                                            textAlign: TextAlign.center,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(fontSize: 12, color: _theme.muted),
                                          ),
                                          const SizedBox(height: 10),
                                          Container(
                                            width: 28,
                                            height: 2.5,
                                            decoration: BoxDecoration(
                                              color: _theme.accent,
                                              borderRadius: BorderRadius.circular(2),
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          ...displayLines.take(4).map(
                                                (line) => Padding(
                                                  padding: const EdgeInsets.only(bottom: 4),
                                                  child: Text(
                                                    line,
                                                    maxLines: 2,
                                                    textAlign: TextAlign.center,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      height: 1.35,
                                                      fontWeight: FontWeight.w500,
                                                      color: _theme.fg,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // Alt Dalga Formu & "OzSound'da Dinle" Etiketi
                          Column(
                            children: [
                              SizedBox(
                                height: 18,
                                width: 180,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: List.generate(
                                    widget.track.waveform.take(26).length,
                                    (i) => Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 0.7),
                                        child: FractionallySizedBox(
                                          heightFactor: widget.track.waveform[i].clamp(0.2, 1.0),
                                          alignment: Alignment.bottomCenter,
                                          child: Container(
                                            color: i < 11
                                                ? _theme.accent
                                                : _theme.muted.withValues(alpha: 0.35),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _theme.pillBg,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  "OzSound'da Dinle",
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: _theme.pillFg,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 18),

            // Doğrudan Şarkı Linki (Story Bağlantı Etiketi için)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'STORY BAĞLANTI ETİKETİ (ŞARKIYA YÖNLENDİRİR)',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: muted),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _trackUrl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: fg),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: _copyTrackLink,
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: border),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                    ),
                    child: Text(
                      _linkCopied ? 'Kopyalandı' : 'Kopyala',
                      style: TextStyle(
                        fontSize: 11,
                        color: _linkCopied ? const Color(0xFF10B981) : fg,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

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
                'SÖZ SATIRLARI (BAŞLANGIÇ SEÇİLİ · EN FAZLA 4 SATIR)',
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
                _busy ? 'Hazırlanıyor...' : 'Instagram Story’de Paylaş (Link Kopyalanır)',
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
      ),
    );
  }
}
