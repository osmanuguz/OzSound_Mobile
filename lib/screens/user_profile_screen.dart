import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import 'wrapped_card_sheet.dart';

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  late TextEditingController _nameCtrl;
  late TextEditingController _bioCtrl;
  late TextEditingController _igCtrl;
  late TextEditingController _ytCtrl;
  late TextEditingController _webCtrl;
  String? _draftAvatar;
  bool _removeAvatar = false;
  late String _accountRole;

  @override
  void initState() {
    super.initState();
    final music = context.read<MusicProvider>();
    final user = context.read<CloudSyncService>().user;
    _accountRole = music.myProfile['accountRole'] == 'listener' ? 'listener' : 'artist';
    final currentName = (music.myProfile['displayName'] ?? '').trim().isNotEmpty
        ? music.myProfile['displayName']!
        : (user?.displayName ?? (_accountRole == 'listener' ? 'Dinleyici' : 'Sanatçı'));
    _nameCtrl = TextEditingController(text: currentName);
    _bioCtrl = TextEditingController(text: music.myProfile['bio'] ?? '');
    _igCtrl = TextEditingController(text: music.myProfile['instagram'] ?? '');
    _ytCtrl = TextEditingController(text: music.myProfile['youtube'] ?? '');
    _webCtrl = TextEditingController(text: music.myProfile['website'] ?? '');
    _draftAvatar = music.myProfile['avatarDataUrl'] ?? user?.photoURL;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    _igCtrl.dispose();
    _ytCtrl.dispose();
    _webCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.image);
    final path = picked?.files.single.path;
    if (path == null) return;
    final bytes = await File(path).readAsBytes();
    if (bytes.length > 450 * 1024) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lütfen 450 KB altında bir fotoğraf seçin.')),
        );
      }
      return;
    }
    setState(() {
      _draftAvatar = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      _removeAvatar = false;
    });
  }

  void _save() {
    final user = context.read<CloudSyncService>().user;
    context.read<MusicProvider>().updateMyProfile(
          displayName: _nameCtrl.text,
          bio: _bioCtrl.text,
          accountRole: _accountRole,
          instagram: _accountRole == 'artist' ? _igCtrl.text : '',
          youtube: _accountRole == 'artist' ? _ytCtrl.text : '',
          website: _accountRole == 'artist' ? _webCtrl.text : '',
          avatarDataUrl: _draftAvatar,
          ownerUid: user?.uid,
          removeAvatar: _removeAvatar,
        );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Profilin kaydedildi ve bulutla senkronize edildi'),
        duration: Duration(seconds: 2),
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final user = context.watch<CloudSyncService>().user;
    final dark = music.darkMode;
    final bg = dark ? const Color(0xFF0C0C0C) : const Color(0xFFFAFAFA);
    final surface = dark ? const Color(0xFF141414) : Colors.white;
    final border = dark ? const Color(0xFF242424) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);

    final avatarImg = _removeAvatar ? null : decodeDataUrlImage(_draftAvatar);
    final uploadedCount = music.tracks.where((t) => t.isUserUploaded).length;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        title: const Text('Profilim', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: border),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: surface,
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: const Color(0xFF262626),
                    backgroundImage: avatarImg,
                    child: avatarImg == null
                        ? Text(
                            _nameCtrl.text.trim().length >= 2
                                ? _nameCtrl.text.trim().substring(0, 2).toUpperCase()
                                : 'OS',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (user?.email != null)
                          Text(
                            user!.email!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _pickPhoto,
                              icon: const Icon(Icons.photo_camera_outlined, size: 15),
                              label: const Text('Fotoğraf Değiştir', style: TextStyle(fontSize: 12)),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: fg,
                                side: BorderSide(color: border),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                minimumSize: Size.zero,
                              ),
                            ),
                            if (avatarImg != null)
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    _removeAvatar = true;
                                    _draftAvatar = null;
                                  });
                                },
                                child: const Text(
                                  'Kaldır',
                                  style: TextStyle(fontSize: 12, color: Colors.redAccent),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => _accountRole = 'listener'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _accountRole == 'listener'
                            ? const Color(0xFFFF5500).withValues(alpha: 0.14)
                            : surface,
                        border: Border.all(
                          color: _accountRole == 'listener' ? const Color(0xFFFF5500) : border,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.headphones_rounded,
                            size: 16,
                            color: _accountRole == 'listener' ? const Color(0xFFFF5500) : muted,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Dinleyici',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _accountRole == 'listener' ? const Color(0xFFFF5500) : fg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => _accountRole = 'artist'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: _accountRole == 'artist'
                            ? const Color(0xFFFF5500).withValues(alpha: 0.14)
                            : surface,
                        border: Border.all(
                          color: _accountRole == 'artist' ? const Color(0xFFFF5500) : border,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.mic_rounded,
                            size: 16,
                            color: _accountRole == 'artist' ? const Color(0xFFFF5500) : muted,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Sanatçı',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _accountRole == 'artist' ? const Color(0xFFFF5500) : fg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (_accountRole == 'artist') ...[
                  _stat('Parça', '$uploadedCount', surface, border, fg, muted),
                  const SizedBox(width: 8),
                ],
                _stat('Beğeni', '${music.likedTracks.length}', surface, border, fg, muted),
                const SizedBox(width: 8),
                _stat('Takip', '${music.followedArtists.length}', surface, border, fg, muted),
                const SizedBox(width: 8),
                _stat('Liste', '${music.playlists.length}', surface, border, fg, muted),
              ],
            ),
            const SizedBox(height: 14),
            // OzSound Dinleme Özeti (Wrapped)
            Builder(
              builder: (_) {
                final sample = music.recentlyPlayedTracks.isNotEmpty
                    ? music.recentlyPlayedTracks
                    : (music.likedTracks.isNotEmpty
                        ? music.likedTracks
                        : music.tracks.take(3).toList());
                final genreCount = <String, int>{};
                final artistCount = <String, int>{};
                var totalSec = 0;
                for (final t in sample) {
                  genreCount[t.genre] = (genreCount[t.genre] ?? 0) + 1;
                  artistCount[t.artist] = (artistCount[t.artist] ?? 0) + 1;
                  totalSec += t.durationSec;
                }
                final topGenre = genreCount.isEmpty
                    ? 'Indie / Alternatif'
                    : (genreCount.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
                        .first
                        .key;
                final topArtist = artistCount.isEmpty
                    ? 'SoundHelix'
                    : (artistCount.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
                        .first
                        .key;
                final mins = (totalSec / 60).round().clamp(1, 9999);

                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: surface,
                    border: Border.all(color: border),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'OZSOUND DİNLEME ÖZETİ',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: Color(0xFFFF5500),
                            ),
                          ),
                          Row(
                            children: [
                              TextButton.icon(
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => WrappedCardSheet(
                                        userName: _nameCtrl.text.trim(),
                                        topGenre: topGenre,
                                        topArtist: topArtist,
                                        listeningMinutes: mins,
                                        likedCount: music.likedTracks.length,
                                        uploadedCount: uploadedCount,
                                        followingCount: music.followedArtists.length,
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.image_outlined, size: 14, color: Color(0xFFFF5500)),
                                label: const Text(
                                  'PNG Kart',
                                  style: TextStyle(fontSize: 11, color: Color(0xFFFF5500)),
                                ),
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                              const SizedBox(width: 10),
                              TextButton.icon(
                                onPressed: () {
                                  Share.share(
                                    'OzSound Dinleme Özetim — ${_nameCtrl.text}\n'
                                    'Favori Tür: $topGenre\n'
                                    'Top Sanatçı: $topArtist\n'
                                    'Tahmini Süre: ~$mins dk · ${music.likedTracks.length} beğeni\n'
                                    'https://ozsound.com/',
                                  );
                                },
                                icon: Icon(Icons.share_outlined, size: 14, color: muted),
                                label: Text('Paylaş', style: TextStyle(fontSize: 11, color: fg)),
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Favori Tür', style: TextStyle(fontSize: 10, color: muted)),
                                Text(
                                  topGenre,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Top Sanatçı', style: TextStyle(fontSize: 10, color: muted)),
                                Text(
                                  topArtist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text('Süre', style: TextStyle(fontSize: 10, color: muted)),
                              Text(
                                '$mins dk',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _nameCtrl,
              maxLength: 40,
              style: TextStyle(fontSize: 14, color: fg),
              decoration: InputDecoration(
                labelText: _accountRole == 'listener' ? 'Görünen Ad' : 'Görünen Ad / Sanatçı Adı',
                labelStyle: TextStyle(color: muted, fontSize: 13),
                filled: true,
                fillColor: surface,
                enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                focusedBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Color(0xFFFF5500)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _bioCtrl,
              maxLines: 3,
              maxLength: 240,
              style: TextStyle(fontSize: 13, color: fg),
              decoration: InputDecoration(
                labelText: 'Biyografi',
                labelStyle: TextStyle(color: muted, fontSize: 13),
                filled: true,
                fillColor: surface,
                enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                focusedBorder: const OutlineInputBorder(
                  borderSide: BorderSide(color: Color(0xFFFF5500)),
                ),
              ),
            ),
            if (_accountRole == 'artist') ...[
              const SizedBox(height: 10),
              TextField(
                controller: _igCtrl,
                style: TextStyle(fontSize: 13, color: fg),
                decoration: InputDecoration(
                  labelText: 'Instagram (@kullanici)',
                  labelStyle: TextStyle(color: muted, fontSize: 12),
                  filled: true,
                  fillColor: surface,
                  enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFFFF5500)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _ytCtrl,
                style: TextStyle(fontSize: 13, color: fg),
                decoration: InputDecoration(
                  labelText: 'YouTube Kanalı',
                  labelStyle: TextStyle(color: muted, fontSize: 12),
                  filled: true,
                  fillColor: surface,
                  enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFFFF5500)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _webCtrl,
                style: TextStyle(fontSize: 13, color: fg),
                decoration: InputDecoration(
                  labelText: 'Web Sitesi',
                  labelStyle: TextStyle(color: muted, fontSize: 12),
                  filled: true,
                  fillColor: surface,
                  enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFFFF5500)),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Bu profili yalnızca kendi hesabınla giriş yaptığında düzenleyebilirsin.',
              style: TextStyle(fontSize: 11, color: muted),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFF5500),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: const Text(
                'Profili Kaydet',
                style: TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(
    String label,
    String value,
    Color surface,
    Color border,
    Color fg,
    Color muted,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: surface,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 10, color: muted)),
          ],
        ),
      ),
    );
  }
}
