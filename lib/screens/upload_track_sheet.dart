import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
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
      description: 'Bağımsız sanatçı yayını',
      lyrics: _lyricsCtrl.text.trim().isEmpty ? null : _lyricsCtrl.text.trim(),
      waveform: generateWaveform('$title-$artist'),
      comments: const [],
      createdAt: DateTime.now().toIso8601String().substring(0, 10),
      isUserUploaded: true,
      ownerUid: cloud.user?.uid,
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
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            cloud.isAdmin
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
    final bg = dark ? const Color(0xFF121212) : Colors.white;
    final border = dark ? const Color(0xFF2A2A2A) : const Color(0xFFE0E0E0);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);
    final coverImg = decodeDataUrlImage(_coverDataUrl);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
          border: Border(top: BorderSide(color: border)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Yeni Parça Yayınla',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg),
                  ),
                  IconButton(
                    onPressed: _submitting ? null : () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, size: 20, color: muted),
                  ),
                ],
              ),
              const SizedBox(height: 10),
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
                        coverImg != null ? 'Kapağı Değiştir' : 'Albüm Kapağı Seç',
                        style: const TextStyle(fontSize: 12),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: fg,
                        side: BorderSide(color: border),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                      ),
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
