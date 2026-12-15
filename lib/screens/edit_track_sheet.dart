import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';

class EditTrackSheet extends StatefulWidget {
  const EditTrackSheet({super.key, required this.track});

  final Track track;

  @override
  State<EditTrackSheet> createState() => _EditTrackSheetState();
}

class _EditTrackSheetState extends State<EditTrackSheet> {
  late TextEditingController _titleCtrl;
  late TextEditingController _artistCtrl;
  late TextEditingController _descCtrl;
  late TextEditingController _storyCtrl;
  late TextEditingController _keyCtrl;
  late TextEditingController _bpmCtrl;
  late TextEditingController _chordsCtrl;
  late TextEditingController _lyricsCtrl;
  late String _genre;
  String? _coverDataUrl;
  bool _clearCover = false;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.track.title);
    _artistCtrl = TextEditingController(text: widget.track.artist);
    _descCtrl = TextEditingController(text: widget.track.description);
    _storyCtrl = TextEditingController(text: widget.track.story ?? '');
    _keyCtrl = TextEditingController(text: widget.track.musicalKey ?? '');
    _bpmCtrl = TextEditingController(text: widget.track.bpm?.toString() ?? '');
    _chordsCtrl = TextEditingController(text: widget.track.chords ?? '');
    _lyricsCtrl = TextEditingController(text: widget.track.lyrics ?? '');
    _genre = kTrackGenres.contains(widget.track.genre) && widget.track.genre != 'Tümü'
        ? widget.track.genre
        : 'Indie / Alternatif';
    _coverDataUrl = widget.track.coverImageUrl;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _artistCtrl.dispose();
    _descCtrl.dispose();
    _storyCtrl.dispose();
    _keyCtrl.dispose();
    _bpmCtrl.dispose();
    _chordsCtrl.dispose();
    _lyricsCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickCover() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    final path = result?.files.single.path;
    if (path == null) return;
    final bytes = await File(path).readAsBytes();
    if (bytes.length > 500 * 1024) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kapak fotoğrafı en fazla 500 KB olmalıdır.')),
        );
      }
      return;
    }
    setState(() {
      _coverDataUrl = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      _clearCover = false;
    });
  }

  void _save() {
    final title = _titleCtrl.text.trim();
    final artist = _artistCtrl.text.trim();
    if (title.isEmpty || artist.isEmpty) return;

    final nextCover = _clearCover ? null : _coverDataUrl;
    final parsedBpm = int.tryParse(_bpmCtrl.text.trim());
    context.read<MusicProvider>().updateTrack(
          widget.track.id,
          title: title,
          artist: artist,
          genre: _genre,
          description: _descCtrl.text.trim(),
          story: _storyCtrl.text.trim(),
          musicalKey: _keyCtrl.text.trim(),
          bpm: (parsedBpm != null && parsedBpm > 0) ? parsedBpm : null,
          chords: _chordsCtrl.text.trim(),
          lyrics: _lyricsCtrl.text.trim(),
          coverImageUrl: nextCover,
          clearCover: _clearCover,
        );
    context.read<CloudSyncService>().updateCommunityTrack(
          widget.track.id,
          title: title,
          artist: artist,
          genre: _genre,
          description: _descCtrl.text.trim(),
          lyrics: _lyricsCtrl.text.trim(),
          coverImageUrl: nextCover,
        );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.watch<MusicProvider>().darkMode;
    final bg = dark ? const Color(0xFF121212) : Colors.white;
    final border = dark ? const Color(0xFF2A2A2A) : const Color(0xFFE0E0E0);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);
    final coverImg = _clearCover ? null : decodeDataUrlImage(_coverDataUrl);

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
                    'Parçayı Düzenle',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, size: 20, color: muted),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: dark ? const Color(0xFF1C1C1C) : const Color(0xFFF0F0F0),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: border),
                      image: coverImg != null
                          ? DecorationImage(image: coverImg, fit: BoxFit.cover)
                          : null,
                    ),
                    child: coverImg == null
                        ? Icon(Icons.album_outlined, size: 22, color: muted)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: _pickCover,
                    icon: const Icon(Icons.image_outlined, size: 16),
                    label: const Text('Kapak Değiştir', style: TextStyle(fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: fg,
                      side: BorderSide(color: border),
                    ),
                  ),
                  if (coverImg != null)
                    TextButton(
                      onPressed: () => setState(() {
                        _clearCover = true;
                        _coverDataUrl = null;
                      }),
                      child: const Text(
                        'Kaldır',
                        style: TextStyle(fontSize: 12, color: Colors.redAccent),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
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
              TextField(
                controller: _artistCtrl,
                style: TextStyle(color: fg, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Sanatçı Adı',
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
                controller: _descCtrl,
                style: TextStyle(color: fg, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Açıklama',
                  labelStyle: TextStyle(color: muted, fontSize: 13),
                  enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFFFF5500)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _keyCtrl,
                      style: TextStyle(color: fg, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: 'Ton (Örn: Am)',
                        labelStyle: TextStyle(color: muted, fontSize: 12),
                        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                        focusedBorder: const OutlineInputBorder(
                          borderSide: BorderSide(color: Color(0xFFFF5500)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _bpmCtrl,
                      keyboardType: TextInputType.number,
                      style: TextStyle(color: fg, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: 'BPM (Örn: 118)',
                        labelStyle: TextStyle(color: muted, fontSize: 12),
                        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                        focusedBorder: const OutlineInputBorder(
                          borderSide: BorderSide(color: Color(0xFFFF5500)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _chordsCtrl,
                style: TextStyle(color: fg, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Akorlar (Örn: Am - F - C - G)',
                  labelStyle: TextStyle(color: muted, fontSize: 12),
                  enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFFFF5500)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _storyCtrl,
                maxLines: 2,
                style: TextStyle(color: fg, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Şarkının Hikayesi (Behind the Track)',
                  labelStyle: TextStyle(color: muted, fontSize: 12),
                  enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFFFF5500)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _lyricsCtrl,
                maxLines: 4,
                style: TextStyle(color: fg, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Şarkı Sözleri',
                  labelStyle: TextStyle(color: muted, fontSize: 13),
                  enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFFFF5500)),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFF5500),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                ),
                child: const Text(
                  'Değişiklikleri Kaydet',
                  style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
