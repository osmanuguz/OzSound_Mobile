import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../utils/timed_lyrics.dart';
import '../widgets/add_to_playlist_sheet.dart';
import '../widgets/oz_verified_badge.dart';
import 'artist_profile_screen.dart';
import 'track_detail_screen.dart';

class ReelsScreen extends StatefulWidget {
  const ReelsScreen({super.key});

  @override
  State<ReelsScreen> createState() => _ReelsScreenState();
}

class _ReelsScreenState extends State<ReelsScreen> {
  final PageController _pageCtrl = PageController();
  int _currentIndex = 0;
  String? _lastAutoStartedId;

  List<Track> _orderedTracks(List<Track> tracks) {
    final copy = List<Track>.from(tracks);
    copy.sort((a, b) {
      final scoreA = ((a.lyrics?.trim().isNotEmpty ?? false) ? 2 : 0) +
          ((a.coverImageUrl?.trim().isNotEmpty ?? false) ? 1 : 0);
      final scoreB = ((b.lyrics?.trim().isNotEmpty ?? false) ? 2 : 0) +
          ((b.coverImageUrl?.trim().isNotEmpty ?? false) ? 1 : 0);
      if (scoreB != scoreA) return scoreB.compareTo(scoreA);
      return b.plays.compareTo(a.plays);
    });
    return copy;
  }

  int _chorusStartFor(Track tr) {
    if (tr.durationSec < 45) return 0;
    final start = (tr.durationSec * 0.28).round();
    return start.clamp(15, tr.durationSec - 20);
  }

