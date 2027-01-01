import 'dart:convert';
import 'package:flutter/widgets.dart';

ImageProvider? decodeDataUrlImage(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final trimmed = raw.trim();
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return NetworkImage(trimmed);
  }
  try {
    final idx = trimmed.indexOf(',');
    final b64 = idx >= 0 ? trimmed.substring(idx + 1) : trimmed;
    return MemoryImage(base64Decode(b64));
  } catch (_) {
    return null;
  }
}

enum SpatialMode {
  standard('Stereo'),
  atmosHrtf('3D Atmos'),
  concertHall('Konser'),
  bassBoost('Bas');

  const SpatialMode(this.label);
  final String label;
}

enum AudioFxPreset {
  normal('Normal'),
  slowedReverb('Slowed + Reverb'),
  nightcore('Nightcore'),
  practice75('Pratik %75');

  const AudioFxPreset(this.label);
  final String label;
}

class EarlyDiscovererBadge {
  const EarlyDiscovererBadge({
    required this.trackId,
    required this.trackTitle,
    required this.artist,
    required this.rankAtDiscovery,
    required this.discoveredAtMs,
  });

  final String trackId;
  final String trackTitle;
  final String artist;
  final int rankAtDiscovery;
  final int discoveredAtMs;

  Map<String, dynamic> toJson() => {
        'trackId': trackId,
        'trackTitle': trackTitle,
        'artist': artist,
        'rankAtDiscovery': rankAtDiscovery,
        'discoveredAtMs': discoveredAtMs,
      };

  factory EarlyDiscovererBadge.fromJson(Map<String, dynamic> json) =>
      EarlyDiscovererBadge(
        trackId: json['trackId']?.toString() ?? '',
        trackTitle: json['trackTitle']?.toString() ?? 'Parça',
        artist: json['artist']?.toString() ?? 'Sanatçı',
        rankAtDiscovery: ((json['rankAtDiscovery'] ?? json['rank']) as num?)
                ?.toInt()
                .clamp(1, 50) ??
            1,
        discoveredAtMs: (json['discoveredAtMs'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
      );
}

const List<String> kTrackGenres = [
  'Tümü',
  'Türkçe Pop',
  'Pop',
  'Indie / Alternatif',
  'Rap / Hip-Hop',
  'Anadolu Rock',
  'Rock / Metal',
  'Arabesk / Fantezi',
  'Türk Halk Müziği',
  'Türk Sanat Müziği',
  'Lo-Fi / Beat',
  'Elektronik / EDM',
  'R&B / Soul',
  'Caz / Blues',
  'Klasik',
  'Akustik',
  'Enstrümantal',
];

List<double> generateWaveform(String seed, {int bars = 48}) {
  var hash = 2166136261;
  for (var i = 0; i < seed.length; i++) {
    hash ^= seed.codeUnitAt(i);
    hash = (hash * 16777619) & 0xffffffff;
  }
  final result = <double>[];
  for (var i = 0; i < bars; i++) {
    hash = (hash * 1664525 + 1013904223) & 0xffffffff;
    final norm = (hash % 1000) / 1000.0;
    final val = 0.22 + (norm * 0.78);
    result.add(double.parse(val.toStringAsFixed(2)));
  }
  return result;
}

String formatTime(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  final m = s ~/ 60;
  final r = s % 60;
  return '$m:${r.toString().padLeft(2, '0')}';
}

class TrackComment {
  const TrackComment({
    required this.id,
    required this.author,
    required this.text,
    this.timestampSec = 0,
    required this.createdAt,
    this.likes = 0,
    this.likedByMe = false,
  });

  final String id;
  final String author;
  final String text;
  final int timestampSec;
  final String createdAt;
  final int likes;
  final bool likedByMe;

  TrackComment copyWith({
    int? likes,
    bool? likedByMe,
  }) =>
      TrackComment(
        id: id,
        author: author,
        text: text,
        timestampSec: timestampSec,
        createdAt: createdAt,
        likes: likes ?? this.likes,
        likedByMe: likedByMe ?? this.likedByMe,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'author': author,
        'text': text,
        'timestampSec': timestampSec,
        'createdAt': createdAt,
        'likes': likes,
        'likedByMe': likedByMe,
      };

  factory TrackComment.fromJson(Map<String, dynamic> json) => TrackComment(
        id: json['id']?.toString() ?? '',
        author: json['author']?.toString() ?? 'Dinleyici',
        text: json['text']?.toString() ?? '',
        timestampSec: (json['timestampSec'] as num?)?.toInt() ?? 0,
        createdAt: json['createdAt']?.toString() ?? 'Az önce',
        likes: (json['likes'] as num?)?.toInt() ?? 0,
        likedByMe: json['likedByMe'] == true,
      );
}

class TrackReaction {
  const TrackReaction({
    required this.id,
    required this.emoji,
    required this.timestampSec,
  });

  final String id;
  final String emoji;
  final int timestampSec;

  Map<String, dynamic> toJson() => {
        'id': id,
        'emoji': emoji,
        'timestampSec': timestampSec,
      };

  factory TrackReaction.fromJson(Map<String, dynamic> json) => TrackReaction(
        id: json['id']?.toString() ?? '',
        emoji: json['emoji']?.toString() ?? '🔥',
        timestampSec: (json['timestampSec'] as num?)?.toInt() ?? 0,
      );
}

class Track {
  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.genre,
    required this.durationSec,
    required this.plays,
    required this.likes,
    this.likedByMe = false,
    this.assetPath,
    this.filePath,
    this.coverImageUrl,
    this.description = '',
    this.lyrics,
    required this.waveform,
    required this.comments,
    this.reactions = const [],
    required this.createdAt,
    this.isUserUploaded = false,
    this.hasCloudAudio = false,
    this.ownerUid,
    this.isUnlistedDemo = false,
    this.demoToken,
    this.releaseAtMs,
    this.album,
    this.tags = const [],
    this.story,
    this.musicalKey,
    this.bpm,
    this.chords,
  });

