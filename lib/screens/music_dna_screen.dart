import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import 'artist_profile_screen.dart';

class MusicDnaScreen extends StatefulWidget {
  const MusicDnaScreen({super.key});

  @override
  State<MusicDnaScreen> createState() => _MusicDnaScreenState();
}

class _MusicDnaScreenState extends State<MusicDnaScreen> {
  final _shareCardKey = GlobalKey();
  int _slideIdx = 0;
  bool _sharing = false;

  Future<void> _shareStoryCard(String persona) async {
    setState(() => _sharing = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _shareCardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}ozsound_muzik_dna.png');
      await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
      await Share.shareXFiles(
        [XFile(file.path)],
        text: "OzSound Müzik DNA'm: $persona · ozsound.com",
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final cloud = context.watch<CloudSyncService>();
    final dark = music.darkMode;
    final isEn = music.lang == 'en';
    final bg = dark ? const Color(0xFF0B0B0D) : const Color(0xFFFAFAFA);
    final card = dark ? const Color(0xFF131316) : Colors.white;
    final sub = dark ? const Color(0xFF0B0B0D) : const Color(0xFFF5F5F5);
    final border = dark ? const Color(0xFF242429) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);
    const accent = Color(0xFFFF5500);

    final playable = music.filteredTracks;
    final liked = playable.where((t) => t.likedByMe).toList();
    final recent = music.recentlyPlayedTracks;
    final sample = recent.isNotEmpty
        ? [...recent, ...liked]
        : (liked.isNotEmpty ? liked : playable.take(6).toList());

    final genreMap = <String, int>{};
    final artistMap = <String, int>{};
    var totalSec = 0;
    for (final tr in sample) {
      genreMap[tr.genre] = (genreMap[tr.genre] ?? 0) + 1;
      artistMap[tr.artist] = (artistMap[tr.artist] ?? 0) + 1;
      totalSec += tr.durationSec;
    }
    final totalHits = sample.isEmpty ? 1 : sample.length;
    final topGenres = genreMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topArtists = artistMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final topArtist = topArtists.isNotEmpty
        ? topArtists.first.key
        : (playable.isNotEmpty ? playable.first.artist : 'OzSound');
    final primaryGenre =
        topGenres.isNotEmpty ? topGenres.first.key : 'Indie / Alternatif';
    final favTrack = liked.isNotEmpty
        ? liked.first
        : (recent.isNotEmpty ? recent.first : (playable.isNotEmpty ? playable.first : null));
    final minutes = ((totalSec * 1.4) / 60).round().clamp(12, 99999);
    final earlyCount = music.earlyBadges.length;

    String personaTitle = isEn ? 'Independent Curator' : 'Bağımsız Küratör';
    String personaDesc = isEn
        ? 'You dig past mainstream charts to discover raw independent artists.'
        : 'Ana akımın ötesine geçip özgün bağımsız sanatçıları keşfediyorsun.';
    if (earlyCount >= 2) {
      personaTitle = isEn ? 'Early Trendsetter' : 'Erken Keşifçi';
      personaDesc = isEn
          ? 'You discovered $earlyCount tracks before 50 plays.'
          : '$earlyCount parçayı daha ilk 50 dinlenmede yakaladın.';
    } else if (RegExp(r'Lo-Fi|Elektronik|Indie|R&B', caseSensitive: false)
        .hasMatch(primaryGenre)) {
      personaTitle = isEn ? 'Midnight Cruiser' : 'Gece Sürüşçüsü';
      personaDesc = isEn
          ? 'Atmospheric synths and late-night beats lead your sound.'
          : 'Atmosferik tınılar ve gece beatleri senin imzan.';
    } else if (RegExp(r'Akustik|Halk|Anadolu|Caz|Klasik', caseSensitive: false)
        .hasMatch(primaryGenre)) {
      personaTitle = isEn ? 'Acoustic Soul' : 'Akustik Ruh';
      personaDesc = isEn
          ? 'Warm instruments and heartfelt melodies shape your playlists.'
          : 'Sıcak enstrümanlar ve samimi melodiler listene yön veriyor.';
    } else if (RegExp(r'Rap|Pop|Rock', caseSensitive: false).hasMatch(primaryGenre)) {
      personaTitle = isEn ? 'High-Voltage Listener' : 'Enerji Kaynağı';
      personaDesc = isEn
          ? 'Bold rhythms and high-energy anthems keep your queue moving.'
          : 'Güçlü ritimler ve yüksek enerji kuyruğunu hiç düşürmüyor.';
    }

    final userName = (music.myProfile['displayName']?.trim().isNotEmpty == true)
        ? music.myProfile['displayName']!.trim()
        : (cloud.user?.displayName?.trim().isNotEmpty == true
            ? cloud.user!.displayName!.trim()
            : 'OzSound Dinleyicisi');

    final slides = [
      (
        eyebrow: isEn ? 'YOUR LISTENER PERSONA' : 'DİNLEYİCİ KARAKTERİN',
        title: personaTitle,
        body: personaDesc,
      ),
      (
        eyebrow: isEn ? 'DOMINANT GENRE' : 'BASKIN TÜR DNA',
        title: primaryGenre,
        body: isEn
            ? 'Your #1 sound on OzSound right now.'
            : 'OzSound dinlemelerinin zirvesindeki tür.',
      ),
      (
        eyebrow: isEn ? 'MOST LOYAL ARTIST' : 'EN SADIK SANATÇIN',
        title: topArtist,
        body: isEn
            ? 'Following ${music.followedArtists.length} artists · ${music.playlists.length} playlists.'
            : '${music.followedArtists.length} takip edilen sanatçı · ${music.playlists.length} liste.',
      ),
      (
        eyebrow: isEn ? 'EARLY DISCOVERER' : 'ERKEN KEŞİF SKORU',
        title: '$earlyCount ${isEn ? 'Early 50 Badges' : 'İlk 50 Rozeti'}',
        body: isEn
            ? '$minutes est. minutes · ${liked.length} liked tracks.'
            : 'Tahmini $minutes dakika · ${liked.length} beğeni.',
      ),
    ];

    final activeSlide = slides[_slideIdx];

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        title: Row(
          children: [
            const Icon(Icons.auto_awesome_rounded, color: accent, size: 20),
            const SizedBox(width: 8),
            Text(
              isEn ? 'OzSound Music DNA' : "OzSound Müzik DNA'n",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fg),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: _sharing ? null : () => _shareStoryCard(personaTitle),
              icon: const Icon(Icons.share_rounded, size: 15, color: Colors.white),
              label: Text(
                _sharing ? '...' : (isEn ? 'Share' : 'Story Paylaş'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                shape: const StadiumBorder(),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          // İnteraktif Slayt Kartı
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: border),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? const [Color(0xFF2B150B), Color(0xFF131316)]
                    : const [Color(0xFFFFF3EC), Colors.white],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: List.generate(slides.length, (i) {
                    return Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _slideIdx = i),
                        child: Container(
                          height: 4,
                          margin: EdgeInsets.only(right: i < slides.length - 1 ? 6 : 0),
                          decoration: BoxDecoration(
                            color: i == _slideIdx ? accent : border,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 18),
                Text(
                  activeSlide.eyebrow,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  activeSlide.title,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: fg),
                ),
                const SizedBox(height: 6),
                Text(activeSlide.body, style: TextStyle(fontSize: 13, color: muted)),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    IconButton(
                      onPressed: () => setState(
                        () => _slideIdx = (_slideIdx - 1 + slides.length) % slides.length,
                      ),
                      icon: Icon(Icons.chevron_left_rounded, color: fg),
                    ),
                    IconButton(
                      onPressed: () => setState(
                        () => _slideIdx = (_slideIdx + 1) % slides.length,
                      ),
                      icon: Icon(Icons.chevron_right_rounded, color: fg),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Paylaşılabilir Mat Stüdyo Story Kartı (RepaintBoundary)
          RepaintBoundary(
            key: _shareCardKey,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF0B0B0D),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFF242429)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'OZSOUND · MÜZİK DNA',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: accent,
                        ),
                      ),
                      Text(
                        userName,
                        style: const TextStyle(fontSize: 11, color: Color(0xFFA1A1AA)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    personaTitle,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _statBox('$minutes', isEn ? 'Minutes' : 'Dakika'),
                      const SizedBox(width: 8),
                      _statBox('${liked.length}', isEn ? 'Likes' : 'Beğeni'),
                      const SizedBox(width: 8),
                      _statBox('$earlyCount', isEn ? 'Early 50' : 'İlk 50'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ...topGenres.take(3).map((e) {
                    final pct = ((e.value / totalHits) * 100).round().clamp(8, 100);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                e.key,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                '%$pct',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: accent,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: pct / 100.0,
                              minHeight: 6,
                              backgroundColor: const Color(0xFF1E1E22),
                              valueColor: const AlwaysStoppedAnimation<Color>(accent),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                  const Text(
                    'ozsound.com',
                    style: TextStyle(fontSize: 11, color: Color(0xFF71717A)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (favTrack != null)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isEn ? 'SIGNATURE TRACK' : 'İMZA PARÇAN',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          favTrack.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: fg),
                        ),
                        InkWell(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => ArtistProfileScreen(artist: favTrack.artist),
                            ),
                          ),
                          child: Text(
                            favTrack.artist,
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => music.playTrack(favTrack.id),
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: sub,
                        shape: BoxShape.circle,
                        border: Border.all(color: accent),
                      ),
                      child: const Icon(Icons.play_arrow_rounded, color: accent),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _statBox(String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF131316),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF242429)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: Color(0xFFFF5500),
              ),
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 10.5, color: Color(0xFFA1A1AA)),
            ),
          ],
        ),
      ),
    );
  }
}
