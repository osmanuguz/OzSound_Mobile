import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../widgets/qr_share_sheet.dart';
import 'direct_messages_screen.dart';

const Map<String, ({String bio, int baseFollowers})> kArtistProfiles = {
  'SoundHelix (Telifsiz)': (
    bio:
        'Açık lisanslı yüksek dinamikli elektronik ve enstrümantal ses kayıtları. 3D Atmos ve yüksek kaliteli ses testleri için ideal.',
    baseFollowers: 1240,
  ),
  'Kuzey & Vera': (
    bio:
        'İstanbul sahilinden ilham alan bağımsız synth-indie ikilisi. Gece yürüyüşleri için atmosferik melodiler.',
    baseFollowers: 860,
  ),
  'BeatByMert': (
    bio: 'Kadıköy ev stüdyosundan sıcak analog lo-fi beat ve odaklanma enstrümantalleri.',
    baseFollowers: 940,
  ),
  'Anadolu Ekspres': (
    bio: 'Modern gitar tonlarını Anadolu rock mirasıyla buluşturan bağımsız dörtlü.',
    baseFollowers: 720,
  ),
};

ImageProvider? _decodeAvatar(String? dataUrl) {
  if (dataUrl == null || dataUrl.isEmpty) return null;
  try {
    final idx = dataUrl.indexOf(',');
    final b64 = idx >= 0 ? dataUrl.substring(idx + 1) : dataUrl;
    return MemoryImage(base64Decode(b64));
  } catch (_) {
    return null;
  }
}

class ArtistProfileScreen extends StatelessWidget {
  const ArtistProfileScreen({super.key, required this.artist});

  final String artist;

