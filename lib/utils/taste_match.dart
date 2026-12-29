import '../models/music_models.dart';

class TasteProfile {
  const TasteProfile({
    this.topGenres = const [],
    this.likedTrackIds = const [],
    this.followedArtists = const [],
  });

  final List<String> topGenres;
  final List<String> likedTrackIds;
  final List<String> followedArtists;

  Map<String, dynamic> toMap() => {
        'topGenres': topGenres.take(6).toList(),
        'likedTrackIds': likedTrackIds.take(40).toList(),
        'followedArtists': followedArtists.take(30).toList(),
      };

  static TasteProfile? fromDynamic(dynamic raw) {
    if (raw is! Map) return null;
    final topGenres = (raw['topGenres'] as List?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .take(10)
            .toList() ??
        const <String>[];
    final likedTrackIds = (raw['likedTrackIds'] as List?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .take(50)
            .toList() ??
        const <String>[];
    final followedArtists = (raw['followedArtists'] as List?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .take(50)
            .toList() ??
        const <String>[];
    if (topGenres.isEmpty && likedTrackIds.isEmpty && followedArtists.isEmpty) {
      return null;
    }
    return TasteProfile(
      topGenres: topGenres,
      likedTrackIds: likedTrackIds,
      followedArtists: followedArtists,
    );
  }
}

class TasteMatchResult {
  const TasteMatchResult({
    required this.score,
    required this.label,
    required this.sharedGenres,
    required this.sharedArtists,
    required this.sharedTrackIds,
  });

  final int score;
  final String label;
  final List<String> sharedGenres;
  final List<String> sharedArtists;
  final List<String> sharedTrackIds;
}

TasteProfile buildTasteProfile({
  required List<String> likedTrackIds,
  required List<String> recentlyPlayedIds,
  required List<String> followedArtists,
  required List<Track> tracks,
}) {
  final trackMap = {for (final t in tracks) t.id: t};
  final genreCounts = <String, int>{};

  for (final id in likedTrackIds) {
    final g = trackMap[id]?.genre.trim();
    if (g != null && g.isNotEmpty) {
      genreCounts[g] = (genreCounts[g] ?? 0) + 2;
    }
  }
  for (final id in recentlyPlayedIds) {
    final g = trackMap[id]?.genre.trim();
    if (g != null && g.isNotEmpty) {
      genreCounts[g] = (genreCounts[g] ?? 0) + 1;
    }
  }

  final sortedGenres = genreCounts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));

  return TasteProfile(
    topGenres: sortedGenres.take(6).map((e) => e.key).toList(),
    likedTrackIds: likedTrackIds.toSet().take(40).toList(),
    followedArtists: followedArtists.toSet().take(30).toList(),
  );
}

double _overlapScore(Set<String> a, Set<String> b) {
  if (a.isEmpty || b.isEmpty) return 0;
  final common = a.intersection(b).length;
  final dice = (2 * common) / (a.length + b.length);
  final minLen = a.length < b.length ? a.length : b.length;
  final simpson = common / minLen;
  return 0.6 * simpson + 0.4 * dice;
}

TasteMatchResult? computeTasteMatch({
  required TasteProfile? mine,
  required TasteProfile? peer,
  String lang = 'tr',
}) {
  if (mine == null || peer == null) return null;

  final myTracks = mine.likedTrackIds.where((e) => e.isNotEmpty).toSet();
  final peerTracks = peer.likedTrackIds.where((e) => e.isNotEmpty).toSet();

  final myArtists = <String, String>{};
  for (final a in mine.followedArtists) {
    final k = a.trim().toLowerCase();
    if (k.isNotEmpty) myArtists[k] = a.trim();
  }
  final peerArtists = <String, String>{};
  for (final a in peer.followedArtists) {
    final k = a.trim().toLowerCase();
    if (k.isNotEmpty) peerArtists[k] = a.trim();
  }

  final myGenres = <String, String>{};
  for (final g in mine.topGenres) {
    final k = g.trim().toLowerCase();
    if (k.isNotEmpty) myGenres[k] = g.trim();
  }
  final peerGenres = <String, String>{};
  for (final g in peer.topGenres) {
    final k = g.trim().toLowerCase();
    if (k.isNotEmpty) peerGenres[k] = g.trim();
  }

  final myHasAny = myTracks.isNotEmpty || myArtists.isNotEmpty || myGenres.isNotEmpty;
  final peerHasAny = peerTracks.isNotEmpty || peerArtists.isNotEmpty || peerGenres.isNotEmpty;
  if (!myHasAny || !peerHasAny) return null;

  final sharedTracks = myTracks.intersection(peerTracks).toList();
  final sharedArtists = myArtists.entries
      .where((e) => peerArtists.containsKey(e.key))
      .map((e) => e.value)
      .toList();
  final sharedGenres = myGenres.entries
      .where((e) => peerGenres.containsKey(e.key))
      .map((e) => e.value)
      .toList();

  double weightedSum = 0;
  double totalWeight = 0;

  if (myTracks.isNotEmpty && peerTracks.isNotEmpty) {
    weightedSum += _overlapScore(myTracks, peerTracks) * 0.45;
    totalWeight += 0.45;
  }
  if (myArtists.isNotEmpty && peerArtists.isNotEmpty) {
    weightedSum += _overlapScore(myArtists.keys.toSet(), peerArtists.keys.toSet()) * 0.30;
    totalWeight += 0.30;
  }
  if (myGenres.isNotEmpty && peerGenres.isNotEmpty) {
    weightedSum += _overlapScore(myGenres.keys.toSet(), peerGenres.keys.toSet()) * 0.25;
    totalWeight += 0.25;
  }

  final rawRatio = totalWeight > 0 ? weightedSum / totalWeight : 0.0;
  final score = rawRatio >= 0.995
      ? 100
      : (rawRatio * 100).round().clamp(12, 99);

  final isEn = lang == 'en';
  final label = score >= 85
      ? (isEn ? 'Music Soulmates' : 'Müzik Ruh İkizi')
      : score >= 65
          ? (isEn ? 'High Harmony' : 'Yüksek Frekans')
          : score >= 40
              ? (isEn ? 'Shared Vibe' : 'Ortak Zevk')
              : (isEn ? 'Fresh Discovery' : 'Yeni Keşif');

  return TasteMatchResult(
    score: score,
    label: label,
    sharedGenres: sharedGenres.take(4).toList(),
    sharedArtists: sharedArtists.take(4).toList(),
    sharedTrackIds: sharedTracks.take(5).toList(),
  );
}
