import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/catalog_tracks.dart';
import '../models/music_models.dart';

const String _kIMissYouLyrics = '''[00:28.0] I miss you, where are you hiding?
[00:31.5] I miss you, your soul's not lighting up now
[00:36.0] I miss you, and the hope once shining through you
[00:42.5] Did someone hurt you?
[00:44.5] Did you give in to bribery?
[00:48.0] Did fear wrap around you?
[00:51.5] Did power strong-arm liberty?
[00:55.5] I would forgive you
[00:58.5] If you would be the change again
[01:02.5] And I could support you
[01:05.5] If freedom rang aloud again
[01:09.0] You're missing
[01:12.5] Where men with courage stand somehow
[01:16.0] You're missing
[01:19.0] Will you listen now?
[01:22.5] I miss you, overturning exec misuse
[01:27.5] Of commander-in-chief signature
[01:32.0] But now you're doling out the dollar
[01:36.5] But I would forgive you
[01:39.5] If you would be the change again
[01:43.0] And I could support you
[01:46.5] If freedom rang aloud again
[01:50.0] You're missing
[01:53.5] Where men with courage stand somehow
[01:56.8] You're missing
[02:00.0] Will you listen now?
[02:04.0] Will you listen now?
[02:07.0] You're missing
[02:13.8] You're missing
[02:20.8] I'm afraid to fly where nothing's sacred
[02:24.3] Afraid to trust this house of fakers
[02:27.8] Made a lie of justice, is she blind?
[02:32.5] I am in terror now
[02:38.5] Did someone hurt you?
[02:41.0] Did you give in to bribery?
[02:44.5] Did fear wrap around you?
[02:48.0] Did power strong-arm liberty?
[02:51.5] I would forgive you
[02:55.0] If you would be the change again
[02:58.5] And I could support you
[03:02.0] If freedom rang aloud again
[03:05.5] You're missing
[03:09.0] Where men with courage stand somehow
[03:12.0] You're missing
[03:15.5] Will you listen now?
[03:19.0] Will you listen now?
[03:22.2] I miss you
[03:26.0] Will you listen now?
[03:29.2] I miss you
[03:33.0] Will you listen now?
[03:36.2] I miss you
[03:39.8] Will you listen now?
[03:43.0] Will you listen now?''';

final List<Track> kInitialTracks = [
  Track(
    id: 'track-cc-i-miss-you',
    title: 'I Miss You',
    artist: 'Gonzo feat. Snowflake',
    genre: 'Indie / Alternatif',
    durationSec: 228,
    plays: 1,
    likes: 0,
    assetPath: 'https://ozsound.com/audio/gonzo_i_miss_u.mp3',
    description: 'Telifsiz (CC-BY 3.0) bağımsız indie-rock vokal kaydı — senkronize sözlerle.',
    story:
        'Creative Commons CC-BY 3.0 telifsiz bağımsız kayıt. Vokal: Snowflake, Prodüksiyon: Gonzo (ccMixter).',
    musicalKey: 'Am',
    bpm: 124,
    chords: 'Am - F - C - G',
    lyrics: _kIMissYouLyrics,
    waveform: generateWaveform('track-cc-i-miss-you'),
    comments: const [],
    tags: const ['telifsiz', 'indie', 'vokal', 'cc-by'],
    createdAt: '2026-12-16',
  ),
  ...buildCatalogTracks(),
];

Map<String, Map<String, String>> buildInitialArtistProfiles() {
  return {
    for (final entry in kCatalogArtistMeta.entries)
      entry.key: {
        'bio': entry.value.bio,
        'avatarDataUrl': entry.value.avatarUrl,
        'bannerDataUrl': entry.value.bannerUrl,
        'events': jsonEncode(entry.value.events),
      },
  };
}

final List<Playlist> kInitialPlaylists = [
  const Playlist(
    id: 'pl-1',
    name: 'Favorilerim',
    trackIds: [],
    createdAt: '2026-12-14',
  ),
];

class MusicProvider extends ChangeNotifier {
  MusicProvider({bool enableAudio = true}) : _enableAudio = enableAudio {
    if (_enableAudio) {
      _player = AudioPlayer(
        handleInterruptions: true,
        androidApplyAudioAttributes: true,
      );
      _configureAudioSession();
      _bindPlayerStreams();
    }
    _loadLocalState();
  }

