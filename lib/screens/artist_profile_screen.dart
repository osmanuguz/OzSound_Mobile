import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../data/catalog_tracks.dart';
import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../utils/taste_match.dart';
import '../widgets/oz_glass.dart';
import '../widgets/oz_verified_badge.dart';
import '../widgets/qr_share_sheet.dart';
import 'direct_messages_screen.dart';
import 'now_playing_sheet.dart';
import 'track_detail_screen.dart';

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

/// Seçenek 3 — Editoryal Sahne & Öne Çıkanlar Sanatçı Profili
class ArtistProfileScreen extends StatefulWidget {
  const ArtistProfileScreen({super.key, required this.artist, this.initialTab});

  final String artist;
  final String? initialTab;

  @override
  State<ArtistProfileScreen> createState() => _ArtistProfileScreenState();
}

class _ArtistProfileScreenState extends State<ArtistProfileScreen> {
  late String _activeTab = widget.initialTab ?? ''; // 'tracks' | 'playlists' | 'reposts' | 'about'
  final _broadcastCtrl = TextEditingController();
  bool _sendingBroadcast = false;

  @override
  void dispose() {
    _broadcastCtrl.dispose();
    super.dispose();
  }

  void _openEditSheet(
    BuildContext context,
    String currentBio,
    String? currentAvatar,
    String? currentBanner,
    String currentInstagram,
    String currentYoutube,
    String currentWebsite,
  ) {
    final bioCtrl = TextEditingController(text: currentBio);
    final igCtrl = TextEditingController(text: currentInstagram);
    final ytCtrl = TextEditingController(text: currentYoutube);
    final webCtrl = TextEditingController(text: currentWebsite);
    String? draftAvatar = currentAvatar;
    String? draftBanner = currentBanner;
    bool removeAvatar = false;
    bool removeBanner = false;
    final musicInit = context.read<MusicProvider>();
    final isOwnEditing = (musicInit.myProfile['displayName'] ?? '').trim().toLowerCase() ==
        widget.artist.trim().toLowerCase();
    String draftRole =
        musicInit.myProfile['accountRole'] == 'listener' ? 'listener' : 'artist';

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
            final previewBanner = removeBanner ? null : decodeDataUrlImage(draftBanner);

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
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.88,
                    ),
                    decoration: BoxDecoration(
                      color: dark
                          ? const Color(0xFF101016).withValues(alpha: 0.92)
                          : Colors.white.withValues(alpha: 0.96),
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
                                'Sanatçı Profilini Düzenle',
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
                          const SizedBox(height: 8),
                          if (isOwnEditing) ...[
                            Text(
                              'HESAP TÜRÜ',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                                color: muted,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: () => setModalState(() => draftRole = 'listener'),
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      decoration: BoxDecoration(
                                        color: draftRole == 'listener'
                                            ? accent.withValues(alpha: 0.16)
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: draftRole == 'listener' ? accent : border,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        'Dinleyici Hesabı',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: draftRole == 'listener' ? accent : fg,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: InkWell(
                                    onTap: () => setModalState(() => draftRole = 'artist'),
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      decoration: BoxDecoration(
                                        color: draftRole == 'artist'
                                            ? accent.withValues(alpha: 0.16)
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: draftRole == 'artist' ? accent : border,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        'Sanatçı Hesabı',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: draftRole == 'artist' ? accent : fg,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                          ],
                          // Banner / Kapak Fotoğrafı Seçici
                          Container(
                            height: 92,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: border),
                              gradient: previewBanner == null
                                  ? const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [Color(0xFF3E180B), Color(0xFF13131A)],
                                    )
                                  : null,
                              image: previewBanner != null
                                  ? DecorationImage(image: previewBanner, fit: BoxFit.cover)
                                  : null,
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                color: Colors.black.withValues(alpha: 0.38),
                              ),
                              alignment: Alignment.center,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () async {
                                      final picked = await FilePicker.platform.pickFiles(
                                        type: FileType.image,
                                      );
                                      final path = picked?.files.single.path;
                                      if (path == null) return;
                                      final bytes = await File(path).readAsBytes();
                                      if (bytes.length > 650 * 1024) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Banner için 650 KB altında bir görsel seçin.',
                                              ),
                                            ),
                                          );
                                        }
                                        return;
                                      }
                                      setModalState(() {
                                        draftBanner =
                                            'data:image/jpeg;base64,${base64Encode(bytes)}';
                                        removeBanner = false;
                                      });
                                    },
                                    icon: const Icon(Icons.panorama_outlined,
                                        size: 16, color: Colors.white),
                                    label: const Text(
                                      'Banner Seç',
                                      style: TextStyle(fontSize: 12, color: Colors.white),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(color: Colors.white54),
                                      shape: const StadiumBorder(),
                                    ),
                                  ),
                                  if (previewBanner != null) ...[
                                    const SizedBox(width: 8),
                                    TextButton(
                                      onPressed: () => setModalState(() {
                                        removeBanner = true;
                                        draftBanner = null;
                                      }),
                                      child: const Text(
                                        'Kaldır',
                                        style: TextStyle(fontSize: 12, color: Colors.redAccent),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 26,
                                backgroundColor: const Color(0xFF242429),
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
                                label: const Text('Avatar Seç', style: TextStyle(fontSize: 12)),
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
                            decoration: fieldDec(
                              'Sanatçı Biyografisi',
                              'Kendinden ve müziğinden bahset...',
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: igCtrl,
                            style: TextStyle(fontSize: 13, color: fg),
                            decoration: fieldDec('Instagram', 'https://instagram.com/...'),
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
                                bannerDataUrl: draftBanner,
                                ownerUid: uid,
                                removeAvatar: removeAvatar,
                                removeBanner: removeBanner,
                              );
                              final myName =
                                  (music.myProfile['displayName'] ?? '').trim().toLowerCase();
                              if (myName == widget.artist.trim().toLowerCase()) {
                                music.updateMyProfile(
                                  displayName: music.myProfile['displayName'] ?? widget.artist,
                                  bio: bioCtrl.text,
                                  accountRole: draftRole,
                                  instagram: igCtrl.text,
                                  youtube: ytCtrl.text,
                                  website: webCtrl.text,
                                  avatarDataUrl: draftAvatar,
                                  bannerDataUrl: draftBanner,
                                  ownerUid: uid,
                                  removeAvatar: removeAvatar,
                                  removeBanner: removeBanner,
                                );
                              }
                              context.read<CloudSyncService>().saveCloudStateNow();
                              Navigator.of(context).pop();
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: const StadiumBorder(),
                            ),
                            child: const Text(
                              'Kaydet',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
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
    final isWide = MediaQuery.of(context).size.width >= 760;

    final artistTracks = music.tracks
        .where((t) => t.artist.trim().toLowerCase() == artistLower)
        .toList()
      ..sort((a, b) => b.plays.compareTo(a.plays));
    final featuredTrack = artistTracks.isNotEmpty ? artistTracks.first : null;
    final totalPlays = artistTracks.fold<int>(0, (s, t) => s + t.plays);
    final totalLikes = artistTracks.fold<int>(0, (s, t) => s + t.likes);
    final totalComments = artistTracks.fold<int>(0, (s, t) => s + t.comments.length);

    final matchedPublic = cloud.publicProfiles
        .where((p) => p.displayName.trim().toLowerCase() == artistLower)
        .firstOrNull;
    final myDisplayName = (music.myProfile['displayName'] ?? '').trim().toLowerCase();
    final isMyProfile = myDisplayName.isNotEmpty && myDisplayName == artistLower;
    final isCatalogVerified = kVerifiedCatalogArtists
        .any((a) => a.trim().toLowerCase() == artistLower);
    final isVerified = (matchedPublic?.isVerifiedAdmin ?? false) ||
        isCatalogVerified ||
        artistTracks.length >= 10;
    final isListenerProfile =
        ((matchedPublic?.accountRole == 'listener') ||
            (isMyProfile && music.isListenerAccount)) &&
        artistTracks.isEmpty &&
        !(matchedPublic?.isVerifiedAdmin ?? false);
    final profilePlaylists = isMyProfile
        ? music.playlists
        : (matchedPublic?.playlists ?? const <Playlist>[]);
    final effectiveTab = _activeTab.isNotEmpty
        ? _activeTab
        : (isListenerProfile ? 'playlists' : 'tracks');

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
    final catalogMeta = kCatalogArtistMeta[artist];
    final defaultProfile = kArtistProfiles[artist] ??
        (catalogMeta != null
            ? (bio: catalogMeta.bio, baseFollowers: catalogMeta.baseFollowers)
            : (
                bio: isEn
                    ? 'Independent artist sharing music on OzSound.'
                    : 'OzSound üzerinde bağımsız olarak müziklerini yayınlayan sanatçı.',
                baseFollowers: 0,
              ));
    final custom = music.artistProfiles[artist];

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
    final bannerDataUrl = custom?['bannerDataUrl'] ??
        matchedPublic?.bannerDataUrl ??
        (isMyProfile ? music.myProfile['bannerDataUrl'] : null);
    final bannerImg = decodeDataUrlImage(bannerDataUrl) ??
        decodeDataUrlImage(featuredTrack?.coverImageUrl) ??
        decodeDataUrlImage(avatarDataUrl);

    final instagram = (custom?['instagram']?.trim().isNotEmpty == true)
        ? custom!['instagram']!
        : ((matchedPublic?.instagram?.trim().isNotEmpty == true)
            ? matchedPublic!.instagram!
            : (isMyProfile ? (music.myProfile['instagram'] ?? '').trim() : ''));
    final youtube = (custom?['youtube']?.trim().isNotEmpty == true)
        ? custom!['youtube']!
        : ((matchedPublic?.youtube?.trim().isNotEmpty == true)
            ? matchedPublic!.youtube!
            : (isMyProfile ? (music.myProfile['youtube'] ?? '').trim() : ''));
    final website = (custom?['website']?.trim().isNotEmpty == true)
        ? custom!['website']!
        : ((matchedPublic?.website?.trim().isNotEmpty == true)
            ? matchedPublic!.website!
            : (isMyProfile ? (music.myProfile['website'] ?? '').trim() : ''));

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
    if (events.isEmpty && matchedPublic != null && matchedPublic.events.isNotEmpty) {
      events.addAll(matchedPublic.events);
    }

    final followers = defaultProfile.baseFollowers + (isFollowed ? 1 : 0);
    final canEdit = cloudUser != null &&
        (custom?['ownerUid'] == cloudUser.uid ||
            isMyProfile ||
            ((cloudUser.displayName ?? '').trim().toLowerCase() == artistLower) ||
            artistTracks.any((t) => t.ownerUid == cloudUser.uid));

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

    Widget circleGlassBtn({required IconData icon, required VoidCallback onTap, String? tooltip}) {
      return Tooltip(
        message: tooltip ?? '',
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(99),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.45),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: Icon(icon, size: 18, color: Colors.white),
          ),
        ),
      );
    }

    Widget glassPillButton({
      required VoidCallback onTap,
      required IconData icon,
      required String label,
      bool highlighted = false,
    }) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: highlighted
                ? accent.withValues(alpha: 0.16)
                : (dark ? Colors.white.withValues(alpha: 0.06) : Colors.white),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: highlighted ? accent : border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: highlighted ? accent : fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: highlighted ? accent : fg,
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget buildLeftColumn() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OzGlassCard(
            darkMode: dark,
            borderRadius: 16,
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                if (!isListenerProfile)
                  _tabButton(
                    'tracks',
                    effectiveTab,
                    '${isEn ? 'Popular' : 'Popüler'} (${artistTracks.length})',
                    fg,
                    muted,
                  ),
                if (isListenerProfile || profilePlaylists.isNotEmpty)
                  _tabButton(
                    'playlists',
                    effectiveTab,
                    '${isEn ? 'Playlists' : 'Listeler'} (${profilePlaylists.length})',
                    fg,
                    muted,
                  ),
                _tabButton(
                  'reposts',
                  effectiveTab,
                  '${isEn ? 'Reposts' : 'Paylaşım'} (${artistReposts.length})',
                  fg,
                  muted,
                ),
                _tabButton('about', effectiveTab, isEn ? 'About' : 'Hakkında', fg, muted),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (effectiveTab == 'tracks') ...[
            if (artistTracks.isEmpty)
              OzGlassCard(
                darkMode: dark,
                borderRadius: 18,
                padding: const EdgeInsets.all(20),
                child: Text(
                  isEn ? 'No published tracks yet.' : 'Henüz yayınlanmış parça bulunmuyor.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: muted),
                ),
              )
            else
              ...List.generate(artistTracks.length, (i) {
                final t = artistTracks[i];
                final isCurrent = music.activeTrackId == t.id;
                final cover = decodeDataUrlImage(t.coverImageUrl);
                return InkWell(
                  onTap: () => isCurrent ? music.togglePlayPause() : music.playTrack(t.id),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    decoration: BoxDecoration(
                      color: isCurrent
                          ? accent.withValues(alpha: 0.14)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isCurrent ? accent.withValues(alpha: 0.35) : Colors.transparent,
                      ),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 24,
                          child: isCurrent && music.isPlaying
                              ? const Icon(Icons.graphic_eq_rounded, size: 16, color: accent)
                              : Text(
                                  '${i + 1}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: isCurrent ? accent : muted,
                                  ),
                                ),
                        ),
                        Container(
                          width: 44,
                          height: 44,
                          margin: const EdgeInsets.only(right: 12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            gradient: cover == null
                                ? const LinearGradient(colors: [accent, Color(0xFF2B1206)])
                                : null,
                            image: cover != null
                                ? DecorationImage(image: cover, fit: BoxFit.cover)
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: cover == null
                              ? Text(
                                  t.title.isNotEmpty ? t.title[0].toUpperCase() : 'O',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                )
                              : null,
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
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
                          style: TextStyle(
                            fontSize: 12,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: muted,
                          ),
                        ),
                        IconButton(
                          tooltip: isEn ? 'Track Detail' : 'Parça Detayı',
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => TrackDetailScreen(track: t),
                              ),
                            );
                          },
                          icon: Icon(Icons.chevron_right_rounded, size: 20, color: muted),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            if (albums.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                '${isEn ? 'Albums' : 'Albümler'} (${albums.length})',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: fg),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 182,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: albums.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, idx) {
                    final entry = albums.entries.elementAt(idx);
                    final albName = entry.key;
                    final albTracks = entry.value;
                    final albCover = decodeDataUrlImage(albTracks.first.coverImageUrl);
                    return InkWell(
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => TrackDetailScreen(track: albTracks.first),
                        ),
                      ),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: 132,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: dark ? const Color(0xFF131316) : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 116,
                              height: 116,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: border),
                                color: dark ? const Color(0xFF0B0B0D) : const Color(0xFFF3F4F6),
                                image: albCover != null
                                    ? DecorationImage(image: albCover, fit: BoxFit.cover)
                                    : null,
                              ),
                              alignment: Alignment.center,
                              child: albCover == null
                                  ? Text(
                                      albName.length >= 2
                                          ? albName.substring(0, 2).toUpperCase()
                                          : albName.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900,
                                        color: fg,
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 7),
                            Text(
                              albName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: fg,
                              ),
                            ),
                            Text(
                              '${albTracks.length} ${isEn ? 'tracks' : 'parça'}',
                              style: TextStyle(fontSize: 10.5, color: muted),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ] else if (effectiveTab == 'playlists') ...[
            if (profilePlaylists.isEmpty)
              OzGlassCard(
                darkMode: dark,
                borderRadius: 18,
                padding: const EdgeInsets.all(20),
                child: Text(
                  isEn
                      ? 'No playlists created yet.'
                      : 'Henüz oluşturulmuş bir çalma listesi yok.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: muted),
                ),
              )
            else
              ...profilePlaylists.map((pl) {
                final plTracks = pl.trackIds
                    .map((id) => music.tracks.where((tr) => tr.id == id).firstOrNull)
                    .whereType<Track>()
                    .toList();
                final firstCoverUrl = plTracks
                    .map((tr) => tr.coverImageUrl)
                    .where((u) => u != null && u.isNotEmpty)
                    .firstOrNull;
                final plCover = decodeDataUrlImage(firstCoverUrl);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: OzGlassCard(
                    darkMode: dark,
                    borderRadius: 18,
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: plCover == null
                                    ? const LinearGradient(colors: [accent, Color(0xFF2B1206)])
                                    : null,
                                image: plCover != null
                                    ? DecorationImage(image: plCover, fit: BoxFit.cover)
                                    : null,
                              ),
                              alignment: Alignment.center,
                              child: plCover == null
                                  ? Text(
                                      pl.name.length >= 2
                                          ? pl.name.substring(0, 2).toUpperCase()
                                          : pl.name.toUpperCase(),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    pl.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: fg,
                                    ),
                                  ),
                                  Text(
                                    '${plTracks.length} ${isEn ? 'tracks' : 'parça'}',
                                    style: TextStyle(fontSize: 11.5, color: muted),
                                  ),
                                ],
                              ),
                            ),
                            if (plTracks.isNotEmpty)
                              InkWell(
                                onTap: () {
                                  for (final t in plTracks.skip(1).toList().reversed) {
                                    music.addToUpNext(t.id);
                                  }
                                  music.playTrack(plTracks.first.id);
                                },
                                borderRadius: BorderRadius.circular(99),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: const BoxDecoration(
                                    color: accent,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (plTracks.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Divider(color: border, height: 1),
                          const SizedBox(height: 6),
                          ...plTracks.take(4).toList().asMap().entries.map((entry) {
                            final t = entry.value;
                            return InkWell(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => TrackDetailScreen(track: t),
                                ),
                              ),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${entry.key + 1}. ${t.title} — ${t.artist}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 12, color: fg),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      formatTime(t.durationSec),
                                      style: TextStyle(fontSize: 11, color: muted),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],
                      ],
                    ),
                  ),
                );
              }),
          ] else if (effectiveTab == 'reposts') ...[
            if (artistReposts.isEmpty)
              OzGlassCard(
                darkMode: dark,
                borderRadius: 18,
                padding: const EdgeInsets.all(20),
                child: Text(
                  isEn ? 'No reposts yet.' : 'Henüz tekrar paylaşılan bir parça yok.',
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
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => TrackDetailScreen(track: t)),
                    ),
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
                              borderRadius: BorderRadius.circular(10),
                              gradient: cover == null
                                  ? const LinearGradient(colors: [accent, Color(0xFF2B1206)])
                                  : null,
                              image: cover != null
                                  ? DecorationImage(image: cover, fit: BoxFit.cover)
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: const Icon(Icons.play_arrow_rounded, color: Colors.white),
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
                                Text(t.artist, style: TextStyle(fontSize: 11.5, color: muted)),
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
              borderRadius: 20,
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
                  Text(activeBio, style: TextStyle(fontSize: 13, height: 1.55, color: fg)),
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
                  if (badges.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: badges
                          .map(
                            (b) => Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(color: accent.withValues(alpha: 0.4)),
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
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: albums.entries
                          .map(
                            (e) => glassPillButton(
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => TrackDetailScreen(track: e.value.first),
                                ),
                              ),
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
      );
    }

    Widget buildRightEditorialCards() {
      final fCover = decodeDataUrlImage(featuredTrack?.coverImageUrl);
      final profileEarlyBadges = isMyProfile
          ? music.earlyBadges
          : (matchedPublic?.earlyBadges ?? const <EarlyDiscovererBadge>[]);
      final artistUpcoming = music.upcomingTracks
          .where((t) => t.artist.trim().toLowerCase() == artistLower)
          .toList();
      final artistBroadcasts = cloud.broadcastsForArtist(artist);

      // En Büyük Destekçiler (yorum + repost + ilk 50 rozet puanı)
      final supporterScores = <String, ({int score, String detail})>{};
      void bumpSupporter(String name, int pts, String tag) {
        final clean = name.trim();
        if (clean.isEmpty || clean.toLowerCase() == artistLower) return;
        final prev = supporterScores[clean];
        supporterScores[clean] = (
          score: (prev?.score ?? 0) + pts,
          detail: prev == null ? tag : (prev.detail.contains(tag) ? prev.detail : '${prev.detail} · $tag'),
        );
      }

      final artistTrackIds = artistTracks.map((t) => t.id).toSet();
      for (final tr in artistTracks) {
        for (final c in tr.comments) {
          bumpSupporter(c.author, 2, isEn ? 'Comment' : 'Yorum');
        }
      }
      for (final rp in cloud.communityReposts) {
        if (artistTrackIds.contains((rp['trackId'] ?? '').toString())) {
          bumpSupporter((rp['authorName'] ?? '').toString(), 4, isEn ? 'Repost' : 'Paylaşım');
        }
      }
      for (final p in cloud.publicProfiles) {
        final count = p.earlyBadges
            .where((b) => b.artist.trim().toLowerCase() == artistLower)
            .length;
        if (count > 0) {
          bumpSupporter(p.displayName, 5 * count, isEn ? 'Early 50' : 'İlk 50 Keşifçi');
        }
      }
      final topSupporters = supporterScores.entries.toList()
        ..sort((a, b) => b.value.score.compareTo(a.value.score));

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (artistUpcoming.isNotEmpty) ...[
            OzGlassCard(
              darkMode: dark,
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.schedule_send_rounded, size: 15, color: accent),
                      const SizedBox(width: 6),
                      Text(
                        isEn ? 'COMING SOON · PRE-SAVE' : 'YAKINDA ÇIKIYOR · PRE-SAVE',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...artistUpcoming.map((up) {
                    final saved = cloud.isPreSaved(up.id);
                    final cnt = cloud.preSaveCount(up.id);
                    final diffMs = ((up.releaseAtMs ?? 0) - DateTime.now().millisecondsSinceEpoch)
                        .clamp(0, 999999999999);
                    final d = diffMs ~/ 86400000;
                    final h = (diffMs % 86400000) ~/ 3600000;
                    final m = (diffMs % 3600000) ~/ 60000;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: dark ? const Color(0xFF0B0B0D) : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  up.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg),
                                ),
                                Text(
                                  '${d > 0 ? '${d}g ' : ''}${h}s ${m}dk · $cnt Pre-Save',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: accent),
                                ),
                              ],
                            ),
                          ),
                          FilledButton(
                            onPressed: () async {
                              final err = await cloud.togglePreSave(up);
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    err ?? (saved ? 'Pre-Save kaldırıldı' : 'Pre-Save kaydedildi!'),
                                  ),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: saved ? accent.withValues(alpha: 0.16) : accent,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              minimumSize: Size.zero,
                              shape: const StadiumBorder(),
                            ),
                            child: Text(
                              saved ? 'Kaydedildi' : 'Pre-Save',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: saved ? accent : Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (!isListenerProfile && (artistBroadcasts.isNotEmpty || canEdit)) ...[
            OzGlassCard(
              darkMode: dark,
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.campaign_rounded, size: 16, color: accent),
                      const SizedBox(width: 6),
                      Text(
                        isEn ? 'BACKSTAGE BROADCASTS' : 'SAHNE ARKASI DUYURU KANALI',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                  if (canEdit) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _broadcastCtrl,
                            maxLength: 280,
                            style: TextStyle(fontSize: 12.5, color: fg),
                            decoration: InputDecoration(
                              counterText: '',
                              isDense: true,
                              hintText: isEn
                                  ? 'Send a short note to followers...'
                                  : 'Takipçilerine duyuru bırak...',
                              hintStyle: TextStyle(fontSize: 12, color: muted),
                              filled: true,
                              fillColor: dark ? const Color(0xFF0B0B0D) : Colors.white,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(color: border),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _sendingBroadcast
                              ? null
                              : () async {
                                  final txt = _broadcastCtrl.text.trim();
                                  if (txt.isEmpty) return;
                                  setState(() => _sendingBroadcast = true);
                                  final err = await cloud.publishArtistBroadcast(
                                    artistName: artist,
                                    text: txt,
                                  );
                                  if (mounted) {
                                    setState(() => _sendingBroadcast = false);
                                    if (err == null) _broadcastCtrl.clear();
                                  }
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(err ?? 'Sahne arkası duyurun paylaşıldı!'),
                                    ),
                                  );
                                },
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                            minimumSize: Size.zero,
                          ),
                          child: const Icon(Icons.send_rounded, size: 16, color: Colors.white),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (artistBroadcasts.isEmpty)
                    Text(
                      isEn ? 'No announcements yet.' : 'Henüz duyuru paylaşılmamış.',
                      style: TextStyle(fontSize: 12, color: muted),
                    )
                  else
                    ...artistBroadcasts.take(4).map((bc) {
                      final canDel = cloud.isAdmin ||
                          (cloudUser != null && (bc['uid'] ?? '').toString() == cloudUser.uid);
                      return Container(
                        margin: const EdgeInsets.only(bottom: 7),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: dark ? const Color(0xFF0B0B0D) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: border),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                (bc['text'] ?? '').toString(),
                                style: TextStyle(fontSize: 12.5, color: fg),
                              ),
                            ),
                            if (canDel)
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                                icon: Icon(Icons.delete_outline_rounded, size: 16, color: muted),
                                onPressed: () =>
                                    cloud.deleteArtistBroadcast((bc['id'] ?? '').toString()),
                              ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (!isListenerProfile && topSupporters.isNotEmpty) ...[
            OzGlassCard(
              darkMode: dark,
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.emoji_events_rounded, size: 15, color: accent),
                      const SizedBox(width: 6),
                      Text(
                        isEn ? 'TOP SUPPORTERS' : 'EN BÜYÜK DESTEKÇİLER',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...topSupporters.take(3).toList().asMap().entries.map((entry) {
                    final idx = entry.key;
                    final sup = entry.value;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 7),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: dark ? const Color(0xFF0B0B0D) : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: idx == 0 ? accent : border,
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              '#${idx + 1}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: idx == 0 ? Colors.white : fg,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  sup.key,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fg),
                                ),
                                Text(
                                  sup.value.detail,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 10.5, color: muted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (profileEarlyBadges.isNotEmpty) ...[
            OzGlassCard(
              darkMode: dark,
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.workspace_premium_rounded, size: 15, color: accent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          isEn ? 'EARLY 50 DISCOVERER' : 'İLK 50 KEŞİFÇİ ROZETLERİ',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: accent,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${profileEarlyBadges.length}',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...profileEarlyBadges.take(6).map((b) {
                    final matched =
                        music.tracks.where((tr) => tr.id == b.trackId).firstOrNull;
                    return InkWell(
                      onTap: matched == null
                          ? null
                          : () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => TrackDetailScreen(track: matched),
                                ),
                              ),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 7),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: dark ? const Color(0xFF0B0B0D) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: border),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: accent.withValues(alpha: 0.4)),
                              ),
                              child: Text(
                                '#${b.rankAtDiscovery.clamp(1, 50)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    b.trackTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: fg,
                                    ),
                                  ),
                                  Text(
                                    b.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 11, color: muted),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          // ÖNE ÇIKAN PARÇA CAM KARTI (Seçenek 3 Sağ Üst Kart)
          if (featuredTrack != null) ...[
            OzGlassCard(
              darkMode: dark,
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome_rounded, size: 14, color: accent),
                      const SizedBox(width: 6),
                      Text(
                        isEn ? 'ARTIST PICK' : 'ÖNE ÇIKAN PARÇA',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => TrackDetailScreen(track: featuredTrack),
                      ),
                    ),
                    borderRadius: BorderRadius.circular(14),
                    child: Row(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            gradient: fCover == null
                                ? const LinearGradient(colors: [accent, Color(0xFF2B1206)])
                                : null,
                            image: fCover != null
                                ? DecorationImage(image: fCover, fit: BoxFit.cover)
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: fCover == null
                              ? Text(
                                  featuredTrack.title.isNotEmpty
                                      ? featuredTrack.title[0].toUpperCase()
                                      : 'O',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                featuredTrack.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color: fg,
                                ),
                              ),
                              Text(
                                '${featuredTrack.genre} · ${featuredTrack.plays} dinlenme',
                                style: TextStyle(fontSize: 11.5, color: muted),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: () => music.activeTrackId == featuredTrack.id
                              ? music.togglePlayPause()
                              : music.playTrack(featuredTrack.id),
                          borderRadius: BorderRadius.circular(99),
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: const BoxDecoration(color: accent, shape: BoxShape.circle),
                            child: Icon(
                              music.activeTrackId == featuredTrack.id && music.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          // KONSER & SAHNE TAKVİMİ CAM KARTI (Yalnızca sanatçı hesaplarında)
          if (!isListenerProfile)
          OzGlassCard(
            darkMode: dark,
            borderRadius: 20,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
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
                        onTap: () => _openAddEventDialog(context, events, dark, border, fg),
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: accent.withValues(alpha: 0.45)),
                          ),
                          child: const Text(
                            '+ Tarih Ekle',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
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
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: dark
                            ? Colors.white.withValues(alpha: 0.04)
                            : const Color(0xFFF6F6F7),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: accent.withValues(alpha: 0.4)),
                            ),
                            child: Text(
                              (ev['date'] ?? '').length >= 10
                                  ? ev['date']!.substring(5, 10)
                                  : (ev['date'] ?? ''),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: accent,
                              ),
                            ),
                          ),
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
                                  ev['city'] ?? '',
                                  style: TextStyle(fontSize: 11.5, color: muted),
                                ),
                              ],
                            ),
                          ),
                          if (canEdit)
                            IconButton(
                              icon: Icon(Icons.delete_outline_rounded, size: 17, color: muted),
                              onPressed: () {
                                final next = events.where((e) => e['id'] != ev['id']).toList();
                                music.updateArtistProfile(artist, eventsJson: jsonEncode(next));
                                cloud.saveCloudStateNow();
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    return OzAmbientBackground(
      darkMode: dark,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        bottomNavigationBar: (MediaQuery.of(context).size.width >= 780 || music.activeTrack == null)
            ? null
            : SafeArea(
                top: false,
                child: Builder(
                  builder: (_) {
                    final active = music.activeTrack!;
                    final totalSec = music.duration.inSeconds > 0
                        ? music.duration.inSeconds
                        : active.durationSec;
                    final progress = totalSec > 0
                        ? (music.position.inSeconds / totalSec).clamp(0.0, 1.0)
                        : 0.0;
                    final activeCover = decodeDataUrlImage(active.coverImageUrl);
                    return InkWell(
                      onTap: () {
                        Navigator.of(context, rootNavigator: true).push(
                          MaterialPageRoute<void>(
                            fullscreenDialog: true,
                            builder: (_) => const NowPlayingSheet(),
                          ),
                        );
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: dark ? const Color(0xFF0E0E11) : Colors.white,
                          border: Border(
                            top: BorderSide(
                              color: dark
                                  ? const Color(0xFF1E1E22)
                                  : const Color(0xFFE5E5E5),
                            ),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            LinearProgressIndicator(
                              value: progress,
                              minHeight: 2,
                              backgroundColor: dark
                                  ? const Color(0xFF1E1E22)
                                  : const Color(0xFFE5E5E5),
                              valueColor: const AlwaysStoppedAnimation<Color>(accent),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                              child: Row(
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: border),
                                      color: const Color(0xFF131316),
                                      image: activeCover != null
                                          ? DecorationImage(
                                              image: activeCover,
                                              fit: BoxFit.cover,
                                            )
                                          : null,
                                    ),
                                    alignment: Alignment.center,
                                    child: activeCover == null
                                        ? Text(
                                            active.title.isNotEmpty
                                                ? active.title[0].toUpperCase()
                                                : 'O',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          active.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: fg,
                                          ),
                                        ),
                                        Text(
                                          active.artist,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 11, color: muted),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    padding: EdgeInsets.zero,
                                    constraints:
                                        const BoxConstraints(minWidth: 32, minHeight: 32),
                                    onPressed: music.playPrev,
                                    icon: Icon(Icons.skip_previous_rounded,
                                        size: 22, color: fg),
                                  ),
                                  InkWell(
                                    onTap: music.togglePlayPause,
                                    borderRadius: BorderRadius.circular(99),
                                    child: Container(
                                      width: 34,
                                      height: 34,
                                      decoration: const BoxDecoration(
                                        color: accent,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        music.isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        size: 20,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    padding: EdgeInsets.zero,
                                    constraints:
                                        const BoxConstraints(minWidth: 32, minHeight: 32),
                                    onPressed: music.playNext,
                                    icon: Icon(Icons.skip_next_rounded,
                                        size: 22, color: fg),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
        body: CustomScrollView(
          slivers: [
            // SEÇENEK 3 — TAM GENİŞLİK SİNEMATİK BANNER HERO
            SliverToBoxAdapter(
              child: SizedBox(
                height: isWide ? 310 : 270,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (bannerImg != null)
                      Image(image: bannerImg, fit: BoxFit.cover)
                    else
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF4F1D0A),
                              Color(0xFF1A141D),
                              Color(0xFF0A0A0E),
                            ],
                          ),
                        ),
                      ),
                    // Alt kenarı koyu obsidyene eriten sinematik vignette
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.35),
                            Colors.black.withValues(alpha: 0.25),
                            (dark ? const Color(0xFF0A0A0E) : const Color(0xFFF6F6F8))
                                .withValues(alpha: 0.96),
                          ],
                          stops: const [0.0, 0.45, 1.0],
                        ),
                      ),
                    ),
                    SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Yüzen üst cam aksiyon butonları
                            Row(
                              children: [
                                circleGlassBtn(
                                  icon: Icons.arrow_back_ios_new_rounded,
                                  onTap: () => Navigator.of(context).pop(),
                                  tooltip: 'Geri',
                                ),
                                const Spacer(),
                                circleGlassBtn(
                                  icon: Icons.qr_code_2_rounded,
                                  tooltip: 'QR ile Paylaş',
                                  onTap: () => showQrShareSheet(
                                    context,
                                    title: artist,
                                    subtitle: 'OzSound Sanatçı Profili',
                                    url: 'https://ozsound.com/?artist=${Uri.encodeComponent(artist)}',
                                    darkMode: dark,
                                  ),
                                ),
                                if (canEdit) ...[
                                  const SizedBox(width: 8),
                                  circleGlassBtn(
                                    icon: Icons.edit_outlined,
                                    tooltip: 'Profili & Bannerı Düzenle',
                                    onTap: () => _openEditSheet(
                                      context,
                                      activeBio,
                                      avatarDataUrl,
                                      bannerDataUrl,
                                      instagram,
                                      youtube,
                                      website,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const Spacer(),
                            if (isVerified)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const OzVerifiedBadge(size: 17),
                                  const SizedBox(width: 6),
                                  Text(
                                    isEn ? 'Verified by OzSound' : 'OzSound Doğrulandı',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            const SizedBox(height: 4),
                            Text(
                              artist,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: isWide ? 44 : 34,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.8,
                                height: 1.05,
                                color: dark ? Colors.white : fg,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              isListenerProfile
                                  ? '${isEn ? 'Listener' : 'Dinleyici'} · $followers ${isEn ? 'followers' : 'takipçi'} · ${profilePlaylists.length} ${isEn ? 'playlists' : 'çalma listesi'}'
                                  : '$followers ${isEn ? 'followers' : 'takipçi'} · $totalPlays ${isEn ? 'plays' : 'dinlenme'} · ${artistTracks.length} ${isEn ? 'tracks' : 'parça'}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: dark ? Colors.white70 : muted,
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
            // AKSİYON SATIRI (Büyük #FF5500 Oynat + Karıştır + Takip + Mesaj + Profil Linki)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (artistTracks.isNotEmpty)
                      InkWell(
                        onTap: () => music.playTrack(artistTracks.first.id),
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: accent,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.45),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 30,
                          ),
                        ),
                      ),
                    IconButton(
                      tooltip: isEn ? 'Shuffle' : 'Karıştır',
                      onPressed: music.toggleShuffle,
                      icon: Icon(
                        Icons.shuffle_rounded,
                        color: music.shuffle ? accent : muted,
                      ),
                    ),
                    if (!isMyProfile)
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
                          final isMutual = cloud.mutualProfiles.any((p) => p.uid == peer.uid);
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
              ),
            ),
            // MÜZİK UYUMUNUZ (TASTE MATCH) KARTI
            if (cloudUser != null && !canEdit && matchedPublic != null && matchedPublic.uid != cloudUser.uid)
              SliverToBoxAdapter(
                child: Builder(
                  builder: (context) {
                    final match = computeTasteMatch(
                      mine: cloud.myTasteProfile,
                      peer: matchedPublic.tasteProfile,
                      lang: music.lang,
                    );
                    if (match == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              const Color(0xFFFF5500).withValues(alpha: dark ? 0.16 : 0.11),
                              dark ? const Color(0xFF141414) : Colors.white,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: const Color(0xFFFF5500).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFF5500),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '%${match.score}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            isEn ? 'Music Taste Match' : 'Müzik Uyumunuz',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: fg,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 7,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFF5500)
                                                  .withValues(alpha: 0.18),
                                              borderRadius: BorderRadius.circular(99),
                                            ),
                                            child: Text(
                                              match.label,
                                              style: const TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFFFF5500),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        match.sharedTrackIds.isNotEmpty
                                            ? (isEn
                                                ? '${match.sharedTrackIds.length} shared liked tracks'
                                                : '${match.sharedTrackIds.length} ortak beğendiğiniz şarkı')
                                            : match.sharedArtists.isNotEmpty
                                                ? (isEn
                                                    ? '${match.sharedArtists.length} shared artists'
                                                    : '${match.sharedArtists.length} ortak takip ettiğiniz sanatçı')
                                                : (isEn
                                                    ? 'Based on your genres & likes'
                                                    : 'Dinlediğiniz türler ve beğenilerinize göre'),
                                        style: TextStyle(fontSize: 11, color: muted),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: match.score / 100.0,
                                minHeight: 6,
                                backgroundColor: border,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  Color(0xFFFF5500),
                                ),
                              ),
                            ),
                            if (match.sharedGenres.isNotEmpty ||
                                match.sharedArtists.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  ...match.sharedGenres.map(
                                    (g) => Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: dark ? const Color(0xFF0C0C0C) : const Color(0xFFFAFAFA),
                                        borderRadius: BorderRadius.circular(99),
                                        border: Border.all(color: border),
                                      ),
                                      child: Text(
                                        '#$g',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: fg,
                                        ),
                                      ),
                                    ),
                                  ),
                                  ...match.sharedArtists.map(
                                    (a) => Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFF5500)
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        a,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFFFF5500),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            // 2 SÜTUNLU EDİTORYAL GÖVDE (Tablette 2 sütun, telefonda alt alta)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 32),
              sliver: SliverToBoxAdapter(
                child: isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 65, child: buildLeftColumn()),
                          const SizedBox(width: 16),
                          Expanded(flex: 35, child: buildRightEditorialCards()),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          buildLeftColumn(),
                          const SizedBox(height: 16),
                          buildRightEditorialCards(),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabButton(String key, String activeKey, String label, Color fg, Color muted) {
    final active = activeKey == key;
    const accent = Color(0xFFFF5500);
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _activeTab = key),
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
        backgroundColor: dark ? const Color(0xFF131316) : Colors.white,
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
              context.read<CloudSyncService>().saveCloudStateNow();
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
