import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../widgets/oz_glass.dart';
import 'artist_profile_screen.dart';
import 'track_detail_screen.dart';

class ChartsScreen extends StatefulWidget {
  const ChartsScreen({super.key});

  @override
  State<ChartsScreen> createState() => _ChartsScreenState();
}

class _ChartsScreenState extends State<ChartsScreen> {
  String _selectedGenre = 'Tümü';

  int _score(Track t) {
    return t.plays + t.likes * 5 + t.comments.length * 3 + t.reactions.length * 2;
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final dark = music.darkMode;
    final border = dark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B6B6B);
    final isEn = music.lang == 'en';
    const accent = Color(0xFFFF5500);

    final filtered = _selectedGenre == 'Tümü'
        ? List<Track>.from(music.tracks)
        : music.tracks.where((t) => t.genre == _selectedGenre).toList();
    filtered.sort((a, b) => _score(b).compareTo(_score(a)));
    final top10 = filtered.take(10).toList();

    final artistMap = <String, ({int score, int plays, int count})>{};
    for (final t in music.tracks) {
      final prev = artistMap[t.artist] ?? (score: 0, plays: 0, count: 0);
      artistMap[t.artist] = (
        score: prev.score + _score(t),
        plays: prev.plays + t.plays,
        count: prev.count + 1,
      );
    }
    final risingArtists = artistMap.entries.toList()
      ..sort((a, b) => b.value.score.compareTo(a.value.score));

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
                      const Icon(Icons.trending_up_rounded, size: 20, color: accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isEn ? 'Weekly Top 10 & Charts' : 'Haftalık Top 10 & Trendler',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: fg),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _selectedGenre,
                            dropdownColor: dark ? const Color(0xFF14141A) : Colors.white,
                            style: TextStyle(fontSize: 13, color: fg),
                            decoration: InputDecoration(
                              isDense: true,
                              filled: true,
                              fillColor: dark
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : Colors.white,
                              contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(color: border),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(color: accent),
                              ),
                            ),
                            items: kTrackGenres
                                .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _selectedGenre = v);
                            },
                          ),
                        ),
                        if (top10.isNotEmpty) ...[
                          const SizedBox(width: 10),
                          FilledButton.icon(
                            onPressed: () {
                              for (final t in top10.skip(1).toList().reversed) {
                                music.addToUpNext(t.id);
                              }
                              music.playTrack(top10.first.id);
                            },
                            icon: const Icon(Icons.play_arrow_rounded, size: 18, color: Colors.white),
                            label: Text(
                              isEn ? 'Play Top 10' : "Top 10'u Çal",
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      isEn ? 'TOP 10 TRACKS' : 'TOP 10 PARÇALAR',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (top10.isEmpty)
                      OzGlassCard(
                        darkMode: dark,
                        borderRadius: 18,
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          isEn ? 'No tracks in this genre yet.' : 'Bu türde henüz parça yok.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: muted),
                        ),
                      )
                    else
                      OzGlassCard(
                        darkMode: dark,
                        borderRadius: 20,
                        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                        child: Column(
                          children: List.generate(top10.length, (idx) {
                            final track = top10[idx];
                            final rank = idx + 1;
                            final isCurrent = music.activeTrackId == track.id;
                            final cover = decodeDataUrlImage(track.coverImageUrl);
                            return InkWell(
                              onTap: () => isCurrent
                                  ? music.togglePlayPause()
                                  : music.playTrack(track.id),
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                                decoration: BoxDecoration(
                                  color: isCurrent
                                      ? accent.withValues(alpha: 0.14)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 26,
                                      child: Text(
                                        '#$rank',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: rank <= 3 ? accent : muted,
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
                                            ? const LinearGradient(
                                                colors: [accent, Color(0xFF2B1206)],
                                              )
                                            : null,
                                        image: cover != null
                                            ? DecorationImage(image: cover, fit: BoxFit.cover)
                                            : null,
                                      ),
                                      alignment: Alignment.center,
                                      child: cover == null
                                          ? Text(
                                              track.title.isNotEmpty
                                                  ? track.title[0].toUpperCase()
                                                  : 'O',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            )
                                          : null,
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            track.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: isCurrent ? accent : fg,
                                            ),
                                          ),
                                          Text(
                                            '${track.artist} · ${track.plays} dinlenme',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(fontSize: 11.5, color: muted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () => Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => TrackDetailScreen(track: track),
                                        ),
                                      ),
                                      icon: Icon(
                                        Icons.chevron_right_rounded,
                                        size: 20,
                                        color: muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    if (risingArtists.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Text(
                        isEn ? 'RISING ARTISTS' : 'YÜKSELEN SANATÇILAR',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...risingArtists.take(6).map(
                            (e) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: InkWell(
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => ArtistProfileScreen(artist: e.key),
                                  ),
                                ),
                                borderRadius: BorderRadius.circular(16),
                                child: OzGlassCard(
                                  darkMode: dark,
                                  borderRadius: 16,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 18,
                                        backgroundColor: accent,
                                        child: Text(
                                          e.key.isNotEmpty ? e.key[0].toUpperCase() : 'O',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              e.key,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: fg,
                                              ),
                                            ),
                                            Text(
                                              '${e.value.count} parça · ${e.value.plays} dinlenme',
                                              style: TextStyle(fontSize: 11.5, color: muted),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(Icons.chevron_right_rounded, size: 18, color: muted),
                                    ],
                                  ),
                                ),
                              ),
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
}
