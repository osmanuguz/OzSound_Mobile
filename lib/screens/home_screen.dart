import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';
import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../widgets/auth_sheet.dart';
import '../widgets/oz_glass.dart';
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
  final _playlistCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();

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
        backgroundColor: dark ? const Color(0xFF14141A) : Colors.white,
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
    });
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
    final surface = dark ? const Color(0xFF141414) : Colors.white;
    final border = dark ? const Color(0xFF262626) : const Color(0xFFE5E5E5);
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
        final bg = dark ? const Color(0xFF121212) : Colors.white;
        final border = dark ? const Color(0xFF262626) : const Color(0xFFE5E5E5);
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
        ? Colors.white.withValues(alpha: 0.045)
        : Colors.white.withValues(alpha: 0.88);
    final border = dark
        ? Colors.white.withValues(alpha: 0.10)
        : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B6B6B);

    final isListener = cloud.user != null && !cloud.isAdmin && music.isListenerAccount;
    final safeTabIndex = (isListener && _tabIndex >= 4) ? 0 : _tabIndex;
    final hasUnreadNotifs =
        music.tracks.fold<int>(0, (s, t) => s + t.comments.length) > _seenNotifCount;

    return OzAmbientBackground(
      darkMode: dark,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // YÜZEN CAM ÜST BAR (Web mobil görünümü: sade + açılır menü)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                child: OzGlassBar(
                  darkMode: dark,
                  borderRadius: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                          fontSize: 17,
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
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const UserProfileScreen(),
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
                      // Web'deki gibi Açılır Menü (☰)
                      PopupMenuButton<String>(
                        tooltip: music.lang == 'en' ? 'Menu' : 'Menü',
                        color: dark ? const Color(0xFF14141A) : Colors.white,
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
              ),

              Expanded(
                child: IndexedStack(
                  index: safeTabIndex,
                  children: [
                    _buildDiscoverTab(music, dark, surface, border, fg, muted),
                    _buildLibraryTab(music, dark, surface, border, fg, muted),
                    _buildQueueTab(music, dark, surface, border, fg, muted),
                    _buildPlaylistsTab(music, dark, surface, border, fg, muted),
                    if (!isListener)
                      _buildStudioTab(music, dark, surface, border, fg, muted),
                  ],
                ),
              ),
              if (music.activeTrack != null)
                _buildMiniPlayer(music, dark, surface, border, fg, muted),
            ],
          ),
        ),
        // YÜZEN CAM ALT BAR (Keşfet, Kütüphane, Kuyruk, Listeler, Stüdyo)
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
            child: OzGlassBar(
              darkMode: dark,
              borderRadius: 22,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                    icon: const Icon(Icons.explore_outlined, size: 20),
                    activeIcon: const Icon(Icons.explore_rounded, size: 21),
                    label: AppStrings.of(music.lang, 'discover'),
                  ),
                  BottomNavigationBarItem(
                    icon: const Icon(Icons.favorite_border, size: 20),
                    activeIcon: const Icon(Icons.favorite_rounded, size: 21),
                    label: AppStrings.of(music.lang, 'library'),
                  ),
                  BottomNavigationBarItem(
                    icon: const Icon(Icons.queue_music_rounded, size: 20),
                    label: AppStrings.of(music.lang, 'queue'),
                  ),
                  BottomNavigationBarItem(
                    icon: const Icon(Icons.library_music_outlined, size: 20),
                    activeIcon: const Icon(Icons.library_music_rounded, size: 21),
                    label: AppStrings.of(music.lang, 'playlists'),
                  ),
                  if (!isListener)
                    BottomNavigationBarItem(
                      icon: const Icon(Icons.bar_chart_rounded, size: 20),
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
    Color muted,
  ) {
    final list = music.filteredTracks;
    final heroTrack = music.activeTrack ?? (music.tracks.isNotEmpty ? music.tracks.first : null);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Option A: Sahne Işığı & Koyu Cam Hero Vitrini
        if (heroTrack != null && music.searchQuery.trim().isEmpty && music.selectedArtist == null) ...[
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
                        Color(0xFF141418),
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
        // Arama + Temizleme + Sıralama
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
                  dropdownColor: dark ? const Color(0xFF14141A) : Colors.white,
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
                                  const Icon(
                                    Icons.verified_rounded,
                                    size: 13,
                                    color: Color(0xFFFF5500),
                                  ),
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
        // KONSEPT C — EDİTORYAL KARE KAPAK VİTRİNİ (Basınca Sinematik Parça Detayı açılır)
        if (list.isNotEmpty) ...[
          Row(
            children: [
              const Icon(Icons.album_rounded, size: 15, color: Color(0xFFFF5500)),
              const SizedBox(width: 6),
              Text(
                music.lang == 'en' ? 'Featured Releases' : 'Öne Çıkan Parçalar',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: fg),
              ),
            ],
          ),
          const SizedBox(height: 10),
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
            for (final p in cloud.publicProfiles) {
              if (p.accountRole == 'listener') continue;
              final name = p.displayName.trim();
              final k = name.toLowerCase();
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
              if (name.isEmpty || seenKeys.contains(k)) continue;
              seenKeys.add(k);
              final cnt = trackCounts[k] ?? 1;
              suggested.add((
                name: name,
                avatar: null,
                verified: cnt >= 10,
                tracks: cnt,
              ));
            }
            if (suggested.isEmpty) return const SizedBox.shrink();
            final topArtists = suggested.take(10).toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.auto_awesome_rounded, size: 15, color: Color(0xFFFF5500)),
                    const SizedBox(width: 6),
                    Text(
                      isEn ? 'Artists Worth Discovering' : 'Keşfetmeye Değer Sanatçılar',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: fg,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 118,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: topArtists.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final a = topArtists[i];
                      final isFollowing = music.followedArtists.contains(a.name);
                      final avatarImg = decodeDataUrlImage(a.avatar);
                      return InkWell(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ArtistProfileScreen(artist: a.name),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: OzGlassCard(
                          darkMode: dark,
                          borderRadius: 16,
                          padding: const EdgeInsets.all(10),
                          child: SizedBox(
                            width: 132,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: avatarImg == null
                                            ? const LinearGradient(
                                                colors: [Color(0xFFFF5500), Color(0xFFFF8C42)],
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
                                                fontSize: 14,
                                              ),
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  a.name,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: fg,
                                                  ),
                                                ),
                                              ),
                                              if (a.verified) ...[
                                                const SizedBox(width: 3),
                                                const Icon(
                                                  Icons.verified_rounded,
                                                  size: 13,
                                                  color: Color(0xFFFF5500),
                                                ),
                                              ],
                                            ],
                                          ),
                                          Text(
                                            '${a.tracks} ${isEn ? 'tracks' : 'parça'}',
                                            style: TextStyle(fontSize: 10.5, color: muted),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                SizedBox(
                                  width: double.infinity,
                                  height: 28,
                                  child: OutlinedButton(
                                    onPressed: () => music.toggleFollowArtist(a.name),
                                    style: OutlinedButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      backgroundColor: isFollowing
                                          ? const Color(0xFFFF5500).withValues(alpha: 0.16)
                                          : Colors.transparent,
                                      side: BorderSide(
                                        color: isFollowing
                                            ? const Color(0xFFFF5500)
                                            : border,
                                      ),
                                      shape: const StadiumBorder(),
                                    ),
                                    child: Text(
                                      isFollowing
                                          ? (isEn ? 'Following' : 'Takip Ediliyor')
                                          : (isEn ? 'Follow' : 'Takip Et'),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: isFollowing ? const Color(0xFFFF5500) : fg,
                                      ),
                                    ),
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
                  onPressed: () => music.toggleFollowArtist(music.selectedArtist!),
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
        // Parça listesi
        ...List.generate(list.length, (idx) {
          final track = list[idx];
          final isCurrent = music.activeTrackId == track.id;
          final totalSec = isCurrent && music.duration.inSeconds > 0
              ? music.duration.inSeconds
              : track.durationSec;
          final progress = isCurrent && totalSec > 0
              ? (music.position.inSeconds / totalSec).clamp(0.0, 1.0)
              : 0.0;
          final matchedLyric = MusicProvider.findMatchingLyricLine(
            track.lyrics,
            music.searchQuery,
          );

          final trackCover = decodeDataUrlImage(track.coverImageUrl);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: OzGlassCard(
              darkMode: dark,
              borderRadius: 18,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (matchedLyric != null) ...[
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF5500).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color(0xFFFF5500).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        '♪ "$matchedLyric"',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                          color: Color(0xFFFF5500),
                        ),
                      ),
                    ),
                  ],
                  Row(
                    children: [
                      if (music.sortBy != 'recent')
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(
                            '#${idx + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: idx < 3 ? const Color(0xFFFF5500) : muted,
                            ),
                          ),
                        ),
                      InkWell(
                        onTap: () {
                          if (isCurrent) {
                            music.togglePlayPause();
                          } else {
                            music.playTrack(track.id);
                          }
                        },
                        borderRadius: BorderRadius.circular(13),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(13),
                            border: Border.all(
                              color: isCurrent
                                  ? const Color(0xFFFF5500)
                                  : (dark
                                      ? Colors.white.withValues(alpha: 0.14)
                                      : border),
                              width: isCurrent ? 1.6 : 1,
                            ),
                            gradient: trackCover == null
                                ? const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [Color(0xFFFF5500), Color(0xFF2B1206)],
                                  )
                                : null,
                            image: trackCover != null
                                ? DecorationImage(image: trackCover, fit: BoxFit.cover)
                                : null,
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: Colors.black.withValues(
                                alpha: isCurrent && music.isPlaying ? 0.35 : 0.24,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: isCurrent
                                    ? const Color(0xFFFF5500)
                                    : Colors.black.withValues(alpha: 0.55),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isCurrent && music.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 17,
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => TrackDetailScreen(track: track),
                                ),
                              );
                            },
                            child: Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: isCurrent ? const Color(0xFFFF5500) : fg,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ArtistProfileScreen(artist: track.artist),
                                ),
                              );
                            },
                            child: Text(
                              '${track.artist} · ${track.genre}${track.album != null ? ' · ${track.album}' : ''}',
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                          ),
                          if (track.tags.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Wrap(
                                spacing: 6,
                                children: track.tags
                                    .map(
                                      (tg) => InkWell(
                                        onTap: () => music.setSelectedTag(tg),
                                        child: Text(
                                          '#$tg',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: music.selectedTag == tg
                                                ? const Color(0xFFFF5500)
                                                : muted,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Text(
                      formatTime(track.durationSec),
                      style: TextStyle(fontSize: 11, color: muted),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                WaveformBars(
                  peaks: track.waveform,
                  progress: progress,
                  darkMode: dark,
                  height: 28,
                  onSeekFraction: (frac) async {
                    if (!isCurrent) {
                      await music.playTrack(track.id);
                    }
                    await music.seek(Duration(seconds: (frac * totalSec).round()));
                  },
                ),
                const SizedBox(height: 10),
                // Web tasarımı: cam hap aksiyon satırı + açılır Paylaş & Araçlar cam paneli
                Builder(
                  builder: (_) {
                    final toolsOpen = _expandedToolsTrackId == track.id;
                    final inUpNext = music.upNextIds.contains(track.id);
                    final isOffline = music.offlineTrackIds.contains(track.id);
                    final pillBg = dark
                        ? Colors.white.withValues(alpha: 0.045)
                        : Colors.white;
                    const accent = Color(0xFFFF5500);

                    Widget glassPill({
                      required VoidCallback onTap,
                      required IconData icon,
                      String? label,
                      bool active = false,
                      Color? iconColor,
                      Color? labelColor,
                    }) {
                      return InkWell(
                        onTap: onTap,
                        borderRadius: BorderRadius.circular(99),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: label != null ? 10 : 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: active ? accent.withValues(alpha: 0.16) : pillBg,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: active ? accent.withValues(alpha: 0.55) : border,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                icon,
                                size: 14,
                                color: iconColor ?? (active ? accent : muted),
                              ),
                              if (label != null) ...[
                                const SizedBox(width: 5),
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: labelColor ?? (active ? accent : fg),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            glassPill(
                              onTap: () => music.toggleLike(track.id),
                              icon: track.likedByMe
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              label: '${track.likes}',
                              active: track.likedByMe,
                            ),
                            const SizedBox(width: 6),
                            glassPill(
                              onTap: () => _openTrackDetails(track),
                              icon: Icons.chat_bubble_outline_rounded,
                              label: '${track.comments.length}',
                            ),
                            const SizedBox(width: 6),
                            glassPill(
                              onTap: () {
                                Clipboard.setData(
                                  ClipboardData(
                                    text: 'https://ozsound.com/?track=${Uri.encodeComponent(track.id)}',
                                  ),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Parça bağlantısı kopyalandı'),
                                    duration: Duration(seconds: 1),
                                  ),
                                );
                              },
                              icon: Icons.share_outlined,
                            ),
                            const SizedBox(width: 6),
                            glassPill(
                              onTap: () => setState(() {
                                _expandedToolsTrackId = toolsOpen ? null : track.id;
                              }),
                              icon: Icons.more_horiz_rounded,
                              active: toolsOpen,
                            ),
                            const Spacer(),
                            Text(
                              '${track.plays} ${music.lang == 'en' ? 'plays' : 'dinlenme'}',
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                          ],
                        ),
                        if (toolsOpen) ...[
                          const SizedBox(height: 10),
                          Builder(
                            builder: (_) {
                              final cloud = context.watch<CloudSyncService>();
                              final isEn = music.lang == 'en';
                              final myUid = cloud.user?.uid ?? '';
                              final trackReposts = cloud.communityReposts
                                  .where((r) => (r['trackId'] ?? '').toString() == track.id)
                                  .toList();
                              final iReposted = myUid.isNotEmpty &&
                                  trackReposts.any((r) => (r['uid'] ?? '').toString() == myUid);

                              Widget subTabBtn(String key, IconData icon, String text) {
                                final active = _expandedToolsSubTab == key;
                                return Expanded(
                                  child: InkWell(
                                    onTap: () => setState(() => _expandedToolsSubTab = key),
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 7),
                                      decoration: BoxDecoration(
                                        color: active
                                            ? accent.withValues(alpha: 0.18)
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: active
                                              ? accent.withValues(alpha: 0.5)
                                              : Colors.transparent,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(icon, size: 13, color: active ? accent : muted),
                                          const SizedBox(width: 4),
                                          Flexible(
                                            child: Text(
                                              text,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: active ? accent : fg,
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
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: dark
                                      ? Colors.white.withValues(alpha: 0.035)
                                      : const Color(0xFFF6F6F7),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        color: dark
                                            ? Colors.black.withValues(alpha: 0.28)
                                            : Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: border),
                                      ),
                                      child: Row(
                                        children: [
                                          subTabBtn(
                                            'lyrics',
                                            Icons.lyrics_outlined,
                                            isEn ? 'Lyrics' : 'Sözler',
                                          ),
                                          subTabBtn(
                                            'comments',
                                            Icons.chat_bubble_outline_rounded,
                                            '${isEn ? 'Comments' : 'Yorumlar'} (${track.comments.length})',
                                          ),
                                          subTabBtn(
                                            'tools',
                                            Icons.tune_rounded,
                                            isEn ? 'Tools' : 'Araçlar',
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    if (_expandedToolsSubTab == 'lyrics')
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(maxHeight: 190),
                                        child: SingleChildScrollView(
                                          child: Text(
                                            (track.lyrics ?? '').trim().isNotEmpty
                                                ? track.lyrics!.trim()
                                                : (isEn
                                                    ? 'This track is instrumental or has no lyrics yet.'
                                                    : 'Bu parça enstrümantal veya henüz şarkı sözü eklenmemiş.'),
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              height: 1.55,
                                              color: (track.lyrics ?? '').trim().isNotEmpty
                                                  ? fg
                                                  : muted,
                                            ),
                                          ),
                                        ),
                                      )
                                    else if (_expandedToolsSubTab == 'comments')
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          if (track.comments.isEmpty)
                                            Text(
                                              isEn
                                                  ? 'No comments yet.'
                                                  : 'Henüz yorum yok. İlk yorumu sen bırak.',
                                              style: TextStyle(fontSize: 12, color: muted),
                                            )
                                          else
                                            ...track.comments.take(3).map(
                                                  (c) => Padding(
                                                    padding: const EdgeInsets.only(bottom: 6),
                                                    child: Row(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Text(
                                                          formatTime(c.timestampSec),
                                                          style: const TextStyle(
                                                            fontSize: 10.5,
                                                            fontWeight: FontWeight.w700,
                                                            color: accent,
                                                          ),
                                                        ),
                                                        const SizedBox(width: 6),
                                                        Expanded(
                                                          child: Text(
                                                            '${c.author}: ${c.text}',
                                                            maxLines: 2,
                                                            overflow: TextOverflow.ellipsis,
                                                            style: TextStyle(
                                                              fontSize: 12,
                                                              color: fg,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                          const SizedBox(height: 6),
                                          Align(
                                            alignment: Alignment.centerRight,
                                            child: glassPill(
                                              onTap: () => _openTrackDetails(track),
                                              icon: Icons.edit_note_rounded,
                                              label: isEn
                                                  ? 'Write / View All'
                                                  : 'Yorum Yaz / Tümü',
                                              active: true,
                                            ),
                                          ),
                                        ],
                                      )
                                    else
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          glassPill(
                                            onTap: () => _openRepostDialog(track),
                                            icon: Icons.repeat_rounded,
                                            label: trackReposts.isNotEmpty
                                                ? '${isEn ? 'Repost' : 'Tekrar Paylaş'} (${trackReposts.length})'
                                                : (isEn ? 'Repost' : 'Tekrar Paylaş'),
                                            active: iReposted,
                                            iconColor: accent,
                                          ),
                                          glassPill(
                                            onTap: () {
                                              music.addToUpNext(track.id);
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    '"${track.title}" sıradaki olarak eklendi',
                                                  ),
                                                  duration: const Duration(seconds: 1),
                                                ),
                                              );
                                            },
                                            icon: Icons.queue_play_next_rounded,
                                            label: inUpNext
                                                ? (isEn ? 'Queued' : 'Sırada')
                                                : (isEn ? 'Up Next' : 'Sıradaki'),
                                            active: inUpNext,
                                            iconColor: accent,
                                          ),
                                          glassPill(
                                            onTap: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute<void>(
                                                  builder: (_) => StoryShareSheet(track: track),
                                                ),
                                              );
                                            },
                                            icon: Icons.auto_awesome_motion_outlined,
                                            label: 'Story',
                                            iconColor: accent,
                                          ),
                                          glassPill(
                                            onTap: () {
                                              showQrShareSheet(
                                                context,
                                                title: track.title,
                                                subtitle: track.artist,
                                                url:
                                                    'https://ozsound.com/?track=${Uri.encodeComponent(track.id)}',
                                                darkMode: dark,
                                              );
                                            },
                                            icon: Icons.qr_code_2_rounded,
                                            label: 'QR',
                                            iconColor: accent,
                                          ),
                                          glassPill(
                                            onTap: () {
                                              final embedCode =
                                                  '<iframe src="https://ozsound.com/?embed=1&track=${Uri.encodeComponent(track.id)}" width="100%" height="166" style="border:0;border-radius:8px;" loading="lazy"></iframe>';
                                              Clipboard.setData(ClipboardData(text: embedCode));
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Embed iframe kodu panoya kopyalandı',
                                                  ),
                                                  duration: Duration(seconds: 2),
                                                ),
                                              );
                                            },
                                            icon: Icons.code_rounded,
                                            label: 'Embed',
                                            iconColor: accent,
                                          ),
                                          glassPill(
                                            onTap: () async {
                                              final saved =
                                                  await music.toggleOfflineDownload(track.id);
                                              if (!mounted) return;
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    saved
                                                        ? 'Çevrimdışı dinleme için indirildi'
                                                        : 'Çevrimdışı önbellekten kaldırıldı',
                                                  ),
                                                  duration: const Duration(seconds: 1),
                                                ),
                                              );
                                            },
                                            icon: isOffline
                                                ? Icons.offline_pin_rounded
                                                : Icons.download_outlined,
                                            label: isOffline
                                                ? (isEn ? 'Downloaded' : 'İndirildi')
                                                : (isEn ? 'Download' : 'İndir'),
                                            iconColor: isOffline
                                                ? const Color(0xFF10B981)
                                                : accent,
                                          ),
                                          if (_canManageTrack(track)) ...[
                                            glassPill(
                                              onTap: () => _openEditTrackSheet(track),
                                              icon: Icons.edit_outlined,
                                              label: isEn ? 'Edit' : 'Düzenle',
                                              iconColor: accent,
                                            ),
                                            glassPill(
                                              onTap: () => _confirmDeleteTrack(track),
                                              icon: Icons.delete_outline,
                                              label: isEn ? 'Delete' : 'Sil',
                                              iconColor: Colors.redAccent,
                                              labelColor: Colors.redAccent,
                                            ),
                                          ],
                                        ],
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
            ),
          );
        }),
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
        Text(
          'İndirilenler / Çevrimdışı (${offline.length})',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg),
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
          ...offline.map((t) => _simpleTrackTile(music, t, surface, border, fg, muted)),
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
          ...List.generate(upNext.length, (i) {
            final t = upNext[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: surface,
                shape: RoundedRectangleBorder(
                  side: BorderSide(color: const Color(0xFFFF5500).withValues(alpha: 0.5)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListTile(
                  dense: true,
                  leading: Text(
                    '#${i + 1}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFFF5500),
                    ),
                  ),
                  title: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: fg)),
                  subtitle: Text(t.artist, style: TextStyle(fontSize: 11, color: muted)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(Icons.keyboard_arrow_up, size: 18, color: muted),
                        onPressed: i == 0 ? null : () => music.moveUpNext(i, -1),
                      ),
                      IconButton(
                        icon: Icon(Icons.keyboard_arrow_down, size: 18, color: muted),
                        onPressed: i == upNext.length - 1 ? null : () => music.moveUpNext(i, 1),
                      ),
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
          }),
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

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
      child: GestureDetector(
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) > 160) {
            setState(() => _miniPlayerDocked = true);
          } else if ((details.primaryVelocity ?? 0) < -180) {
            _openNowPlaying();
          }
        },
        child: InkWell(
          onTap: _openNowPlaying,
          borderRadius: BorderRadius.circular(20),
          child: OzGlassBar(
            darkMode: dark,
            borderRadius: 20,
            padding: EdgeInsets.zero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Küçük aşağı çekme tutamacı (sitedeki gibi sola küçültme ipucu)
                Center(
                  child: Container(
                    width: 28,
                    height: 3,
                    margin: const EdgeInsets.only(top: 5),
                    decoration: BoxDecoration(
                      color: muted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 6, 6),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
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
                              '${track.artist} · ${formatTime(music.position.inSeconds.clamp(0, totalSec))} / ${formatTime(totalSec)}',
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
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF5500),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFF5500).withValues(alpha: 0.45),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: Icon(
                            music.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            size: 21,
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
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 2.5,
                  backgroundColor: border,
                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFF5500)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
