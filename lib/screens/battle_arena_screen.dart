import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../widgets/auth_sheet.dart';
import 'artist_profile_screen.dart';

class BattleArenaScreen extends StatefulWidget {
  const BattleArenaScreen({super.key});

  @override
  State<BattleArenaScreen> createState() => _BattleArenaScreenState();
}

class _BattleArenaScreenState extends State<BattleArenaScreen> {
  late final String _weekKey = getCurrentWeekKey();
  String? _votingMatchId;

  static int _hashSeed(String input) {
    var h = 2166136261;
    for (var i = 0; i < input.length; i++) {
      h ^= input.codeUnitAt(i);
      h = (h * 16777619) & 0xffffffff;
    }
    return h;
  }

  List<({String matchId, String label, Track trackA, Track trackB})> _buildMatchups(
    List<Track> allTracks,
    bool isEn,
  ) {
    final eligible = allTracks.where((t) => !t.isUnlistedDemo).toList();
    if (eligible.length < 2) return const [];
    eligible.sort((a, b) =>
        _hashSeed('$_weekKey::${a.id}').compareTo(_hashSeed('$_weekKey::${b.id}')));
    final maxMatches = (eligible.length ~/ 2).clamp(0, 4);
    return List.generate(maxMatches, (i) {
      return (
        matchId: 'm${i + 1}',
        label: isEn ? 'Match #${i + 1}' : 'Eşleşme #${i + 1}',
        trackA: eligible[i * 2],
        trackB: eligible[i * 2 + 1],
      );
    });
  }

