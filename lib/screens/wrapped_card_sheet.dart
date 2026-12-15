import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class WrappedCardSheet extends StatefulWidget {
  const WrappedCardSheet({
    super.key,
    required this.userName,
    required this.topGenre,
    required this.topArtist,
    required this.listeningMinutes,
    required this.likedCount,
    required this.uploadedCount,
    required this.followingCount,
  });

  final String userName;
  final String topGenre;
  final String topArtist;
  final int listeningMinutes;
  final int likedCount;
  final int uploadedCount;
  final int followingCount;

  @override
  State<WrappedCardSheet> createState() => _WrappedCardSheetState();
}

class _WrappedCardSheetState extends State<WrappedCardSheet> {
  final GlobalKey _cardKey = GlobalKey();
  bool _darkCard = true;
  bool _exporting = false;

  Future<void> _sharePng() async {
    setState(() => _exporting = true);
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
        '${dir.path}${Platform.pathSeparator}ozsound_wrapped_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes);
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'OzSound Dinleme Özetim — ${widget.userName} https://osmanuguz.github.io/OzSound/',
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = _darkCard ? const Color(0xFF0C0C0C) : const Color(0xFFFAFAFA);
    final surface = _darkCard ? const Color(0xFF141414) : Colors.white;
    final border = _darkCard ? const Color(0xFF262626) : const Color(0xFFE5E5E5);
    final fg = _darkCard ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = _darkCard ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0A0A),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('OzSound Özet Kartı', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        actions: [
          TextButton(
            onPressed: () => setState(() => _darkCard = !_darkCard),
            child: Text(
              _darkCard ? 'Açık Tema' : 'Koyu Tema',
              style: const TextStyle(color: Color(0xFFFF5500), fontSize: 12),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: RepaintBoundary(
                key: _cardKey,
                child: Container(
                  width: 340,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border, width: 1.5),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(width: 40, height: 4, color: const Color(0xFFFF5500)),
                      const SizedBox(height: 14),
                      const Text(
                        'OZSOUND DİNLEME ÖZETİ',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                          color: Color(0xFFFF5500),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.userName.isEmpty ? 'OzSound Dinleyici' : widget.userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: fg,
                        ),
                      ),
                      const SizedBox(height: 18),
                      _infoCard('FAVORİ TÜR', widget.topGenre, surface, border, fg, muted),
                      const SizedBox(height: 10),
                      _infoCard('EN ÇOK DİNLENEN SANATÇI', widget.topArtist, surface, border, fg, muted),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _miniCard(
                              'DİNLEME',
                              '${widget.listeningMinutes} dk',
                              surface,
                              border,
                              const Color(0xFFFF5500),
                              muted,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _miniCard(
                              'BEĞENİ',
                              '${widget.likedCount}',
                              surface,
                              border,
                              fg,
                              muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _miniCard(
                              'PARÇA',
                              '${widget.uploadedCount}',
                              surface,
                              border,
                              fg,
                              muted,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _miniCard(
                              'TAKİP',
                              '${widget.followingCount}',
                              surface,
                              border,
                              fg,
                              muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'OzSound',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFFF5500),
                            ),
                          ),
                          Text(
                            'osmanuguz.github.io/OzSound',
                            style: TextStyle(fontSize: 10, color: muted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: _exporting ? null : _sharePng,
              icon: _exporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.share_rounded, size: 18, color: Colors.white),
              label: Text(
                _exporting ? 'Hazırlanıyor...' : 'PNG Olarak Paylaş',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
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

  Widget _infoCard(
    String label,
    String value,
    Color surface,
    Color border,
    Color fg,
    Color muted,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: muted),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg),
          ),
        ],
      ),
    );
  }

  Widget _miniCard(
    String label,
    String value,
    Color surface,
    Color border,
    Color valueColor,
    Color muted,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: muted),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: valueColor),
          ),
        ],
      ),
    );
  }
}
