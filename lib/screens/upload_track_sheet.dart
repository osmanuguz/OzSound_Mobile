import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';

class UploadTrackSheet extends StatefulWidget {
  const UploadTrackSheet({super.key});

  @override
  State<UploadTrackSheet> createState() => _UploadTrackSheetState();
}

class _UploadTrackSheetState extends State<UploadTrackSheet> {
  final _titleCtrl = TextEditingController();
  final _lyricsCtrl = TextEditingController();
  String _genre = 'Indie / Alternatif';
  String? _filePath;
  String? _fileName;
  String? _coverDataUrl;
  bool _submitting = false;
  bool _useAiSync = true;
  bool _isUnlistedDemo = false;
  bool _isScheduledRelease = false;
  DateTime? _releaseDateTime;
  String _prepStatus = '';
  String? _prepError;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _lyricsCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAudio() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.audio);
    if (result != null && result.files.single.path != null) {
      setState(() {
        _filePath = result.files.single.path;
        _fileName = result.files.single.name;
        if (_titleCtrl.text.trim().isEmpty) {
          _titleCtrl.text = result.files.single.name.replaceAll(RegExp(r'\.[^.]+$'), '');
        }
      });
    }
  }

  Future<void> _pickCover() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    final path = result?.files.single.path;
    if (path == null) return;
    final bytes = await File(path).readAsBytes();
    if (bytes.length > 500 * 1024) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kapak fotoğrafı en fazla 500 KB olmalıdır.'),
          ),
        );
      }
      return;
    }
    setState(() {
      _coverDataUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';
    });
  }

  Future<String> _renderGeneratedCoverPng({
    required String title,
    required String artist,
    required int templateIdx,
    required Color accentColor,
    required int seed,
  }) async {
    const size = 512.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, size, size));

    // Mat koyu stüdyo zemin
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, size, size),
      Paint()..color = const Color(0xFF0E0E12),
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, size, size),
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(size * 0.25, size * 0.22),
          size * 0.85,
          [accentColor.withValues(alpha: 0.42), const Color(0x000E0E12)],
        ),
    );

    final rng = Random(seed);
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    if (templateIdx == 0) {
      // Stüdyo Izgara
      for (double p = 48; p < size; p += 48) {
        canvas.drawLine(Offset(p, 0), Offset(p, size), linePaint);
        canvas.drawLine(Offset(0, p), Offset(size, p), linePaint);
      }
      canvas.drawCircle(
        Offset(size * 0.72, size * 0.3),
        94,
        Paint()
          ..color = accentColor.withValues(alpha: 0.25)
          ..style = PaintingStyle.fill,
      );
    } else if (templateIdx == 1) {
      // Plak Halkası
      final center = const Offset(size * 0.5, size * 0.46);
      for (var r = 64.0; r <= 190.0; r += 22.0) {
        canvas.drawCircle(center, r, linePaint);
      }
      canvas.drawCircle(
        center,
        46,
        Paint()..color = accentColor,
      );
      canvas.drawCircle(center, 11, Paint()..color = const Color(0xFF0E0E12));
    } else if (templateIdx == 2) {
      // Ses Dalgası
      final barPaint = Paint()..color = accentColor.withValues(alpha: 0.78);
      for (var i = 0; i < 24; i++) {
        final h = 40.0 + rng.nextDouble() * 190.0;
        final x = 44.0 + i * 18.0;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, (size * 0.46) - h / 2, 10, h),
            const Radius.circular(5),
          ),
          barPaint,
        );
      }
    } else {
      // Editoryal Şerit
      canvas.drawRect(
        Rect.fromLTWH(0, size * 0.62, size, 10),
        Paint()..color = accentColor,
      );
      canvas.drawRect(
        const Rect.fromLTWH(36, 36, size - 72, size - 72),
        linePaint,
      );
    }

    // Metin katmanı
    final titlePara = (ui.ParagraphBuilder(
      ui.ParagraphStyle(maxLines: 2, ellipsis: '...'),
    )
          ..pushStyle(ui.TextStyle(
            color: Colors.white,
            fontSize: 40,
            fontWeight: FontWeight.w800,
          ))
          ..addText(title.trim().isEmpty ? 'YENİ PARÇA' : title.trim()))
        .build()
      ..layout(const ui.ParagraphConstraints(width: size - 72));
    canvas.drawParagraph(titlePara, const Offset(36, 356));

    final artistPara = (ui.ParagraphBuilder(
      ui.ParagraphStyle(maxLines: 1, ellipsis: '...'),
    )
          ..pushStyle(ui.TextStyle(
            color: const Color(0xFFD4D4D8),
            fontSize: 22,
            fontWeight: FontWeight.w600,
          ))
          ..addText(artist.trim().isEmpty ? 'OzSound Sanatçısı' : artist.trim()))
        .build()
      ..layout(const ui.ParagraphConstraints(width: size - 72));
    canvas.drawParagraph(artistPara, const Offset(36, 444));

    final picture = recorder.endRecording();
    final image = await picture.toImage(512, 512);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final bytes = byteData!.buffer.asUint8List();
    return 'data:image/png;base64,${base64Encode(bytes)}';
  }

  Future<void> _openCoverGeneratorDialog() async {
    final music = context.read<MusicProvider>();
    final cloud = context.read<CloudSyncService>();
    final dark = music.darkMode;
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);
    final border = dark ? const Color(0xFF242429) : const Color(0xFFE5E5E5);

    final artistLabel = (music.myProfile['displayName']?.trim().isNotEmpty == true)
        ? music.myProfile['displayName']!.trim()
        : (cloud.user?.displayName?.trim() ?? 'Bağımsız Sanatçı');

    const templateNames = ['Stüdyo Izgara', 'Plak Halkası', 'Ses Dalgası', 'Editoryal'];
    const palette = [
      Color(0xFFFF5500),
      Color(0xFFE11D48),
      Color(0xFF2563EB),
      Color(0xFF10B981),
      Color(0xFF8B5CF6),
      Color(0xFFF59E0B),
    ];

    var templateIdx = 0;
    var colorIdx = 0;
    var seed = DateTime.now().millisecondsSinceEpoch & 0xFFFF;
    String? previewUrl = await _renderGeneratedCoverPng(
      title: _titleCtrl.text,
      artist: artistLabel,
      templateIdx: templateIdx,
      accentColor: palette[colorIdx],
      seed: seed,
    );

    if (!mounted) return;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          Future<void> refreshPreview() async {
            final next = await _renderGeneratedCoverPng(
              title: _titleCtrl.text,
              artist: artistLabel,
              templateIdx: templateIdx,
              accentColor: palette[colorIdx],
              seed: seed,
            );
            setDialogState(() => previewUrl = next);
          }

          final img = decodeDataUrlImage(previewUrl);
          return AlertDialog(
            backgroundColor: dark ? const Color(0xFF131316) : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: border),
            ),
            title: Text(
              'Ücretsiz Albüm Kapağı Oluşturucu',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: fg),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 196,
                      height: 196,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: border),
                        image: img != null
                            ? DecorationImage(image: img, fit: BoxFit.cover)
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('Şablon', style: TextStyle(fontSize: 11, color: muted)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: List.generate(templateNames.length, (i) {
                      final active = templateIdx == i;
                      return ChoiceChip(
                        label: Text(
                          templateNames[i],
                          style: TextStyle(
                            fontSize: 11,
                            color: active ? Colors.white : fg,
                          ),
                        ),
                        selected: active,
                        selectedColor: const Color(0xFFFF5500),
                        backgroundColor: dark ? const Color(0xFF0B0B0D) : const Color(0xFFF3F4F6),
                        onSelected: (_) {
                          templateIdx = i;
                          refreshPreview();
                        },
                      );
                    }),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (var i = 0; i < palette.length; i++)
                        GestureDetector(
                          onTap: () {
                            colorIdx = i;
                            refreshPreview();
                          },
                          child: Container(
                            width: 26,
                            height: 26,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              color: palette[i],
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: colorIdx == i ? Colors.white : Colors.transparent,
                                width: 2.2,
                              ),
                            ),
                          ),
                        ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Deseni Karıştır',
                        onPressed: () {
                          seed = Random().nextInt(99999);
                          refreshPreview();
                        },
                        icon: Icon(Icons.shuffle_rounded, size: 18, color: fg),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('İptal'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(previewUrl),
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF5500)),
                child: const Text('Kapağı Kullan', style: TextStyle(color: Colors.white)),
              ),
            ],
          );
        },
      ),
    );

    if (result != null && mounted) {
      setState(() => _coverDataUrl = result);
    }
  }

  Future<void> _publish() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;

    final cloud = context.read<CloudSyncService>();
    final music = context.read<MusicProvider>();
    final artist = (music.myProfile['displayName']?.trim().isNotEmpty == true)
        ? music.myProfile['displayName']!.trim()
        : (cloud.user?.displayName?.trim().isNotEmpty == true
            ? cloud.user!.displayName!.trim()
            : 'Bağımsız Sanatçı');

    final demoToken = _isUnlistedDemo
        ? 'dm${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}${Random().nextInt(9999)}'
        : null;

    final validReleaseAtMs = (!_isUnlistedDemo &&
            _isScheduledRelease &&
            _releaseDateTime != null &&
            _releaseDateTime!.isAfter(DateTime.now().add(const Duration(minutes: 1))))
        ? _releaseDateTime!.millisecondsSinceEpoch
        : null;

    final track = Track(
      id: 'user-${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      artist: artist,
      genre: _genre,
      durationSec: 180,
      plays: 1,
      likes: 0,
      filePath: _filePath,
      assetPath: _filePath == null ? 'assets/audio/gece_surusu.mp3' : null,
      coverImageUrl: _coverDataUrl,
      description: _isUnlistedDemo
          ? 'Gizli Demo — Saniyeli geri bildirim'
          : 'Bağımsız sanatçı yayını',
      lyrics: _lyricsCtrl.text.trim().isEmpty ? null : _lyricsCtrl.text.trim(),
      waveform: generateWaveform('$title-$artist'),
      comments: const [],
      createdAt: DateTime.now().toIso8601String().substring(0, 10),
      isUserUploaded: true,
      ownerUid: cloud.user?.uid,
      isUnlistedDemo: _isUnlistedDemo,
      demoToken: demoToken,
      releaseAtMs: validReleaseAtMs,
    );

    final messenger = ScaffoldMessenger.of(context);

    if (cloud.user == null) {
      music.publishTrack(track);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Parça cihaza eklendi. Linkten herkesin dinleyebilmesi ve Gemini eşitlemesi için Google ile giriş yapın.',
          ),
          duration: Duration(seconds: 3),
        ),
      );
      return;
    }

    setState(() {
      _submitting = true;
      _prepError = null;
      _prepStatus = 'Hazırlık başlatılıyor...';
    });

    try {
      final hasManualLyrics = _lyricsCtrl.text.trim().isNotEmpty;
      final alreadyLrc = RegExp(r'^\s*\[\d{1,2}:\d{2}', multiLine: true).hasMatch(_lyricsCtrl.text);
      final finalTrack = await cloud.prepareAndPublishTrack(
        track,
        useAiSync: hasManualLyrics && !alreadyLrc && _useAiSync,
        onStatus: (msg) {
          if (mounted) setState(() => _prepStatus = msg);
        },
      );
      music.publishTrack(finalTrack);
      if (!mounted) return;
      if (finalTrack.isUnlistedDemo) {
        final shareUrl = buildShareTrackUrl(
          finalTrack.id,
          demoToken: finalTrack.demoToken,
        );
        Clipboard.setData(ClipboardData(text: shareUrl));
      }
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            finalTrack.isUnlistedDemo
                ? 'Gizli demo hazır! Özel davet linki panoya kopyalandı.'
                : cloud.isAdmin
                    ? 'Parça başarıyla yayınlandı!'
                    : 'Parçan incelemeye gönderildi! Telif ve kalite onayından sonra herkese açık yayınlanacak.',
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _prepError = 'Hazırlık sırasında hata oluştu: $e';
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.watch<MusicProvider>().darkMode;
    final bg = dark ? const Color(0xFF0C0C0C) : const Color(0xFFFAFAFA);
    final border = dark ? const Color(0xFF2A2A2A) : const Color(0xFFE0E0E0);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);
    final coverImg = decodeDataUrlImage(_coverDataUrl);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        title: Text(
          'Yeni Parça Yayınla',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Kapak Fotoğrafı Seçici
              Row(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: dark ? const Color(0xFF1C1C1C) : const Color(0xFFF0F0F0),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: border),
                      image: coverImg != null
                          ? DecorationImage(image: coverImg, fit: BoxFit.cover)
                          : null,
                    ),
                    child: coverImg == null
                        ? Icon(Icons.album_outlined, size: 24, color: muted)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickCover,
                      icon: const Icon(Icons.image_outlined, size: 17),
                      label: Text(
                        coverImg != null ? 'Değiştir' : 'Kapak Seç',
                        style: const TextStyle(fontSize: 12),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: fg,
                        side: BorderSide(color: border),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _openCoverGeneratorDialog,
                    icon: const Icon(Icons.palette_outlined, size: 17, color: Color(0xFFFF5500)),
                    label: const Text(
                      'Oluştur',
                      style: TextStyle(fontSize: 12, color: Color(0xFFFF5500)),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: const Color(0xFFFF5500).withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _pickAudio,
                icon: const Icon(Icons.audio_file_outlined, size: 18),
                label: Text(
                  _fileName ?? 'Cihazdan MP3 / WAV Seç',
                  overflow: TextOverflow.ellipsis,
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: fg,
                  side: BorderSide(color: border),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
              const SizedBox(height: 12),
              Builder(
                builder: (_) {
                  final m = context.watch<MusicProvider>();
                  final c = context.watch<CloudSyncService>();
                  final artistLabel = (m.myProfile['displayName']?.trim().isNotEmpty == true)
                      ? m.myProfile['displayName']!.trim()
                      : (c.user?.displayName?.trim() ?? 'Bağımsız Sanatçı');
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: dark ? const Color(0xFF1A1A1A) : const Color(0xFFF5F5F5),
                      border: Border.all(color: border),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Sanatçı Hesabı', style: TextStyle(fontSize: 12, color: muted)),
                        Text(
                          artistLabel,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFFF5500),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _titleCtrl,
                style: TextStyle(color: fg, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Parça Adı',
                  labelStyle: TextStyle(color: muted, fontSize: 13),
                  enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFFFF5500)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _genre,
                dropdownColor: bg,
                style: TextStyle(color: fg, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Tür',
                  labelStyle: TextStyle(color: muted, fontSize: 13),
                  enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFFFF5500)),
                  ),
                ),
                items: kTrackGenres
                    .where((g) => g != 'Tümü')
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _genre = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _lyricsCtrl,
                maxLines: 3,
                onChanged: (_) => setState(() {}),
                style: TextStyle(color: fg, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Şarkı Sözleri (Saniyeli [00:12] veya düz metin)',
                  hintText: '[00:12] İlk satır... (veya düz yazıp aşağıdan AI ile saniyele)',
                  hintStyle: TextStyle(color: muted, fontSize: 12),
                  labelStyle: TextStyle(color: muted, fontSize: 13),
                  enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFFFF5500)),
                  ),
                ),
              ),
              if (_lyricsCtrl.text.trim().isNotEmpty &&
                  !RegExp(r'^\s*\[\d{1,2}:\d{2}', multiLine: true).hasMatch(_lyricsCtrl.text))
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  activeTrackColor: const Color(0xFFFF5500),
                  title: Text(
                    'Yapay Zeka ile Saniyele (İsteğe Bağlı)',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
                  ),
                  subtitle: Text(
                    'Sözlerini değiştirmeden sadece saniyelerini hizalar',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                  value: _useAiSync,
                  onChanged: (v) => setState(() => _useAiSync = v),
                ),
              const SizedBox(height: 6),
              Container(
                decoration: BoxDecoration(
                  color: dark ? const Color(0xFF131316) : Colors.white,
                  border: Border.all(
                    color: _isUnlistedDemo
                        ? const Color(0xFFFF5500).withValues(alpha: 0.6)
                        : border,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SwitchListTile.adaptive(
                  activeTrackColor: const Color(0xFFFF5500),
                  secondary: Icon(
                    Icons.lock_outline_rounded,
                    size: 19,
                    color: _isUnlistedDemo ? const Color(0xFFFF5500) : muted,
                  ),
                  title: Text(
                    'Gizli Demo Modu (Sadece Linki Olanlar)',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
                  ),
                  subtitle: Text(
                    'Keşfet ve aramalarda görünmez; özel linkle saniyeli mix geri bildirimi al.',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                  value: _isUnlistedDemo,
                  onChanged: (v) => setState(() {
                    _isUnlistedDemo = v;
                    if (v) _isScheduledRelease = false;
                  }),
                ),
              ),
              if (!_isUnlistedDemo) ...[
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: dark ? const Color(0xFF131316) : Colors.white,
                    border: Border.all(
                      color: _isScheduledRelease
                          ? const Color(0xFFFF5500).withValues(alpha: 0.6)
                          : border,
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      SwitchListTile.adaptive(
                        activeTrackColor: const Color(0xFFFF5500),
                        secondary: Icon(
                          Icons.schedule_send_rounded,
                          size: 19,
                          color: _isScheduledRelease ? const Color(0xFFFF5500) : muted,
                        ),
                        title: Text(
                          'İleri Tarihli Yayın (Pre-Save & Geri Sayım)',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
                        ),
                        subtitle: Text(
                          'Çıkış saatine kadar profil ve Keşfet’te Pre-Save kartı görünür.',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                        value: _isScheduledRelease,
                        onChanged: (v) => setState(() {
                          _isScheduledRelease = v;
                          if (v && _releaseDateTime == null) {
                            _releaseDateTime = DateTime.now().add(const Duration(days: 2));
                          }
                        }),
                      ),
                      if (_isScheduledRelease)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final now = DateTime.now();
                              final pickedDate = await showDatePicker(
                                context: context,
                                initialDate: _releaseDateTime ?? now.add(const Duration(days: 2)),
                                firstDate: now,
                                lastDate: now.add(const Duration(days: 365)),
                              );
                              if (pickedDate == null || !context.mounted) return;
                              final pickedTime = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay.fromDateTime(
                                  _releaseDateTime ?? now.add(const Duration(hours: 2)),
                                ),
                              );
                              if (!mounted) return;
                              setState(() {
                                _releaseDateTime = DateTime(
                                  pickedDate.year,
                                  pickedDate.month,
                                  pickedDate.day,
                                  pickedTime?.hour ?? 21,
                                  pickedTime?.minute ?? 0,
                                );
                              });
                            },
                            icon: const Icon(Icons.calendar_month_rounded, size: 16, color: Color(0xFFFF5500)),
                            label: Text(
                              _releaseDateTime == null
                                  ? 'Yayın Tarihi & Saati Seç'
                                  : 'Yayın: ${_releaseDateTime!.day.toString().padLeft(2, '0')}.${_releaseDateTime!.month.toString().padLeft(2, '0')}.${_releaseDateTime!.year} ${_releaseDateTime!.hour.toString().padLeft(2, '0')}:${_releaseDateTime!.minute.toString().padLeft(2, '0')}',
                              style: TextStyle(fontSize: 12, color: fg),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: border),
                              minimumSize: const Size(double.infinity, 40),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (_submitting && _prepStatus.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF5500).withValues(alpha: 0.12),
                    border: Border.all(color: const Color(0xFFFF5500).withValues(alpha: 0.4)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFFFF5500),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _prepStatus,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFFF5500),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (_prepError != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.12),
                    border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _prepError!,
                    style: const TextStyle(fontSize: 12, color: Colors.redAccent),
                  ),
                ),
              FilledButton(
                onPressed: _submitting ? null : _publish,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFF5500),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                child: Text(
                  _submitting ? 'Hazırlanıyor...' : 'Yayınla',
                  style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