  Future<void> _vote({
    required String matchId,
    required String choice,
    required Track track,
  }) async {
    final cloud = context.read<CloudSyncService>();
    final isEn = context.read<MusicProvider>().lang == 'en';
    if (cloud.user == null) {
      final ok = await showAuthSheet(context);
      if (!mounted || !ok || cloud.user == null) return;
    }
    setState(() => _votingMatchId = matchId);
    final err = await cloud.castBattleVote(
      weekKey: _weekKey,
      matchId: matchId,
      choice: choice,
      trackId: track.id,
    );
    if (!mounted) return;
    setState(() => _votingMatchId = null);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          err ??
              (isEn
                  ? 'Voted for "${track.title}"!'
                  : '"${track.title}" için oyun kaydedildi!'),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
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

    final matchups = _buildMatchups(music.tracks, isEn);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        title: Row(
          children: [
            const Icon(Icons.bolt_rounded, color: accent, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isEn ? 'Weekly 1v1 Battle Arena' : 'Haftalık 1v1 Düello',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fg),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(99),
                border: Border.all(color: accent.withValues(alpha: 0.4)),
              ),
              child: Text(
                _weekKey,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
      ),
      body: StreamBuilder<List<BattleVote>>(
        stream: cloud.streamBattleVotes(_weekKey),
        builder: (context, snap) {
          final votes = snap.data ?? const <BattleVote>[];
          final counts = <String, int>{};
          for (final v in votes) {
            if (v.trackId.isNotEmpty) {
              counts[v.trackId] = (counts[v.trackId] ?? 0) + 1;
            }
          }
          final topChampions = counts.entries
              .map((e) => (
                    track: music.tracks.where((t) => t.id == e.key).firstOrNull,
                    count: e.value,
                  ))
              .where((x) => x.track != null)
              .toList()
            ..sort((a, b) => b.count.compareTo(a.count));

          if (matchups.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  isEn
                      ? 'At least 2 tracks are required to start a battle.'
                      : 'Düello başlatmak için en az 2 parça gerekiyor.',
                  style: TextStyle(fontSize: 13, color: muted),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            children: [
              if (topChampions.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.emoji_events_rounded, size: 16, color: accent),
                          const SizedBox(width: 6),
                          Text(
                            isEn ? 'WEEKLY CHAMPIONS' : 'HAFTANIN ŞAMPİYONLARI',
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
                      ...topChampions.take(3).toList().asMap().entries.map((entry) {
                        final idx = entry.key;
                        final tr = entry.value.track!;
                        final cnt = entry.value.count;
                        final isPlayingThis =
                            music.activeTrackId == tr.id && music.isPlaying;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: sub,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: border),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 26,
                                height: 26,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: idx == 0 ? accent : border,
                                  borderRadius: BorderRadius.circular(8),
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
                                      tr.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: fg,
                                      ),
                                    ),
                                    Text(
                                      tr.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 11, color: muted),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                '$cnt ${isEn ? 'votes' : 'oy'}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(width: 8),
                              InkWell(
                                onTap: () => music.activeTrackId == tr.id
                                    ? music.togglePlayPause()
                                    : music.playTrack(tr.id),
                                borderRadius: BorderRadius.circular(99),
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: const BoxDecoration(
                                    color: accent,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isPlayingThis
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 17,
                                    color: Colors.white,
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
              ],
              ...matchups.map((m) {
                final matchVotes = votes.where((v) => v.matchId == m.matchId).toList();
                final votesA = matchVotes.where((v) => v.choice == 'A').length;
                final votesB = matchVotes.where((v) => v.choice == 'B').length;
                final total = votesA + votesB;
                final pctA = total > 0 ? ((votesA / total) * 100).round() : 50;
                final pctB = total > 0 ? 100 - pctA : 50;
                final myUid = cloud.user?.uid;
                final myVote = myUid == null
                    ? null
                    : matchVotes.where((v) => v.uid == myUid).firstOrNull?.choice;

                Widget buildSide(String side, Track tr, int count, int pct) {
                  final playing = music.activeTrackId == tr.id && music.isPlaying;
                  final selected = myVote == side;
                  final cover = decodeDataUrlImage(tr.coverImageUrl);
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: selected ? accent.withValues(alpha: 0.1) : sub,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: selected ? accent : border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            InkWell(
                              onTap: () => music.activeTrackId == tr.id
                                  ? music.togglePlayPause()
                                  : music.playTrack(tr.id),
                              borderRadius: BorderRadius.circular(10),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Container(
                                    width: 52,
                                    height: 52,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10),
                                      color: card,
                                      border: Border.all(color: border),
                                      image: cover != null
                                          ? DecorationImage(image: cover, fit: BoxFit.cover)
                                          : null,
                                    ),
                                  ),
                                  Container(
                                    width: 28,
                                    height: 28,
                                    decoration: const BoxDecoration(
                                      color: accent,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      playing
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: card,
                                          borderRadius: BorderRadius.circular(5),
                                        ),
                                        child: Text(
                                          side,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w900,
                                            color: accent,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          tr.genre,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 11, color: muted),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    tr.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: fg,
                                    ),
                                  ),
                                  InkWell(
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
                                      style: TextStyle(fontSize: 11.5, color: muted),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '%$pct · $count ${isEn ? 'votes' : 'oy'}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: selected ? accent : muted,
                              ),
                            ),
                            FilledButton.icon(
                              onPressed: _votingMatchId == m.matchId
                                  ? null
                                  : () => _vote(
                                        matchId: m.matchId,
                                        choice: side,
                                        track: tr,
                                      ),
                              icon: Icon(
                                selected ? Icons.check_rounded : Icons.how_to_vote_rounded,
                                size: 15,
                                color: selected ? Colors.white : fg,
                              ),
                              label: Text(
                                selected
                                    ? (isEn ? 'Voted' : 'Oylandı')
                                    : (isEn ? 'Vote $side' : '$side Oy Ver'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: selected ? Colors.white : fg,
                                ),
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: selected ? accent : card,
                                side: BorderSide(color: selected ? accent : border),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                shape: const StadiumBorder(),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }

                return Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            m.label.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: accent,
                            ),
                          ),
                          Text(
                            '$total ${isEn ? 'votes' : 'oy'}',
                            style: TextStyle(fontSize: 11.5, color: muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      buildSide('A', m.trackA, votesA, pctA),
                      const SizedBox(height: 8),
                      buildSide('B', m.trackB, votesB, pctB),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: SizedBox(
                          height: 7,
                          child: Row(
                            children: [
                              Expanded(
                                flex: pctA.clamp(1, 99),
                                child: Container(color: accent),
                              ),
                              Expanded(
                                flex: pctB.clamp(1, 99),
                                child: Container(
                                  color: dark
                                      ? const Color(0xFF3F3F46)
                                      : const Color(0xFF52525B),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}
