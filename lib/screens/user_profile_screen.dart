import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../widgets/oz_glass.dart';
import 'artist_profile_screen.dart';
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
    context.read<CloudSyncService>().saveCloudStateNow();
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
    final cloud = context.watch<CloudSyncService>();
    final user = cloud.user;
    final dark = music.darkMode;
    final isEn = music.lang == 'en';
    final border = dark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B6B6B);
    const accent = Color(0xFFFF5500);

    final avatarImg = _removeAvatar ? null : decodeDataUrlImage(_draftAvatar);
    final uploadedCount = music.tracks.where((t) => t.isUserUploaded).length;

    InputDecoration fieldDec(String label, {String? hint}) => InputDecoration(
          labelText: label,
          hintText: hint,
          labelStyle: TextStyle(color: muted, fontSize: 12),
          hintStyle: TextStyle(color: muted.withValues(alpha: 0.7), fontSize: 12),
          filled: true,
          fillColor: dark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF6F6F7),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: accent),
          ),
        );

    return OzAmbientBackground(
      darkMode: dark,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: OzGlassBar(
                  darkMode: dark,
                  borderRadius: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: fg),
                      ),
                      Expanded(
                        child: Text(
                          isEn ? 'My Profile' : 'Profilim',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fg),
                        ),
                      ),
                      if (_accountRole == 'artist' && _nameCtrl.text.trim().isNotEmpty)
                        TextButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ArtistProfileScreen(artist: _nameCtrl.text.trim()),
                              ),
                            );
                          },
                          icon: const Icon(Icons.open_in_new_rounded, size: 14, color: accent),
                          label: Text(
                            isEn ? 'Public Page' : 'Sanatçı Sayfam',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      OzGlassCard(
                        darkMode: dark,
                        borderRadius: 22,
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: border, width: 1.5),
                                gradient: avatarImg == null
                                    ? const LinearGradient(
                                        colors: [accent, Color(0xFF2B1206)],
                                      )
                                    : null,
                                image: avatarImg != null
                                    ? DecorationImage(image: avatarImg, fit: BoxFit.cover)
                                    : null,
                              ),
                              alignment: Alignment.center,
                              child: avatarImg == null
                                  ? Text(
                                      _nameCtrl.text.trim().length >= 2
                                          ? _nameCtrl.text.trim().substring(0, 2).toUpperCase()
                                          : 'OS',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 19,
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          _nameCtrl.text.trim().isNotEmpty
                                              ? _nameCtrl.text.trim()
                                              : 'OzSound',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                            color: fg,
                                          ),
                                        ),
                                      ),
                                      if (cloud.isAdmin) ...[
                                        const SizedBox(width: 5),
                                        const Icon(
                                          Icons.verified_rounded,
                                          size: 16,
                                          color: Color(0xFFD4D4D8),
                                        ),
                                      ],
                                    ],
                                  ),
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
                                        label: Text(
                                          isEn ? 'Change Photo' : 'Fotoğraf Değiştir',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: fg,
                                          side: BorderSide(color: border),
                                          shape: const StadiumBorder(),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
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
                                          child: Text(
                                            isEn ? 'Remove' : 'Kaldır',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.redAccent,
                                            ),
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
                      const SizedBox(height: 12),
                      // Hesap Rolü Seçici (Dinleyici / Sanatçı)
                      OzGlassCard(
                        darkMode: dark,
                        borderRadius: 16,
                        padding: const EdgeInsets.all(4),
                        child: Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => setState(() => _accountRole = 'listener'),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: _accountRole == 'listener'
                                        ? accent.withValues(alpha: 0.16)
                                        : Colors.transparent,
                                    border: Border.all(
                                      color: _accountRole == 'listener'
                                          ? accent.withValues(alpha: 0.5)
                                          : Colors.transparent,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.headphones_rounded,
                                        size: 16,
                                        color: _accountRole == 'listener' ? accent : muted,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        isEn ? 'Listener' : 'Dinleyici',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: _accountRole == 'listener' ? accent : fg,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => setState(() => _accountRole = 'artist'),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: _accountRole == 'artist'
                                        ? accent.withValues(alpha: 0.16)
                                        : Colors.transparent,
                                    border: Border.all(
                                      color: _accountRole == 'artist'
                                          ? accent.withValues(alpha: 0.5)
                                          : Colors.transparent,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.mic_rounded,
                                        size: 16,
                                        color: _accountRole == 'artist' ? accent : muted,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        isEn ? 'Artist' : 'Sanatçı',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: _accountRole == 'artist' ? accent : fg,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (_accountRole == 'artist') ...[
                            _stat('Parça', '$uploadedCount', dark, fg, muted),
                            const SizedBox(width: 8),
                          ],
                          _stat('Beğeni', '${music.likedTracks.length}', dark, fg, muted),
                          const SizedBox(width: 8),
                          _stat('Takip', '${music.followedArtists.length}', dark, fg, muted),
                          const SizedBox(width: 8),
                          _stat('Liste', '${music.playlists.length}', dark, fg, muted),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // OzSound Dinleme Özeti (Wrapped) Cam Kart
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
                              : (genreCount.entries.toList()
                                    ..sort((a, b) => b.value.compareTo(a.value)))
                                  .first
                                  .key;
                          final topArtist = artistCount.isEmpty
                              ? 'OzSound'
                              : (artistCount.entries.toList()
                                    ..sort((a, b) => b.value.compareTo(a.value)))
                                  .first
                                  .key;
                          final mins = (totalSec / 60).round().clamp(1, 9999);

                          return OzGlassCard(
                            darkMode: dark,
                            borderRadius: 20,
                            padding: const EdgeInsets.all(14),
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
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.7,
                                        color: accent,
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
                                          icon: const Icon(Icons.image_outlined,
                                              size: 14, color: accent),
                                          label: const Text(
                                            'PNG Kart',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: accent,
                                            ),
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
                                          Text('Favori Tür',
                                              style: TextStyle(fontSize: 10, color: muted)),
                                          Text(
                                            topGenre,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: fg,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('Top Sanatçı',
                                              style: TextStyle(fontSize: 10, color: muted)),
                                          Text(
                                            topArtist,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: fg,
                                            ),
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
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: fg,
                                          ),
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
                      const SizedBox(height: 14),
                      OzGlassCard(
                        darkMode: dark,
                        borderRadius: 22,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              isEn ? 'PROFILE DETAILS' : 'PROFİL BİLGİLERİ',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                                color: muted,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _nameCtrl,
                              style: TextStyle(fontSize: 13.5, color: fg),
                              decoration: fieldDec(
                                _accountRole == 'artist'
                                    ? (isEn ? 'Artist / Stage Name' : 'Sanatçı / Sahne Adı')
                                    : (isEn ? 'Display Name' : 'Ad Soyad / Kullanıcı Adı'),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _bioCtrl,
                              maxLines: 3,
                              maxLength: 240,
                              style: TextStyle(fontSize: 13.5, color: fg),
                              decoration: fieldDec(
                                isEn ? 'Biography' : 'Biyografi',
                                hint: isEn
                                    ? 'Tell listeners about yourself...'
                                    : 'Kendinden ve müziğinden kısaca bahset...',
                              ),
                            ),
                            if (_accountRole == 'artist') ...[
                              const SizedBox(height: 10),
                              TextField(
                                controller: _igCtrl,
                                style: TextStyle(fontSize: 13.5, color: fg),
                                decoration: fieldDec(
                                  'Instagram',
                                  hint: 'https://instagram.com/...',
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _ytCtrl,
                                style: TextStyle(fontSize: 13.5, color: fg),
                                decoration: fieldDec(
                                  'YouTube',
                                  hint: 'https://youtube.com/@...',
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _webCtrl,
                                style: TextStyle(fontSize: 13.5, color: fg),
                                decoration: fieldDec(
                                  isEn ? 'Website' : 'Web Sitesi',
                                  hint: 'https://...',
                                ),
                              ),
                            ],
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: _save,
                              icon: const Icon(Icons.check_rounded, size: 18, color: Colors.white),
                              label: Text(
                                isEn ? 'Save Profile' : 'Profili Kaydet',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: accent,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value, bool dark, Color fg, Color muted) {
    return Expanded(
      child: OzGlassCard(
        darkMode: dark,
        borderRadius: 16,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fg)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 10.5, color: muted)),
          ],
        ),
      ),
    );
  }
}