  void _openEditSheet(
    BuildContext context,
    String currentBio,
    String? currentAvatar,
    String? currentIban,
    String? currentSupportLink,
  ) {
    final bioCtrl = TextEditingController(text: currentBio);
    final ibanCtrl = TextEditingController(text: currentIban ?? '');
    final linkCtrl = TextEditingController(text: currentSupportLink ?? '');
    String? draftAvatar = currentAvatar;
    bool removeAvatar = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final dark = context.watch<MusicProvider>().darkMode;
            final bg = dark ? const Color(0xFF121212) : Colors.white;
            final border = dark ? const Color(0xFF262626) : const Color(0xFFE5E5E5);
            final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
            final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);
            final previewImg = removeAvatar ? null : _decodeAvatar(draftAvatar);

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
                          'Sanatçı Profilini Düzenle',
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
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: const Color(0xFF262626),
                          backgroundImage: previewImg,
                          child: previewImg == null
                              ? Text(
                                  artist.length >= 2
                                      ? artist.substring(0, 2).toUpperCase()
                                      : artist.toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await FilePicker.platform.pickFiles(
                              type: FileType.image,
                            );
                            final path = picked?.files.single.path;
                            if (path == null) return;
                            final bytes = await File(path).readAsBytes();
                            if (bytes.length > 450 * 1024) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Lütfen 450 KB altında bir fotoğraf seçin.'),
                                  ),
                                );
                              }
                              return;
                            }
                            setModalState(() {
                              draftAvatar = 'data:image/jpeg;base64,${base64Encode(bytes)}';
                              removeAvatar = false;
                            });
                          },
                          icon: const Icon(Icons.photo_camera_outlined, size: 16),
                          label: const Text('Fotoğraf Seç', style: TextStyle(fontSize: 12)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: fg,
                            side: BorderSide(color: border),
                          ),
                        ),
                        if (previewImg != null) ...[
                          const SizedBox(width: 8),
                          TextButton(
                            onPressed: () {
                              setModalState(() {
                                removeAvatar = true;
                                draftAvatar = null;
                              });
                            },
                            child: const Text(
                              'Kaldır',
                              style: TextStyle(fontSize: 12, color: Colors.redAccent),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: bioCtrl,
                      maxLines: 3,
                      maxLength: 240,
                      style: TextStyle(fontSize: 13, color: fg),
                      decoration: InputDecoration(
                        labelText: 'Sanatçı Biyografisi',
                        labelStyle: TextStyle(color: muted, fontSize: 12),
                        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                        focusedBorder: const OutlineInputBorder(
                          borderSide: BorderSide(color: Color(0xFFFF5500)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: ibanCtrl,
                      style: TextStyle(fontSize: 13, color: fg),
                      decoration: InputDecoration(
                        labelText: 'Destek IBAN / Papara No (isteğe bağlı)',
                        hintText: 'TR00 0000 ... veya Papara No',
                        hintStyle: TextStyle(color: muted, fontSize: 12),
                        labelStyle: TextStyle(color: muted, fontSize: 12),
                        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                        focusedBorder: const OutlineInputBorder(
                          borderSide: BorderSide(color: Color(0xFFFF5500)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: linkCtrl,
                      style: TextStyle(fontSize: 13, color: fg),
                      decoration: InputDecoration(
                        labelText: 'Destek Linki (BuyMeACoffee, Patreon vb.)',
                        hintText: 'https://...',
                        hintStyle: TextStyle(color: muted, fontSize: 12),
                        labelStyle: TextStyle(color: muted, fontSize: 12),
                        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                        focusedBorder: const OutlineInputBorder(
                          borderSide: BorderSide(color: Color(0xFFFF5500)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        final uid = context.read<CloudSyncService>().user?.uid;
                        context.read<MusicProvider>().updateArtistProfile(
                              artist,
                              bio: bioCtrl.text,
                              avatarDataUrl: draftAvatar,
                              ownerUid: uid,
                              supportIban: ibanCtrl.text,
                              supportLink: linkCtrl.text,
                              removeAvatar: removeAvatar,
                            );
                        Navigator.of(context).pop();
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFFF5500),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: const Text('Kaydet', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final cloud = context.watch<CloudSyncService>();
    final cloudUser = cloud.user;
    final dark = music.darkMode;
    final bg = dark ? const Color(0xFF0C0C0C) : const Color(0xFFFAFAFA);
    final surface = dark ? const Color(0xFF141414) : Colors.white;
    final border = dark ? const Color(0xFF242424) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);

    final artistTracks = music.tracks.where((t) => t.artist == artist).toList()
      ..sort((a, b) => b.plays.compareTo(a.plays));
    final totalPlays = artistTracks.fold<int>(0, (s, t) => s + t.plays);
    final totalLikes = artistTracks.fold<int>(0, (s, t) => s + t.likes);
    final totalComments = artistTracks.fold<int>(0, (s, t) => s + t.comments.length);
    final badges = <String>[
      if (artistTracks.isNotEmpty) 'İlk Yayın',
      if (totalPlays >= 2000) 'Haftanın Trendi',
      if (totalLikes >= 350 || totalComments >= 2) 'Topluluk Favorisi',
    ];
    final albums = <String, List<Track>>{};
    for (final t in artistTracks) {
      if (t.album != null && t.album!.trim().isNotEmpty) {
        albums.putIfAbsent(t.album!.trim(), () => []).add(t);
      }
    }
    final isFollowed = music.followedArtists.contains(artist);
    final defaultProfile = kArtistProfiles[artist] ??
        (
          bio: 'OzSound üzerinde bağımsız olarak müziklerini yayınlayan sanatçı.',
          baseFollowers: 120,
        );
    final custom = music.artistProfiles[artist];
    final activeBio =
        (custom?['bio'] != null && custom!['bio']!.trim().isNotEmpty)
            ? custom['bio']!
            : defaultProfile.bio;
    final avatarDataUrl = custom?['avatarDataUrl'];
    final supportIban = (custom?['supportIban'] ?? '').trim();
    final supportLink = (custom?['supportLink'] ?? '').trim();
    final avatarImg = _decodeAvatar(avatarDataUrl);
    final events = <Map<String, String>>[];
    if (custom?['events'] != null && custom!['events']!.isNotEmpty) {
      try {
        final rawList = jsonDecode(custom['events']!) as List<dynamic>;
        for (final item in rawList) {
          if (item is Map) {
            events.add({
              'id': (item['id'] ?? '').toString(),
              'date': (item['date'] ?? '').toString(),
              'city': (item['city'] ?? '').toString(),
              'venue': (item['venue'] ?? '').toString(),
            });
          }
        }
      } catch (_) {}
    }
    final followers = defaultProfile.baseFollowers + (isFollowed ? 1 : 0);
    final myDisplayName = (music.myProfile['displayName'] ?? '').trim().toLowerCase();
    final artistLower = artist.trim().toLowerCase();
    final canEdit = cloudUser != null &&
        (custom?['ownerUid'] == cloudUser.uid ||
            (myDisplayName.isNotEmpty && myDisplayName == artistLower) ||
            ((cloudUser.displayName ?? '').trim().toLowerCase() == artistLower) ||
            artistTracks.any((t) => t.ownerUid == cloudUser.uid));

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        title: Text(artist, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            tooltip: 'QR ile Paylaş',
            onPressed: () {
              showQrShareSheet(
                context,
                title: artist,
                subtitle: 'OzSound Sanatçı Profili',
                url: 'https://ozsound.com/?artist=${Uri.encodeComponent(artist)}',
                darkMode: dark,
              );
            },
            icon: Icon(Icons.qr_code_2_rounded, size: 19, color: muted),
          ),
          if (canEdit)
            IconButton(
              tooltip: 'Profili Düzenle',
              onPressed: () => _openEditSheet(
                context,
                activeBio,
                avatarDataUrl,
                supportIban,
                supportLink,
              ),
              icon: Icon(Icons.edit_outlined, size: 19, color: muted),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: border),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: const Color(0xFF262626),
                      backgroundImage: avatarImg,
                      child: avatarImg == null
                          ? Text(
                              artist.length >= 2
                                  ? artist.substring(0, 2).toUpperCase()
                                  : artist.toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            artist,
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: fg),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Bağımsız Sanatçı · $followers takipçi',
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                          if (badges.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: badges
                                  .map(
                                    (b) => Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFF5500).withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        b,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFFFF5500),
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  activeBio,
                  style: TextStyle(fontSize: 13, height: 1.5, color: muted),
                ),
                if ((custom?['instagram'] ?? '').isNotEmpty ||
                    (custom?['youtube'] ?? '').isNotEmpty ||
                    (custom?['website'] ?? '').isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if ((custom?['instagram'] ?? '').isNotEmpty)
                        _socialChip(context, 'Instagram', custom!['instagram']!, border, fg),
                      if ((custom?['youtube'] ?? '').isNotEmpty)
                        _socialChip(context, 'YouTube', custom!['youtube']!, border, fg),
                      if ((custom?['website'] ?? '').isNotEmpty)
                        _socialChip(context, 'Web', custom!['website']!, border, fg),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text('$totalPlays dinlenme', style: TextStyle(fontSize: 12, color: fg)),
                    const SizedBox(width: 14),
                    Text('$totalLikes beğeni', style: TextStyle(fontSize: 12, color: fg)),
                    const SizedBox(width: 14),
                    Text('${artistTracks.length} parça', style: TextStyle(fontSize: 12, color: fg)),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (artistTracks.isNotEmpty)
                      FilledButton.icon(
                        onPressed: () => music.playTrack(artistTracks.first.id),
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: const Text('Tümünü Çal', style: TextStyle(fontSize: 13)),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFF5500),
                        ),
                      ),
                    OutlinedButton(
                      onPressed: () {
                        final willFollow = !isFollowed;
                        music.toggleFollowArtist(artist);
                        cloud.toggleCloudArtistFollow(artist, willFollow);
                      },
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: isFollowed ? const Color(0xFFFF5500) : border,
                        ),
                      ),
                      child: Text(
                        isFollowed ? 'Takip Ediliyor' : 'Takip Et',
                        style: TextStyle(
                          fontSize: 13,
                          color: isFollowed ? const Color(0xFFFF5500) : fg,
                        ),
                      ),
                    ),
                    if (cloudUser != null && !canEdit)
                      Builder(
                        builder: (context) {
                          final artistKey = normalizeArtistKey(artist);
                          final peer = cloud.publicProfiles
                              .where((p) =>
                                  normalizeArtistKey(p.displayName) == artistKey &&
                                  p.uid != cloudUser.uid)
                              .firstOrNull;
                          if (peer == null) return const SizedBox.shrink();
                          final isMutual =
                              cloud.mutualProfiles.any((p) => p.uid == peer.uid);
                          return OutlinedButton.icon(
                            onPressed: () {
                              if (!isMutual) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Mesajlaşmak için karşılıklı takipleşmeniz gerekir.',
                                    ),
                                  ),
                                );
                                return;
                              }
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => DirectChatRoomScreen(
                                    peerUid: peer.uid,
                                    peerName: peer.displayName,
                                    peerAvatar: peer.avatarDataUrl,
                                    peerRole: peer.accountRole,
                                  ),
                                ),
                              );
                            },
                            icon: Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 15,
                              color: isMutual ? const Color(0xFFFF5500) : muted,
                            ),
                            label: Text(
                              'Mesaj',
                              style: TextStyle(
                                fontSize: 12,
                                color: isMutual ? const Color(0xFFFF5500) : fg,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: isMutual ? const Color(0xFFFF5500) : border,
                              ),
                            ),
                          );
                        },
                      ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final bioUrl =
                            'https://ozsound.com/?artist=${Uri.encodeComponent(artist)}';
                        await Clipboard.setData(ClipboardData(text: bioUrl));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Sanatçı profil linki kopyalandı!'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.link_rounded, size: 15, color: Color(0xFFFF5500)),
                      label: Text('Profil Linki', style: TextStyle(fontSize: 12, color: fg)),
                      style: OutlinedButton.styleFrom(side: BorderSide(color: border)),
                    ),
                    if (canEdit)
                      OutlinedButton.icon(
                        onPressed: () => _openEditSheet(
                          context,
                          activeBio,
                          avatarDataUrl,
                          supportIban,
                          supportLink,
                        ),
                        icon: Icon(Icons.edit_outlined, size: 15, color: muted),
                        label: Text('Düzenle', style: TextStyle(fontSize: 12, color: fg)),
                        style: OutlinedButton.styleFrom(side: BorderSide(color: border)),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (supportIban.isNotEmpty || supportLink.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.volunteer_activism_outlined, size: 16, color: Color(0xFFFF5500)),
                      const SizedBox(width: 6),
                      Text(
                        'SANATÇIYA DESTEK OL',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: fg,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (supportIban.isNotEmpty)
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: border),
                            ),
                            child: Text(
                              supportIban,
                              style: TextStyle(
                                fontSize: 12,
                                fontFamily: 'monospace',
                                color: fg,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: supportIban));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('IBAN / Papara kopyalandı.')),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 14, color: Colors.white),
                          label: const Text('Kopyala', style: TextStyle(fontSize: 12, color: Colors.white)),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFFF5500),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                        ),
                      ],
                    ),
                  if (supportIban.isNotEmpty && supportLink.isNotEmpty) const SizedBox(height: 8),
                  if (supportLink.isNotEmpty)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            supportLink,
                            style: TextStyle(fontSize: 12, color: muted),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: supportLink));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Destek linki kopyalandı.')),
                            );
                          },
                          icon: const Icon(Icons.link_rounded, size: 14, color: Color(0xFFFF5500)),
                          label: Text('Linki Kopyala', style: TextStyle(fontSize: 12, color: fg)),
                          style: OutlinedButton.styleFrom(side: BorderSide(color: border)),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
          if (albums.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'ALBÜMLER & EP’LER',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
                color: muted,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: albums.entries.map((e) {
                return OutlinedButton.icon(
                  onPressed: () => music.playTrack(e.value.first.id),
                  icon: const Icon(Icons.play_arrow_rounded, size: 15, color: Color(0xFFFF5500)),
                  label: Text(
                    '${e.key} (${e.value.length})',
                    style: TextStyle(fontSize: 12, color: fg),
                  ),
                  style: OutlinedButton.styleFrom(side: BorderSide(color: border)),
                );
              }).toList(),
            ),
          ],
          if (events.isNotEmpty || canEdit) ...[
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'KONSER & SAHNE TAKVİMİ',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.8,
                    color: muted,
                  ),
                ),
                if (canEdit)
                  TextButton.icon(
                    onPressed: () => _openAddEventDialog(context, events, dark, surface, border, fg),
                    icon: const Icon(Icons.add_rounded, size: 15, color: Color(0xFFFF5500)),
                    label: const Text(
                      'Tarih Ekle',
                      style: TextStyle(fontSize: 11, color: Color(0xFFFF5500)),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      minimumSize: Size.zero,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (events.isEmpty)
              Text(
                'Yaklaşan konser veya sahne tarihi eklenmemiş.',
                style: TextStyle(fontSize: 12, color: muted),
              )
            else
              ...events.map((ev) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: surface,
                      shape: RoundedRectangleBorder(
                        side: BorderSide(color: border),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: ListTile(
                        dense: true,
                        leading: const Icon(Icons.event_rounded, size: 18, color: Color(0xFFFF5500)),
                        title: Text(
                          ev['venue'] ?? '',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
                        ),
                        subtitle: Text(
                          '${ev['date'] ?? ''} · ${ev['city'] ?? ''}',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                        trailing: canEdit
                            ? IconButton(
                                icon: Icon(Icons.delete_outline_rounded, size: 18, color: muted),
                                onPressed: () {
                                  final next = events.where((e) => e['id'] != ev['id']).toList();
                                  music.updateArtistProfile(
                                    artist,
                                    eventsJson: jsonEncode(next),
                                  );
                                },
                              )
                            : null,
                      ),
                    ),
                  )),
          ],
          const SizedBox(height: 18),
          Text(
            'POPÜLER PARÇALAR',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              color: muted,
            ),
          ),
          const SizedBox(height: 10),
          ...List.generate(artistTracks.length, (i) {
            final t = artistTracks[i];
            final isCurrent = music.activeTrackId == t.id;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: surface,
                shape: RoundedRectangleBorder(
                  side: BorderSide(color: isCurrent ? const Color(0xFFFF5500) : border),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListTile(
                  dense: true,
                  leading: Text(
                    '#${i + 1}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFFF5500),
                    ),
                  ),
                  title: Text(
                    t.title,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
                  ),
                  subtitle: Text(
                    '${t.plays} dinlenme · ${t.likes} beğeni',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                  trailing: Text(
                    formatTime(t.durationSec),
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                  onTap: () => isCurrent ? music.togglePlayPause() : music.playTrack(t.id),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Future<void> _openAddEventDialog(
    BuildContext context,
    List<Map<String, String>> existing,
    bool dark,
    Color surface,
    Color border,
    Color fg,
  ) async {
    final dateCtrl = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10),
    );
    final cityCtrl = TextEditingController();
    final venueCtrl = TextEditingController();
    final music = context.read<MusicProvider>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: surface,
        title: Text('Sahne / Konser Ekle', style: TextStyle(fontSize: 15, color: fg)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: dateCtrl,
              style: TextStyle(color: fg, fontSize: 13),
              decoration: const InputDecoration(labelText: 'Tarih (YYYY-AA-GG)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: cityCtrl,
              style: TextStyle(color: fg, fontSize: 13),
              decoration: const InputDecoration(labelText: 'Şehir (örn: İstanbul)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: venueCtrl,
              style: TextStyle(color: fg, fontSize: 13),
              decoration: const InputDecoration(labelText: 'Mekan (örn: Kadıköy Sahne)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('İptal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF5500)),
            onPressed: () {
              if (dateCtrl.text.trim().isEmpty ||
                  cityCtrl.text.trim().isEmpty ||
                  venueCtrl.text.trim().isEmpty) {
                return;
              }
              final next = [
                ...existing,
                {
                  'id': 'ev-${DateTime.now().millisecondsSinceEpoch}',
                  'date': dateCtrl.text.trim(),
                  'city': cityCtrl.text.trim(),
                  'venue': venueCtrl.text.trim(),
                },
              ];
              music.updateArtistProfile(artist, eventsJson: jsonEncode(next));
              Navigator.of(ctx).pop();
            },
            child: const Text('Ekle'),
          ),
        ],
      ),
    );
  }

  Widget _socialChip(
    BuildContext context,
    String label,
    String value,
    Color border,
    Color fg,
  ) {
    return OutlinedButton.icon(
      onPressed: () {
        Clipboard.setData(ClipboardData(text: value));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$label bağlantısı kopyalandı: $value'),
            duration: const Duration(seconds: 2),
          ),
        );
      },
      icon: const Icon(Icons.open_in_new_rounded, size: 13),
      label: Text(label, style: TextStyle(fontSize: 11, color: fg)),
      style: OutlinedButton.styleFrom(
        foregroundColor: fg,
        side: BorderSide(color: border),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        minimumSize: Size.zero,
      ),
    );
  }
}
