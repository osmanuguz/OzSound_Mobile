import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../widgets/oz_glass.dart';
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

class ArtistProfileScreen extends StatefulWidget {
  const ArtistProfileScreen({super.key, required this.artist});

  final String artist;

  @override
  State<ArtistProfileScreen> createState() => _ArtistProfileScreenState();
}

class _ArtistProfileScreenState extends State<ArtistProfileScreen> {
  int _activeTab = 0; // 0: Parçalar, 1: Tekrar Paylaşımlar, 2: Hakkında

  void _openEditSheet(
    BuildContext context,
    String currentBio,
    String? currentAvatar,
    String currentInstagram,
    String currentYoutube,
    String currentWebsite,
  ) {
    final bioCtrl = TextEditingController(text: currentBio);
    final igCtrl = TextEditingController(text: currentInstagram);
    final ytCtrl = TextEditingController(text: currentYoutube);
    final webCtrl = TextEditingController(text: currentWebsite);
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
            final border = dark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE5E5E5);
            final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
            final muted = dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B6B6B);
            const accent = Color(0xFFFF5500);
            final previewImg = removeAvatar ? null : decodeDataUrlImage(draftAvatar);

            InputDecoration fieldDec(String label, String hint) => InputDecoration(
                  labelText: label,
                  hintText: hint,
                  labelStyle: TextStyle(color: muted, fontSize: 12),
                  hintStyle: TextStyle(color: muted.withValues(alpha: 0.7), fontSize: 12),
                  filled: true,
                  fillColor: dark
                      ? Colors.white.withValues(alpha: 0.05)
                      : const Color(0xFFF6F6F7),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: accent),
                  ),
                );

            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    decoration: BoxDecoration(
                      color: dark
                          ? const Color(0xFF101016).withValues(alpha: 0.92)
                          : Colors.white.withValues(alpha: 0.95),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                      border: Border(top: BorderSide(color: border)),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Profili Düzenle',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: fg,
                                ),
                              ),
                              IconButton(
                                onPressed: () => Navigator.of(context).pop(),
                                icon: Icon(Icons.close_rounded, size: 20, color: muted),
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
                                        widget.artist.length >= 2
                                            ? widget.artist.substring(0, 2).toUpperCase()
                                            : widget.artist.toUpperCase(),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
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
                                  shape: const StadiumBorder(),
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
                            decoration: fieldDec('Sanatçı Biyografisi', 'Kendinden ve müziğinden bahset...'),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: igCtrl,
                            style: TextStyle(fontSize: 13, color: fg),
                            decoration: fieldDec('Instagram', 'https://instagram.com/... veya @kullanici'),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: ytCtrl,
                            style: TextStyle(fontSize: 13, color: fg),
                            decoration: fieldDec('YouTube', 'https://youtube.com/@...'),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: webCtrl,
                            style: TextStyle(fontSize: 13, color: fg),
                            decoration: fieldDec('Web Sitesi', 'https://...'),
                          ),
                          const SizedBox(height: 14),
                          FilledButton(
                            onPressed: () {
                              final uid = context.read<CloudSyncService>().user?.uid;
                              final music = context.read<MusicProvider>();
                              music.updateArtistProfile(
                                widget.artist,
                                bio: bioCtrl.text,
                                avatarDataUrl: draftAvatar,
                                ownerUid: uid,
                                removeAvatar: removeAvatar,
                              );
                              // Eğer kendi profiliyse sosyal linkleri de senkronize et
                              final myName = (music.myProfile['displayName'] ?? '').trim().toLowerCase();
                              if (myName == widget.artist.trim().toLowerCase()) {
                                music.updateMyProfile(
                                  displayName: music.myProfile['displayName'] ?? widget.artist,
                                  bio: bioCtrl.text,
                                  accountRole: music.myProfile['accountRole'] ?? 'artist',
                                  instagram: igCtrl.text,
                                  youtube: ytCtrl.text,
                                  website: webCtrl.text,
                                  avatarDataUrl: draftAvatar,
                                  ownerUid: uid,
                                  removeAvatar: removeAvatar,
                                );
                              }
                              Navigator.of(context).pop();
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: const StadiumBorder(),
                            ),
                            child: const Text(
                              'Kaydet',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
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
    final isEn = music.lang == 'en';
    final border = dark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B6B6B);
    const accent = Color(0xFFFF5500);
    final artist = widget.artist;
    final artistLower = artist.trim().toLowerCase();

    final artistTracks = music.tracks
        .where((t) => t.artist.trim().toLowerCase() == artistLower)
        .toList()
      ..sort((a, b) => b.plays.compareTo(a.plays));
    final totalPlays = artistTracks.fold<int>(0, (s, t) => s + t.plays);
    final totalLikes = artistTracks.fold<int>(0, (s, t) => s + t.likes);
    final totalComments = artistTracks.fold<int>(0, (s, t) => s + t.comments.length);

    final matchedPublic = cloud.publicProfiles
        .where((p) => p.displayName.trim().toLowerCase() == artistLower)
        .firstOrNull;
    final isVerified = (matchedPublic?.isVerifiedAdmin ?? false) || artistTracks.length >= 10;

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
          bio: isEn
              ? 'Independent artist sharing music on OzSound.'
              : 'OzSound üzerinde bağımsız olarak müziklerini yayınlayan sanatçı.',
          baseFollowers: 0,
        );
    final custom = music.artistProfiles[artist];
    final myDisplayName = (music.myProfile['displayName'] ?? '').trim().toLowerCase();
    final isMyProfile = myDisplayName.isNotEmpty && myDisplayName == artistLower;

    final activeBio = (custom?['bio']?.trim().isNotEmpty == true)
        ? custom!['bio']!
        : ((matchedPublic?.bio?.trim().isNotEmpty == true)
            ? matchedPublic!.bio!
            : (isMyProfile && (music.myProfile['bio']?.trim().isNotEmpty == true)
                ? music.myProfile['bio']!
                : defaultProfile.bio));

    final avatarDataUrl = custom?['avatarDataUrl'] ??
        matchedPublic?.avatarDataUrl ??
        (isMyProfile ? music.myProfile['avatarDataUrl'] : null);
    final avatarImg = decodeDataUrlImage(avatarDataUrl);

    final instagram = (custom?['instagram']?.trim().isNotEmpty == true)
        ? custom!['instagram']!
        : (isMyProfile ? (music.myProfile['instagram'] ?? '').trim() : '');
    final youtube = (custom?['youtube']?.trim().isNotEmpty == true)
        ? custom!['youtube']!
        : (isMyProfile ? (music.myProfile['youtube'] ?? '').trim() : '');
    final website = (custom?['website']?.trim().isNotEmpty == true)
        ? custom!['website']!
        : (isMyProfile ? (music.myProfile['website'] ?? '').trim() : '');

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
    final canEdit = cloudUser != null &&
        (custom?['ownerUid'] == cloudUser.uid ||
            isMyProfile ||
            ((cloudUser.displayName ?? '').trim().toLowerCase() == artistLower) ||
            artistTracks.any((t) => t.ownerUid == cloudUser.uid));

    // Bu sanatçının tekrar paylaşımları (web ile uyumlu)
    final artistReposts = <({Map<String, dynamic> repost, Track track})>[];
    for (final r in cloud.communityReposts) {
      final rAuthor = (r['authorName'] ?? '').toString().trim().toLowerCase();
      final rUid = (r['uid'] ?? '').toString();
      if (rAuthor == artistLower ||
          (matchedPublic != null && rUid.isNotEmpty && rUid == matchedPublic.uid)) {
        final tid = (r['trackId'] ?? '').toString();
        final found = music.tracks.where((t) => t.id == tid);
        if (found.isNotEmpty) {
          artistReposts.add((repost: r, track: found.first));
        }
      }
    }

    Widget glassPillButton({
      required VoidCallback onTap,
      required IconData icon,
      required String label,
      bool highlighted = false,
      bool filledOrange = false,
    }) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: filledOrange
                ? accent
                : highlighted
                    ? accent.withValues(alpha: 0.16)
                    : (dark ? Colors.white.withValues(alpha: 0.06) : Colors.white),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: filledOrange || highlighted ? accent : border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: filledOrange
                    ? Colors.white
                    : highlighted
                        ? accent
                        : fg,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: filledOrange
                      ? Colors.white
                      : highlighted
                          ? accent
                          : fg,
                ),
              ),
            ],
          ),
        ),
      );
    }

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
                          artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: fg),
                        ),
                      ),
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
                            instagram,
                            youtube,
                            website,
                          ),
                          icon: Icon(Icons.edit_outlined, size: 19, color: muted),
                        ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 28),
                  children: [
                    // WEB TARZI CAM PROFİL KARTI
                    OzGlassCard(
                      darkMode: dark,
                      borderRadius: 24,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: dark
                                        ? Colors.white.withValues(alpha: 0.14)
                                        : border,
                                    width: 1.5,
                                  ),
                                  gradient: avatarImg == null
                                      ? const LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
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
                                        artist.length >= 2
                                            ? artist.substring(0, 2).toUpperCase()
                                            : artist.toUpperCase(),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 20,
                                        ),
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          artist,
                                          style: TextStyle(
                                            fontSize: 19,
                                            fontWeight: FontWeight.w800,
                                            color: fg,
                                          ),
                                        ),
                                        if (isVerified) ...[
                                          const Icon(
                                            Icons.verified_rounded,
                                            size: 18,
                                            color: Color(0xFFD4D4D8),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: dark
                                                  ? Colors.white.withValues(alpha: 0.08)
                                                  : const Color(0xFFF3F3F5),
                                              borderRadius: BorderRadius.circular(99),
                                              border: Border.all(color: border),
                                            ),
                                            child: Text(
                                              isEn ? 'Verified Artist' : 'Doğrulanmış Sanatçı',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: fg,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      activeBio,
                                      style: TextStyle(fontSize: 12.5, height: 1.45, color: muted),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (instagram.isNotEmpty || youtube.isNotEmpty || website.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                if (instagram.isNotEmpty)
                                  _socialChip(context, 'Instagram', instagram, dark, border, fg),
                                if (youtube.isNotEmpty)
                                  _socialChip(context, 'YouTube', youtube, dark, border, fg),
                                if (website.isNotEmpty)
                                  _socialChip(context, 'Web', website, dark, border, fg),
                              ],
                            ),
                          ],
                          const SizedBox(height: 14),
                          // Web istatistik satırı: 1 takipçi · 0 dinlenme · 0 beğeni · 0 parça
                          Wrap(
                            spacing: 14,
                            runSpacing: 6,
                            children: [
                              _inlineStat('$followers', isEn ? 'followers' : 'takipçi', fg, muted),
                              _inlineStat('$totalPlays', isEn ? 'plays' : 'dinlenme', fg, muted),
                              _inlineStat('$totalLikes', isEn ? 'likes' : 'beğeni', fg, muted),
                              _inlineStat(
                                '${artistTracks.length}',
                                isEn ? 'tracks' : 'parça',
                                fg,
                                muted,
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          // Web aksiyon hapları
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (artistTracks.isNotEmpty)
                                glassPillButton(
                                  onTap: () => music.playTrack(artistTracks.first.id),
                                  icon: Icons.play_arrow_rounded,
                                  label: isEn ? 'Play All' : 'Tümünü Çal',
                                  filledOrange: true,
                                ),
                              glassPillButton(
                                onTap: () {
                                  final willFollow = !isFollowed;
                                  music.toggleFollowArtist(artist);
                                  cloud.toggleCloudArtistFollow(artist, willFollow);
                                },
                                icon: isFollowed
                                    ? Icons.how_to_reg_rounded
                                    : Icons.person_add_alt_1_outlined,
                                label: isFollowed
                                    ? (isEn ? 'Following' : 'Takip Ediliyor')
                                    : (isEn ? 'Follow' : 'Takip Et'),
                                highlighted: isFollowed,
                              ),
                              glassPillButton(
                                onTap: () async {
                                  final bioUrl =
                                      'https://ozsound.com/?artist=${Uri.encodeComponent(artist)}';
                                  await Clipboard.setData(ClipboardData(text: bioUrl));
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Profil linki kopyalandı!'),
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                  }
                                },
                                icon: Icons.link_rounded,
                                label: isEn ? 'Profile Link' : 'Profil Linki',
                              ),
                              if (canEdit)
                                glassPillButton(
                                  onTap: () => _openEditSheet(
                                    context,
                                    activeBio,
                                    avatarDataUrl,
                                    instagram,
                                    youtube,
                                    website,
                                  ),
                                  icon: Icons.edit_outlined,
                                  label: isEn ? 'Edit Profile' : 'Profili Düzenle',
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
                                    return glassPillButton(
                                      onTap: () {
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
                                      icon: Icons.chat_bubble_outline_rounded,
                                      label: isEn ? 'Message' : 'Mesaj',
                                      highlighted: isMutual,
                                    );
                                  },
                                ),
                            ],
                          ),
                          // KONSER & SAHNE TAKVİMİ (Web kart içi alt bölüm)
                          if (events.isNotEmpty || canEdit) ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Divider(color: border, height: 1),
                            ),
                            Row(
                              children: [
                                const Icon(Icons.calendar_today_rounded, size: 14, color: accent),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    isEn ? 'CONCERT & STAGE SCHEDULE' : 'KONSER & SAHNE TAKVİMİ',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.7,
                                      color: muted,
                                    ),
                                  ),
                                ),
                                if (canEdit)
                                  InkWell(
                                    onTap: () => _openAddEventDialog(
                                      context,
                                      events,
                                      dark,
                                      border,
                                      fg,
                                    ),
                                    borderRadius: BorderRadius.circular(99),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: dark
                                            ? Colors.white.withValues(alpha: 0.06)
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(99),
                                        border: Border.all(color: border),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.add_rounded, size: 13, color: fg),
                                          const SizedBox(width: 3),
                                          Text(
                                            isEn ? 'Add Date' : 'Tarih Ekle',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: fg,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (events.isEmpty)
                              Text(
                                isEn
                                    ? 'No upcoming concerts or stage dates added yet.'
                                    : 'Yaklaşan konser veya sahne tarihi eklenmemiş.',
                                style: TextStyle(fontSize: 12, color: muted),
                              )
                            else
                              ...events.map(
                                (ev) => Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: dark
                                        ? Colors.white.withValues(alpha: 0.04)
                                        : const Color(0xFFF6F6F7),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: border),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.event_rounded, size: 17, color: accent),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              ev['venue'] ?? '',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: fg,
                                              ),
                                            ),
                                            Text(
                                              '${ev['date'] ?? ''} · ${ev['city'] ?? ''}',
                                              style: TextStyle(fontSize: 11, color: muted),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (canEdit)
                                        IconButton(
                                          icon: Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: muted,
                                          ),
                                          onPressed: () {
                                            final next =
                                                events.where((e) => e['id'] != ev['id']).toList();
                                            music.updateArtistProfile(
                                              artist,
                                              eventsJson: jsonEncode(next),
                                            );
                                          },
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    // WEB TARZI 3 SEKMELİ PROFİL BARI (Parçalar / Tekrar Paylaşımlar / Hakkında)
                    OzGlassCard(
                      darkMode: dark,
                      borderRadius: 16,
                      padding: const EdgeInsets.all(4),
                      child: Row(
                        children: [
                          _tabButton(
                            0,
                            '${isEn ? 'Tracks' : 'Parçalar'} (${artistTracks.length})',
                            fg,
                            muted,
                          ),
                          _tabButton(
                            1,
                            '${isEn ? 'Reposts' : 'Tekrar Paylaşım'} (${artistReposts.length})',
                            fg,
                            muted,
                          ),
                          _tabButton(
                            2,
                            isEn ? 'About' : 'Hakkında',
                            fg,
                            muted,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_activeTab == 0) ...[
                      if (artistTracks.isEmpty)
                        OzGlassCard(
                          darkMode: dark,
                          borderRadius: 18,
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            isEn
                                ? 'No published tracks yet.'
                                : 'Henüz yayınlanmış parça bulunmuyor.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: muted),
                          ),
                        )
                      else
                        ...List.generate(artistTracks.length, (i) {
                          final t = artistTracks[i];
                          final isCurrent = music.activeTrackId == t.id;
                          final cover = decodeDataUrlImage(t.coverImageUrl);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              onTap: () => isCurrent ? music.togglePlayPause() : music.playTrack(t.id),
                              borderRadius: BorderRadius.circular(16),
                              child: OzGlassCard(
                                darkMode: dark,
                                borderRadius: 16,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(11),
                                        gradient: cover == null
                                            ? const LinearGradient(
                                                colors: [accent, Color(0xFF2B1206)],
                                              )
                                            : null,
                                        image: cover != null
                                            ? DecorationImage(image: cover, fit: BoxFit.cover)
                                            : null,
                                      ),
                                      alignment: Alignment.center,
                                      child: Icon(
                                        isCurrent && music.isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        color: Colors.white,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            t.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: isCurrent ? accent : fg,
                                            ),
                                          ),
                                          Text(
                                            '${t.plays} dinlenme · ${t.likes} beğeni',
                                            style: TextStyle(fontSize: 11.5, color: muted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      formatTime(t.durationSec),
                                      style: TextStyle(fontSize: 11.5, color: muted),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                    ] else if (_activeTab == 1) ...[
                      if (artistReposts.isEmpty)
                        OzGlassCard(
                          darkMode: dark,
                          borderRadius: 18,
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            isEn
                                ? 'No reposts yet.'
                                : 'Henüz tekrar paylaşılan bir parça yok.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: muted),
                          ),
                        )
                      else
                        ...artistReposts.map((item) {
                          final t = item.track;
                          final note = (item.repost['note'] ?? '').toString().trim();
                          final cover = decodeDataUrlImage(t.coverImageUrl);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              onTap: () => music.playTrack(t.id),
                              borderRadius: BorderRadius.circular(16),
                              child: OzGlassCard(
                                darkMode: dark,
                                borderRadius: 16,
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(11),
                                        gradient: cover == null
                                            ? const LinearGradient(
                                                colors: [accent, Color(0xFF2B1206)],
                                              )
                                            : null,
                                        image: cover != null
                                            ? DecorationImage(image: cover, fit: BoxFit.cover)
                                            : null,
                                      ),
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.play_arrow_rounded,
                                        color: Colors.white,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            t.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: fg,
                                            ),
                                          ),
                                          Text(
                                            t.artist,
                                            style: TextStyle(fontSize: 11.5, color: muted),
                                          ),
                                          if (note.isNotEmpty)
                                            Text(
                                              '"$note"',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                fontStyle: FontStyle.italic,
                                                color: accent,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                    ] else ...[
                      OzGlassCard(
                        darkMode: dark,
                        borderRadius: 18,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEn ? 'BIOGRAPHY' : 'BİYOGRAFİ',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                                color: muted,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(activeBio, style: TextStyle(fontSize: 13, height: 1.5, color: fg)),
                            if (badges.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Text(
                                isEn ? 'BADGES' : 'ROZETLER',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: muted,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: badges
                                    .map(
                                      (b) => Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: accent.withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(99),
                                          border: Border.all(
                                            color: accent.withValues(alpha: 0.4),
                                          ),
                                        ),
                                        child: Text(
                                          b,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: accent,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                            if (albums.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Text(
                                isEn ? 'ALBUMS & EPs' : 'ALBÜMLER & EP’LER',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.7,
                                  color: muted,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: albums.entries
                                    .map(
                                      (e) => glassPillButton(
                                        onTap: () => music.playTrack(e.value.first.id),
                                        icon: Icons.album_outlined,
                                        label: '${e.key} (${e.value.length})',
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabButton(int index, String label, Color fg, Color muted) {
    final active = _activeTab == index;
    const accent = Color(0xFFFF5500);
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _activeTab = index),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? accent.withValues(alpha: 0.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? accent.withValues(alpha: 0.45) : Colors.transparent,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: active ? accent : muted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _inlineStat(String value, String label, Color fg, Color muted) {
    return RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: '$value ',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: fg),
          ),
          TextSpan(
            text: label,
            style: TextStyle(fontSize: 12.5, color: muted),
          ),
        ],
      ),
    );
  }

  Future<void> _openAddEventDialog(
    BuildContext context,
    List<Map<String, String>> existing,
    bool dark,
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
        backgroundColor: dark ? const Color(0xFF14141A) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: border),
        ),
        title: Text(
          'Sahne / Konser Ekle',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: fg),
        ),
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
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF5500),
              shape: const StadiumBorder(),
            ),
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
              music.updateArtistProfile(widget.artist, eventsJson: jsonEncode(next));
              Navigator.of(ctx).pop();
            },
            child: const Text('Ekle', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _socialChip(
    BuildContext context,
    String label,
    String value,
    bool dark,
    Color border,
    Color fg,
  ) {
    return InkWell(
      onTap: () {
        Clipboard.setData(ClipboardData(text: value));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$label bağlantısı kopyalandı: $value'),
            duration: const Duration(seconds: 2),
          ),
        );
      },
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: dark ? Colors.white.withValues(alpha: 0.06) : Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: fg)),
            const SizedBox(width: 4),
            Icon(Icons.open_in_new_rounded, size: 12, color: fg.withValues(alpha: 0.7)),
          ],
        ),
      ),
    );
  }
}
