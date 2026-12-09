import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';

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

class ArtistProfileScreen extends StatelessWidget {
  const ArtistProfileScreen({super.key, required this.artist});

  final String artist;

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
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
    final isFollowed = music.followedArtists.contains(artist);
    final profile = kArtistProfiles[artist] ??
        (
          bio: 'OzSound üzerinde bağımsız olarak müziklerini yayınlayan sanatçı.',
          baseFollowers: 120,
        );
    final followers = profile.baseFollowers + (isFollowed ? 1 : 0);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        title: Text(artist, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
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
                      child: Text(
                        artist.length >= 2
                            ? artist.substring(0, 2).toUpperCase()
                            : artist.toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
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
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  profile.bio,
                  style: TextStyle(fontSize: 13, height: 1.5, color: muted),
                ),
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
                Row(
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
                    const SizedBox(width: 10),
                    OutlinedButton(
                      onPressed: () => music.toggleFollowArtist(artist),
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
                  ],
                ),
              ],
            ),
          ),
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
                  title: Text(t.title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg)),
                  subtitle: Text(
                    '${t.plays} dinlenme · ${t.likes} beğeni',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                  trailing: Text(formatTime(t.durationSec), style: TextStyle(fontSize: 11, color: muted)),
                  onTap: () => isCurrent ? music.togglePlayPause() : music.playTrack(t.id),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