  final String id;
  final String title;
  final String artist;
  final String genre;
  final int durationSec;
  final int plays;
  final int likes;
  final bool likedByMe;
  final String? assetPath;
  final String? filePath;
  final String? coverImageUrl;
  final String description;
  final String? lyrics;
  final List<double> waveform;
  final List<TrackComment> comments;
  final List<TrackReaction> reactions;
  final String createdAt;
  final bool isUserUploaded;
  final bool hasCloudAudio;
  final String? ownerUid;
  final bool isUnlistedDemo;
  final String? demoToken;
  final int? releaseAtMs;
  final String? album;
  final List<String> tags;
  final String? story;
  final String? musicalKey;
  final int? bpm;
  final String? chords;

  Track copyWith({
    String? title,
    String? artist,
    String? genre,
    String? coverImageUrl,
    bool clearCover = false,
    String? description,
    String? lyrics,
    String? assetPath,
    bool? hasCloudAudio,
    bool? isUnlistedDemo,
    String? demoToken,
    int? releaseAtMs,
    String? album,
    List<String>? tags,
    String? story,
    String? musicalKey,
    int? bpm,
    String? chords,
    int? plays,
    int? likes,
    bool? likedByMe,
    int? durationSec,
    List<TrackComment>? comments,
    List<TrackReaction>? reactions,
  }) {
    return Track(
      id: id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      genre: genre ?? this.genre,
      durationSec: durationSec ?? this.durationSec,
      plays: plays ?? this.plays,
      likes: likes ?? this.likes,
      likedByMe: likedByMe ?? this.likedByMe,
      assetPath: assetPath ?? this.assetPath,
      filePath: filePath,
      coverImageUrl: clearCover ? null : (coverImageUrl ?? this.coverImageUrl),
      description: description ?? this.description,
      lyrics: lyrics ?? this.lyrics,
      waveform: waveform,
      comments: comments ?? this.comments,
      reactions: reactions ?? this.reactions,
      createdAt: createdAt,
      isUserUploaded: isUserUploaded,
      hasCloudAudio: hasCloudAudio ?? this.hasCloudAudio,
      ownerUid: ownerUid,
      isUnlistedDemo: isUnlistedDemo ?? this.isUnlistedDemo,
      demoToken: demoToken ?? this.demoToken,
      releaseAtMs: releaseAtMs ?? this.releaseAtMs,
      album: album ?? this.album,
      tags: tags ?? this.tags,
      story: story ?? this.story,
      musicalKey: musicalKey ?? this.musicalKey,
      bpm: bpm ?? this.bpm,
      chords: chords ?? this.chords,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'genre': genre,
        'durationSec': durationSec,
        'plays': plays,
        'likes': likes,
        'likedByMe': likedByMe,
        'assetPath': assetPath,
        'filePath': filePath,
        'coverImageUrl': coverImageUrl,
        'description': description,
        'lyrics': lyrics,
        'waveform': waveform,
        'comments': comments.map((c) => c.toJson()).toList(),
        'reactions': reactions.map((r) => r.toJson()).toList(),
        'createdAt': createdAt,
        'isUserUploaded': isUserUploaded,
        'hasCloudAudio': hasCloudAudio,
        'ownerUid': ownerUid,
        'isUnlistedDemo': isUnlistedDemo,
        'demoToken': demoToken,
        'releaseAtMs': releaseAtMs,
        'album': album,
        'tags': tags,
        'story': story,
        'musicalKey': musicalKey,
        'bpm': bpm,
        'chords': chords,
      };

  factory Track.fromJson(Map<String, dynamic> json) => Track(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        artist: json['artist']?.toString() ?? '',
        genre: json['genre']?.toString() ?? 'Indie / Alternatif',
        durationSec: (json['durationSec'] as num?)?.toInt() ?? 180,
        plays: (json['plays'] as num?)?.toInt() ?? 0,
        likes: (json['likes'] as num?)?.toInt() ?? 0,
        likedByMe: json['likedByMe'] == true,
        assetPath: json['assetPath']?.toString(),
        filePath: json['filePath']?.toString(),
        coverImageUrl: json['coverImageUrl']?.toString(),
        description: json['description']?.toString() ?? '',
        lyrics: json['lyrics']?.toString(),
        waveform: (json['waveform'] as List?)
                ?.map((e) => (e as num).toDouble())
                .toList() ??
            generateWaveform(json['id']?.toString() ?? 'track'),
        comments: (json['comments'] as List?)
                ?.map((e) => TrackComment.fromJson(Map<String, dynamic>.from(e as Map)))
                .toList() ??
            const [],
        reactions: (json['reactions'] as List?)
                ?.map((e) => TrackReaction.fromJson(Map<String, dynamic>.from(e as Map)))
                .toList() ??
            const [],
        createdAt: json['createdAt']?.toString() ?? '2026-12-09',
        isUserUploaded: json['isUserUploaded'] == true,
        hasCloudAudio: json['hasCloudAudio'] == true,
        ownerUid: json['ownerUid']?.toString(),
        isUnlistedDemo: json['isUnlistedDemo'] == true,
        demoToken: json['demoToken']?.toString(),
        releaseAtMs: (json['releaseAtMs'] as num?)?.toInt(),
        album: json['album']?.toString(),
        tags: (json['tags'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        story: json['story']?.toString(),
        musicalKey: json['musicalKey']?.toString(),
        bpm: (json['bpm'] as num?)?.toInt(),
        chords: json['chords']?.toString(),
      );
}

class Playlist {
  const Playlist({
    required this.id,
    required this.name,
    required this.trackIds,
    required this.createdAt,
  });

  final String id;
  final String name;
  final List<String> trackIds;
  final String createdAt;

  Playlist copyWith({String? name, List<String>? trackIds}) => Playlist(
        id: id,
        name: name ?? this.name,
        trackIds: trackIds ?? this.trackIds,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'trackIds': trackIds,
        'createdAt': createdAt,
      };

  factory Playlist.fromJson(Map<String, dynamic> json) => Playlist(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? 'Liste',
        trackIds: (json['trackIds'] as List?)?.map((e) => e.toString()).toList() ?? const [],
        createdAt: json['createdAt']?.toString() ?? '2026-12-09',
      );
}