  Future<void> _configureAudioSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
    } catch (e) {
      debugPrint('AudioSession yapılandırma uyarısı: $e');
    }
  }

  static const _storageKey = 'ozsound_mobile_state_v2';

  final bool _enableAudio;
  AudioPlayer? _player;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlayerState>? _stateSub;
  Timer? _sleepTimer;

  List<Track> _tracks = List<Track>.from(kInitialTracks);
  List<Playlist> _playlists = List<Playlist>.from(kInitialPlaylists);
  List<String> _followedArtists = [];
  List<String> _recentlyPlayedIds = [];
  List<String> _upNextIds = [];
  List<EarlyDiscovererBadge> _earlyBadges = [];
  Map<String, String> _offlinePaths = {};
  Map<String, Map<String, String>> _artistProfiles = buildInitialArtistProfiles();
  Map<String, String> _myProfile = {
    'displayName': '',
    'bio': 'OzSound üzerinde müzik dinleyen ve paylaşan bağımsız sanatçı.',
  };

  String? _activeTrackId;
  bool _isPlaying = false;
  bool _shuffle = false;
  bool _repeatOne = false;
  bool _radioMode = true;
  bool _darkMode = true;
  bool _crossfadeEnabled = true;
  String _lang = 'tr';
  List<double> _eqBands = [0, 0, 0, 0, 0];
  String _eqPreset = 'Düz';
  double _playbackRate = 1.0;
  SpatialMode _spatialMode = SpatialMode.standard;
  AudioFxPreset _audioFxPreset = AudioFxPreset.normal;
  int? _sleepMinutesLeft;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  int? _loopASec;
  int? _loopBSec;

  String _selectedGenre = 'Tümü';
  String _searchQuery = '';
  String _sortBy = 'recent'; // recent | plays | likes
  bool _onlyFollowing = false;
  String? _selectedTag;
  String? _selectedArtist;

  VoidCallback? onCloudRelevantStateChanged;
  Future<String?> Function(String trackId)? onFetchCloudAudioFile;
  void Function(Track track)? onTrackPlayed;
  void Function(Track track)? onTrackLiked;

  List<Track> get tracks => _tracks;
  List<Playlist> get playlists => _playlists;
  List<String> get followedArtists => _followedArtists;
  List<String> get recentlyPlayedIds => _recentlyPlayedIds;
  List<EarlyDiscovererBadge> get earlyBadges => _earlyBadges;
  List<String> get upNextIds => _upNextIds;
  List<Track> get upNextTracks {
    final map = {for (final t in _tracks) t.id: t};
    return _upNextIds.map((id) => map[id]).whereType<Track>().toList();
  }
  Map<String, Map<String, String>> get artistProfiles => _artistProfiles;
  Map<String, String> get myProfile => _myProfile;
  bool get isListenerAccount => _myProfile['accountRole'] == 'listener';
  Set<String> get offlineTrackIds => _offlinePaths.keys.toSet();
  List<Track> get offlineTracks =>
      _tracks.where((t) => _offlinePaths.containsKey(t.id)).toList();
  String? get activeTrackId => _activeTrackId;
  bool get isPlaying => _isPlaying;
  bool get shuffle => _shuffle;
  bool get repeatOne => _repeatOne;
  bool get radioMode => _radioMode;
  bool get darkMode => _darkMode;
  bool get crossfadeEnabled => _crossfadeEnabled;
  String get lang => _lang;
  List<double> get eqBands => _eqBands;
  String get eqPreset => _eqPreset;
  double get playbackRate => _playbackRate;

  static const List<String> eqLabels = ['60Hz', '230Hz', '910Hz', '3.6kHz', '14kHz'];
  static const Map<String, List<double>> eqPresets = {
    'Düz': [0, 0, 0, 0, 0],
    'Pop': [-1, 2, 4, 2, -1],
    'Rock': [4, 2, -1, 3, 4],
    'Akustik': [2, 1, 2, 3, 2],
    'Bas': [7, 4, 0, -1, 1],
    'Vokal': [-2, 0, 4, 4, 1],
  };
  SpatialMode get spatialMode => _spatialMode;
  AudioFxPreset get audioFxPreset => _audioFxPreset;
  int? get sleepMinutesLeft => _sleepMinutesLeft;
  Duration get position => _position;
  Duration get duration => _duration;
  int? get loopASec => _loopASec;
  int? get loopBSec => _loopBSec;
  String get selectedGenre => _selectedGenre;
  String get searchQuery => _searchQuery;
  String get sortBy => _sortBy;
  bool get onlyFollowing => _onlyFollowing;
  String? get selectedTag => _selectedTag;
  String? get selectedArtist => _selectedArtist;

  Track? get activeTrack {
    if (_activeTrackId == null) return null;
    for (final t in _tracks) {
      if (t.id == _activeTrackId) return t;
    }
    return null;
  }

  List<String> get likedTrackIds =>
      _tracks.where((t) => t.likedByMe).map((t) => t.id).toList();

  List<Track> get likedTracks => _tracks.where((t) => t.likedByMe).toList();

  List<Track> get recentlyPlayedTracks {
    final map = {for (final t in _tracks) t.id: t};
    return _recentlyPlayedIds.map((id) => map[id]).whereType<Track>().toList();
  }

  static String? findMatchingLyricLine(String? lyrics, String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (lyrics == null || lyrics.isEmpty || q.length < 2) return null;
    final tagRe = RegExp(r'\[\d{1,2}:\d{2}(?:\.\d{1,3})?\]');
    for (final rawLine in lyrics.split(RegExp(r'\r?\n'))) {
      final clean = rawLine.replaceAll(tagRe, '').trim();
      if (clean.isNotEmpty && clean.toLowerCase().contains(q)) {
        return clean;
      }
    }
    return null;
  }

  List<Track> get upcomingTracks {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final list = _tracks
        .where((t) =>
            !t.isUnlistedDemo && t.releaseAtMs != null && t.releaseAtMs! > nowMs)
        .toList()
      ..sort((a, b) => (a.releaseAtMs ?? 0).compareTo(b.releaseAtMs ?? 0));
    return list;
  }

  List<Track> get filteredTracks {
    final q = _searchQuery.trim().toLowerCase();
    final tagRe = RegExp(r'\[\d{1,2}:\d{2}(?:\.\d{1,3})?\]');
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final list = _tracks.where((t) {
      if (t.isUnlistedDemo) return false;
      if (t.releaseAtMs != null && t.releaseAtMs! > nowMs) return false;
      if (_onlyFollowing && !_followedArtists.contains(t.artist)) return false;
      if (_selectedTag != null && !t.tags.contains(_selectedTag)) return false;
      if (_selectedArtist != null && t.artist != _selectedArtist) return false;
      if (_selectedGenre != 'Tümü' && t.genre != _selectedGenre) return false;
      if (q.isNotEmpty) {
        final cleanLyrics = (t.lyrics ?? '').replaceAll(tagRe, ' ').toLowerCase();
        final matches = t.title.toLowerCase().contains(q) ||
            t.artist.toLowerCase().contains(q) ||
            t.genre.toLowerCase().contains(q) ||
            t.tags.any((tg) => tg.toLowerCase().contains(q)) ||
            cleanLyrics.contains(q);
        if (!matches) return false;
      }
      return true;
    }).toList();

    if (_sortBy == 'plays') {
      list.sort((a, b) => b.plays.compareTo(a.plays));
    } else if (_sortBy == 'likes') {
      list.sort((a, b) => b.likes.compareTo(a.likes));
    }
    return list;
  }

  void _bindPlayerStreams() {
    final p = _player;
    if (p == null) return;
    _posSub = p.positionStream.listen((pos) {
      _position = pos;
      if (_loopASec != null &&
          _loopBSec != null &&
          _loopBSec! > _loopASec! &&
          pos.inSeconds >= _loopBSec!) {
        seek(Duration(seconds: _loopASec!));
      }
      notifyListeners();
    });
    _stateSub = p.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.completed) {
        playNext();
      }
    });
  }

  Future<void> _loadLocalState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      if (map['darkMode'] is bool) _darkMode = map['darkMode'] as bool;
      if (map['crossfadeEnabled'] is bool) {
        _crossfadeEnabled = map['crossfadeEnabled'] as bool;
      }
      if (map['lang'] is String && (map['lang'] == 'tr' || map['lang'] == 'en')) {
        _lang = map['lang'] as String;
      }
      if (map['eqBands'] is List && (map['eqBands'] as List).length == 5) {
        _eqBands = (map['eqBands'] as List).map((e) => (e as num).toDouble()).toList();
      }
      if (map['eqPreset'] is String) {
        _eqPreset = map['eqPreset'] as String;
      }
      if (map['followedArtists'] is List) {
        _followedArtists =
            (map['followedArtists'] as List).map((e) => e.toString()).toList();
      }
      if (map['recentlyPlayedIds'] is List) {
        _recentlyPlayedIds =
            (map['recentlyPlayedIds'] as List).map((e) => e.toString()).toList();
      }
      if (map['earlyBadges'] is List) {
        _earlyBadges = (map['earlyBadges'] as List)
            .whereType<Map>()
            .map((e) => EarlyDiscovererBadge.fromJson(Map<String, dynamic>.from(e)))
            .where((b) => b.trackId.isNotEmpty)
            .take(20)
            .toList();
      }
      if (map['offlinePaths'] is Map) {
        _offlinePaths = (map['offlinePaths'] as Map)
            .map((k, v) => MapEntry(k.toString(), v.toString()));
      }
      if (map['artistProfiles'] is Map) {
        final loadedProfiles = (map['artistProfiles'] as Map).map((k, v) {
          final inner = v is Map
              ? v.map((ik, iv) => MapEntry(ik.toString(), iv.toString()))
              : <String, String>{};
          return MapEntry(k.toString(), inner);
        });
        _artistProfiles = {...buildInitialArtistProfiles(), ...loadedProfiles};
      }
      if (map['myProfile'] is Map) {
        _myProfile = {
          ..._myProfile,
          ...(map['myProfile'] as Map)
              .map((k, v) => MapEntry(k.toString(), v.toString())),
        };
      }
      if (map['playlists'] is List) {
        final loaded = (map['playlists'] as List)
            .map((e) => Playlist.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        if (loaded.isNotEmpty) _playlists = loaded;
      }
      if (map['likedTrackIds'] is List) {
        final likedSet =
            (map['likedTrackIds'] as List).map((e) => e.toString()).toSet();
        _tracks = _tracks
            .map((t) => t.copyWith(likedByMe: likedSet.contains(t.id)))
            .toList();
      }
      notifyListeners();
    } catch (_) {
      // Ignore storage read errors in tests or fresh installs
    }
  }

  Future<void> _saveLocalState({bool notifyCloud = true}) async {
    if (notifyCloud) {
      onCloudRelevantStateChanged?.call();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final data = {
        'darkMode': _darkMode,
        'crossfadeEnabled': _crossfadeEnabled,
        'lang': _lang,
        'eqBands': _eqBands,
        'eqPreset': _eqPreset,
        'likedTrackIds': likedTrackIds,
        'followedArtists': _followedArtists,
        'recentlyPlayedIds': _recentlyPlayedIds,
        'earlyBadges': _earlyBadges.map((b) => b.toJson()).toList(),
        'offlinePaths': _offlinePaths,
        'artistProfiles': _artistProfiles,
        'myProfile': _myProfile,
        'playlists': _playlists.map((p) => p.toJson()).toList(),
      };
      await prefs.setString(_storageKey, jsonEncode(data));
    } catch (_) {}
  }

  void updateArtistProfile(
    String artist, {
    String? bio,
    String? avatarDataUrl,
    String? bannerDataUrl,
    String? ownerUid,
    String? eventsJson,
    String? supportIban,
    String? supportLink,
    bool removeAvatar = false,
    bool removeBanner = false,
  }) {
    final prev = Map<String, String>.from(_artistProfiles[artist] ?? {});
    if (bio != null) prev['bio'] = bio.trim();
    if (ownerUid != null && ownerUid.isNotEmpty) prev['ownerUid'] = ownerUid;
    if (eventsJson != null) prev['events'] = eventsJson;
    if (supportIban != null) {
      if (supportIban.trim().isEmpty) {
        prev.remove('supportIban');
      } else {
        prev['supportIban'] = supportIban.trim();
      }
    }
    if (supportLink != null) {
      if (supportLink.trim().isEmpty) {
        prev.remove('supportLink');
      } else {
        prev['supportLink'] = supportLink.trim();
      }
    }
    if (removeAvatar) {
      prev.remove('avatarDataUrl');
    } else if (avatarDataUrl != null) {
      prev['avatarDataUrl'] = avatarDataUrl;
    }
    if (removeBanner) {
      prev.remove('bannerDataUrl');
    } else if (bannerDataUrl != null) {
      prev['bannerDataUrl'] = bannerDataUrl;
    }
    _artistProfiles = {..._artistProfiles, artist: prev};
    _saveLocalState();
    notifyListeners();
  }

  void updateMyProfile({
    String? displayName,
    String? bio,
    String? accountRole,
    String? instagram,
    String? youtube,
    String? website,
    String? avatarDataUrl,
    String? bannerDataUrl,
    String? ownerUid,
    bool removeAvatar = false,
    bool removeBanner = false,
  }) {
    final next = Map<String, String>.from(_myProfile);
    if (displayName != null) next['displayName'] = displayName.trim();
    if (bio != null) next['bio'] = bio.trim();
    if (accountRole != null && (accountRole == 'artist' || accountRole == 'listener')) {
      next['accountRole'] = accountRole;
    }
    if (instagram != null) next['instagram'] = instagram.trim();
    if (youtube != null) next['youtube'] = youtube.trim();
    if (website != null) next['website'] = website.trim();
    if (removeAvatar) {
      next.remove('avatarDataUrl');
    } else if (avatarDataUrl != null) {
      next['avatarDataUrl'] = avatarDataUrl;
    }
    if (removeBanner) {
      next.remove('bannerDataUrl');
    } else if (bannerDataUrl != null) {
      next['bannerDataUrl'] = bannerDataUrl;
    }
    _myProfile = next;
    final artistKey = (next['displayName'] ?? '').trim();
    if (artistKey.isNotEmpty && next['accountRole'] != 'listener') {
      final prevArtist = Map<String, String>.from(_artistProfiles[artistKey] ?? {});
      prevArtist['bio'] = next['bio'] ?? '';
      if ((next['instagram'] ?? '').isNotEmpty) prevArtist['instagram'] = next['instagram']!;
      if ((next['youtube'] ?? '').isNotEmpty) prevArtist['youtube'] = next['youtube']!;
      if ((next['website'] ?? '').isNotEmpty) prevArtist['website'] = next['website']!;
      if (ownerUid != null && ownerUid.isNotEmpty) prevArtist['ownerUid'] = ownerUid;
      if (removeAvatar) {
        prevArtist.remove('avatarDataUrl');
      } else if (next['avatarDataUrl'] != null) {
        prevArtist['avatarDataUrl'] = next['avatarDataUrl']!;
      }
      if (removeBanner) {
        prevArtist.remove('bannerDataUrl');
      } else if (next['bannerDataUrl'] != null) {
        prevArtist['bannerDataUrl'] = next['bannerDataUrl']!;
      }
      _artistProfiles = {..._artistProfiles, artistKey: prevArtist};
    }
    _saveLocalState();
    notifyListeners();
  }

  void hydrateFromCloud({
    required List<String> likedTrackIds,
    required List<String> followedArtists,
    required List<String> recentlyPlayedIds,
    required List<Playlist> playlists,
    List<EarlyDiscovererBadge>? earlyBadges,
    Map<String, Map<String, String>>? artistProfiles,
    Map<String, String>? myProfile,
  }) {
    final likedSet = likedTrackIds.toSet();
    _followedArtists = List<String>.from(followedArtists);
    _recentlyPlayedIds = List<String>.from(recentlyPlayedIds);
    if (earlyBadges != null && earlyBadges.isNotEmpty) {
      final merged = <String, EarlyDiscovererBadge>{
        for (final b in earlyBadges) b.trackId: b,
        for (final b in _earlyBadges) b.trackId: b,
      };
      _earlyBadges = merged.values.take(20).toList();
    }
    if (playlists.isNotEmpty) {
      _playlists = List<Playlist>.from(playlists);
    }
    if (artistProfiles != null && artistProfiles.isNotEmpty) {
      _artistProfiles = {..._artistProfiles, ...artistProfiles};
    }
    if (myProfile != null && myProfile.isNotEmpty) {
      final mergedProfile = {..._myProfile, ...myProfile};
      if ((myProfile['displayName'] ?? '').trim().isEmpty &&
          (_myProfile['displayName'] ?? '').trim().isNotEmpty) {
        mergedProfile['displayName'] = _myProfile['displayName']!;
      }
      _myProfile = mergedProfile;
    }
    _tracks = _tracks
        .map((t) => t.copyWith(likedByMe: likedSet.contains(t.id)))
        .toList();
    _saveLocalState(notifyCloud: false);
    notifyListeners();
  }

  void mergeCommunityComments(Map<String, List<TrackComment>> byTrack) {
    if (byTrack.isEmpty) return;
    _tracks = _tracks.map((t) {
      final incoming = byTrack[t.id];
      if (incoming == null || incoming.isEmpty) return t;
      final seen = incoming.map((c) => '${c.author}|${c.text}|${c.timestampSec}').toSet();
      final localOnly = t.comments
          .where((c) => !seen.contains('${c.author}|${c.text}|${c.timestampSec}'))
          .toList();
      return t.copyWith(comments: [...incoming, ...localOnly]);
    }).toList();
    notifyListeners();
  }

  void mergeCommunityTracks(List<Track> communityTracks) {
    final byId = {for (final ct in communityTracks) ct.id: ct};
    // Buluttan silinen veya reddedilen kullanıcı yüklemelerini yerel listeden de temizle
    final surviving = _tracks
        .where((local) => !local.isUserUploaded || byId.containsKey(local.id))
        .toList();
    final existingIds = surviving.map((t) => t.id).toSet();

    // Mevcut şarkıları buluttan gelen güncel söz, kapak, albüm, etiket ve dinlenme sayısıyla güncelle
    final updatedExisting = surviving.map((local) {
      final cloud = byId[local.id];
      if (cloud == null) return local;
      return local.copyWith(
        title: cloud.title.isNotEmpty ? cloud.title : local.title,
        artist: cloud.artist.isNotEmpty ? cloud.artist : local.artist,
        genre: cloud.genre.isNotEmpty ? cloud.genre : local.genre,
        description: cloud.description.isNotEmpty ? cloud.description : local.description,
        lyrics: cloud.lyrics ?? local.lyrics,
        coverImageUrl: (cloud.coverImageUrl != null && cloud.coverImageUrl!.isNotEmpty)
            ? cloud.coverImageUrl
            : local.coverImageUrl,
        album: (cloud.album != null && cloud.album!.isNotEmpty) ? cloud.album : local.album,
        tags: cloud.tags.isNotEmpty ? cloud.tags : local.tags,
        durationSec: cloud.durationSec > 0 ? cloud.durationSec : local.durationSec,
        plays: cloud.plays > local.plays ? cloud.plays : local.plays,
      );
    }).toList();

    final fresh = communityTracks.where((t) => !existingIds.contains(t.id)).toList();
    _tracks = [...fresh, ...updatedExisting];
    final activeExists = _activeTrackId != null && _tracks.any((t) => t.id == _activeTrackId);
    if (!activeExists) {
      _player?.stop();
      _isPlaying = false;
      _activeTrackId = _tracks.isNotEmpty ? _tracks.first.id : null;
      _duration = _tracks.isNotEmpty
          ? Duration(seconds: _tracks.first.durationSec)
          : Duration.zero;
    }
    notifyListeners();
  }

  void resetUserSession() {
    _player?.stop();
    _isPlaying = false;
    _tracks = _tracks.map((t) => t.copyWith(likedByMe: false)).toList();
    _followedArtists = [];
    _recentlyPlayedIds = [];
    _earlyBadges = [];
    _upNextIds = [];
    _playlists = [
      Playlist(
        id: 'pl-1',
        name: 'Favorilerim',
        trackIds: const [],
        createdAt: DateTime.now().toIso8601String().substring(0, 10),
      ),
    ];
    _artistProfiles = buildInitialArtistProfiles();
    _myProfile = {};
    _selectedArtist = null;
    _onlyFollowing = false;
    _saveLocalState(notifyCloud: false);
    notifyListeners();
  }

  void updateTrackLyrics(String trackId, String lyrics) {
    _tracks = _tracks
        .map((t) => t.id == trackId ? t.copyWith(lyrics: lyrics) : t)
        .toList();
    _saveLocalState(notifyCloud: false);
    notifyListeners();
  }

  void toggleDarkMode() {
    _darkMode = !_darkMode;
    _saveLocalState(notifyCloud: false);
    notifyListeners();
  }

  void toggleCrossfade() {
    _crossfadeEnabled = !_crossfadeEnabled;
    _saveLocalState(notifyCloud: false);
    notifyListeners();
  }

  void toggleLang() {
    _lang = _lang == 'tr' ? 'en' : 'tr';
    _saveLocalState(notifyCloud: false);
    notifyListeners();
  }

  void setEqBand(int index, double gainDb) {
    if (index < 0 || index >= _eqBands.length) return;
    final next = List<double>.from(_eqBands);
    next[index] = gainDb.clamp(-12.0, 12.0);
    _eqBands = next;
    _eqPreset = 'Özel';
    _saveLocalState(notifyCloud: false);
    notifyListeners();
  }

  void applyEqPreset(String presetName) {
    final vals = eqPresets[presetName];
    if (vals == null) return;
    _eqBands = List<double>.from(vals);
    _eqPreset = presetName;
    _saveLocalState(notifyCloud: false);
    notifyListeners();
  }

  void setSelectedGenre(String genre) {
    _selectedGenre = genre;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setSortBy(String sort) {
    _sortBy = sort;
    notifyListeners();
  }

  void toggleOnlyFollowing() {
    _onlyFollowing = !_onlyFollowing;
    notifyListeners();
  }

  void setSelectedTag(String? tag) {
    _selectedTag = _selectedTag == tag ? null : tag;
    notifyListeners();
  }

  void setSelectedArtist(String? artist) {
    _selectedArtist = artist;
    notifyListeners();
  }

  void toggleShuffle() {
    _shuffle = !_shuffle;
    notifyListeners();
  }

  void toggleRepeatOne() {
    _repeatOne = !_repeatOne;
    notifyListeners();
  }

  Future<void> _applySpeedAndPitch() async {
    if (_player == null) return;
    double speed = _playbackRate;
    double pitch = 1.0;
    switch (_audioFxPreset) {
      case AudioFxPreset.normal:
        speed = _playbackRate;
        pitch = 1.0;
        break;
      case AudioFxPreset.slowedReverb:
        speed = 0.84;
        pitch = 0.88;
        break;
      case AudioFxPreset.nightcore:
        speed = 1.22;
        pitch = 1.15;
        break;
      case AudioFxPreset.practice75:
        speed = 0.75;
        pitch = 1.0;
        break;
    }
    try {
      await _player!.setSpeed(speed);
    } catch (_) {}
    try {
      await _player!.setPitch(pitch);
    } catch (_) {}
  }

  Future<void> setPlaybackRate(double rate) async {
    _playbackRate = rate;
    await _applySpeedAndPitch();
    notifyListeners();
  }

  Future<void> setAudioFxPreset(AudioFxPreset preset) async {
    _audioFxPreset = preset;
    await _applySpeedAndPitch();
    notifyListeners();
  }

  Future<void> pausePlayback() async {
    _isPlaying = false;
    notifyListeners();
    try {
      await _player?.pause();
    } catch (_) {}
  }

  bool awardEarlyBadgeIfEligible(Track track, {String? currentUid}) {
    if (currentUid == null || currentUid.isEmpty) return false;
    if (track.isUnlistedDemo || !track.isUserUploaded) return false;
    if (track.ownerUid != null && track.ownerUid == currentUid) return false;
    if (track.plays > 50) return false;
    if (_earlyBadges.length >= 20 ||
        _earlyBadges.any((b) => b.trackId == track.id)) {
      return false;
    }
    final rank = track.plays.clamp(1, 50);
    _earlyBadges = [
      EarlyDiscovererBadge(
        trackId: track.id,
        trackTitle: track.title,
        artist: track.artist,
        rankAtDiscovery: rank,
        discoveredAtMs: DateTime.now().millisecondsSinceEpoch,
      ),
      ..._earlyBadges,
    ].take(20).toList();
    _saveLocalState();
    notifyListeners();
    return true;
  }

  Future<void> setSpatialMode(SpatialMode mode) async {
    _spatialMode = mode;
    // Subtle acoustic profile tuning
    try {
      if (_player != null) {
        switch (mode) {
          case SpatialMode.standard:
            await _player!.setVolume(0.85);
            break;
          case SpatialMode.atmosHrtf:
            await _player!.setVolume(1.0);
            break;
          case SpatialMode.concertHall:
            await _player!.setVolume(0.95);
            break;
          case SpatialMode.bassBoost:
            await _player!.setVolume(1.0);
            break;
        }
      }
    } catch (_) {}
    notifyListeners();
  }

  void setSleepTimer(int? minutes) {
    _sleepTimer?.cancel();
    _sleepMinutesLeft = minutes;
    if (minutes != null) {
      _sleepTimer = Timer(Duration(minutes: minutes), () {
        if (_isPlaying) togglePlayPause();
        _sleepMinutesLeft = null;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  void setLoopA() {
    final sec = _position.inSeconds;
    _loopASec = sec;
    if (_loopBSec != null && _loopBSec! <= sec) _loopBSec = null;
    notifyListeners();
  }

  void setLoopB() {
    final sec = _position.inSeconds;
    if (_loopASec != null && sec > _loopASec!) {
      _loopBSec = sec;
      notifyListeners();
    }
  }

  void clearLoop() {
    _loopASec = null;
    _loopBSec = null;
    notifyListeners();
  }

  Future<void> playTrack(String id) async {
    final idx = _tracks.indexWhere((t) => t.id == id);
    if (idx == -1) return;

    final track = _tracks[idx];
    _activeTrackId = id;
    _isPlaying = true;
    _loopASec = null;
    _loopBSec = null;
    _position = Duration.zero;
    _duration = Duration(seconds: track.durationSec);
    _tracks[idx] = track.copyWith(plays: track.plays + 1);
    onTrackPlayed?.call(track);
    _recentlyPlayedIds = [
      id,
      ..._recentlyPlayedIds.where((item) => item != id),
    ].take(20).toList();
    _saveLocalState();
    notifyListeners();

    if (!_enableAudio || _player == null) return;
    try {
      final tag = MediaItem(
        id: track.id,
        album: 'OzSound · ${track.genre}',
        title: track.title,
        artist: track.artist,
        duration: Duration(seconds: track.durationSec),
      );
      Duration? loadedDur;
      final cachedPath = _offlinePaths[track.id];
      if (cachedPath != null && File(cachedPath).existsSync()) {
        loadedDur = await _player!.setAudioSource(
          AudioSource.file(cachedPath, tag: tag),
        );
      } else if (track.filePath != null &&
          track.filePath!.isNotEmpty &&
          File(track.filePath!).existsSync()) {
        loadedDur = await _player!.setAudioSource(
          AudioSource.file(track.filePath!, tag: tag),
        );
      } else if (track.hasCloudAudio && onFetchCloudAudioFile != null) {
        final cloudPath = await onFetchCloudAudioFile!(track.id);
        if (cloudPath != null && File(cloudPath).existsSync()) {
          loadedDur = await _player!.setAudioSource(
            AudioSource.file(cloudPath, tag: tag),
          );
        } else if (track.assetPath != null && track.assetPath!.isNotEmpty) {
          loadedDur = await _player!.setAudioSource(
            AudioSource.asset(track.assetPath!, tag: tag),
          );
        }
      } else if (track.assetPath != null && track.assetPath!.isNotEmpty) {
        final isRemote = track.assetPath!.startsWith('http://') ||
            track.assetPath!.startsWith('https://');
        loadedDur = await _player!.setAudioSource(
          isRemote
              ? AudioSource.uri(Uri.parse(track.assetPath!), tag: tag)
              : AudioSource.asset(track.assetPath!, tag: tag),
        );
      }
      if (loadedDur != null && loadedDur.inSeconds > 0) {
        _duration = loadedDur;
      }
      await _applySpeedAndPitch();
      if (_crossfadeEnabled) {
        await _player!.setVolume(0.08);
        await _player!.play();
        for (var step = 1; step <= 8; step++) {
          await Future<void>.delayed(const Duration(milliseconds: 65));
          if (!_isPlaying) break;
          await _player?.setVolume((step / 8.0).clamp(0.1, 1.0));
        }
      } else {
        await _player!.setVolume(1.0);
        await _player!.play();
      }
      notifyListeners();
    } catch (e) {
      debugPrint('OzSound ses çalma hatası: $e');
    }
  }

  Future<void> togglePlayPause() async {
    if (_activeTrackId == null && _tracks.isNotEmpty) {
      await playTrack(_tracks.first.id);
      return;
    }
    _isPlaying = !_isPlaying;
    notifyListeners();

    if (!_enableAudio || _player == null) return;
    try {
      if (_isPlaying) {
        if (_player!.audioSource == null && _activeTrackId != null) {
          await playTrack(_activeTrackId!);
        } else {
          await _player!.play();
        }
      } else {
        await _player!.pause();
      }
    } catch (_) {}
  }

  Future<void> seek(Duration pos) async {
    _position = pos;
    notifyListeners();
    try {
      await _player?.seek(pos);
    } catch (_) {}
  }

  Future<void> playNext() async {
    if (_tracks.isEmpty) return;
    if (_repeatOne && _activeTrackId != null) {
      await playTrack(_activeTrackId!);
      return;
    }
    if (_upNextIds.isNotEmpty) {
      final nextId = _upNextIds.removeAt(0);
      notifyListeners();
      if (_tracks.any((t) => t.id == nextId)) {
        await playTrack(nextId);
        return;
      }
    }
    if (_shuffle && _tracks.length > 1) {
      final others = _tracks.where((t) => t.id != _activeTrackId).toList();
      final pick = others[Random().nextInt(others.length)];
      await playTrack(pick.id);
      return;
    }
    if (_radioMode && _tracks.length > 1 && _activeTrackId != null) {
      final currentIdx = _tracks.indexWhere((t) => t.id == _activeTrackId);
      if (currentIdx >= 0) {
        final current = _tracks[currentIdx];
        final currentTags = current.tags.map((e) => e.toLowerCase()).toSet();
        final recentSet = _recentlyPlayedIds.take(3).toSet();
        Track? bestTrack;
        int bestScore = 2;
        for (final candidate in _tracks) {
          if (candidate.id == _activeTrackId) continue;
          int score = 0;
          if (candidate.genre == current.genre) score += 3;
          if (candidate.artist == current.artist) score += 1;
          for (final tag in candidate.tags) {
            if (currentTags.contains(tag.toLowerCase())) score += 2;
          }
          if (!recentSet.contains(candidate.id)) score += 2;
          if (score > bestScore) {
            bestScore = score;
            bestTrack = candidate;
          }
        }
        if (bestTrack != null) {
          await playTrack(bestTrack.id);
          return;
        }
      }
    }
    final idx = _tracks.indexWhere((t) => t.id == _activeTrackId);
    final next = _tracks[(idx + 1) % _tracks.length];
    await playTrack(next.id);
  }

  void toggleRadioMode() {
    _radioMode = !_radioMode;
    notifyListeners();
  }

  void addToUpNext(String id) {
    _upNextIds = [id, ..._upNextIds.where((e) => e != id)];
    notifyListeners();
  }

  void removeFromUpNext(String id) {
    _upNextIds = _upNextIds.where((e) => e != id).toList();
    notifyListeners();
  }

  void moveUpNext(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _upNextIds.length) return;
    final copy = List<String>.from(_upNextIds);
    final item = copy.removeAt(index);
    copy.insert(target, item);
    _upNextIds = copy;
    notifyListeners();
  }

  void reorderUpNext(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _upNextIds.length) return;
    var target = newIndex;
    if (target > oldIndex) target -= 1;
    if (target < 0 || target >= _upNextIds.length || target == oldIndex) return;
    final copy = List<String>.from(_upNextIds);
    final item = copy.removeAt(oldIndex);
    copy.insert(target, item);
    _upNextIds = copy;
    notifyListeners();
  }

  void clearUpNext() {
    _upNextIds = [];
    notifyListeners();
  }

  Future<void> playPrev() async {
    if (_tracks.isEmpty) return;
    final idx = _tracks.indexWhere((t) => t.id == _activeTrackId);
    final prev = _tracks[(idx - 1 + _tracks.length) % _tracks.length];
    await playTrack(prev.id);
  }

  void toggleLike(String id) {
    Track? likedTrack;
    _tracks = _tracks.map((t) {
      if (t.id != id) return t;
      final nextLiked = !t.likedByMe;
      final updated = t.copyWith(
        likedByMe: nextLiked,
        likes: nextLiked ? t.likes + 1 : max(0, t.likes - 1),
      );
      if (nextLiked) likedTrack = updated;
      return updated;
    }).toList();
    if (likedTrack != null) {
      onTrackLiked?.call(likedTrack!);
    }
    _saveLocalState();
    notifyListeners();
  }

  Future<bool> toggleOfflineDownload(String trackId) async {
    if (_offlinePaths.containsKey(trackId)) {
      final path = _offlinePaths.remove(trackId);
      if (path != null) {
        try {
          final f = File(path);
          if (f.existsSync()) await f.delete();
        } catch (_) {}
      }
      _saveLocalState(notifyCloud: false);
      notifyListeners();
      return false;
    }

    final track = _tracks.firstWhere(
      (t) => t.id == trackId,
      orElse: () => _tracks.first,
    );
    try {
      final dir = await getApplicationDocumentsDirectory();
      final cacheDir = Directory('${dir.path}${Platform.pathSeparator}offline_tracks');
      if (!cacheDir.existsSync()) {
        await cacheDir.create(recursive: true);
      }
      final target = File('${cacheDir.path}${Platform.pathSeparator}$trackId.mp3');
      if (track.filePath != null && File(track.filePath!).existsSync()) {
        await File(track.filePath!).copy(target.path);
      } else if (track.assetPath != null) {
        final data = await rootBundle.load(track.assetPath!);
        await target.writeAsBytes(data.buffer.asUint8List(), flush: true);
      } else {
        return false;
      }
      _offlinePaths[trackId] = target.path;
      _saveLocalState(notifyCloud: false);
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Çevrimdışı indirme hatası: $e');
      return false;
    }
  }

  Future<double> getOfflineStorageMb() async {
    int totalBytes = 0;
    for (final path in _offlinePaths.values) {
      try {
        final f = File(path);
        if (f.existsSync()) {
          totalBytes += await f.length();
        }
      } catch (_) {}
    }
    return totalBytes / (1024 * 1024);
  }

  Future<void> clearAllOfflineDownloads() async {
    final paths = _offlinePaths.values.toList();
    _offlinePaths.clear();
    for (final path in paths) {
      try {
        final f = File(path);
        if (f.existsSync()) await f.delete();
      } catch (_) {}
    }
    _saveLocalState(notifyCloud: false);
    notifyListeners();
  }

  void toggleFollowArtist(String artist) {
    if (_followedArtists.contains(artist)) {
      _followedArtists = _followedArtists.where((a) => a != artist).toList();
    } else {
      _followedArtists = [..._followedArtists, artist];
    }
    _saveLocalState();
    notifyListeners();
  }

  void addComment(String trackId, String author, String text, {int timestampSec = 0}) {
    final cleanText = text.trim();
    if (cleanText.isEmpty) return;
    final cleanAuthor = author.trim().isEmpty ? 'Dinleyici' : author.trim();
    _tracks = _tracks.map((t) {
      if (t.id != trackId) return t;
      return t.copyWith(
        comments: [
          TrackComment(
            id: 'c-${DateTime.now().millisecondsSinceEpoch}',
            author: cleanAuthor,
            text: cleanText,
            timestampSec: timestampSec,
            createdAt: 'Az önce',
          ),
          ...t.comments,
        ],
      );
    }).toList();
    notifyListeners();
  }

  void toggleCommentLike(String trackId, String commentId) {
    _tracks = _tracks.map((t) {
      if (t.id != trackId) return t;
      return t.copyWith(
        comments: t.comments.map((c) {
          if (c.id != commentId) return c;
          final liked = !c.likedByMe;
          return c.copyWith(
            likedByMe: liked,
            likes: max(0, c.likes + (liked ? 1 : -1)),
          );
        }).toList(),
      );
    }).toList();
    notifyListeners();
  }

  void addReaction(String trackId, String emoji, int timestampSec) {
    _tracks = _tracks.map((t) {
      if (t.id != trackId) return t;
      final next = [
        ...t.reactions,
        TrackReaction(
          id: 'r-${DateTime.now().millisecondsSinceEpoch}',
          emoji: emoji,
          timestampSec: max(0, timestampSec),
        ),
      ];
      return t.copyWith(
        reactions: next.length > 120 ? next.sublist(next.length - 120) : next,
      );
    }).toList();
    notifyListeners();
  }

  void publishTrack(Track track) {
    _tracks = [track, ..._tracks];
    playTrack(track.id);
  }

  void updateTrack(
    String id, {
    String? title,
    String? artist,
    String? genre,
    String? description,
    String? lyrics,
    String? story,
    String? musicalKey,
    int? bpm,
    String? chords,
    String? coverImageUrl,
    bool clearCover = false,
  }) {
    _tracks = _tracks.map((t) {
      if (t.id != id) return t;
      return t.copyWith(
        title: title?.trim().isNotEmpty == true ? title!.trim() : t.title,
        artist: artist?.trim().isNotEmpty == true ? artist!.trim() : t.artist,
        genre: genre ?? t.genre,
        description: description ?? t.description,
        lyrics: lyrics,
        story: story,
        musicalKey: musicalKey,
        bpm: bpm,
        chords: chords,
        coverImageUrl: coverImageUrl,
        clearCover: clearCover,
      );
    }).toList();
    notifyListeners();
  }

  void deleteTrack(String id) {
    _tracks = _tracks.where((t) => t.id != id).toList();
    if (_activeTrackId == id) {
      _activeTrackId = _tracks.isNotEmpty ? _tracks.first.id : null;
      _isPlaying = false;
      _player?.stop();
    }
    notifyListeners();
  }

  void createPlaylist(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _playlists = [
      Playlist(
        id: 'pl-${DateTime.now().millisecondsSinceEpoch}',
        name: trimmed,
        trackIds: const [],
        createdAt: DateTime.now().toIso8601String().substring(0, 10),
      ),
      ..._playlists,
    ];
    _saveLocalState();
    notifyListeners();
  }

  void importCollaborativePlaylist(String name, List<String> trackIds) {
    final trimmed = name.trim().isEmpty ? 'Ortak Liste' : name.trim();
    final validIds = trackIds
        .where((id) => _tracks.any((t) => t.id == id))
        .toSet()
        .toList();
    _playlists = [
      Playlist(
        id: 'pl-collab-${DateTime.now().millisecondsSinceEpoch}',
        name: '$trimmed (Ortak)',
        trackIds: validIds,
        createdAt: DateTime.now().toIso8601String().substring(0, 10),
      ),
      ..._playlists,
    ];
    _saveLocalState();
    notifyListeners();
  }

  void renamePlaylist(String playlistId, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    _playlists = _playlists
        .map((pl) => pl.id == playlistId ? pl.copyWith(name: trimmed) : pl)
        .toList();
    _saveLocalState();
    notifyListeners();
  }

  void deletePlaylist(String playlistId) {
    _playlists = _playlists.where((pl) => pl.id != playlistId).toList();
    _saveLocalState();
    notifyListeners();
  }

  Future<void> playPlaylist(String playlistId) async {
    final pl = _playlists.where((p) => p.id == playlistId).firstOrNull;
    if (pl == null) return;
    final validIds =
        pl.trackIds.where((id) => _tracks.any((t) => t.id == id)).toList();
    if (validIds.isEmpty) return;
    _upNextIds = validIds.skip(1).toList();
    await playTrack(validIds.first);
  }

  void toggleTrackInPlaylist(String playlistId, String trackId) {
    _playlists = _playlists.map((pl) {
      if (pl.id != playlistId) return pl;
      final exists = pl.trackIds.contains(trackId);
      return pl.copyWith(
        trackIds: exists
            ? pl.trackIds.where((id) => id != trackId).toList()
            : [...pl.trackIds, trackId],
      );
    }).toList();
    _saveLocalState();
    notifyListeners();
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    _posSub?.cancel();
    _stateSub?.cancel();
    _player?.dispose();
    super.dispose();
  }
}
