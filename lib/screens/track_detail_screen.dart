import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../widgets/auth_sheet.dart';
import '../widgets/add_to_playlist_sheet.dart';
import '../widgets/oz_glass.dart';
import '../widgets/qr_share_sheet.dart';
import 'artist_profile_screen.dart';
import 'now_playing_sheet.dart';
import 'story_share_sheet.dart';

/// Konsept C — Sinematik Parça / Albüm Detayı Ekranı
class TrackDetailScreen extends StatefulWidget {
  const TrackDetailScreen({super.key, required this.track});

  final Track track;

  @override
  State<TrackDetailScreen> createState() => _TrackDetailScreenState();
}

class _TrackDetailScreenState extends State<TrackDetailScreen> {
  int _panelTab = 0; // 0: Şarkı Sözleri, 1: Yorumlar
  final _commentCtrl = TextEditingController();

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  String _resolveAuthor(MusicProvider music, CloudSyncService cloud) {
    final p = (music.myProfile['displayName'] ?? '').trim();
    if (p.isNotEmpty) return p;
    final u = (cloud.user?.displayName ?? '').trim();
    if (u.isNotEmpty) return u;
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: dark ? const Color(0xFF131316) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
        content: TextField(
          controller: noteCtrl,
          maxLines: 2,
          maxLength: 140,
          style: TextStyle(fontSize: 13, color: dark ? Colors.white : const Color(0xFF171717)),
          decoration: InputDecoration(
            hintText: isEn ? 'Add an optional note...' : 'İsteğe bağlı not ekle...',
            filled: true,
            fillColor: dark ? Colors.white.withValues(alpha: 0.05) : const Color(0xFFF6F6F7),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(isEn ? 'Cancel' : 'İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF5500),
              shape: const StadiumBorder(),
            ),
            child: Text(
              isEn ? 'Repost' : 'Tekrar Paylaş',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    final note = noteCtrl.text.trim();
    noteCtrl.dispose();
    if (ok != true || !mounted) return;
    final err = await cloud.publishCommunityRepost(trackId: track.id, note: note);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          err ?? (isEn ? 'Reposted to your followers!' : 'Tekrar paylaşıldı!'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final cloud = context.watch<CloudSyncService>();
    final dark = music.darkMode;
    final isEn = music.lang == 'en';
    const accent = Color(0xFFFF5500);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B6B6B);
    final border = dark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE5E5E5);

    final track = music.tracks.firstWhere(
      (t) => t.id == widget.track.id,
      orElse: () => widget.track,
    );
    final isCurrent = music.activeTrackId == track.id;
    final isOffline = music.offlineTrackIds.contains(track.id);
    final coverImg = decodeDataUrlImage(track.coverImageUrl);

    // Aynı albümdeki veya aynı sanatçının diğer parçaları (2. fotoğraftaki tablo deneyimi)
    final hasAlbum = track.album != null && track.album!.trim().isNotEmpty;
    final relatedTracks = <Track>[
      track,
      ...music.tracks.where((t) {
        if (t.id == track.id) return false;
        if (hasAlbum && t.album?.trim().toLowerCase() == track.album!.trim().toLowerCase()) {
          return true;
        }
        return t.artist.trim().toLowerCase() == track.artist.trim().toLowerCase();
      }),
    ];

    final trackReposts = cloud.communityReposts
        .where((r) => (r['trackId'] ?? '').toString() == track.id)
        .toList();
    final isWide = MediaQuery.of(context).size.width >= 760;

    Widget buildTrackTable() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 26,
                  child: Text('#', style: TextStyle(fontSize: 11, color: muted)),
                ),
                Expanded(
                  child: Text(
                    isEn ? 'Title' : 'Başlık',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: muted),
                  ),
                ),
                Text(
                  isEn ? 'Plays' : 'Çalma',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: muted),
                ),
                const SizedBox(width: 20),
                Icon(Icons.schedule_rounded, size: 14, color: muted),
              ],
            ),
          ),
          Divider(color: border, height: 1),
          const SizedBox(height: 6),
          ...List.generate(relatedTracks.length, (i) {
            final t = relatedTracks[i];
            final active = music.activeTrackId == t.id;
            final playing = active && music.isPlaying;
            final tCover = decodeDataUrlImage(t.coverImageUrl);
            return InkWell(
              onTap: () => active ? music.togglePlayPause() : music.playTrack(t.id),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                decoration: BoxDecoration(
                  color: active
                      ? accent.withValues(alpha: 0.14)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: active ? accent.withValues(alpha: 0.35) : Colors.transparent,
                  ),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 26,
                      child: playing
                          ? const Icon(Icons.graphic_eq_rounded, size: 16, color: accent)
                          : Text(
                              '${i + 1}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: active ? accent : muted,
                              ),
                            ),
                    ),
                    Container(
                      width: 38,
                      height: 38,
                      margin: const EdgeInsets.only(right: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        gradient: tCover == null
                            ? const LinearGradient(colors: [accent, Color(0xFF2B1206)])
                            : null,
                        image: tCover != null
                            ? DecorationImage(image: tCover, fit: BoxFit.cover)
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: tCover == null
                          ? Text(
                              t.title.isNotEmpty ? t.title[0].toUpperCase() : 'O',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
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
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: active ? accent : fg,
                            ),
                          ),
                          Text(
                            t.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${t.plays}',
                      style: TextStyle(
                        fontSize: 12,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: muted,
                      ),
                    ),
                    const SizedBox(width: 18),
                    SizedBox(
                      width: 38,
                      child: Text(
                        formatTime(t.durationSec),
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 12,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      );
    }

    Widget buildLyricsCommentsCard() {
      final authorName = _resolveAuthor(music, cloud);
      return OzGlassCard(
        darkMode: dark,
        borderRadius: 20,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: dark ? Colors.black.withValues(alpha: 0.25) : const Color(0xFFF3F3F5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _panelTab = 0),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _panelTab == 0 ? accent.withValues(alpha: 0.16) : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          isEn ? 'Lyrics' : 'Şarkı Sözleri',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _panelTab == 0 ? accent : muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _panelTab = 1),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _panelTab == 1 ? accent.withValues(alpha: 0.16) : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${isEn ? 'Comments' : 'Yorumlar'} (${track.comments.length})',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _panelTab == 1 ? accent : muted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_panelTab == 0)
              Text(
                (track.lyrics ?? '').trim().isNotEmpty
                    ? track.lyrics!.trim()
                    : (isEn
                        ? 'This track is instrumental or has no lyrics yet.'
                        : 'Bu parça enstrümantal veya henüz şarkı sözü eklenmemiş.'),
                style: TextStyle(
                  fontSize: 13,
                  height: 1.65,
                  color: (track.lyrics ?? '').trim().isNotEmpty ? fg : muted,
                ),
              )
            else ...[
              if (track.comments.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    isEn ? 'No comments yet.' : 'Henüz yorum yok. İlk yorumu sen bırak.',
                    style: TextStyle(fontSize: 12.5, color: muted),
                  ),
                )
              else
                ...track.comments.take(8).map(
                      (c) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              onTap: () {
                                if (music.activeTrackId != track.id) {
                                  music.playTrack(track.id);
                                }
                                music.seek(Duration(seconds: c.timestampSec));
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: accent.withValues(alpha: 0.6)),
                                ),
                                child: Text(
                                  formatTime(c.timestampSec),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: accent,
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
                                      fontWeight: FontWeight.w700,
                                      color: muted,
                                    ),
                                  ),
                                  Text(c.text, style: TextStyle(fontSize: 12.5, color: fg)),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      InkWell(
                                        onTap: () => music.toggleCommentLike(track.id, c.id),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              c.likedByMe
                                                  ? Icons.favorite_rounded
                                                  : Icons.favorite_border_rounded,
                                              size: 13,
                                              color: c.likedByMe ? accent : muted,
                                            ),
                                            const SizedBox(width: 3),
                                            Text(
                                              '${c.likes}',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: c.likedByMe
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                                color: c.likedByMe ? accent : muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      InkWell(
                                        onTap: () {
                                          _commentCtrl.text = '@${c.author} ';
                                          _commentCtrl.selection = TextSelection.fromPosition(
                                            TextPosition(offset: _commentCtrl.text.length),
                                          );
                                        },
                                        child: Text(
                                          isEn ? 'Reply' : 'Yanıtla',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: muted,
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
                    ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _commentCtrl,
                      style: TextStyle(fontSize: 12.5, color: fg),
                      decoration: InputDecoration(
                        hintText: isEn
                            ? 'Comment as $authorName...'
                            : '$authorName olarak yorum yaz...',
                        hintStyle: TextStyle(fontSize: 12, color: muted),
                        isDense: true,
                        filled: true,
                        fillColor: dark
                            ? Colors.white.withValues(alpha: 0.05)
                            : const Color(0xFFF6F6F7),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: border),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      final text = _commentCtrl.text.trim();
                      if (text.isEmpty) return;
                      final ts = isCurrent ? music.position.inSeconds : 0;
                      music.addComment(track.id, authorName, text, timestampSec: ts);
                      cloud.publishCommunityComment(
                        trackId: track.id,
                        author: authorName,
                        text: text,
                        timestampSec: ts,
                      );
                      _commentCtrl.clear();
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
          ],
        ),
      );
    }

    return OzAmbientBackground(
      darkMode: dark,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: CustomScrollView(
          slivers: [
            // SİNEMATİK GRADIENT HERO BAŞLIK (Konsept C / 2. fotoğraf tarzı)
            SliverToBoxAdapter(
              child: Stack(
                children: [
                  if (coverImg != null)
                    Positioned.fill(
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 34, sigmaY: 34),
                        child: Opacity(
                          opacity: dark ? 0.36 : 0.22,
                          child: Image(image: coverImg, fit: BoxFit.cover),
                        ),
                      ),
                    ),
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: dark
                            ? [
                                const Color(0xFF4A180D).withValues(alpha: 0.72),
                                const Color(0xFF1A0D0A).withValues(alpha: 0.84),
                                const Color(0xFF0A0A0E).withValues(alpha: 0.96),
                              ]
                            : [
                                const Color(0xFFFFEFE6),
                                const Color(0xFFFAFAFC),
                              ],
                      ),
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onVerticalDragEnd: (details) {
                          if ((details.primaryVelocity ?? 0) > 220) {
                            Navigator.of(context).pop();
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 6, 14, 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Center(
                                child: Container(
                                  width: 40,
                                  height: 4,
                                  margin: const EdgeInsets.only(bottom: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                              ),
                              // Yüzen üst cam geri + paylaş butonları
                            Row(
                              children: [
                                _circleGlassBtn(
                                  dark: dark,
                                  icon: Icons.arrow_back_ios_new_rounded,
                                  onTap: () => Navigator.of(context).pop(),
                                ),
                                const Spacer(),
                                _circleGlassBtn(
                                  dark: dark,
                                  icon: Icons.qr_code_2_rounded,
                                  onTap: () => showQrShareSheet(
                                    context,
                                    title: track.title,
                                    subtitle: track.artist,
                                    url: buildShareTrackUrl(
                                      track.id,
                                      demoToken: track.demoToken,
                                    ),
                                    darkMode: dark,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _circleGlassBtn(
                                  dark: dark,
                                  icon: Icons.share_outlined,
                                  onTap: () {
                                    Clipboard.setData(
                                      ClipboardData(
                                        text: buildShareTrackUrl(
                                          track.id,
                                          demoToken: track.demoToken,
                                        ),
                                      ),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          track.isUnlistedDemo
                                              ? 'Özel demo linki kopyalandı'
                                              : 'Zengin paylaşım linki kopyalandı',
                                        ),
                                        duration: const Duration(seconds: 1),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            // Büyük Kare Kapak + Dev Başlık
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Container(
                                  width: isWide ? 186 : 124,
                                  height: isWide ? 186 : 124,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.16),
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.45),
                                        blurRadius: 24,
                                        offset: const Offset(0, 12),
                                      ),
                                    ],
                                    gradient: coverImg == null
                                        ? const LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [accent, Color(0xFF2B1206)],
                                          )
                                        : null,
                                    image: coverImg != null
                                        ? DecorationImage(image: coverImg, fit: BoxFit.cover)
                                        : null,
                                  ),
                                  alignment: Alignment.center,
                                  child: coverImg == null
                                      ? Text(
                                          track.title.length >= 2
                                              ? track.title.substring(0, 2).toUpperCase()
                                              : track.title.toUpperCase(),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 34,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        track.isUnlistedDemo
                                            ? (isEn ? 'PRIVATE DEMO' : 'GİZLİ DEMO')
                                            : hasAlbum
                                                ? (isEn ? 'ALBUM' : 'ALBÜM')
                                                : (isEn ? 'SINGLE' : 'TEKLİ'),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1.0,
                                          color: accent,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        track.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: isWide ? 32 : 24,
                                          fontWeight: FontWeight.w900,
                                          height: 1.1,
                                          color: fg,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      InkWell(
                                        onTap: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  ArtistProfileScreen(artist: track.artist),
                                            ),
                                          );
                                        },
                                        child: Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            CircleAvatar(
                                              radius: 10,
                                              backgroundColor: accent,
                                              child: Text(
                                                track.artist.isNotEmpty
                                                    ? track.artist[0].toUpperCase()
                                                    : 'O',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              track.artist,
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                                color: fg,
                                              ),
                                            ),
                                            Text(
                                              '· ${track.genre} · ${formatTime(track.durationSec)}',
                                              style: TextStyle(fontSize: 12, color: muted),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            if (track.isUnlistedDemo) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: dark ? const Color(0xFF131316) : Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.45),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.lock_outline_rounded,
                                        size: 18, color: accent),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            isEn
                                                ? 'Private Demo · Timestamped Feedback'
                                                : 'Gizli Demo · Saniyeli Geri Bildirim',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: fg,
                                            ),
                                          ),
                                          Text(
                                            isEn
                                                ? 'Hidden from Discover & Search.'
                                                : 'Keşfet ve aramalarda gizlidir.',
                                            style: TextStyle(fontSize: 11, color: muted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    FilledButton(
                                      onPressed: () {
                                        Clipboard.setData(
                                          ClipboardData(
                                            text: buildShareTrackUrl(
                                              track.id,
                                              demoToken: track.demoToken,
                                            ),
                                          ),
                                        );
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('Özel demo linki kopyalandı'),
                                            duration: Duration(seconds: 2),
                                          ),
                                        );
                                      },
                                      style: FilledButton.styleFrom(
                                        backgroundColor: accent,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        minimumSize: Size.zero,
                                        shape: const StadiumBorder(),
                                      ),
                                      child: Text(
                                        isEn ? 'Copy Link' : 'Linki Kopyala',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],
                            // Aksiyon Barı (Dev #FF5500 Oynat + Karıştır + Beğen + Tekrar Paylaş + İndir + Story)
                            Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                InkWell(
                                  onTap: () => isCurrent
                                      ? music.togglePlayPause()
                                      : music.playTrack(track.id),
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
                                    child: Icon(
                                      isCurrent && music.isPlaying
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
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
                                if (relatedTracks.length > 1) ...[
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      music.clearUpNext();
                                      for (final tr in relatedTracks.skip(1).toList().reversed) {
                                        music.addToUpNext(tr.id);
                                      }
                                      music.playTrack(relatedTracks.first.id);
                                    },
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: dark ? const Color(0xFF131316) : Colors.white,
                                      side: BorderSide(color: border),
                                      shape: const StadiumBorder(),
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    ),
                                    icon: const Icon(Icons.play_arrow_rounded, size: 16, color: accent),
                                    label: Text(
                                      isEn
                                          ? 'Play Album (${relatedTracks.length})'
                                          : 'Albümü Oynat (${relatedTracks.length})',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
                                    ),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      final shuf = List<Track>.from(relatedTracks)..shuffle();
                                      music.clearUpNext();
                                      for (final tr in shuf.skip(1).toList().reversed) {
                                        music.addToUpNext(tr.id);
                                      }
                                      music.playTrack(shuf.first.id);
                                    },
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: dark ? const Color(0xFF131316) : Colors.white,
                                      side: BorderSide(color: border),
                                      shape: const StadiumBorder(),
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    ),
                                    icon: const Icon(Icons.shuffle_rounded, size: 15, color: accent),
                                    label: Text(
                                      isEn ? 'Shuffle Album' : 'Albümü Karıştır',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
                                    ),
                                  ),
                                ],
                                IconButton(
                                  tooltip: isEn ? 'Like' : 'Beğen',
                                  onPressed: () => music.toggleLike(track.id),
                                  icon: Icon(
                                    track.likedByMe
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    color: track.likedByMe ? accent : fg,
                                  ),
                                ),
                                IconButton(
                                  tooltip: isEn
                                      ? 'Repost (${trackReposts.length})'
                                      : 'Tekrar Paylaş (${trackReposts.length})',
                                  onPressed: () => _openRepostDialog(track),
                                  icon: Icon(Icons.repeat_rounded, color: fg),
                                ),
                                IconButton(
                                  tooltip: isEn
                                      ? 'Add to Playlist'
                                      : 'Çalma Listesine Ekle',
                                  onPressed: () => showAddToPlaylistSheet(context, track),
                                  icon: Icon(Icons.playlist_add_rounded, color: fg),
                                ),
                                IconButton(
                                  tooltip: isOffline ? 'İndirildi' : 'Çevrimdışı İndir',
                                  onPressed: () async {
                                    final saved = await music.toggleOfflineDownload(track.id);
                                    if (!context.mounted) return;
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
                                  icon: Icon(
                                    isOffline
                                        ? Icons.offline_pin_rounded
                                        : Icons.download_for_offline_outlined,
                                    color: isOffline ? const Color(0xFF10B981) : fg,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Story Kartı',
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => StoryShareSheet(track: track),
                                      ),
                                    );
                                  },
                                  icon: Icon(Icons.auto_awesome_motion_outlined, color: fg),
                                ),
                                IconButton(
                                  tooltip: isEn ? 'Add to Up Next' : 'Sıradaki Olarak Ekle',
                                  onPressed: () {
                                    music.addToUpNext(track.id);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('"${track.title}" sıradaki olarak eklendi'),
                                        duration: const Duration(seconds: 1),
                                      ),
                                    );
                                  },
                                  icon: Icon(
                                    Icons.queue_play_next_rounded,
                                    color: music.upNextIds.contains(track.id) ? accent : fg,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Embed Kodu Kopyala',
                                  onPressed: () {
                                    final embedCode =
                                        '<iframe src="https://ozsound.com/?embed=1&track=${Uri.encodeComponent(track.id)}" width="100%" height="166" style="border:0;border-radius:8px;" loading="lazy"></iframe>';
                                    Clipboard.setData(ClipboardData(text: embedCode));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Embed iframe kodu panoya kopyalandı'),
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                  },
                                  icon: Icon(Icons.code_rounded, color: fg),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            // Canlı oynatma & sarma çubuğu
                            Builder(
                              builder: (_) {
                                final totalSec = isCurrent && music.duration.inSeconds > 0
                                    ? music.duration.inSeconds
                                    : track.durationSec;
                                final posSec = isCurrent
                                    ? music.position.inSeconds.clamp(0, totalSec > 0 ? totalSec : 1)
                                    : 0;
                                return Row(
                                  children: [
                                    Text(
                                      formatTime(posSec),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                        color: muted,
                                      ),
                                    ),
                                    Expanded(
                                      child: SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          trackHeight: 3.5,
                                          thumbShape: const RoundSliderThumbShape(
                                            enabledThumbRadius: 6,
                                          ),
                                          overlayShape: const RoundSliderOverlayShape(
                                            overlayRadius: 12,
                                          ),
                                        ),
                                        child: Slider(
                                          value: posSec.toDouble(),
                                          min: 0,
                                          max: (totalSec > 0 ? totalSec : 1).toDouble(),
                                          activeColor: accent,
                                          inactiveColor: dark
                                              ? Colors.white.withValues(alpha: 0.16)
                                              : const Color(0xFFE5E5E5),
                                          onChanged: (v) async {
                                            if (!isCurrent) {
                                              await music.playTrack(track.id);
                                            }
                                            await music.seek(Duration(seconds: v.round()));
                                          },
                                        ),
                                      ),
                                    ),
                                    Text(
                                      formatTime(totalSec),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                        color: muted,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  ),
                ],
              ),
            ),
            // ALT İÇERİK: Tablette 2 sütun, telefonda alt alta
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 32),
              sliver: SliverToBoxAdapter(
                child: isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: buildTrackTable()),
                          const SizedBox(width: 16),
                          Expanded(flex: 4, child: buildLyricsCommentsCard()),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          buildTrackTable(),
                          const SizedBox(height: 16),
                          buildLyricsCommentsCard(),
                        ],
                      ),
              ),
            ),
          ],
        ),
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
                                              fontSize: 14,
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
                                          '${active.artist} · ${formatTime(music.position.inSeconds.clamp(0, totalSec))} / ${formatTime(totalSec)}',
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
      ),
    );
  }

  Widget _circleGlassBtn({
    required bool dark,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: dark
              ? Colors.black.withValues(alpha: 0.45)
              : Colors.white.withValues(alpha: 0.85),
          shape: BoxShape.circle,
          border: Border.all(
            color: dark ? Colors.white.withValues(alpha: 0.14) : const Color(0xFFE5E5E5),
          ),
        ),
        child: Icon(
          icon,
          size: 18,
          color: dark ? Colors.white : const Color(0xFF171717),
        ),
      ),
    );
  }
}
