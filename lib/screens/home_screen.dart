import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/catalog_tracks.dart';
import '../l10n/app_strings.dart';
import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../utils/timed_lyrics.dart';
import '../widgets/add_to_playlist_sheet.dart';
import '../widgets/apple_lyrics_line.dart';
import '../widgets/auth_sheet.dart';
import '../widgets/oz_glass.dart';
import '../widgets/oz_verified_badge.dart';
import '../widgets/qr_share_sheet.dart';
import '../widgets/studio_tools_card.dart';
import '../widgets/waveform_bars.dart';
import 'artist_profile_screen.dart';
import 'charts_screen.dart';
import 'collab_board_screen.dart';
import 'direct_messages_screen.dart';
import 'edit_track_sheet.dart';
import 'listening_room_screen.dart';
import 'now_playing_sheet.dart';
import 'open_mic_screen.dart';
import 'reels_screen.dart';
import 'story_share_sheet.dart';
import 'track_detail_screen.dart';
import 'upload_track_sheet.dart';
import 'user_profile_screen.dart';
import 'welcome_intro_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tabIndex = 0;
  int _seenNotifCount = 0;
  String? _expandedToolsTrackId;
  String _expandedToolsSubTab = 'lyrics';
  bool _miniPlayerDocked = false;
  bool _featuredExpanded = false;
  bool _repostsExpanded = false;
  static const String _kCurrentAppVersion = '1.11.0';
  String? _availableUpdateTag;
  String? _availableUpdateUrl;
  bool _updateBannerDismissed = false;
  final GlobalKey<NavigatorState> _tabletCenterNavKey = GlobalKey<NavigatorState>();
  final ValueNotifier<int> _tabNotifier = ValueNotifier<int>(0);
  final _playlistCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();

  void _selectTab(int idx) {
    _tabletCenterNavKey.currentState?.popUntil((r) => r.isFirst);
    _tabNotifier.value = idx;
    if (_tabIndex != idx) setState(() => _tabIndex = idx);
  }

  void _openPage(Widget page) {
    final nav = _tabletCenterNavKey.currentState;
    if (nav != null) {
      nav.push(MaterialPageRoute<void>(builder: (_) => page));
    } else {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    }
  }

  String _resolveCommentAuthor(MusicProvider music, CloudSyncService cloud) {
    final profileName = (music.myProfile['displayName'] ?? '').trim();
    if (profileName.isNotEmpty) return profileName;
    final userName = (cloud.user?.displayName ?? '').trim();
    if (userName.isNotEmpty) return userName;
    final email = (cloud.user?.email ?? '').trim();
    if (email.contains('@')) return email.split('@').first;
    return music.lang == 'en' ? 'Listener' : 'Dinleyici';
  }

  Future<void> _openRepostDialog(Track track) async {
    final cloud = context.read<CloudSyncService>();
    final music = context.read<MusicProvider>();
    if (cloud.user == null) {
      final ok = await showAuthSheet(context);
      if (!mounted || !ok || cloud.user == null) return;
    }
    final noteCtrl = TextEditingController();
    final dark = music.darkMode;
    final isEn = music.lang == 'en';
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: dark ? const Color(0xFF131316) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: dark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE5E5E5),
          ),
        ),
        title: Row(
          children: [
            const Icon(Icons.repeat_rounded, color: Color(0xFFFF5500), size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isEn ? 'Repost Track' : 'Parçayı Tekrar Paylaş',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: dark ? Colors.white : const Color(0xFF171717),
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${track.title} · ${track.artist}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B6B6B),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: noteCtrl,
              maxLines: 2,
              maxLength: 140,
              style: TextStyle(
                fontSize: 13,
                color: dark ? Colors.white : const Color(0xFF171717),
              ),
              decoration: InputDecoration(
                hintText: isEn
                    ? 'Add a note (optional, e.g. Amazing beat!)'
                    : 'Not ekle (isteğe bağlı, örn: Bu beat efsane!)',
                hintStyle: TextStyle(
                  fontSize: 12,
                  color: dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B),
                ),
                filled: true,
                fillColor: dark
                    ? Colors.white.withValues(alpha: 0.05)
                    : const Color(0xFFF6F6F7),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(isEn ? 'Cancel' : 'İptal'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF5500),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.repeat_rounded, size: 15, color: Colors.white),
            label: Text(
              isEn ? 'Repost' : 'Tekrar Paylaş',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    final note = noteCtrl.text.trim();
    noteCtrl.dispose();
    if (submitted != true || !mounted) return;
    final err = await cloud.publishCommunityRepost(
      trackId: track.id,
      note: note,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          err == null
              ? (isEn
                  ? 'Reposted! Followers will see it in their feed.'
                  : 'Tekrar paylaşıldı! Takipçilerinin akışında görünecek.')
              : err,
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeShowWelcomeIntro();
      _checkForAppUpdate();
    });
  }

  bool _isNewerVersion(String remoteTag, String localVersion) {
    final rParts = remoteTag
        .replaceFirst(RegExp(r'^[vV]'), '')
        .split('.')
        .map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
    final lParts = localVersion
        .split('.')
        .map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
    final len = rParts.length > lParts.length ? rParts.length : lParts.length;
    for (var i = 0; i < len; i++) {
      final r = i < rParts.length ? rParts[i] : 0;
      final l = i < lParts.length ? lParts[i] : 0;
      if (r > l) return true;
      if (r < l) return false;
    }
    return false;
  }

  Future<void> _checkForAppUpdate() async {
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
      final req = await client.getUrl(
        Uri.parse('https://api.github.com/repos/osmanuguz/OzSound_Mobile/releases/latest'),
      );
      req.headers.set('User-Agent', 'OzSound-Mobile/$_kCurrentAppVersion');
      final res = await req.close().timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return;
      final body = await res.transform(utf8.decoder).join();
      final data = jsonDecode(body) as Map<String, dynamic>;
      final tag = data['tag_name']?.toString() ?? '';
      final htmlUrl = data['html_url']?.toString() ??
          'https://github.com/osmanuguz/OzSound_Mobile/releases/latest';
      if (tag.isNotEmpty && _isNewerVersion(tag, _kCurrentAppVersion) && mounted) {
        setState(() {
          _availableUpdateTag = tag;
          _availableUpdateUrl = htmlUrl;
        });
      }
    } catch (_) {
      // Çevrimdışı veya API sınırında sessizce geç
    } finally {
      client?.close(force: true);
    }
  }

  Future<void> _maybeShowWelcomeIntro() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getBool('ozsound_intro_seen_v1') ?? false;
      if (!seen && mounted) {
        _openWelcomeIntro(markSeen: true);
      }
    } catch (_) {
      // Test veya ortam kısıtında sessizce geç
    }
  }

  void _openWelcomeIntro({bool markSeen = false}) {
    final dark = context.read<MusicProvider>().darkMode;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (ctx) => WelcomeIntroScreen(
          darkMode: dark,
          onFinish: () async {
            if (markSeen) {
              try {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setBool('ozsound_intro_seen_v1', true);
              } catch (_) {}
            }
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _playlistCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openNowPlaying() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => const NowPlayingSheet(),
      ),
    );
  }

  Future<void> _openUploadSheet() async {
    final cloud = context.read<CloudSyncService>();
    final music = context.read<MusicProvider>();

    if (cloud.user == null) {
      final signedIn = await showAuthSheet(context);
      if (!mounted) return;
      if (!signedIn || cloud.user == null) {
        return;
      }
    }

    if (!cloud.isAdmin && music.isListenerAccount) {
      return;
    }

    if ((music.myProfile['displayName'] ?? '').trim().isEmpty ||
        (music.myProfile['accountRole'] ?? '').trim().isEmpty) {
      final chosenRole = await _openArtistSetupDialog(initialRole: 'artist');
      if (chosenRole != 'artist' || !mounted) return;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const UploadTrackSheet(),
    );
  }

  Future<String?> _openArtistSetupDialog({String initialRole = 'listener'}) async {
    final cloud = context.read<CloudSyncService>();
    final music = context.read<MusicProvider>();
    final dark = music.darkMode;
    final surface = dark ? const Color(0xFF131316) : Colors.white;
    final border = dark ? const Color(0xFF242429) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? Colors.white60 : Colors.black54;
    final nameCtrl = TextEditingController(
      text: music.myProfile['displayName']?.trim().isNotEmpty == true
          ? music.myProfile['displayName']!
          : (cloud.user?.displayName ?? ''),
    );
    final bioCtrl = TextEditingController(text: music.myProfile['bio'] ?? '');
    var selectedRole = initialRole;
    String? savedRole;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isArtist = selectedRole == 'artist';
          return AlertDialog(
            backgroundColor: surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              "OzSound'u nasıl kullanacaksın?",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Dinleyici veya Sanatçı seç — profilinden istediğin zaman değiştirebilirsin.',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => setDialogState(() => selectedRole = 'listener'),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: !isArtist
                                  ? const Color(0xFFFF5500).withValues(alpha: 0.14)
                                  : Colors.transparent,
                              border: Border.all(
                                color: !isArtist ? const Color(0xFFFF5500) : border,
                                width: !isArtist ? 1.5 : 1,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.headphones_rounded,
                                  size: 20,
                                  color: !isArtist ? const Color(0xFFFF5500) : muted,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Dinleyici',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: fg,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Keşfet, beğen, liste kur & canlı odalar.',
                                  style: TextStyle(fontSize: 10, color: muted),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => setDialogState(() => selectedRole = 'artist'),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: isArtist
                                  ? const Color(0xFFFF5500).withValues(alpha: 0.14)
                                  : Colors.transparent,
                              border: Border.all(
                                color: isArtist ? const Color(0xFFFF5500) : border,
                                width: isArtist ? 1.5 : 1,
                              ),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.mic_rounded,
                                  size: 20,
                                  color: isArtist ? const Color(0xFFFF5500) : muted,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Sanatçı',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: fg,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Şarkı yayınla, Stüdyo & Collab kullan.',
                                  style: TextStyle(fontSize: 10, color: muted),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    style: TextStyle(color: fg, fontSize: 14),
                    decoration: InputDecoration(
                      labelText: isArtist ? 'Sanatçı / Sahne Adı *' : 'Görünen Adın *',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: bioCtrl,
                    maxLines: 2,
                    style: TextStyle(color: fg, fontSize: 13),
                    decoration: const InputDecoration(labelText: 'Kısa Biyografi (İsteğe bağlı)'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Sonra'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF5500)),
                onPressed: () {
                  final cleaned = nameCtrl.text.trim();
                  if (cleaned.length < 2) return;
                  music.updateMyProfile(
                    displayName: cleaned,
                    accountRole: selectedRole,
                    bio: bioCtrl.text.trim().isNotEmpty
                        ? bioCtrl.text.trim()
                        : (isArtist
                            ? 'OzSound üzerinde bağımsız olarak müziklerini yayınlayan sanatçı.'
                            : 'OzSound üzerinde yeni sanatçıları keşfeden müzik dinleyicisi.'),
                    ownerUid: cloud.user?.uid,
                  );
                  savedRole = selectedRole;
                  cloud.saveCloudStateNow();
                  Navigator.of(ctx).pop();
                },
                child: Text(isArtist ? 'Sanatçı Olarak Başla' : 'Dinleyici Olarak Başla'),
              ),
            ],
          );
        },
      ),
    );
    return savedRole;
  }

  void _openEditTrackSheet(Track track) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EditTrackSheet(track: track),
    );
  }

  void _openNotificationsSheet(MusicProvider music) {
    final items = <({Track track, TrackComment comment})>[];
    for (final t in music.tracks) {
      for (final c in t.comments) {
        items.add((track: t, comment: c));
      }
    }
    setState(() => _seenNotifCount = items.length);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final dark = music.darkMode;
        final bg = dark ? const Color(0xFF131316) : Colors.white;
        final border = dark ? const Color(0xFF242429) : const Color(0xFFE5E5E5);
        final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
        final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.65,
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            border: Border(top: BorderSide(color: border)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Bildirimler',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg),
                  ),
                  Text('${items.length} etkinlik', style: TextStyle(fontSize: 12, color: muted)),
                ],
              ),
              const SizedBox(height: 12),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text('Henüz yeni bildirim yok.', style: TextStyle(fontSize: 13, color: muted)),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.take(15).length,
                    separatorBuilder: (_, __) => Divider(color: border, height: 12),
                    itemBuilder: (_, i) {
                      final entry = items[i];
                      return InkWell(
                        onTap: () {
                          Navigator.of(ctx).pop();
                          _openTrackDetails(entry.track);
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  entry.comment.author,
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
                                ),
                                Text(
                                  entry.comment.createdAt,
                                  style: TextStyle(fontSize: 10, color: muted),
                                ),
                              ],
                            ),
                            Text(
                              entry.track.title,
                              style: const TextStyle(fontSize: 11, color: Color(0xFFFF5500)),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              entry.comment.text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _openSettingsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Consumer<MusicProvider>(
        builder: (context, music, _) {
          final dark = music.darkMode;
          final isEn = music.lang == 'en';
          final border = dark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE5E5E5);
          final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
          final muted = dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B6B6B);
          const accent = Color(0xFFFF5500);
          return ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.86,
                ),
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xFF101016).withValues(alpha: 0.88)
                      : Colors.white.withValues(alpha: 0.94),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                  border: Border(top: BorderSide(color: border)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: muted.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: accent.withValues(alpha: 0.35)),
                            ),
                            child: const Icon(Icons.equalizer_rounded, size: 18, color: accent),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              AppStrings.of(music.lang, 'settings'),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: fg,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: Icon(Icons.close_rounded, size: 20, color: muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      OzGlassCard(
                        darkMode: dark,
                        borderRadius: 16,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Dil / Language',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
                            ),
                            InkWell(
                              onTap: music.toggleLang,
                              borderRadius: BorderRadius.circular(99),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: accent.withValues(alpha: 0.45)),
                                ),
                                child: Text(
                                  music.lang == 'tr' ? 'Türkçe (TR)' : 'English (EN)',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: accent,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      OzGlassCard(
                        darkMode: dark,
                        borderRadius: 16,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        child: SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            isEn ? 'Smooth Transition (Fade-In)' : 'Yumuşak Geçiş (Fade-In)',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
                          ),
                          subtitle: Text(
                            isEn
                                ? 'Smoothly fades volume in when a track starts'
                                : 'Parça başlarken sesi yumuşakça yükseltir',
                            style: TextStyle(fontSize: 11, color: muted),
                          ),
                          value: music.crossfadeEnabled,
                          activeThumbColor: accent,
                          onChanged: (_) => music.toggleCrossfade(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        isEn ? 'DEFAULT AUDIO PROFILE' : 'VARSAYILAN SES PROFİLİ',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: SpatialMode.values.map((m) {
                          final active = music.spatialMode == m;
                          return ChoiceChip(
                            label: Text(m.label),
                            selected: active,
                            selectedColor: accent,
                            backgroundColor: dark
                                ? Colors.white.withValues(alpha: 0.05)
                                : const Color(0xFFF3F3F5),
                            side: BorderSide(color: active ? accent : border),
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: active ? Colors.white : fg,
                            ),
                            onSelected: (_) => music.setSpatialMode(m),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Text(
                            isEn ? '5-BAND MANUAL EQ' : '5-BANT MANUEL EQ',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: muted,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () {
                              final flatKey = MusicProvider.eqPresets.keys.first;
                              music.applyEqPreset(flatKey);
                            },
                            icon: const Icon(Icons.refresh_rounded, size: 14, color: accent),
                            label: Text(
                              isEn ? 'Reset' : 'Sıfırla',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: accent,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: MusicProvider.eqPresets.keys.map((preset) {
                          final active = music.eqPreset == preset;
                          return ChoiceChip(
                            label: Text(preset, style: const TextStyle(fontSize: 11)),
                            selected: active,
                            selectedColor: accent,
                            backgroundColor: dark
                                ? Colors.white.withValues(alpha: 0.05)
                                : const Color(0xFFF3F3F5),
                            side: BorderSide(color: active ? accent : border),
                            labelStyle: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: active ? Colors.white : fg,
                            ),
                            onSelected: (_) => music.applyEqPreset(preset),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      // Web'deki dikey 5-bant EQ mikser konsolu
                      OzGlassCard(
                        darkMode: dark,
                        borderRadius: 18,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: List.generate(5, (i) {
                            final val = music.eqBands[i];
                            return Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    '${val > 0 ? '+' : ''}${val.round()} dB',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: val == 0 ? muted : accent,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  SizedBox(
                                    height: 136,
                                    child: RotatedBox(
                                      quarterTurns: 3,
                                      child: SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          trackHeight: 4,
                                          thumbShape: const RoundSliderThumbShape(
                                            enabledThumbRadius: 7,
                                          ),
                                          overlayShape: const RoundSliderOverlayShape(
                                            overlayRadius: 14,
                                          ),
                                        ),
                                        child: Slider(
                                          value: val,
                                          min: -12,
                                          max: 12,
                                          divisions: 24,
                                          activeColor: accent,
                                          inactiveColor: dark
                                              ? Colors.white.withValues(alpha: 0.12)
                                              : const Color(0xFFE5E5E5),
                                          onChanged: (v) => music.setEqBand(i, v),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    MusicProvider.eqLabels[i],
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: fg,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ),
                      ),
                      Builder(
                        builder: (innerCtx) {
                          final cloud = innerCtx.watch<CloudSyncService>();
                          if (cloud.user == null) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 16),
                            child: Column(
                              children: [
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: () async {
                                      Navigator.of(context).pop();
                                      await cloud.signOut();
                                    },
                                    icon: const Icon(
                                      Icons.logout_rounded,
                                      size: 18,
                                      color: Colors.redAccent,
                                    ),
                                    label: Text(
                                      isEn ? 'Sign Out' : 'Hesaptan Çık',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.redAccent,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: Colors.redAccent.withValues(alpha: 0.12),
                                      side: BorderSide(
                                        color: Colors.redAccent.withValues(alpha: 0.45),
                                      ),
                                      padding: const EdgeInsets.symmetric(vertical: 12),
                                      shape: const StadiumBorder(),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: TextButton.icon(
                                    onPressed: () async {
                                      final ok = await showDialog<bool>(
                                        context: context,
                                        builder: (dlgCtx) => AlertDialog(
                                          backgroundColor:
                                              dark ? const Color(0xFF131316) : Colors.white,
                                          title: Text(
                                            isEn ? 'Delete Account' : 'Hesabı Kalıcı Sil',
                                            style: TextStyle(color: fg, fontWeight: FontWeight.w800),
                                          ),
                                          content: Text(
                                            isEn
                                                ? 'Are you sure you want to permanently delete your OzSound account? This cannot be undone.'
                                                : 'OzSound hesabını kalıcı olarak silmek istediğine emin misin? Bu işlem geri alınamaz.',
                                            style: TextStyle(color: muted, fontSize: 13),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.of(dlgCtx).pop(false),
                                              child: Text(isEn ? 'Cancel' : 'İptal'),
                                            ),
                                            FilledButton(
                                              onPressed: () => Navigator.of(dlgCtx).pop(true),
                                              style: FilledButton.styleFrom(
                                                backgroundColor: Colors.redAccent,
                                              ),
                                              child: Text(
                                                isEn ? 'Delete' : 'Kalıcı Sil',
                                                style: const TextStyle(color: Colors.white),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (ok != true || !mounted) return;
                                      Navigator.of(context).pop();
                                      final err = await cloud.deleteMyAccount(isEn: isEn);
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            err ??
                                                (isEn
                                                    ? 'Your account has been permanently deleted.'
                                                    : 'Hesabın kalıcı olarak silindi.'),
                                          ),
                                        ),
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.delete_forever_rounded,
                                      size: 16,
                                      color: Colors.redAccent,
                                    ),
                                    label: Text(
                                      isEn ? 'Delete Account Permanently' : 'Hesabı Kalıcı Sil',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.redAccent,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  bool _canManageTrack(Track track) {
    final uid = context.read<CloudSyncService>().user?.uid;
    return uid != null && uid.isNotEmpty && track.ownerUid != null && track.ownerUid == uid;
  }

  Future<void> _confirmDeleteTrack(Track track) async {
    if (!_canManageTrack(track)) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Parçayı Sil'),
        content: Text('"${track.title}" parçasını silmek istediğine emin misin?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    context.read<MusicProvider>().deleteTrack(track.id);
    context.read<CloudSyncService>().deleteCommunityTrack(track.id);
  }

  void _openTrackDetails(Track track) {
    final commentCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Consumer2<MusicProvider, CloudSyncService>(
          builder: (context, music, cloud, _) {
            final current = music.tracks.firstWhere(
              (t) => t.id == track.id,
              orElse: () => track,
            );
            final dark = music.darkMode;
            final isEn = music.lang == 'en';
            final border = dark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE5E5E5);
            final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
            final muted = dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B6B6B);
            final authorName = _resolveCommentAuthor(music, cloud);

            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.80,
                    ),
                    decoration: BoxDecoration(
                      color: dark
                          ? const Color(0xFF101016).withValues(alpha: 0.90)
                          : Colors.white.withValues(alpha: 0.95),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                      border: Border(top: BorderSide(color: border)),
                    ),
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    current.title,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: fg,
                                    ),
                                  ),
                                  Text(
                                    '${current.artist} · ${current.genre}',
                                    style: TextStyle(fontSize: 12, color: muted),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.of(context).pop(),
                              icon: Icon(Icons.close_rounded, size: 20, color: muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (music.playlists.isNotEmpty) ...[
                          Text(
                            isEn ? 'ADD TO PLAYLIST' : 'ÇALMA LİSTESİNE EKLE',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: muted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            children: music.playlists.map((pl) {
                              final inList = pl.trackIds.contains(current.id);
                              return FilterChip(
                                label: Text(pl.name, style: const TextStyle(fontSize: 12)),
                                selected: inList,
                                selectedColor: const Color(0xFFFF5500).withValues(alpha: 0.2),
                                checkmarkColor: const Color(0xFFFF5500),
                                onSelected: (_) => music.toggleTrackInPlaylist(pl.id, current.id),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Text(
                          isEn
                              ? 'TIMED COMMENTS (${current.comments.length})'
                              : 'ZAMAN DAMGALI YORUMLAR (${current.comments.length})',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: muted),
                        ),
                        const SizedBox(height: 8),
                        Flexible(
                          child: current.comments.isEmpty
                              ? Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  child: Text(
                                    isEn
                                        ? 'No comments yet. Be the first to comment.'
                                        : 'Henüz yorum yok. İlk yorumu sen bırak.',
                                    style: TextStyle(fontSize: 12, color: muted),
                                  ),
                                )
                              : ListView.separated(
                                  shrinkWrap: true,
                                  itemCount: current.comments.length,
                                  separatorBuilder: (_, __) => Divider(color: border, height: 12),
                                  itemBuilder: (_, i) {
                                    final c = current.comments[i];
                                    return Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        InkWell(
                                          onTap: () {
                                            if (music.activeTrackId != current.id) {
                                              music.playTrack(current.id);
                                            }
                                            music.seek(Duration(seconds: c.timestampSec));
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              border: Border.all(color: const Color(0xFFFF5500)),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              formatTime(c.timestampSec),
                                              style: const TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color: Color(0xFFFF5500),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${c.author} · ${c.createdAt}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: muted,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                c.text,
                                                style: TextStyle(fontSize: 13, color: fg),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: commentCtrl,
                                style: TextStyle(fontSize: 13, color: fg),
                                decoration: InputDecoration(
                                  hintText: isEn
                                      ? 'Comment as $authorName...'
                                      : '$authorName olarak yorum yaz...',
                                  hintStyle: TextStyle(color: muted, fontSize: 12),
                                  isDense: true,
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
                                    borderSide: const BorderSide(color: Color(0xFFFF5500)),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: () {
                                final text = commentCtrl.text.trim();
                                if (text.isEmpty) return;
                                final ts = music.activeTrackId == current.id
                                    ? music.position.inSeconds
                                    : 0;
                                music.addComment(
                                  current.id,
                                  authorName,
                                  text,
                                  timestampSec: ts,
                                );
                                cloud.publishCommunityComment(
                                  trackId: current.id,
                                  author: authorName,
                                  text: text,
                                  timestampSec: ts,
                                );
                                commentCtrl.clear();
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFFF5500),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                                minimumSize: Size.zero,
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                isEn ? 'Send' : 'Gönder',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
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
    final dark = music.darkMode;

    final surface = dark
        ? const Color(0xFF131316)
        : Colors.white;
    final border = dark
        ? const Color(0xFF242429)
        : const Color(0xFFE5E5E5);
    final hairline = dark
        ? const Color(0xFF1E1E22)
        : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B6B6B);

    final isListener = cloud.user != null && !cloud.isAdmin && music.isListenerAccount;
    final safeTabIndex = (isListener && _tabIndex >= 4) ? 0 : _tabIndex;
    final hasUnreadNotifs =
        music.tracks.fold<int>(0, (s, t) => s + t.comments.length) > _seenNotifCount;
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth >= 780;
    final showRightPanel = screenWidth >= 1020;

    return PopScope(
      canPop: !isTablet,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final nav = _tabletCenterNavKey.currentState;
        if (nav != null && nav.canPop()) {
          nav.pop();
        }
      },
      child: OzAmbientBackground(
      darkMode: dark,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: isTablet,
          child: Column(
            children: [
              // Tablet: Web 2A Tam Genişlik Üst Bar | Telefon: M1 Mobil Üst Bar
              if (isTablet)
                _buildTabletTopBar(
                  music,
                  cloud,
                  dark,
                  surface,
                  border,
                  hairline,
                  fg,
                  muted,
                  isListener,
                  hasUnreadNotifs,
                  showRightPanel,
                )
              else
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: dark ? const Color(0xFF0B0B0D) : Colors.white,
                    border: Border(bottom: BorderSide(color: hairline)),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Image.asset(
                          'assets/images/ozsound_icon.png',
                          width: 26,
                          height: 26,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'OzSound',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: fg,
                        ),
                      ),
                      const Spacer(),
                      if (!isListener)
                        IconButton(
                          tooltip: 'Parça Yükle',
                          visualDensity: VisualDensity.compact,
                          onPressed: _openUploadSheet,
                          icon: const Icon(
                            Icons.upload_rounded,
                            size: 20,
                            color: Color(0xFFFF5500),
                          ),
                        ),
                      IconButton(
                        tooltip: music.lang == 'en'
                            ? 'Messages & Listen Together'
                            : 'Mesajlar & Beraber Dinle',
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const DirectMessagesScreen(),
                            ),
                          );
                        },
                        icon: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Icon(Icons.chat_bubble_outline_rounded, size: 19, color: fg),
                            if (cloud.unreadDmCount > 0)
                              Positioned(
                                right: -4,
                                top: -4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFF5500),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    cloud.unreadDmCount > 9 ? '9+' : '${cloud.unreadDmCount}',
                                    style: const TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Bildirimler',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _openNotificationsSheet(music),
                        icon: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Icon(Icons.notifications_none_rounded, size: 20, color: fg),
                            if (hasUnreadNotifs)
                              Positioned(
                                right: -1,
                                top: -1,
                                child: Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFF5500),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 2),
                      if (cloud.user != null)
                        InkWell(
                          onTap: () {
                            final myName = (music.myProfile['displayName']?.trim().isNotEmpty == true)
                                ? music.myProfile['displayName']!.trim()
                                : (cloud.user?.displayName ?? '').trim();
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => myName.isNotEmpty
                                    ? ArtistProfileScreen(artist: myName)
                                    : const UserProfileScreen(),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(99),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                            decoration: BoxDecoration(
                              color: surface,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(color: border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Builder(
                                  builder: (_) {
                                    final avatar = decodeDataUrlImage(
                                      music.myProfile['avatarDataUrl'] ?? cloud.user!.photoURL,
                                    );
                                    if (avatar != null) {
                                      return CircleAvatar(
                                        radius: 10,
                                        backgroundImage: avatar,
                                      );
                                    }
                                    return Icon(
                                      Icons.cloud_done_outlined,
                                      size: 15,
                                      color: cloud.status == CloudSyncStatus.syncing
                                          ? const Color(0xFFFF5500)
                                          : cloud.status == CloudSyncStatus.error
                                              ? Colors.redAccent
                                              : const Color(0xFF10B981),
                                    );
                                  },
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  ((music.myProfile['displayName'] ?? '').trim().isNotEmpty
                                          ? music.myProfile['displayName']!
                                          : (cloud.user!.displayName ?? 'Hesap'))
                                      .split(' ')
                                      .first,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: fg,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        InkWell(
                          onTap: cloud.busy
                              ? null
                              : () async {
                                  final signedIn = await showAuthSheet(context);
                                  if (!mounted || !signedIn) return;
                                  await cloud.waitForInitialCloudSync();
                                  if (!mounted) return;
                                  final latestMusic = context.read<MusicProvider>();
                                  if (cloud.user != null &&
                                      !cloud.isAdmin &&
                                      (latestMusic.myProfile['accountRole'] ?? '').trim().isEmpty) {
                                    await _openArtistSetupDialog();
                                  }
                                },
                          borderRadius: BorderRadius.circular(99),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF5500).withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: const Color(0xFFFF5500).withValues(alpha: 0.45),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.login_rounded,
                                  size: 15,
                                  color: Color(0xFFFF5500),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  music.lang == 'en' ? 'Sign In' : 'Giriş',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFFF5500),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(width: 4),
                      // 1-tık Nakarat Reels butonu
                      IconButton(
                        tooltip: 'Reels',
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const ReelsScreen(),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.video_library_rounded,
                          size: 20,
                          color: Color(0xFFFF5500),
                        ),
                        padding: const EdgeInsets.all(6),
                        constraints: const BoxConstraints(),
                      ),
                      const SizedBox(width: 2),
                      // Web'deki gibi Açılır Menü (☰)
                      PopupMenuButton<String>(
                        tooltip: music.lang == 'en' ? 'Menu' : 'Menü',
                        color: dark ? const Color(0xFF131316) : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                          side: BorderSide(color: border),
                        ),
                        onSelected: (val) {
                          switch (val) {
                            case 'profile':
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const UserProfileScreen(),
                                ),
                              );
                              break;
                            case 'reels':
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const ReelsScreen(),
                                ),
                              );
                              break;
                            case 'charts':
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const ChartsScreen(),
                                ),
                              );
                              break;
                            case 'openmic':
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => OpenMicScreen(
                                    onJoinChallenge: _openUploadSheet,
                                  ),
                                ),
                              );
                              break;
                            case 'room':
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const ListeningRoomScreen(),
                                ),
                              );
                              break;
                            case 'collab':
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const CollabBoardScreen(),
                                ),
                              );
                              break;
                            case 'intro':
                              _openWelcomeIntro(markSeen: true);
                              break;
                            case 'settings':
                              _openSettingsSheet();
                              break;
                            case 'theme':
                              music.toggleDarkMode();
                              break;
                            case 'logout':
                              cloud.signOut();
                              break;
                          }
                        },
                        itemBuilder: (_) => [
                          if (cloud.user != null)
                            PopupMenuItem(
                              value: 'profile',
                              child: Row(
                                children: [
                                  Icon(Icons.person_outline_rounded, size: 18, color: fg),
                                  const SizedBox(width: 10),
                                  Text(
                                    music.lang == 'en' ? 'My Profile' : 'Profilim',
                                    style: TextStyle(fontSize: 13, color: fg),
                                  ),
                                ],
                              ),
                            ),
                          PopupMenuItem(
                            value: 'reels',
                            child: Row(
                              children: [
                                const Icon(Icons.video_library_rounded,
                                    size: 18, color: Color(0xFFFF5500)),
                                const SizedBox(width: 10),
                                Text(
                                  music.lang == 'en' ? 'Chorus Reels' : 'Reels (Nakarat Akışı)',
                                  style: TextStyle(fontSize: 13, color: fg),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'charts',
                            child: Row(
                              children: [
                                const Icon(Icons.trending_up_rounded,
                                    size: 18, color: Color(0xFFFF5500)),
                                const SizedBox(width: 10),
                                Text(
                                  music.lang == 'en' ? 'Weekly Top 10' : 'Haftalık Top 10',
                                  style: TextStyle(fontSize: 13, color: fg),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'openmic',
                            child: Row(
                              children: [
                                const Icon(Icons.mic_rounded,
                                    size: 18, color: Color(0xFFFF5500)),
                                const SizedBox(width: 10),
                                Text(
                                  music.lang == 'en' ? 'Open Mic' : 'Açık Sahne',
                                  style: TextStyle(fontSize: 13, color: fg),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'room',
                            child: Row(
                              children: [
                                Icon(Icons.radio_rounded, size: 18, color: fg),
                                const SizedBox(width: 10),
                                Text(
                                  music.lang == 'en' ? 'Live Room' : 'Canlı Dinleme Odası',
                                  style: TextStyle(fontSize: 13, color: fg),
                                ),
                              ],
                            ),
                          ),
                          if (!isListener)
                            PopupMenuItem(
                              value: 'collab',
                              child: Row(
                                children: [
                                  Icon(Icons.handshake_outlined, size: 18, color: fg),
                                  const SizedBox(width: 10),
                                  Text(
                                    music.lang == 'en' ? 'Collab Board' : 'İş Birliği (Collab)',
                                    style: TextStyle(fontSize: 13, color: fg),
                                  ),
                                ],
                              ),
                            ),
                          const PopupMenuDivider(),
                          PopupMenuItem(
                            value: 'settings',
                            child: Row(
                              children: [
                                Icon(Icons.tune_rounded, size: 18, color: muted),
                                const SizedBox(width: 10),
                                Text(
                                  music.lang == 'en' ? 'Player Settings' : 'Oynatıcı Ayarları',
                                  style: TextStyle(fontSize: 13, color: fg),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'theme',
                            child: Row(
                              children: [
                                Icon(
                                  dark ? Icons.wb_sunny_outlined : Icons.dark_mode_outlined,
                                  size: 18,
                                  color: muted,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  dark
                                      ? (music.lang == 'en' ? 'Light Theme' : 'Açık Tema')
                                      : (music.lang == 'en' ? 'Dark Theme' : 'Koyu Tema'),
                                  style: TextStyle(fontSize: 13, color: fg),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'intro',
                            child: Row(
                              children: [
                                Icon(Icons.help_outline_rounded, size: 18, color: muted),
                                const SizedBox(width: 10),
                                Text(
                                  music.lang == 'en' ? 'About OzSound' : 'OzSound Tanıtım',
                                  style: TextStyle(fontSize: 13, color: fg),
                                ),
                              ],
                            ),
                          ),
                          if (cloud.user != null) ...[
                            const PopupMenuDivider(),
                            PopupMenuItem(
                              value: 'logout',
                              child: Row(
                                children: [
                                  const Icon(Icons.logout_rounded,
                                      size: 18, color: Colors.redAccent),
                                  const SizedBox(width: 10),
                                  Text(
                                    music.lang == 'en' ? 'Sign Out' : 'Çıkış Yap',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Colors.redAccent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: border),
                          ),
                          child: Icon(Icons.menu_rounded, size: 19, color: fg),
                        ),
                      ),
                    ],
                  ),
                ),

              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (isTablet)
                      _buildTabletLeftSidebar(
                        music,
                        dark,
                        hairline,
                        fg,
                        muted,
                        isListener,
                        safeTabIndex,
                      ),
                    Expanded(
                      child: isTablet
                          ? ClipRect(
                              child: Navigator(
                                key: _tabletCenterNavKey,
                                onGenerateRoute: (_) => MaterialPageRoute<void>(
                                  builder: (_) => ValueListenableBuilder<int>(
                                    valueListenable: _tabNotifier,
                                    builder: (ctx, activeIdx, __) {
                                      final m = ctx.watch<MusicProvider>();
                                      final c = ctx.watch<CloudSyncService>();
                                      final d = m.darkMode;
                                      final s = d ? const Color(0xFF131316) : Colors.white;
                                      final b = d
                                          ? const Color(0xFF242429)
                                          : const Color(0xFFE5E5E5);
                                      final f = d
                                          ? const Color(0xFFF5F5F5)
                                          : const Color(0xFF171717);
                                      final mu = d
                                          ? const Color(0xFF9CA3AF)
                                          : const Color(0xFF6B6B6B);
                                      final lis = c.user != null &&
                                          !c.isAdmin &&
                                          m.isListenerAccount;
                                      final idx = (lis && activeIdx >= 4) ? 0 : activeIdx;
                                      return IndexedStack(
                                        index: idx,
                                        children: [
                                          _buildDiscoverTab(m, d, s, b, f, mu, isTablet: true),
                                          _buildLibraryTab(m, d, s, b, f, mu),
                                          _buildQueueTab(m, d, s, b, f, mu),
                                          _buildPlaylistsTab(m, d, s, b, f, mu),
                                          if (!lis) _buildStudioTab(m, d, s, b, f, mu),
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ),
                            )
                          : IndexedStack(
                              index: safeTabIndex,
                              children: [
                                _buildDiscoverTab(music, dark, surface, border, fg, muted,
                                    isTablet: false),
                                _buildLibraryTab(music, dark, surface, border, fg, muted),
                                _buildQueueTab(music, dark, surface, border, fg, muted),
                                _buildPlaylistsTab(music, dark, surface, border, fg, muted),
                                if (!isListener)
                                  _buildStudioTab(music, dark, surface, border, fg, muted),
                              ],
                            ),
                    ),
                    if (showRightPanel)
                      _buildTabletRightPanel(
                        music,
                        cloud,
                        dark,
                        surface,
                        border,
                        hairline,
                        fg,
                        muted,
                      ),
                  ],
                ),
              ),
              if (isTablet)
                _buildTabletPlayerBar(music, dark, border, hairline, fg, muted)
              else if (music.activeTrack != null)
                _buildMiniPlayer(music, dark, surface, border, fg, muted),
            ],
          ),
        ),
        // Referans M1: Tam Genişlik Mat Koyu Alt Bar (Sadece telefonda; tablette sol kenar çubuğu var)
        bottomNavigationBar: isTablet
            ? null
            : Container(
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF0E0E11) : Colors.white,
            border: Border(top: BorderSide(color: hairline)),
          ),
          child: SafeArea(
            top: false,
            child: BottomNavigationBar(
              currentIndex: safeTabIndex,
              onTap: (i) => setState(() => _tabIndex = i),
              type: BottomNavigationBarType.fixed,
              backgroundColor: Colors.transparent,
              selectedItemColor: const Color(0xFFFF5500),
              unselectedItemColor: muted,
              selectedFontSize: 11,
              unselectedFontSize: 11,
              elevation: 0,
              items: [
                BottomNavigationBarItem(
                  icon: const Icon(Icons.explore_outlined, size: 21),
                  activeIcon: const Icon(Icons.explore_rounded, size: 22),
                  label: AppStrings.of(music.lang, 'discover'),
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.favorite_border, size: 21),
                  activeIcon: const Icon(Icons.favorite_rounded, size: 22),
                  label: AppStrings.of(music.lang, 'library'),
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.queue_music_rounded, size: 21),
                  label: AppStrings.of(music.lang, 'queue'),
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.library_music_outlined, size: 21),
                  activeIcon: const Icon(Icons.library_music_rounded, size: 22),
                  label: AppStrings.of(music.lang, 'playlists'),
                ),
                if (!isListener)
                  BottomNavigationBarItem(
                    icon: const Icon(Icons.bar_chart_rounded, size: 21),
                    label: AppStrings.of(music.lang, 'studio'),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildDiscoverTab(
    MusicProvider music,
    bool dark,
    Color surface,
    Color border,
    Color fg,
    Color muted, {
    bool isTablet = false,
  }) {
    final list = music.filteredTracks;
    final heroTrack = music.activeTrack ?? (music.tracks.isNotEmpty ? music.tracks.first : null);
    return ListView(
      padding: EdgeInsets.all(isTablet ? 24 : 16),
      children: [
        if (_availableUpdateTag != null && !_updateBannerDismissed) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFF5500).withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                const Icon(Icons.system_update_rounded, size: 18, color: Color(0xFFFF5500)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Yeni OzSound Sürümü Hazır ($_availableUpdateTag)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: fg,
                        ),
                      ),
                      Text(
                        'Mevcut sürüm: v$_kCurrentAppVersion · Güncel APK bağlantısını kopyala.',
                        style: TextStyle(fontSize: 11, color: muted),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () {
                    final url = _availableUpdateUrl ??
                        'https://github.com/osmanuguz/OzSound_Mobile/releases/latest';
                    Clipboard.setData(ClipboardData(text: url));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Güncelleme linki kopyalandı! Tarayıcıda açabilirsin.'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFFF5500),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                  ),
                  child: const Text('Güncelle', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  tooltip: 'Kapat',
                  onPressed: () => setState(() => _updateBannerDismissed = true),
                  icon: Icon(Icons.close_rounded, size: 16, color: muted),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),
        ],
        // Option A: Sahne Işığı Hero Vitrini (Yalnızca telefonda; tablette Web 2A gibi doğrudan Öne Çıkan Parçalar başlar)
        if (!isTablet && heroTrack != null && music.searchQuery.trim().isEmpty && music.selectedArtist == null) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
              gradient: dark
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF2B160C),
                        Color(0xFF131316),
                        Color(0xFF0E0E12),
                      ],
                    )
                  : const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFFF4EE), Colors.white],
                    ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF5500).withValues(alpha: dark ? 0.14 : 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: [
                Builder(
                  builder: (_) {
                    final cover = decodeDataUrlImage(heroTrack.coverImageUrl);
                    return Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                        gradient: cover == null
                            ? const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFFFF5500), Color(0xFF1E1E24)],
                              )
                            : null,
                        image: cover != null
                            ? DecorationImage(image: cover, fit: BoxFit.cover)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: cover == null
                          ? Text(
                              heroTrack.title.length >= 2
                                  ? heroTrack.title.substring(0, 2).toUpperCase()
                                  : heroTrack.title.toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            )
                          : null,
                    );
                  },
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF5500).withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFFFF5500).withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          music.lang == 'en' ? 'FEATURED TRACK' : 'ÖNE ÇIKAN PARÇA',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: Color(0xFFFF5500),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        heroTrack.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: fg,
                        ),
                      ),
                      Text(
                        '${heroTrack.artist} · ${heroTrack.genre}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: () {
                          if (music.activeTrackId == heroTrack.id) {
                            music.togglePlayPause();
                          } else {
                            music.playTrack(heroTrack.id);
                          }
                        },
                        icon: Icon(
                          music.activeTrackId == heroTrack.id && music.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                        label: Text(
                          music.activeTrackId == heroTrack.id && music.isPlaying
                              ? (music.lang == 'en' ? 'Pause' : 'Duraklat')
                              : (music.lang == 'en' ? 'Listen Now' : 'Hemen Dinle'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFF5500),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          minimumSize: Size.zero,
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        // Arama + Temizleme + Sıralama (Tablette arama üst barda olduğu için yalnızca telefonda gösterilir)
        if (!isTablet)
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                onChanged: music.setSearchQuery,
                style: TextStyle(fontSize: 13, color: fg),
                decoration: InputDecoration(
                  hintText: music.lang == 'en'
                      ? 'Search songs, artists or accounts...'
                      : 'Şarkı, sanatçı veya hesap ara...',
                  hintStyle: TextStyle(fontSize: 13, color: muted),
                  prefixIcon: Icon(Icons.search_rounded, size: 18, color: muted),
                  suffixIcon: music.searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: music.lang == 'en' ? 'Clear' : 'Temizle',
                          onPressed: () {
                            _searchCtrl.clear();
                            music.setSearchQuery('');
                          },
                          icon: Icon(Icons.close_rounded, size: 18, color: muted),
                        )
                      : null,
                  isDense: true,
                  filled: true,
                  fillColor: dark
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFFF5500)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: dark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(14),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: music.sortBy,
                  dropdownColor: dark ? const Color(0xFF131316) : Colors.white,
                  style: TextStyle(fontSize: 12, color: fg),
                  items: const [
                    DropdownMenuItem(value: 'recent', child: Text('Yeni')),
                    DropdownMenuItem(value: 'plays', child: Text('Trendler')),
                    DropdownMenuItem(value: 'likes', child: Text('Beğeni')),
                  ],
                  onChanged: (v) {
                    if (v != null) music.setSortBy(v);
                  },
                ),
              ),
            ),
          ],
        ),
        // Arama yapılırken harf duyarsız eşleşen hesaplar / sanatçılar
        if (music.searchQuery.trim().isNotEmpty)
          Builder(
            builder: (_) {
              final cloud = context.watch<CloudSyncService>();
              final q = music.searchQuery.trim().toLowerCase();
              final qCompact = q.replaceAll(RegExp(r'\s+'), '');
              final seen = <String>{};
              final matchedAccounts = <({String name, String? avatar, bool verified})>[];
              bool matches(String name) {
                final lower = name.toLowerCase();
                final compact = lower.replaceAll(RegExp(r'\s+'), '');
                return lower.contains(q) || compact.contains(qCompact);
              }

              for (final p in cloud.publicProfiles) {
                final name = p.displayName.trim();
                final key = name.toLowerCase();
                if (name.isEmpty || seen.contains(key)) continue;
                if (matches(name)) {
                  seen.add(key);
                  matchedAccounts.add((
                    name: name,
                    avatar: p.avatarDataUrl,
                    verified: p.isVerifiedAdmin,
                  ));
                }
              }
              for (final t in music.tracks) {
                final name = t.artist.trim();
                final key = name.toLowerCase();
                if (name.isEmpty || seen.contains(key)) continue;
                if (matches(name)) {
                  seen.add(key);
                  matchedAccounts.add((name: name, avatar: null, verified: false));
                }
              }
              if (matchedAccounts.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      music.lang == 'en' ? 'MATCHING ACCOUNTS' : 'EŞLEŞEN HESAPLAR',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: matchedAccounts.take(6).map((acc) {
                        final img = decodeDataUrlImage(acc.avatar);
                        return InkWell(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => ArtistProfileScreen(artist: acc.name),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(99),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(6, 5, 12, 5),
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
                                CircleAvatar(
                                  radius: 12,
                                  backgroundColor: const Color(0xFFFF5500),
                                  backgroundImage: img,
                                  child: img == null
                                      ? Text(
                                          acc.name.substring(0, 1).toUpperCase(),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  acc.name,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: fg,
                                  ),
                                ),
                                if (acc.verified) ...[
                                  const SizedBox(width: 4),
                                  const OzVerifiedBadge(size: 14),
                                ],
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              );
            },
          ),
        const SizedBox(height: 14),
        // Referans M1/2A: Tür / Ruh Hali Keşif Şeridi + Sana Özel Günlük Mix
        if (music.searchQuery.trim().isEmpty && music.selectedArtist == null) ...[
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final g in const [
                  'Tümü',
                  'Akustik',
                  'Anadolu Rock',
                  'Rap / Hip-Hop',
                  'Lo-Fi / Beat',
                  'Elektronik / EDM',
                  'Pop',
                  'Klasik',
                  'Indie / Alternatif',
                  'Türk Halk Müziği',
                  'Enstrümantal',
                ]) ...[
                  InkWell(
                    onTap: () => music.setSelectedGenre(g),
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                      decoration: BoxDecoration(
                        color: music.selectedGenre == g
                            ? (dark ? Colors.white : const Color(0xFF171717))
                            : surface,
                        borderRadius: BorderRadius.circular(99),
                        border: music.selectedGenre == g ? null : Border.all(color: border),
                      ),
                      child: Text(
                        g,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: music.selectedGenre == g
                              ? (dark ? const Color(0xFF0B0B0D) : Colors.white)
                              : fg,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (music.tracks.length >= 4)
            Builder(
              builder: (_) {
                final dayKey = DateTime.now().toIso8601String().substring(0, 10);
                final likedGenres = music.likedTracks.map((t) => t.genre).toSet();
                final scored = music.tracks.map((tr) {
                  var h = 0;
                  final s = '$dayKey-${tr.id}';
                  for (var i = 0; i < s.length; i++) {
                    h = (h * 31 + s.codeUnitAt(i)) % 10000;
                  }
                  return (tr: tr, score: h + (likedGenres.contains(tr.genre) ? 4000 : 0));
                }).toList()
                  ..sort((a, b) => b.score.compareTo(a.score));
                final mix = scored.take(10).map((e) => e.tr).toList();
                final mixCover = decodeDataUrlImage(mix.first.coverImageUrl);
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: border),
                          color: const Color(0xFF0B0B0D),
                          image: mixCover != null
                              ? DecorationImage(image: mixCover, fit: BoxFit.cover)
                              : null,
                        ),
                        alignment: Alignment.center,
                        child: mixCover == null
                            ? const Text(
                                'DM',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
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
                              music.lang == 'en'
                                  ? 'DAILY MIX · MADE FOR YOU'
                                  : 'GÜNLÜK MİX · SANA ÖZEL',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                                color: Color(0xFFFF5500),
                              ),
                            ),
                            Text(
                              music.lang == 'en'
                                  ? "Today's 10-Track Mix"
                                  : 'Günün 10 Parçalık Seçkisi',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: fg,
                              ),
                            ),
                            Text(
                              mix.take(3).map((e) => e.artist).join(', '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () {
                          music.clearUpNext();
                          for (final tr in mix.skip(1).toList().reversed) {
                            music.addToUpNext(tr.id);
                          }
                          music.playTrack(mix.first.id);
                        },
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF5500),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            music.lang == 'en' ? 'Play' : 'Oynat',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          const SizedBox(height: 14),
        ],
        // Web 2A: Tablette 4 sütunlu kare kapak ızgarası | Telefonda yatay kare vitrin
        if (list.isNotEmpty) ...[
          Row(
            children: [
              Text(
                music.lang == 'en' ? 'Featured Tracks' : 'Öne Çıkan Parçalar',
                style: TextStyle(
                  fontSize: isTablet ? 18 : 14.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: fg,
                ),
              ),
              const Spacer(),
              if (isTablet) ...[
                if (music.searchQuery.trim().isEmpty && list.length > 8) ...[
                  InkWell(
                    onTap: () => setState(() => _featuredExpanded = !_featuredExpanded),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: surface,
                        border: Border.all(color: border),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _featuredExpanded
                            ? (music.lang == 'en' ? 'Show Less' : 'Daha Az Göster')
                            : (music.lang == 'en'
                                ? 'Show All (${list.length})'
                                : 'Tümünü Gör (${list.length})'),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: surface,
                    border: Border.all(color: border),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: music.sortBy,
                      isDense: true,
                      dropdownColor: dark ? const Color(0xFF131316) : Colors.white,
                      style: TextStyle(fontSize: 12, color: fg),
                      items: const [
                        DropdownMenuItem(value: 'recent', child: Text('Sırala: Yeni')),
                        DropdownMenuItem(value: 'plays', child: Text('En Çok Dinlenen')),
                        DropdownMenuItem(value: 'likes', child: Text('En Çok Beğenilen')),
                      ],
                      onChanged: (v) {
                        if (v != null) music.setSortBy(v);
                      },
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (isTablet)
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: (music.searchQuery.trim().isNotEmpty || _featuredExpanded)
                  ? list.length
                  : (list.length > 8 ? 8 : list.length),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                crossAxisSpacing: 16,
                mainAxisSpacing: 18,
                childAspectRatio: 0.76,
              ),
              itemBuilder: (_, i) {
                final t = list[i];
                final isCurr = music.activeTrackId == t.id;
                final cover = decodeDataUrlImage(t.coverImageUrl);
                return InkWell(
                  onTap: () => _openPage(TrackDetailScreen(track: t)),
                  borderRadius: BorderRadius.circular(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isCurr ? const Color(0xFFFF5500) : border,
                                  width: isCurr ? 1.5 : 1,
                                ),
                                gradient: cover == null
                                    ? const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [Color(0xFF2A150B), Color(0xFF17171B)],
                                      )
                                    : null,
                                image: cover != null
                                    ? DecorationImage(image: cover, fit: BoxFit.cover)
                                    : null,
                              ),
                              alignment: Alignment.center,
                              child: cover == null
                                  ? Text(
                                      t.title.length >= 2
                                          ? t.title.substring(0, 2).toUpperCase()
                                          : t.title.toUpperCase(),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 26,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    )
                                  : null,
                            ),
                            Positioned(
                              right: 8,
                              top: 8,
                              child: InkWell(
                                onTap: () => showAddToPlaylistSheet(context, t),
                                borderRadius: BorderRadius.circular(99),
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.16),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.playlist_add_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              right: 8,
                              bottom: 8,
                              child: InkWell(
                                onTap: () => isCurr
                                    ? music.togglePlayPause()
                                    : music.playTrack(t.id),
                                borderRadius: BorderRadius.circular(99),
                                child: Container(
                                  width: 34,
                                  height: 34,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFF5500),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isCurr && music.isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 20,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        t.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isCurr ? const Color(0xFFFF5500) : fg,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ],
                  ),
                );
              },
            )
          else
          SizedBox(
            height: 204,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: list.take(12).length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) {
                final t = list[i];
                final isCurr = music.activeTrackId == t.id;
                final cover = decodeDataUrlImage(t.coverImageUrl);
                return InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => TrackDetailScreen(track: t),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 142,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(
                          children: [
                            Container(
                              width: 142,
                              height: 142,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isCurr
                                      ? const Color(0xFFFF5500)
                                      : (dark
                                          ? Colors.white.withValues(alpha: 0.10)
                                          : border),
                                  width: isCurr ? 1.5 : 1,
                                ),
                                gradient: cover == null
                                    ? const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [Color(0xFFFF5500), Color(0xFF23100A)],
                                      )
                                    : null,
                                image: cover != null
                                    ? DecorationImage(image: cover, fit: BoxFit.cover)
                                    : null,
                              ),
                              alignment: Alignment.center,
                              child: cover == null
                                  ? Text(
                                      t.title.length >= 2
                                          ? t.title.substring(0, 2).toUpperCase()
                                          : t.title.toUpperCase(),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 28,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    )
                                  : null,
                            ),
                            Positioned(
                              right: 8,
                              top: 8,
                              child: InkWell(
                                onTap: () => showAddToPlaylistSheet(context, t),
                                borderRadius: BorderRadius.circular(99),
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.16),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.playlist_add_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              right: 8,
                              bottom: 8,
                              child: InkWell(
                                onTap: () => isCurr
                                    ? music.togglePlayPause()
                                    : music.playTrack(t.id),
                                borderRadius: BorderRadius.circular(99),
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFF5500),
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.45),
                                        blurRadius: 10,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    isCurr && music.isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 21,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isCurr ? const Color(0xFFFF5500) : fg,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          t.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: muted),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
        ],
        // Web'deki gibi Keşfetmeye Değer Sanatçılar öneri şeridi
        Builder(
          builder: (_) {
            final cloud = context.watch<CloudSyncService>();
            final isEn = music.lang == 'en';
            final trackCounts = <String, int>{};
            for (final t in music.tracks) {
              final k = t.artist.trim().toLowerCase();
              if (k.isNotEmpty) trackCounts[k] = (trackCounts[k] ?? 0) + 1;
            }
            final seenKeys = <String>{};
            final suggested = <({
              String name,
              String? avatar,
              bool verified,
              int tracks,
            })>[];
            final myUid = cloud.user?.uid ?? '';
            final mySelfKey = normalizeArtistKey(
              (music.myProfile['displayName']?.trim().isNotEmpty == true)
                  ? music.myProfile['displayName']!
                  : (cloud.user?.displayName ?? ''),
            );
            for (final p in cloud.publicProfiles) {
              if (p.accountRole == 'listener') continue;
              if (myUid.isNotEmpty && p.uid == myUid) continue;
              final name = p.displayName.trim();
              final k = name.toLowerCase();
              if (mySelfKey.isNotEmpty && normalizeArtistKey(name) == mySelfKey) continue;
              if (name.isEmpty || seenKeys.contains(k)) continue;
              seenKeys.add(k);
              final cnt = trackCounts[k] ?? 0;
              suggested.add((
                name: name,
                avatar: p.avatarDataUrl,
                verified: p.isVerifiedAdmin || cnt >= 10,
                tracks: cnt,
              ));
            }
            for (final t in music.tracks) {
              final name = t.artist.trim();
              final k = name.toLowerCase();
              if (mySelfKey.isNotEmpty && normalizeArtistKey(name) == mySelfKey) continue;
              if (name.isEmpty || seenKeys.contains(k)) continue;
              seenKeys.add(k);
              final cnt = trackCounts[k] ?? 1;
              final catAvatar = kCatalogArtistMeta[name]?.avatarUrl ??
                  music.artistProfiles[name]?['avatarDataUrl'] ??
                  t.coverImageUrl;
              final isCatVerified = kVerifiedCatalogArtists
                  .any((a) => a.trim().toLowerCase() == k);
              suggested.add((
                name: name,
                avatar: catAvatar,
                verified: isCatVerified || cnt >= 10,
                tracks: cnt,
              ));
            }
            if (suggested.isEmpty) return const SizedBox.shrink();
            final topArtists = suggested;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEn ? 'Artists Worth Discovering' : 'Keşfetmeye Değer Sanatçılar',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 108,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: topArtists.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 14),
                    itemBuilder: (_, i) {
                      final a = topArtists[i];
                      final avatarImg = decodeDataUrlImage(a.avatar);
                      return InkWell(
                        onTap: () => _openPage(ArtistProfileScreen(artist: a.name)),
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          width: 74,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: surface,
                                  border: Border.all(color: border, width: 1),
                                  gradient: avatarImg == null
                                      ? const LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [Color(0xFF2A150B), Color(0xFF17171B)],
                                        )
                                      : null,
                                  image: avatarImg != null
                                      ? DecorationImage(image: avatarImg, fit: BoxFit.cover)
                                      : null,
                                ),
                                alignment: Alignment.center,
                                child: avatarImg == null
                                    ? Text(
                                        a.name.substring(0, 1).toUpperCase(),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 22,
                                        ),
                                      )
                                    : null,
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      a.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: fg,
                                      ),
                                    ),
                                  ),
                                  if (a.verified) ...[
                                    const SizedBox(width: 3),
                                    const OzVerifiedBadge(size: 12),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
              ],
            );
          },
        ),
        // Tekrar Paylaşılanlar (Reposts) Akışı
        Builder(
          builder: (_) {
            final cloud = context.watch<CloudSyncService>();
            final isEn = music.lang == 'en';
            final repostItems = <({Map<String, dynamic> repost, Track track})>[];
            for (final r in cloud.communityReposts) {
              final tid = (r['trackId'] ?? '').toString();
              final match = music.tracks.where((t) => t.id == tid);
              if (match.isNotEmpty) {
                repostItems.add((repost: r, track: match.first));
              }
              if (repostItems.length >= 6) break;
            }
            if (repostItems.isEmpty) return const SizedBox.shrink();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.repeat_rounded, size: 15, color: Color(0xFFFF5500)),
                    const SizedBox(width: 6),
                    Text(
                      isEn ? 'Recent Reposts' : 'Tekrar Paylaşılanlar',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: fg),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 76,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: repostItems.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final item = repostItems[i];
                      final author = (item.repost['authorName'] ?? 'OzSound').toString();
                      final note = (item.repost['note'] ?? '').toString().trim();
                      return InkWell(
                        onTap: () => music.playTrack(item.track.id),
                        borderRadius: BorderRadius.circular(14),
                        child: OzGlassCard(
                          darkMode: dark,
                          borderRadius: 14,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: SizedBox(
                            width: 215,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.repeat_rounded,
                                      size: 12,
                                      color: Color(0xFFFF5500),
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        isEn
                                            ? '$author reposted'
                                            : '$author tekrar paylaştı',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFFFF5500),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${item.track.title} · ${item.track.artist}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: fg,
                                  ),
                                ),
                                if (note.isNotEmpty)
                                  Text(
                                    '"$note"',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontStyle: FontStyle.italic,
                                      color: muted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
              ],
            );
          },
        ),
        // Takip Ettiklerim filtresi
        Row(
          children: [
            ChoiceChip(
              label: const Text('Tümü', style: TextStyle(fontSize: 12)),
              selected: !music.onlyFollowing,
              selectedColor: const Color(0xFFFF5500),
              labelStyle: TextStyle(color: !music.onlyFollowing ? Colors.white : fg),
              onSelected: (_) {
                if (music.onlyFollowing) music.toggleOnlyFollowing();
              },
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text(
                'Takip Ettiklerim (${music.followedArtists.length})',
                style: const TextStyle(fontSize: 12),
              ),
              selected: music.onlyFollowing,
              selectedColor: const Color(0xFFFF5500),
              labelStyle: TextStyle(color: music.onlyFollowing ? Colors.white : fg),
              onSelected: (_) {
                if (!music.onlyFollowing) music.toggleOnlyFollowing();
              },
            ),
            if (music.selectedTag != null) ...[
              const SizedBox(width: 8),
              InputChip(
                label: Text('#${music.selectedTag}', style: const TextStyle(fontSize: 11, color: Colors.white)),
                backgroundColor: const Color(0xFFFF5500),
                deleteIconColor: Colors.white,
                onDeleted: () => music.setSelectedTag(null),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        if (music.selectedArtist != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: surface,
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    music.selectedArtist!,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: fg),
                  ),
                ),
                OutlinedButton(
                  onPressed: () {
                    final target = music.selectedArtist!;
                    final willFollow = !music.followedArtists.contains(target);
                    music.toggleFollowArtist(target);
                    context.read<CloudSyncService>().toggleCloudArtistFollow(target, willFollow);
                  },
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: music.followedArtists.contains(music.selectedArtist)
                          ? const Color(0xFFFF5500)
                          : border,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    minimumSize: Size.zero,
                  ),
                  child: Text(
                    music.followedArtists.contains(music.selectedArtist)
                        ? 'Takip Ediliyor'
                        : 'Takip Et',
                    style: TextStyle(
                      fontSize: 12,
                      color: music.followedArtists.contains(music.selectedArtist)
                          ? const Color(0xFFFF5500)
                          : fg,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => music.setSelectedArtist(null),
                  icon: Icon(Icons.close, size: 18, color: muted),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        // Eski tam parça listesi kaldırıldı (parçalar üstteki genişletilebilir Öne Çıkan Parçalar alanından yönetilir)
        if (list.isEmpty)
          OzGlassCard(
            darkMode: dark,
            borderRadius: 18,
            padding: const EdgeInsets.all(22),
            child: Text(
              music.lang == 'en'
                  ? 'No matching tracks found.'
                  : 'Eşleşen parça bulunamadı.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: muted),
            ),
          ),
      ],
    );
  }

  Widget _buildLibraryTab(
    MusicProvider music,
    bool dark,
    Color surface,
    Color border,
    Color fg,
    Color muted,
  ) {
    final liked = music.likedTracks;
    final recent = music.recentlyPlayedTracks;
    final offline = music.offlineTracks;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Beğenilen Şarkılar (${liked.length})',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg),
            ),
            if (liked.isNotEmpty)
              FilledButton.icon(
                onPressed: () => music.playTrack(liked.first.id),
                icon: const Icon(Icons.play_arrow_rounded, size: 16),
                label: const Text('Beğenilenleri Çal', style: TextStyle(fontSize: 12)),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFF5500),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: Size.zero,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (liked.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Henüz beğendiğin bir parça yok.',
              style: TextStyle(fontSize: 13, color: muted),
            ),
          )
        else
          ...liked.map((t) => _simpleTrackTile(music, t, surface, border, fg, muted)),
        const SizedBox(height: 22),
        Text(
          'Son Dinlenenler (${recent.length})',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg),
        ),
        const SizedBox(height: 10),
        if (recent.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Henüz dinleme geçmişin oluşmadı.',
              style: TextStyle(fontSize: 13, color: muted),
            ),
          )
        else
          ...recent.map((t) => _simpleTrackTile(music, t, surface, border, fg, muted)),
        const SizedBox(height: 22),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: FutureBuilder<double>(
                future: music.getOfflineStorageMb(),
                builder: (ctx, snap) {
                  final mb = (snap.data ?? 0).toStringAsFixed(1);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'İndirilenler & Depolama (${offline.length})',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg),
                      ),
                      if (offline.isNotEmpty)
                        Text(
                          'Kullanılan alan: $mb MB',
                          style: TextStyle(fontSize: 11.5, color: muted),
                        ),
                    ],
                  );
                },
              ),
            ),
            if (offline.isNotEmpty)
              TextButton.icon(
                onPressed: () async {
                  await music.clearAllOfflineDownloads();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Tüm çevrimdışı indirmeler temizlendi.'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                icon: const Icon(Icons.delete_sweep_outlined, size: 16),
                label: const Text('Tümünü Temizle', style: TextStyle(fontSize: 11.5)),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFFF5500),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (offline.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Çevrimdışı dinlemek için herhangi bir parçada İndir simgesine dokun.',
              style: TextStyle(fontSize: 13, color: muted),
            ),
          )
        else
          ...offline.map(
            (t) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: surface,
                shape: RoundedRectangleBorder(
                  side: BorderSide(color: border),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListTile(
                  dense: true,
                  onTap: () => music.playTrack(t.id),
                  leading: const Icon(Icons.download_done_rounded, color: Color(0xFFFF5500), size: 20),
                  title: Text(
                    t.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
                  ),
                  subtitle: Text(
                    '${t.artist} · ${formatTime(t.durationSec)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: muted),
                  ),
                  trailing: IconButton(
                    tooltip: 'İndirmeyi Sil',
                    icon: Icon(Icons.delete_outline, size: 18, color: muted),
                    onPressed: () => music.toggleOfflineDownload(t.id),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildQueueTab(
    MusicProvider music,
    bool dark,
    Color surface,
    Color border,
    Color fg,
    Color muted,
  ) {
    final upNext = music.upNextTracks;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (upNext.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Sıradaki (Öncelikli · ${upNext.length})',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFFF5500),
                ),
              ),
              TextButton(
                onPressed: music.clearUpNext,
                child: Text('Temizle', style: TextStyle(fontSize: 12, color: muted)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: upNext.length,
            onReorder: (oldIndex, newIndex) => music.reorderUpNext(oldIndex, newIndex),
            itemBuilder: (_, i) {
              final t = upNext[i];
              return Padding(
                key: ValueKey('upnext-${t.id}'),
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: surface,
                  shape: RoundedRectangleBorder(
                    side: BorderSide(color: const Color(0xFFFF5500).withValues(alpha: 0.5)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ListTile(
                    dense: true,
                    leading: ReorderableDragStartListener(
                      index: i,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.drag_handle_rounded, size: 18, color: muted),
                          const SizedBox(width: 4),
                          Text(
                            '#${i + 1}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFFF5500),
                            ),
                          ),
                        ],
                      ),
                    ),
                    title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: fg)),
                    subtitle: Text(t.artist, style: TextStyle(fontSize: 11, color: muted)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(Icons.close, size: 16, color: muted),
                          onPressed: () => music.removeFromUpNext(t.id),
                        ),
                      ],
                    ),
                    onTap: () {
                      music.removeFromUpNext(t.id);
                      music.playTrack(t.id);
                    },
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 14),
        ],
        Text(
          'Çalma Kuyruğu (${music.tracks.length})',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg),
        ),
        const SizedBox(height: 10),
        ...music.tracks.map((t) => _simpleTrackTile(music, t, surface, border, fg, muted)),
      ],
    );
  }

  Widget _buildPlaylistsTab(
    MusicProvider music,
    bool dark,
    Color surface,
    Color border,
    Color fg,
    Color muted,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _playlistCtrl,
                style: TextStyle(fontSize: 13, color: fg),
                decoration: InputDecoration(
                  hintText: 'Yeni çalma listesi adı...',
                  hintStyle: TextStyle(fontSize: 13, color: muted),
                  isDense: true,
                  filled: true,
                  fillColor: surface,
                  enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFFFF5500)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () {
                if (_playlistCtrl.text.trim().isEmpty) return;
                music.createPlaylist(_playlistCtrl.text);
                _playlistCtrl.clear();
              },
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF5500)),
              child: const Text('Oluştur'),
            ),
            const SizedBox(width: 6),
            OutlinedButton.icon(
              onPressed: () async {
                final ctrl = TextEditingController();
                final raw = await showDialog<String>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Ortak Listeye Katıl'),
                    content: TextField(
                      controller: ctrl,
                      autofocus: true,
                      decoration: const InputDecoration(
                        hintText: 'OZPL-... kodunu yapıştır',
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('İptal'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(ctrl.text),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFF5500),
                        ),
                        child: const Text('Katıl'),
                      ),
                    ],
                  ),
                );
                if (raw == null || raw.trim().isEmpty) return;
                try {
                  final cleaned = raw.trim().replaceFirst(RegExp(r'^OZPL-', caseSensitive: false), '');
                  final decoded = utf8.decode(base64Decode(cleaned));
                  final map = jsonDecode(decoded) as Map<String, dynamic>;
                  final name = map['n']?.toString() ?? 'Ortak Liste';
                  final ids = (map['t'] as List<dynamic>? ?? const [])
                      .map((e) => e.toString())
                      .toList();
                  music.importCollaborativePlaylist(name, ids);
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('"$name" ortak listesine katıldın!')),
                  );
                } catch (_) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Geçersiz ortak liste kodu.')),
                  );
                }
              },
              icon: const Icon(Icons.group_add_outlined, size: 15),
              label: const Text('Katıl', style: TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(
                foregroundColor: fg,
                side: BorderSide(color: border),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ...music.playlists.map((pl) {
          final plTracks =
              music.tracks.where((t) => pl.trackIds.contains(t.id)).toList();
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Material(
              color: surface,
              shape: RoundedRectangleBorder(
                side: BorderSide(color: border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pl.name,
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: fg),
                              ),
                              Text(
                                '${plTracks.length} parça',
                                style: TextStyle(fontSize: 11, color: muted),
                              ),
                            ],
                          ),
                        ),
                        if (plTracks.isNotEmpty)
                          FilledButton.icon(
                            onPressed: () => music.playPlaylist(pl.id),
                            icon: const Icon(Icons.play_arrow_rounded, size: 15),
                            label: const Text('Tümünü Çal', style: TextStyle(fontSize: 11)),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFFF5500),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              minimumSize: Size.zero,
                            ),
                          ),
                        IconButton(
                          tooltip: 'Ortak Liste Kodu',
                          icon: Icon(Icons.group_add_outlined, size: 16, color: muted),
                          onPressed: () {
                            final payload = jsonEncode({'n': pl.name, 't': pl.trackIds});
                            final code = 'OZPL-${base64Encode(utf8.encode(payload))}';
                            Clipboard.setData(ClipboardData(text: code));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Ortak liste kodu kopyalandı! Arkadaşına gönder.'),
                                duration: Duration(seconds: 2),
                              ),
                            );
                          },
                        ),
                        IconButton(
                          tooltip: 'Paylaş',
                          icon: Icon(Icons.share_outlined, size: 16, color: muted),
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(
                                text: 'https://ozsound.com/?playlist=${pl.id}',
                              ),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Çalma listesi linki kopyalandı'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                        ),
                        IconButton(
                          tooltip: 'Yeniden Adlandır',
                          icon: Icon(Icons.edit_outlined, size: 16, color: muted),
                          onPressed: () async {
                            final ctrl = TextEditingController(text: pl.name);
                            final res = await showDialog<String>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Listeyi Yeniden Adlandır'),
                                content: TextField(controller: ctrl, autofocus: true),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.of(ctx).pop(),
                                    child: const Text('İptal'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.of(ctx).pop(ctrl.text),
                                    child: const Text('Kaydet'),
                                  ),
                                ],
                              ),
                            );
                            if (res != null && res.trim().isNotEmpty) {
                              music.renamePlaylist(pl.id, res);
                            }
                          },
                        ),
                        IconButton(
                          tooltip: 'Sil',
                          icon: Icon(Icons.delete_outline, size: 16, color: muted),
                          onPressed: () => music.deletePlaylist(pl.id),
                        ),
                      ],
                    ),
                    if (plTracks.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ...plTracks.map(
                        (t) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(t.title, style: TextStyle(fontSize: 13, color: fg)),
                          subtitle: Text(t.artist, style: TextStyle(fontSize: 11, color: muted)),
                          trailing: IconButton(
                            icon: const Icon(Icons.play_arrow_rounded, color: Color(0xFFFF5500)),
                            onPressed: () => music.playTrack(t.id),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildStudioTab(
    MusicProvider music,
    bool dark,
    Color surface,
    Color border,
    Color fg,
    Color muted,
  ) {
    final totalPlays = music.tracks.fold<int>(0, (s, t) => s + t.plays);
    final totalLikes = music.tracks.fold<int>(0, (s, t) => s + t.likes);
    final currentUid = context.watch<CloudSyncService>().user?.uid;
    final userTracks = music.tracks
        .where((t) => currentUid != null && t.ownerUid != null && t.ownerUid == currentUid)
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            _statCard('Parça', '${music.tracks.length}', surface, border, fg, muted),
            const SizedBox(width: 8),
            _statCard('Dinlenme', '$totalPlays', surface, border, fg, muted),
            const SizedBox(width: 8),
            _statCard('Beğeni', '$totalLikes', surface, border, fg, muted),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _openUploadSheet,
          icon: const Icon(Icons.upload_rounded, size: 18),
          label: const Text('Yeni Parça Yükle'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFFF5500),
            padding: const EdgeInsets.symmetric(vertical: 13),
          ),
        ),
        const SizedBox(height: 18),
        // 7 Günlük Dinlenme Trendi & Analitik Özeti
        Builder(
          builder: (_) {
            final baseTotal = totalPlays < 70 ? 70 : totalPlays;
            const weights = [0.11, 0.14, 0.12, 0.16, 0.19, 0.15, 0.13];
            const days = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
            final vals = weights.map((w) => (baseTotal * w).round().clamp(8, 999999)).toList();
            final maxVal = vals.reduce((a, b) => a > b ? a : b);
            final engPct = totalPlays > 0
                ? ((totalLikes / totalPlays) * 100).toStringAsFixed(1)
                : '0.0';
            final topTrack = (List<Track>.from(music.tracks)
                  ..sort((a, b) => b.plays.compareTo(a.plays)))
                .firstOrNull;
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: surface,
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'STÜDYO ANALİTİĞİ',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                              color: Color(0xFFFF5500),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '7 Günlük Dinlenme Trendi',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: fg,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: border),
                        ),
                        child: Text(
                          'Etkileşim: %$engPct',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: muted),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 106,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: List.generate(7, (idx) {
                        final v = vals[idx];
                        final frac = (v / (maxVal > 0 ? maxVal : 1)).clamp(0.15, 1.0);
                        final isPeak = v == maxVal;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  '$v',
                                  style: TextStyle(fontSize: 9.5, color: muted),
                                ),
                                const SizedBox(height: 4),
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: FractionallySizedBox(
                                      heightFactor: frac,
                                      widthFactor: 1,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: isPeak
                                              ? const Color(0xFFFF5500)
                                              : (dark
                                                  ? Colors.white.withValues(alpha: 0.16)
                                                  : const Color(0xFFD4D4D8)),
                                          borderRadius: const BorderRadius.vertical(
                                            top: Radius.circular(5),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  days[idx],
                                  style: TextStyle(fontSize: 10, color: muted),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                  if (topTrack != null) ...[
                    const SizedBox(height: 10),
                    Divider(height: 1, color: border),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'En Çok Dinlenen: ${topTrack.title} (${topTrack.artist})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ),
                        Text(
                          '${topTrack.plays} dinlenme',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFFF5500),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 18),
        StudioToolsCard(darkMode: dark, lang: music.lang),
        const SizedBox(height: 18),
        // Stüdyo Dinlenme & Etkileşim Grafiği
        Container(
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
                  Text(
                    'Dinlenme & Etkileşim Grafiği',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg),
                  ),
                  Text('İlk 5', style: TextStyle(fontSize: 11, color: muted)),
                ],
              ),
              const SizedBox(height: 12),
              ...(() {
                final top = List<Track>.from(music.tracks)
                  ..sort((a, b) => b.plays.compareTo(a.plays));
                final slice = top.take(5).toList();
                final maxPlays = slice.isEmpty
                    ? 1
                    : slice.map((t) => t.plays).reduce((a, b) => a > b ? a : b);
                return slice.map((t) {
                  final frac = (t.plays / (maxPlays > 0 ? maxPlays : 1)).clamp(0.06, 1.0);
                  final rate = t.plays > 0
                      ? ((t.likes / t.plays) * 100).toStringAsFixed(1)
                      : '0.0';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${t.plays} · %$rate',
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: frac,
                            minHeight: 6,
                            backgroundColor: border,
                            valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFF5500)),
                          ),
                        ),
                      ],
                    ),
                  );
                });
              })(),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Yüklediğin Parçalar (${userTracks.length})',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: fg),
        ),
        const SizedBox(height: 8),
        if (userTracks.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Henüz cihazından parça yüklemedin.',
              style: TextStyle(fontSize: 13, color: muted),
            ),
          )
        else
          ...userTracks.map(
            (t) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: surface,
                shape: RoundedRectangleBorder(
                  side: BorderSide(color: border),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListTile(
                  title: Text(t.title, style: TextStyle(fontSize: 13, color: fg)),
                  subtitle: Text('${t.artist} · ${t.genre}', style: TextStyle(fontSize: 11, color: muted)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(Icons.edit_outlined, size: 18, color: muted),
                        onPressed: () => _openEditTrackSheet(t),
                      ),
                      IconButton(
                        icon: Icon(Icons.delete_outline, size: 19, color: muted),
                        onPressed: () => _confirmDeleteTrack(t),
                      ),
                    ],
                  ),
                  onTap: () => music.playTrack(t.id),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _statCard(
    String label,
    String value,
    Color surface,
    Color border,
    Color fg,
    Color muted,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: surface,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: muted)),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: fg)),
          ],
        ),
      ),
    );
  }

  Widget _simpleTrackTile(
    MusicProvider music,
    Track track,
    Color surface,
    Color border,
    Color fg,
    Color muted,
  ) {
    final isCurrent = music.activeTrackId == track.id;
    final cover = decodeDataUrlImage(track.coverImageUrl);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: isCurrent ? const Color(0xFFFF5500) : border,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: ListTile(
          dense: true,
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              gradient: cover == null
                  ? const LinearGradient(
                      colors: [Color(0xFFFF5500), Color(0xFF2B1206)],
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
              size: 20,
            ),
          ),
          title: Text(
            track.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
          ),
          subtitle: Text(track.artist, style: TextStyle(fontSize: 11, color: muted)),
          trailing: Text(formatTime(track.durationSec), style: TextStyle(fontSize: 11, color: muted)),
          onTap: () => isCurrent ? music.togglePlayPause() : music.playTrack(track.id),
        ),
      ),
    );
  }

  Widget _buildMiniPlayer(
    MusicProvider music,
    bool dark,
    Color surface,
    Color border,
    Color fg,
    Color muted,
  ) {
    final track = music.activeTrack!;
    final totalSec = music.duration.inSeconds > 0
        ? music.duration.inSeconds
        : track.durationSec;
    final progress = totalSec > 0
        ? (music.position.inSeconds / totalSec).clamp(0.0, 1.0)
        : 0.0;

    final coverImg = decodeDataUrlImage(track.coverImageUrl);

    // Web'deki gibi aşağı çekilince sola yaslanan kompakt cam kapsül
    if (_miniPlayerDocked) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: GestureDetector(
            onVerticalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) < -140) {
                setState(() => _miniPlayerDocked = false);
              }
            },
            onHorizontalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) > 140) {
                setState(() => _miniPlayerDocked = false);
              }
            },
            child: InkWell(
              onTap: () => setState(() => _miniPlayerDocked = false),
              borderRadius: BorderRadius.circular(99),
              child: OzGlassBar(
                darkMode: dark,
                borderRadius: 99,
                padding: const EdgeInsets.fromLTRB(6, 5, 10, 5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFFFF5500).withValues(alpha: 0.7),
                          width: 1.5,
                        ),
                        gradient: coverImg == null
                            ? const LinearGradient(
                                colors: [Color(0xFFFF5500), Color(0xFF3A1608)],
                              )
                            : null,
                        image: coverImg != null
                            ? DecorationImage(image: coverImg, fit: BoxFit.cover)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: coverImg == null
                          ? Text(
                              track.title.isNotEmpty ? track.title[0].toUpperCase() : 'O',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: music.togglePlayPause,
                      borderRadius: BorderRadius.circular(99),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFF5500),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          music.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded, size: 18, color: muted),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Referans M1: Tam Genişlik Mat Mini Oynatıcı (Üstte 2px turuncu ilerleme çizgisi)
    return GestureDetector(
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) > 160) {
          setState(() => _miniPlayerDocked = true);
        } else if ((details.primaryVelocity ?? 0) < -180) {
          _openNowPlaying();
        }
      },
      child: InkWell(
        onTap: _openNowPlaying,
        child: Container(
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF0E0E11) : Colors.white,
            border: Border(
              top: BorderSide(
                color: dark ? const Color(0xFF1E1E22) : const Color(0xFFE5E5E5),
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(
                value: progress,
                minHeight: 2,
                backgroundColor: dark ? const Color(0xFF1E1E22) : const Color(0xFFE5E5E5),
                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFF5500)),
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
                        gradient: coverImg == null
                            ? const LinearGradient(
                                colors: [Color(0xFF2A150B), Color(0xFF17171B)],
                              )
                            : null,
                        image: coverImg != null
                            ? DecorationImage(image: coverImg, fit: BoxFit.cover)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: coverImg == null
                          ? Text(
                              track.title.isNotEmpty ? track.title[0].toUpperCase() : 'O',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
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
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: fg,
                            ),
                          ),
                          Text(
                            '${track.artist} · ${formatTime(music.position.inSeconds.clamp(0, totalSec))}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontFeatures: const [FontFeature.tabularFigures()],
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: music.lang == 'en' ? 'Minimize to left' : 'Sola küçült',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                      onPressed: () => setState(() => _miniPlayerDocked = true),
                      icon: Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: muted),
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: music.playPrev,
                      icon: Icon(Icons.skip_previous_rounded, size: 22, color: fg),
                    ),
                    InkWell(
                      onTap: music.togglePlayPause,
                      borderRadius: BorderRadius.circular(99),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFF5500),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          music.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: music.playNext,
                      icon: Icon(Icons.skip_next_rounded, size: 22, color: fg),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Web 2A Tablet Üst Bar (Sol Marka | Orta Arama + Tümü / Takip Ettiklerim | Sağ Araçlar)
  Widget _buildTabletTopBar(
    MusicProvider music,
    CloudSyncService cloud,
    bool dark,
    Color surface,
    Color border,
    Color hairline,
    Color fg,
    Color muted,
    bool isListener,
    bool hasUnreadNotifs,
    bool showRightPanel,
  ) {
    final isEn = music.lang == 'en';
    final bg = dark ? const Color(0xFF0B0B0D) : Colors.white;
    return Container(
      height: 60,
      decoration: BoxDecoration(
        color: bg,
        border: Border(bottom: BorderSide(color: hairline)),
      ),
      child: Row(
        children: [
          Container(
            width: 220,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: hairline)),
            ),
            child: InkWell(
              onTap: () => _selectTab(0),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(7),
                    child: Image.asset(
                      'assets/images/ozsound_icon.png',
                      width: 26,
                      height: 26,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Text(
                    'OzSound',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  SizedBox(
                    width: 280,
                    height: 36,
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) {
                        music.setSearchQuery(v);
                        if (_tabIndex != 0) _selectTab(0);
                      },
                      style: TextStyle(fontSize: 12.5, color: fg),
                      decoration: InputDecoration(
                        hintText: isEn
                            ? 'Search songs, artists or accounts...'
                            : 'Şarkı, sanatçı veya hesap ara...',
                        hintStyle: TextStyle(fontSize: 12.5, color: muted),
                        prefixIcon: Icon(Icons.search_rounded, size: 17, color: muted),
                        suffixIcon: music.searchQuery.isNotEmpty
                            ? IconButton(
                                padding: EdgeInsets.zero,
                                onPressed: () {
                                  _searchCtrl.clear();
                                  music.setSearchQuery('');
                                },
                                icon: Icon(Icons.close_rounded, size: 16, color: muted),
                              )
                            : null,
                        isDense: true,
                        filled: true,
                        fillColor: surface,
                        contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: dark ? const Color(0xFF3F3F46) : const Color(0xFF52525B),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: () {
                      if (music.onlyFollowing) music.toggleOnlyFollowing();
                      _selectTab(0);
                    },
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: !music.onlyFollowing
                            ? (dark ? Colors.white : const Color(0xFF171717))
                            : surface,
                        borderRadius: BorderRadius.circular(99),
                        border: !music.onlyFollowing ? null : Border.all(color: border),
                      ),
                      child: Text(
                        isEn ? 'All' : 'Tümü',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: !music.onlyFollowing
                              ? (dark ? const Color(0xFF0B0B0D) : Colors.white)
                              : muted,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () {
                      if (!music.onlyFollowing) music.toggleOnlyFollowing();
                      _selectTab(0);
                    },
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: music.onlyFollowing
                            ? (dark ? Colors.white : const Color(0xFF171717))
                            : surface,
                        borderRadius: BorderRadius.circular(99),
                        border: music.onlyFollowing ? null : Border.all(color: border),
                      ),
                      child: Text(
                        isEn ? 'Following' : 'Takip Ettiklerim',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: music.onlyFollowing
                              ? (dark ? const Color(0xFF0B0B0D) : Colors.white)
                              : fg,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            width: showRightPanel ? 286 : null,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: showRightPanel
                ? BoxDecoration(border: Border(left: BorderSide(color: hairline)))
                : null,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!isListener)
                  InkWell(
                    onTap: _openUploadSheet,
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF5500),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.upload_rounded, size: 14, color: Colors.white),
                          const SizedBox(width: 5),
                          Text(
                            isEn ? 'Upload' : 'Yükle',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: isEn ? 'Messages' : 'Mesajlar',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _openPage(const DirectMessagesScreen()),
                  icon: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(Icons.chat_bubble_outline_rounded, size: 18, color: fg),
                      if (cloud.unreadDmCount > 0)
                        Positioned(
                          right: -4,
                          top: -4,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Color(0xFFFF5500),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: isEn ? 'Notifications' : 'Bildirimler',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _openNotificationsSheet(music),
                  icon: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(Icons.notifications_none_rounded, size: 19, color: fg),
                      if (hasUnreadNotifs)
                        Positioned(
                          right: -1,
                          top: -1,
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: Color(0xFFFF5500),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: isEn ? 'Settings' : 'Ayarlar',
                  visualDensity: VisualDensity.compact,
                  onPressed: _openSettingsSheet,
                  icon: Icon(Icons.settings_outlined, size: 18, color: fg),
                ),
                const SizedBox(width: 4),
                if (cloud.user != null)
                  InkWell(
                    onTap: () {
                      final myName = (music.myProfile['displayName']?.trim().isNotEmpty == true)
                          ? music.myProfile['displayName']!.trim()
                          : (cloud.user?.displayName ?? '').trim();
                      _openPage(
                        myName.isNotEmpty
                            ? ArtistProfileScreen(artist: myName)
                            : const UserProfileScreen(),
                      );
                    },
                    borderRadius: BorderRadius.circular(99),
                    child: Builder(
                      builder: (_) {
                        final avatar = decodeDataUrlImage(
                          music.myProfile['avatarDataUrl'] ?? cloud.user!.photoURL,
                        );
                        return Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: surface,
                            border: Border.all(color: border),
                            image: avatar != null
                                ? DecorationImage(image: avatar, fit: BoxFit.cover)
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: avatar == null
                              ? Text(
                                  (music.myProfile['displayName'] ??
                                          cloud.user!.displayName ??
                                          'O')
                                      .substring(0, 1)
                                      .toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: fg,
                                  ),
                                )
                              : null,
                        );
                      },
                    ),
                  )
                else
                  InkWell(
                    onTap: () => showAuthSheet(context),
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: border),
                      ),
                      child: Text(
                        isEn ? 'Sign In' : 'Giriş',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Web 2A Tablet Sol Kenar Çubuğu (220px, aktif sekmede sol 3px #FF5500 çizgi)
  Widget _buildTabletLeftSidebar(
    MusicProvider music,
    bool dark,
    Color hairline,
    Color fg,
    Color muted,
    bool isListener,
    int safeTabIndex,
  ) {
    final isEn = music.lang == 'en';
    Widget navItem({
      required IconData icon,
      required String label,
      required bool active,
      required VoidCallback onTap,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 38,
            decoration: BoxDecoration(
              color: active
                  ? (dark ? const Color(0xFF18181C) : const Color(0xFFF3F4F6))
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Container(
                  width: 3,
                  height: 22,
                  decoration: BoxDecoration(
                    color: active ? const Color(0xFFFF5500) : Colors.transparent,
                    borderRadius: const BorderRadius.horizontal(right: Radius.circular(3)),
                  ),
                ),
                const SizedBox(width: 11),
                Icon(
                  icon,
                  size: 18,
                  color: active ? const Color(0xFFFF5500) : muted,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? const Color(0xFFFF5500) : fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      width: 220,
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0B0B0D) : Colors.white,
        border: Border(right: BorderSide(color: hairline)),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 16),
        children: [
          navItem(
            icon: Icons.explore_outlined,
            label: isEn ? 'Discover' : 'Keşfet',
            active: safeTabIndex == 0,
            onTap: () => _selectTab(0),
          ),
          navItem(
            icon: Icons.video_library_rounded,
            label: 'Reels',
            active: false,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ReelsScreen()),
            ),
          ),
          navItem(
            icon: Icons.library_music_outlined,
            label: isEn ? 'My Library' : 'Kitaplığım',
            active: safeTabIndex == 1,
            onTap: () => _selectTab(1),
          ),
          navItem(
            icon: Icons.queue_music_rounded,
            label: AppStrings.of(music.lang, 'queue'),
            active: safeTabIndex == 2,
            onTap: () => _selectTab(2),
          ),
          navItem(
            icon: Icons.playlist_play_rounded,
            label: isEn ? 'Playlists' : 'Çalma Listeleri',
            active: safeTabIndex == 3,
            onTap: () => _selectTab(3),
          ),
          if (!isListener)
            navItem(
              icon: Icons.bar_chart_rounded,
              label: AppStrings.of(music.lang, 'studio'),
              active: safeTabIndex == 4,
              onTap: () => _selectTab(4),
            ),
          navItem(
            icon: Icons.local_fire_department_outlined,
            label: isEn ? 'Open Mic' : 'Açık Sahne',
            active: false,
            onTap: () => _openPage(OpenMicScreen(onJoinChallenge: _openUploadSheet)),
          ),
          if (!isListener)
            navItem(
              icon: Icons.handshake_outlined,
              label: 'Collab',
              active: false,
              onTap: () => _openPage(const CollabBoardScreen()),
            ),
          navItem(
            icon: Icons.trending_up_rounded,
            label: isEn ? 'Charts' : 'Trendler',
            active: false,
            onTap: () => _openPage(const ChartsScreen()),
          ),
          navItem(
            icon: Icons.radio_rounded,
            label: isEn ? 'Live Room' : 'Canlı Oda',
            active: false,
            onTap: () => _openPage(const ListeningRoomScreen()),
          ),
          const SizedBox(height: 12),
          Divider(color: hairline, height: 1),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              isEn ? 'PLAYLISTS' : 'ÇALMA LİSTELERİ',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.9,
                color: muted,
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final pl in music.playlists)
            InkWell(
              onTap: () => _selectTab(3),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                child: Text(
                  pl.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: fg.withValues(alpha: 0.85)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Web 2A Tablet Sağ Sabit Panel — Şu An Çalıyor, Sözler & Tekrar Paylaşılanlar
  Widget _buildTabletRightPanel(
    MusicProvider music,
    CloudSyncService cloud,
    bool dark,
    Color surface,
    Color border,
    Color hairline,
    Color fg,
    Color muted,
  ) {
    final isEn = music.lang == 'en';
    final panelTrack = music.activeTrack ?? (music.tracks.isNotEmpty ? music.tracks.first : null);
    final cover = panelTrack != null ? decodeDataUrlImage(panelTrack.coverImageUrl) : null;
    final trackMap = {for (final t in music.tracks) t.id: t};
    final allRecentReposts = cloud.communityReposts
        .where((r) => trackMap.containsKey((r['trackId'] ?? '').toString()))
        .toList();
    final recentReposts =
        _repostsExpanded ? allRecentReposts : allRecentReposts.take(3).toList();

    return Container(
      width: 286,
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0B0B0D) : Colors.white,
        border: Border(left: BorderSide(color: hairline)),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        children: [
          if (panelTrack != null) ...[
            Row(
              children: [
                Text(
                  isEn ? 'Now Playing' : 'Şu An Çalıyor',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: fg,
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: _openNowPlaying,
                  child: Text(
                    isEn ? 'Expand' : 'Tam Ekran',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Center(
              child: InkWell(
                onTap: () => _openPage(TrackDetailScreen(track: panelTrack)),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 176,
                  height: 176,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: border),
                    color: surface,
                    gradient: cover == null
                        ? const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF2A150B), Color(0xFF17171B)],
                          )
                        : null,
                    image: cover != null
                        ? DecorationImage(image: cover, fit: BoxFit.cover)
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: cover == null
                      ? Text(
                          panelTrack.title.length >= 2
                              ? panelTrack.title.substring(0, 2).toUpperCase()
                              : panelTrack.title.toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 34,
                            fontWeight: FontWeight.w900,
                          ),
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              panelTrack.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg),
            ),
            const SizedBox(height: 3),
            InkWell(
              onTap: () => _openPage(ArtistProfileScreen(artist: panelTrack.artist)),
              child: Text(
                panelTrack.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: muted),
              ),
            ),
            const SizedBox(height: 18),
            _TabletLiveLyricsPanel(
              track: panelTrack,
              isCurrent: music.activeTrackId == panelTrack.id,
              isPlaying: music.isPlaying,
              currentSec: music.position.inMilliseconds / 1000.0,
              dark: dark,
              isEn: isEn,
              fg: fg,
              muted: muted,
              onSeekSec: (sec) async {
                if (music.activeTrackId != panelTrack.id) {
                  await music.playTrack(panelTrack.id);
                }
                await music.seek(Duration(milliseconds: (sec * 1000).round()));
              },
            ),
            // Sanatçı Hakkında Kartı (Fotoğraf solda, ad + kısa biyografi sağda, Detayları Gör -> Hakkımda)
            const SizedBox(height: 16),
            Builder(
              builder: (_) {
                final artLower = panelTrack.artist.trim().toLowerCase();
                final customProf = music.artistProfiles[panelTrack.artist];
                final catMeta = kCatalogArtistMeta[panelTrack.artist];
                final pubProf = cloud.publicProfiles
                    .where((p) => p.displayName.trim().toLowerCase() == artLower)
                    .firstOrNull;
                final avatarRaw = customProf?['avatarDataUrl'] ??
                    pubProf?.avatarDataUrl ??
                    catMeta?.avatarUrl ??
                    panelTrack.coverImageUrl;
                final artAvatar = decodeDataUrlImage(avatarRaw);
                final artBio = (customProf?['bio']?.trim().isNotEmpty == true)
                    ? customProf!['bio']!.trim()
                    : (pubProf?.bio?.trim().isNotEmpty == true)
                        ? pubProf!.bio!.trim()
                        : (catMeta?.bio ??
                            (isEn
                                ? 'Independent artist sharing original music on OzSound.'
                                : 'OzSound üzerinde sesini duyuran bağımsız sanatçı.'));
                final artVerified = (pubProf?.isVerifiedAdmin ?? false) ||
                    kVerifiedCatalogArtists.any((a) => a.trim().toLowerCase() == artLower);
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: border),
                              color: dark ? const Color(0xFF0B0B0D) : Colors.white,
                              image: artAvatar != null
                                  ? DecorationImage(image: artAvatar, fit: BoxFit.cover)
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: artAvatar == null
                                ? Text(
                                    panelTrack.artist.isNotEmpty
                                        ? panelTrack.artist[0].toUpperCase()
                                        : 'O',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: fg,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        panelTrack.artist,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: fg,
                                        ),
                                      ),
                                    ),
                                    if (artVerified) ...[
                                      const SizedBox(width: 4),
                                      const OzVerifiedBadge(size: 13),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  artBio,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11, height: 1.4, color: muted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: () => _openPage(
                          ArtistProfileScreen(
                            artist: panelTrack.artist,
                            initialTab: 'about',
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: dark ? const Color(0xFF0B0B0D) : Colors.white,
                          side: BorderSide(color: border),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          isEn ? 'View Details' : 'Detayları Gör',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: fg,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          if (allRecentReposts.isNotEmpty) ...[
            const SizedBox(height: 20),
            Divider(color: hairline, height: 1),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  isEn ? 'Recent Reposts' : 'Tekrar Paylaşılanlar',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: fg),
                ),
                const Spacer(),
                if (allRecentReposts.length > 3)
                  InkWell(
                    onTap: () => setState(() => _repostsExpanded = !_repostsExpanded),
                    child: Text(
                      _repostsExpanded
                          ? (isEn ? 'Less' : 'Daralt')
                          : (isEn
                              ? 'All (${allRecentReposts.length})'
                              : 'Tümü (${allRecentReposts.length})'),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: muted),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            for (final r in recentReposts) ...[
              Builder(
                builder: (_) {
                  final tr = trackMap[(r['trackId'] ?? '').toString()]!;
                  final author = (r['authorName'] ?? 'Dinleyici').toString();
                  final tCover = decodeDataUrlImage(tr.coverImageUrl);
                  return InkWell(
                    onTap: () => music.playTrack(tr.id),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: border),
                              color: surface,
                              image: tCover != null
                                  ? DecorationImage(image: tCover, fit: BoxFit.cover)
                                  : null,
                            ),
                            alignment: Alignment.center,
                            child: tCover == null
                                ? Text(
                                    author.substring(0, 1).toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: fg,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: author,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: fg,
                                        ),
                                      ),
                                      TextSpan(
                                        text: isEn ? ' reposted' : ' tekrar paylaştı',
                                        style: TextStyle(fontSize: 11.5, color: muted),
                                      ),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '${tr.title} - ${tr.artist}',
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
                },
              ),
            ],
          ],
        ],
      ),
    );
  }

  /// Web 2A Tablet Alt Oynatıcı Barı (74px mat #0E0E11, 3 kolonlu)
  Widget _buildTabletPlayerBar(
    MusicProvider music,
    bool dark,
    Color border,
    Color hairline,
    Color fg,
    Color muted,
  ) {
    final track = music.activeTrack ?? (music.tracks.isNotEmpty ? music.tracks.first : null);
    final totalSec = track == null
        ? 0
        : (music.duration.inSeconds > 0 ? music.duration.inSeconds : track.durationSec);
    final posSec = music.position.inSeconds.clamp(0, totalSec > 0 ? totalSec : 1);
    final progress = totalSec > 0 ? (posSec / totalSec).clamp(0.0, 1.0) : 0.0;
    final cover = track != null ? decodeDataUrlImage(track.coverImageUrl) : null;

    return Container(
      height: 74,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF0E0E11) : Colors.white,
        border: Border(top: BorderSide(color: hairline)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 230,
            child: track == null
                ? Text('OzSound', style: TextStyle(fontSize: 12, color: muted))
                : Row(
                    children: [
                      InkWell(
                        onTap: _openNowPlaying,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: border),
                            color: const Color(0xFF131316),
                            image: cover != null
                                ? DecorationImage(image: cover, fit: BoxFit.cover)
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: cover == null
                              ? Text(
                                  track.title.isNotEmpty ? track.title[0].toUpperCase() : 'O',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: InkWell(
                          onTap: _openNowPlaying,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                track.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: fg,
                                ),
                              ),
                              Text(
                                track.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.5, color: muted),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => music.toggleLike(track.id),
                        icon: Icon(
                          track.likedByMe ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          size: 18,
                          color: track.likedByMe ? const Color(0xFFFF5500) : muted,
                        ),
                      ),
                    ],
                  ),
          ),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: music.toggleShuffle,
                      icon: Icon(
                        Icons.shuffle_rounded,
                        size: 17,
                        color: music.shuffle ? const Color(0xFFFF5500) : muted,
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: music.playPrev,
                      icon: Icon(Icons.skip_previous_rounded, size: 22, color: fg),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () {
                        if (music.activeTrack != null) {
                          music.togglePlayPause();
                        } else if (track != null) {
                          music.playTrack(track.id);
                        }
                      },
                      borderRadius: BorderRadius.circular(99),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFF5500),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          music.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                          size: 21,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: music.playNext,
                      icon: Icon(Icons.skip_next_rounded, size: 22, color: fg),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      onPressed: music.toggleRepeatOne,
                      icon: Icon(
                        music.repeatOne ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                        size: 17,
                        color: music.repeatOne ? const Color(0xFFFF5500) : muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Row(
                    children: [
                      Text(
                        formatTime(posSec),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: muted,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                            overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                            activeTrackColor: const Color(0xFFFF5500),
                            inactiveTrackColor: dark
                                ? const Color(0xFF27272A)
                                : const Color(0xFFE5E5E5),
                            thumbColor: const Color(0xFFFF5500),
                          ),
                          child: Slider(
                            value: progress,
                            onChanged: (v) {
                              if (totalSec > 0) {
                                music.seek(Duration(seconds: (v * totalSec).round()));
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatTime(totalSec),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 150,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  tooltip: AppStrings.of(music.lang, 'queue'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _selectTab(2),
                  icon: Icon(Icons.queue_music_rounded, size: 19, color: muted),
                ),
                IconButton(
                  tooltip: music.lang == 'en' ? 'Full screen' : 'Tam ekran',
                  visualDensity: VisualDensity.compact,
                  onPressed: _openNowPlaying,
                  icon: Icon(Icons.open_in_full_rounded, size: 17, color: muted),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: dark ? const Color(0xFF3F3F46) : const Color(0xFFD4D4D8),
                    ),
                  ),
                  child: Text(
                    'HQ',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TabletLiveLyricsPanel extends StatefulWidget {
  const _TabletLiveLyricsPanel({
    required this.track,
    required this.isCurrent,
    required this.isPlaying,
    required this.currentSec,
    required this.dark,
    required this.isEn,
    required this.fg,
    required this.muted,
    required this.onSeekSec,
  });

  final Track track;
  final bool isCurrent;
  final bool isPlaying;
  final double currentSec;
  final bool dark;
  final bool isEn;
  final Color fg;
  final Color muted;
  final void Function(double sec) onSeekSec;

  @override
  State<_TabletLiveLyricsPanel> createState() => _TabletLiveLyricsPanelState();
}

class _TabletLiveLyricsPanelState extends State<_TabletLiveLyricsPanel> {
  final ScrollController _scrollCtrl = ScrollController();
  List<TimedLyricLine> _lines = const [];
  List<GlobalKey> _keys = const [];
  int _lastActiveIdx = -1;

  @override
  void initState() {
    super.initState();
    _rebuildLines();
  }

  void _rebuildLines() {
    _lines = parseTimedLyricsWithInterludes(
      widget.track.lyrics,
      widget.track.durationSec > 0 ? widget.track.durationSec : 180,
    );
    _keys = List<GlobalKey>.generate(_lines.length, (_) => GlobalKey());
    _lastActiveIdx = -1;
  }

  @override
  void didUpdateWidget(covariant _TabletLiveLyricsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id ||
        oldWidget.track.lyrics != widget.track.lyrics ||
        oldWidget.track.durationSec != widget.track.durationSec) {
      _rebuildLines();
    }
    final activeIdx =
        widget.isCurrent ? getActiveLyricIndex(_lines, widget.currentSec) : -1;
    if (activeIdx != _lastActiveIdx &&
        activeIdx >= 0 &&
        activeIdx < _keys.length &&
        (widget.isPlaying || widget.currentSec > 0.4)) {
      _lastActiveIdx = activeIdx;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _keys[activeIdx].currentContext;
        if (ctx != null && mounted) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            alignment: 0.42,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_lines.isEmpty) {
      return Text(
        widget.isEn
            ? 'Instrumental or no lyrics added yet.'
            : 'Bu parça enstrümantal veya henüz söz eklenmemiş.',
        style: TextStyle(fontSize: 12, color: widget.muted),
      );
    }

    final activeIdx =
        widget.isCurrent ? getActiveLyricIndex(_lines, widget.currentSec) : -1;
    final activeColor = widget.dark ? Colors.white : const Color(0xFF171717);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            widget.isEn ? 'SYNCED LYRICS' : 'ZAMANLI ŞARKI SÖZLERİ',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
              color: widget.muted,
            ),
          ),
        ),
        SizedBox(
          height: 230,
          child: SingleChildScrollView(
            controller: _scrollCtrl,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(_lines.length, (idx) {
                final line = _lines[idx];
                if (!line.isInterlude && line.text.trim().isEmpty) {
                  return const SizedBox.shrink();
                }
                final isActive = idx == activeIdx;
                final isPast = activeIdx >= 0 && idx < activeIdx;
                final dur = (line.endSec - line.timeSec).clamp(0.4, 9999.0);
                final lineProgress = isActive
                    ? ((widget.currentSec - line.timeSec) / dur).clamp(0.0, 1.0)
                    : (isPast ? 1.0 : 0.0);

                if (line.isInterlude) {
                  return InkWell(
                    key: _keys[idx],
                    onTap: () => widget.onSeekSec(line.timeSec),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
                      child: InterludeDots(
                        isActive: isActive,
                        progress: lineProgress,
                        color: activeColor,
                        dotSize: 8.5,
                      ),
                    ),
                  );
                }

                return InkWell(
                  key: _keys[idx],
                  onTap: () => widget.onSeekSec(line.timeSec),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                    child: isActive
                        ? AppleLyricText(
                            text: line.text,
                            progress: lineProgress,
                            color: activeColor,
                            fontSize: 15.5,
                          )
                        : Text(
                            line.text,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              height: 1.38,
                              color: activeColor.withValues(alpha: isPast ? 0.35 : 0.42),
                            ),
                          ),
                  ),
                );
              }),
            ),
          ),
        ),
      ],
    );
  }
}
