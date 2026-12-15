import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import 'artist_profile_screen.dart';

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
    final bg = dark ? const Color(0xFF0C0C0C) : const Color(0xFFFAFAFA);
    final surface = dark ? const Color(0xFF141414) : Colors.white;
    final border = dark ? const Color(0xFF242424) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);
    final isEn = music.lang == 'en';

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

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        title: Row(
          children: [
            const Icon(Icons.trending_up_rounded, size: 20, color: Color(0xFFFF5500)),
            const SizedBox(width: 8),
            Text(
              isEn ? 'Weekly Top 10 & Charts' : 'Haftalık Top 10 & Trendler',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: border),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedGenre,
                  dropdownColor: surface,
                  style: TextStyle(fontSize: 13, color: fg),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: border)),
                    focusedBorder: const OutlineInputBorder(
                      borderSide: BorderSide(color: Color(0xFFFF5500)),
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
                    style: const TextStyle(fontSize: 12, color: Colors.white),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFFF5500),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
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
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: muted,
            ),
          ),
          const SizedBox(height: 8),
          if (top10.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: border),
              ),
              child: Text(
                isEn ? 'No tracks in this genre yet.' : 'Bu türde henüz parça yok.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: muted),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: border),
              ),
              child: Column(
                children: List.generate(top10.length, (idx) {
                  final track = top10[idx];
                  final rank = idx + 1;
                  final isCurrent = music.activeTrackId == track.id;
                  final cover = decodeDataUrlImage(track.coverImageUrl);
                  return Column(
                    children: [
                      if (idx > 0) Divider(height: 1, color: border),
                      ListTile(
                        dense: true,
                        onTap: () {
                          if (isCurrent) {
                            music.togglePlayPause();
                          } else {
                            music.playTrack(track.id);
                          }
                        },
                        leading: SizedBox(
                          width: 68,
                          child: Row(
                            children: [
                              SizedBox(
                                width: 26,
                                child: Text(
                                  '#$rank',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: rank <= 3 ? const Color(0xFFFF5500) : muted,
                                  ),
                                ),
                              ),
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF262626),
                                  borderRadius: BorderRadius.circular(6),
                                  image: cover != null
                                      ? DecorationImage(image: cover, fit: BoxFit.cover)
                                      : null,
                                ),
                                alignment: Alignment.center,
                                child: cover == null
                                    ? Text(
                                        track.title.length >= 2
                                            ? track.title.substring(0, 2).toUpperCase()
                                            : track.title.toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                        title: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isCurrent ? const Color(0xFFFF5500) : fg,
                          ),
                        ),
                        subtitle: Text(
                          '${track.artist} · ${track.plays} ${isEn ? 'plays' : 'dinlenme'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF5500).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${_score(track)}p',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFFF5500),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
          const SizedBox(height: 22),
          Text(
            isEn ? 'RISING ARTISTS' : 'YÜKSELEN SANATÇILAR',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: muted,
            ),
          ),
          const SizedBox(height: 8),
          if (risingArtists.isEmpty)
            Text(
              isEn ? 'No artists yet.' : 'Henüz sanatçı yok.',
              style: TextStyle(fontSize: 12, color: muted),
            )
          else
            Container(
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: border),
              ),
              child: Column(
                children: List.generate(risingArtists.take(6).length, (idx) {
                  final entry = risingArtists[idx];
                  return Column(
                    children: [
                      if (idx > 0) Divider(height: 1, color: border),
                      ListTile(
                        dense: true,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ArtistProfileScreen(artist: entry.key),
                            ),
                          );
                        },
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: const Color(0xFF262626),
                          child: Text(
                            entry.key.length >= 2
                                ? entry.key.substring(0, 2).toUpperCase()
                                : entry.key.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        title: Text(
                          '${idx + 1}. ${entry.key}',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
                        ),
                        subtitle: Text(
                          '${entry.value.count} ${isEn ? 'tracks' : 'parça'} · ${entry.value.plays} ${isEn ? 'plays' : 'dinlenme'}',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                        trailing: Text(
                          '${entry.value.score}p',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFFF5500),
                          ),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }
}