  Future<void> _playReelTrack(MusicProvider music, Track tr) async {
    _lastAutoStartedId = tr.id;
    final startSec = _chorusStartFor(tr);
    if (music.activeTrackId != tr.id) {
      await music.playTrack(tr.id);
      if (startSec > 0) {
        Future<void>.delayed(const Duration(milliseconds: 350), () {
          if (mounted && music.activeTrackId == tr.id) {
            music.seek(Duration(seconds: startSec));
          }
        });
      }
    } else {
      music.seek(Duration(seconds: startSec));
      if (!music.isPlaying) {
        music.togglePlayPause();
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final music = context.read<MusicProvider>();
      final list = _orderedTracks(music.tracks);
      if (list.isNotEmpty && _lastAutoStartedId != list.first.id) {
        _playReelTrack(music, list.first);
      }
    });
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final isEn = music.lang == 'en';
    final tracks = _orderedTracks(music.tracks);
    const accent = Color(0xFFFF5500);

    if (tracks.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF0B0B0D),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          title: const Text('Reels'),
        ),
        body: Center(
          child: Text(
            isEn ? 'No tracks available for Reels.' : 'Reels akışı için parça bulunamadı.',
            style: const TextStyle(color: Color(0xFFA1A1AA)),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0D),
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageCtrl,
            scrollDirection: Axis.vertical,
            itemCount: tracks.length,
            onPageChanged: (idx) {
              setState(() => _currentIndex = idx);
              _playReelTrack(music, tracks[idx]);
            },
            itemBuilder: (ctx, idx) {
              final tr = tracks[idx];
              final isCurr = music.activeTrackId == tr.id;
              final playingThis = isCurr && music.isPlaying;
              final isFollowed = music.followedArtists.contains(tr.artist);
              final coverImg = decodeDataUrlImage(tr.coverImageUrl);
              final totalSec = isCurr && music.duration.inSeconds > 0
                  ? music.duration.inSeconds
                  : tr.durationSec;
              final shownSec = isCurr ? music.position.inSeconds : _chorusStartFor(tr);
              final progress =
                  totalSec > 0 ? (shownSec / totalSec).clamp(0.0, 1.0) : 0.0;

              final parsedLyrics = parseTimedLyricsWithInterludes(tr.lyrics, totalSec);
              final activeLineIdx = isCurr && parsedLyrics.isNotEmpty
                  ? getActiveLyricIndex(parsedLyrics, shownSec.toDouble())
                  : -1;
              final activeLine =
                  activeLineIdx >= 0 ? parsedLyrics[activeLineIdx] : null;
              final nextLine = (activeLineIdx >= 0 &&
                      activeLineIdx + 1 < parsedLyrics.length)
                  ? parsedLyrics[activeLineIdx + 1]
                  : parsedLyrics.where((l) => !l.isInterlude).firstOrNull;

              return Stack(
                fit: StackFit.expand,
                children: [
                  if (coverImg != null)
                    ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                      child: Opacity(
                        opacity: 0.42,
                        child: Image(image: coverImg, fit: BoxFit.cover),
                      ),
                    )
                  else
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xFF2B1408),
                            Color(0xFF121216),
                            Color(0xFF0B0B0D),
                          ],
                        ),
                      ),
                    ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.52),
                          Colors.black.withValues(alpha: 0.30),
                          Colors.black.withValues(alpha: 0.90),
                        ],
                      ),
                    ),
                  ),
                  // Orta dokunma alanı: Oynat / Duraklat + Kapak + Canlı Sözler
                  GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () {
                      if (isCurr) {
                        music.togglePlayPause();
                      } else {
                        _playReelTrack(music, tr);
                      }
                    },
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedScale(
                              scale: playingThis ? 1.0 : 0.94,
                              duration: const Duration(milliseconds: 220),
                              child: Container(
                                width: 204,
                                height: 204,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.16),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.55),
                                      blurRadius: 28,
                                      offset: const Offset(0, 12),
                                    ),
                                  ],
                                  image: coverImg != null
                                      ? DecorationImage(
                                          image: coverImg,
                                          fit: BoxFit.cover,
                                        )
                                      : null,
                                  gradient: coverImg == null
                                      ? const LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [accent, Color(0xFF1E100A)],
                                        )
                                      : null,
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    if (coverImg == null)
                                      Text(
                                        tr.title.length >= 2
                                            ? tr.title.substring(0, 2).toUpperCase()
                                            : tr.title.toUpperCase(),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 40,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    if (!playingThis)
                                      Container(
                                        width: 54,
                                        height: 54,
                                        decoration: const BoxDecoration(
                                          color: accent,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.play_arrow_rounded,
                                          color: Colors.white,
                                          size: 32,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 22),
                            SizedBox(
                              height: 76,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (activeLine != null && !activeLine.isInterlude) ...[
                                    Text(
                                      activeLine.text,
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        height: 1.25,
                                      ),
                                    ),
                                    if (nextLine != null &&
                                        !nextLine.isInterlude &&
                                        nextLine.text != activeLine.text) ...[
                                      const SizedBox(height: 5),
                                      Text(
                                        nextLine.text,
                                        textAlign: TextAlign.center,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.5),
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ] else if (nextLine != null && !nextLine.isInterlude)
                                    Text(
                                      nextLine.text,
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.78),
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    )
                                  else
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.music_note_rounded,
                                          size: 16,
                                          color: accent,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '${tr.genre} · ${formatTime(tr.durationSec)}',
                                          style: TextStyle(
                                            color: Colors.white.withValues(alpha: 0.65),
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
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
                  ),
                  // Sağ Dikey Aksiyon Şeridi
                  Positioned(
                    right: 14,
                    bottom: 118,
                    child: Column(
                      children: [
                        _reelActionBtn(
                          icon: tr.likedByMe
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          label: '${tr.likes}',
                          active: tr.likedByMe,
                          onTap: () => music.toggleLike(tr.id),
                        ),
                        const SizedBox(height: 14),
                        _reelActionBtn(
                          icon: Icons.playlist_add_rounded,
                          label: isEn ? 'List' : 'Liste',
                          onTap: () => showAddToPlaylistSheet(context, tr),
                        ),
                        const SizedBox(height: 14),
                        _reelActionBtn(
                          icon: isFollowed
                              ? Icons.person_remove_outlined
                              : Icons.person_add_alt_1_outlined,
                          label: isFollowed
                              ? (isEn ? 'Following' : 'Takipte')
                              : (isEn ? 'Follow' : 'Takip'),
                          active: isFollowed,
                          onTap: () => music.toggleFollowArtist(tr.artist),
                        ),
                        const SizedBox(height: 14),
                        _reelActionBtn(
                          icon: Icons.share_outlined,
                          label: isEn ? 'Share' : 'Paylaş',
                          onTap: () {
                            Clipboard.setData(
                              ClipboardData(
                                text:
                                    'https://ozsound.com/?track=${Uri.encodeComponent(tr.id)}',
                              ),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Parça bağlantısı kopyalandı'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  // Alt Sanatçı + Parça Bilgisi + Tamamını Dinle
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 24,
                    child: SafeArea(
                      top: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 68),
                            child: Row(
                              children: [
                                Flexible(
                                  child: InkWell(
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            ArtistProfileScreen(artist: tr.artist),
                                      ),
                                    ),
                                    child: Text(
                                      tr.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const OzVerifiedBadge(size: 15),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    tr.genre,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tr.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${formatTime(shownSec)} / ${formatTime(totalSec)} · ${tr.plays} ${isEn ? 'plays' : 'dinlenme'}',
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.65),
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              FilledButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => TrackDetailScreen(track: tr),
                                  ),
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: accent,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 8,
                                  ),
                                  shape: const StadiumBorder(),
                                ),
                                icon: Icon(
                                  playingThis
                                      ? Icons.graphic_eq_rounded
                                      : Icons.play_arrow_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                                label: Text(
                                  isEn ? 'Full Track' : 'Tamamını Dinle',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 3,
                              backgroundColor: Colors.white.withValues(alpha: 0.2),
                              valueColor: const AlwaysStoppedAnimation<Color>(accent),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          // Yüzen Üst Bar (Geri + Nakarat Reels + Sayaç)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withValues(alpha: 0.45),
                      ),
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.video_library_rounded,
                            size: 14,
                            color: accent,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isEn ? 'Chorus Reels' : 'Nakarat Reels',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${_currentIndex + 1} / ${tracks.length}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reelActionBtn({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
  }) {
    const accent = Color(0xFFFF5500);
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active
                  ? accent.withValues(alpha: 0.25)
                  : Colors.black.withValues(alpha: 0.48),
              border: Border.all(
                color: active ? accent : Colors.white.withValues(alpha: 0.16),
              ),
            ),
            child: Icon(
              icon,
              size: 21,
              color: active ? accent : Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
