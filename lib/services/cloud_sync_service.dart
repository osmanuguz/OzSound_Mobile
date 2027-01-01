import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:path_provider/path_provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../utils/taste_match.dart';
import 'lyric_sync_service.dart';

enum CloudSyncStatus { idle, syncing, synced, error }

const String kOzSoundApiBase = 'https://ozsound-api.vercel.app';

String buildShareTrackUrl(String trackId, {String? demoToken}) {
  final base = '$kOzSoundApiBase/api/share?track=${Uri.encodeComponent(trackId)}';
  if (demoToken != null && demoToken.trim().isNotEmpty) {
    return '$base&demo=${Uri.encodeComponent(demoToken.trim())}';
  }
  return base;
}

String getCurrentWeekKey([DateTime? now]) {
  final utc = (now ?? DateTime.now()).toUtc();
  final d = DateTime.utc(utc.year, utc.month, utc.day);
  final dayNum = d.weekday; // 1=Mon .. 7=Sun
  final thursday = d.add(Duration(days: 4 - dayNum));
  final yearStart = DateTime.utc(thursday.year, 1, 1);
  final weekNo = ((thursday.difference(yearStart).inDays + 1) / 7).ceil();
  return '${thursday.year}-W${weekNo.toString().padLeft(2, '0')}';
}

class BattleVote {
  const BattleVote({
    required this.id,
    required this.weekKey,
    required this.matchId,
    required this.uid,
    required this.choice,
    required this.trackId,
    required this.updatedAtMs,
  });

  final String id;
  final String weekKey;
  final String matchId;
  final String uid;
  final String choice; // 'A' | 'B'
  final String trackId;
  final int updatedAtMs;
}

List<EarlyDiscovererBadge> _parseEarlyBadges(dynamic raw) {
  if (raw is! List) return const [];
  final seen = <String>{};
  final out = <EarlyDiscovererBadge>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final badge = EarlyDiscovererBadge.fromJson(Map<String, dynamic>.from(item));
    if (badge.trackId.isEmpty || seen.contains(badge.trackId)) continue;
    seen.add(badge.trackId);
    out.add(badge);
    if (out.length >= 20) break;
  }
  return out;
}

bool _isR2TrackUrl(String? raw) {
  if (raw == null || raw.isEmpty) return false;
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || uri.scheme != 'https') return false;
  final host = uri.host.toLowerCase();
  return (host == 'media.ozsound.com' || host.endsWith('.r2.dev')) &&
      uri.path.startsWith('/tracks/');
}

class PublicAccountProfile {
  const PublicAccountProfile({
    required this.uid,
    required this.displayName,
    this.bio,
    this.accountRole = 'artist',
    this.avatarDataUrl,
    this.bannerDataUrl,
    this.instagram,
    this.youtube,
    this.website,
    this.events = const [],
    this.playlists = const [],
    this.tasteProfile,
    this.earlyBadges = const [],
    this.isVerifiedAdmin = false,
  });

  final String uid;
  final String displayName;
  final String? bio;
  final String accountRole;
  final String? avatarDataUrl;
  final String? bannerDataUrl;
  final String? instagram;
  final String? youtube;
  final String? website;
  final List<Map<String, String>> events;
  final List<Playlist> playlists;
  final TasteProfile? tasteProfile;
  final List<EarlyDiscovererBadge> earlyBadges;
  final bool isVerifiedAdmin;
}

String normalizeRoomCode(String raw) {
  final cleaned = raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
  if (cleaned.isEmpty) return '';
  if (RegExp(r'^\d{4,6}$').hasMatch(cleaned)) return 'OZ-$cleaned';
  return cleaned;
}

List<Map<String, String>> _parseEventsList(dynamic raw) {
  List<dynamic> list = const [];
  if (raw is List) {
    list = raw;
  } else if (raw is String && raw.trim().startsWith('[')) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) list = decoded;
    } catch (_) {}
  }
  final out = <Map<String, String>>[];
  for (var i = 0; i < list.length && out.length < 40; i++) {
    final item = list[i];
    if (item is Map) {
      final ev = {
        'id': (item['id'] ?? 'ev-$i').toString(),
        'date': (item['date'] ?? '').toString(),
        'city': (item['city'] ?? '').toString(),
        'venue': (item['venue'] ?? '').toString(),
      };
      if (ev['date']!.isNotEmpty || ev['city']!.isNotEmpty || ev['venue']!.isNotEmpty) {
        out.add(ev);
      }
    }
  }
  return out;
}

Map<String, Map<String, dynamic>> _serializeArtistProfilesForCloud(
  Map<String, Map<String, String>> local,
) {
  final out = <String, Map<String, dynamic>>{};
  local.forEach((artist, data) {
    final copy = <String, dynamic>{};
    data.forEach((k, v) {
      if (k == 'events') {
        copy['events'] = _parseEventsList(v);
      } else {
        copy[k] = v;
      }
    });
    out[artist] = copy;
  });
  return out;
}

class CloudFollowEvent {
  const CloudFollowEvent({
    required this.id,
    required this.followerUid,
    required this.artistName,
    required this.artistKey,
    required this.createdAtMs,
  });

  final String id;
  final String followerUid;
  final String artistName;
  final String artistKey;
  final int createdAtMs;
}

class DirectChatThread {
  const DirectChatThread({
    required this.chatId,
    required this.participants,
    required this.participantNames,
    required this.participantAvatars,
    required this.lastMessageText,
    required this.lastMessageType,
    required this.lastSenderUid,
    required this.lastMessageAtMs,
    required this.unreadBy,
  });

  final String chatId;
  final List<String> participants;
  final Map<String, String> participantNames;
  final Map<String, String> participantAvatars;
  final String lastMessageText;
  final String lastMessageType;
  final String lastSenderUid;
  final int lastMessageAtMs;
  final List<String> unreadBy;
}

class DirectChatMessage {
  const DirectChatMessage({
    required this.id,
    required this.senderUid,
    required this.senderName,
    required this.type,
    required this.text,
    this.trackId,
    this.trackTitle,
    this.trackArtist,
    this.trackCoverUrl,
    this.roomCode,
    required this.createdAtMs,
  });

  final String id;
  final String senderUid;
  final String senderName;
  final String type; // 'text' | 'track' | 'room_invite'
  final String text;
  final String? trackId;
  final String? trackTitle;
  final String? trackArtist;
  final String? trackCoverUrl;
  final String? roomCode;
  final int createdAtMs;
}

String normalizeArtistKey(String artist) {
  final lower = artist.trim().toLowerCase();
  final replaced = lower.replaceAll(RegExp(r'[^a-z0-9ğüşıöç]+', caseSensitive: false), '_');
  final stripped = replaced.replaceAll(RegExp(r'^_+|_+$'), '');
  return stripped.length > 80 ? stripped.substring(0, 80) : stripped;
}

String buildDirectChatId(String uidA, String uidB) {
  return uidA.compareTo(uidB) < 0 ? '${uidA}__$uidB' : '${uidB}__$uidA';
}

class CloudSyncService extends ChangeNotifier {
  CloudSyncService(this._music) {
    _music.onCloudRelevantStateChanged = _schedulePush;
    _music.onFetchCloudAudioFile = fetchCommunityAudioFile;
    _music.onTrackPlayed = (track) {
      if (track.isUserUploaded) {
        incrementCommunityPlayCount(track.id);
      }
      if (_user != null) {
        _music.awardEarlyBadgeIfEligible(track, currentUid: _user!.uid);
      }
    };
    _music.onTrackLiked = (track) {
      if (_user != null) {
        _music.awardEarlyBadgeIfEligible(track, currentUid: _user!.uid);
      }
    };
    _init();
  }

  final MusicProvider _music;
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    serverClientId:
        '1002684591585-itb2ji0bacq6ueikhpf6np5t5lf77rsl.apps.googleusercontent.com',
  );

  User? _user;
  CloudSyncStatus _status = CloudSyncStatus.idle;
  bool _busy = false;
  bool _firebaseAvailable = false;
  bool _cloudReady = false;
  Completer<void>? _initialSyncCompleter;
  String _lastSyncedJson = '';

  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _docSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _commentsSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _tracksSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _publicProfilesSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _followsSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _directChatsSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _repostsSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _preSavesSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _broadcastsSub;
  List<PublicAccountProfile> _publicProfiles = const [];
  List<CloudFollowEvent> _followEvents = const [];
  List<DirectChatThread> _directChats = const [];
  List<Map<String, dynamic>> _communityReposts = const [];
  List<Map<String, dynamic>> _preSaves = const [];
  List<Map<String, dynamic>> _artistBroadcasts = const [];
  List<Map<String, dynamic>> get communityReposts => _communityReposts;
  List<Map<String, dynamic>> get preSaves => _preSaves;
  List<Map<String, dynamic>> get artistBroadcasts => _artistBroadcasts;

  int preSaveCount(String trackId) =>
      _preSaves.where((p) => (p['trackId'] ?? '').toString() == trackId).length;

  bool isPreSaved(String trackId) {
    final uid = _user?.uid;
    if (uid == null) return false;
    return _preSaves.any(
      (p) => (p['trackId'] ?? '').toString() == trackId && (p['uid'] ?? '').toString() == uid,
    );
  }

  List<Map<String, dynamic>> broadcastsForArtist(String artistName) {
    final key = normalizeArtistKey(artistName);
    return _artistBroadcasts
        .where((b) => (b['artistKey'] ?? '').toString() == key)
        .toList();
  }
  final Set<String> _cloudTrackIds = {};
  final Set<String> _backfilledTrackIds = {};
  final Set<String> _autoSyncedLyricIds = {};
  String? _syncingLyricTrackId;
  bool _cloudTracksLoaded = false;

  String? get syncingLyricTrackId => _syncingLyricTrackId;
  Timer? _debounceTimer;
  Timer? _readyTimer;

  User? get user => _user;
  bool get isAdmin => (_user?.email ?? '').trim().toLowerCase() == 'ozsoundofficial@gmail.com';
  CloudSyncStatus get status => _status;
  bool get busy => _busy;
  bool get firebaseAvailable => _firebaseAvailable;
  List<PublicAccountProfile> get publicProfiles => _publicProfiles;
  List<CloudFollowEvent> get followEvents => _followEvents;
  List<DirectChatThread> get directChats => _directChats;

  List<PublicAccountProfile> get mutualProfiles {
    final u = _user;
    if (u == null) return const [];
    final myName = (_music.myProfile['displayName']?.trim().isNotEmpty == true)
        ? _music.myProfile['displayName']!.trim()
        : (u.displayName ?? '').trim();
    final myKey = normalizeArtistKey(myName);
    if (myKey.isEmpty) return const [];
    final iFollowKeys = <String>{
      for (final a in _music.followedArtists) normalizeArtistKey(a),
    };
    final followsMeUids = <String>{};
    for (final fe in _followEvents) {
      if (fe.followerUid == u.uid && fe.artistKey.isNotEmpty) {
        iFollowKeys.add(fe.artistKey);
      }
      if (fe.artistKey == myKey && fe.followerUid.isNotEmpty) {
        followsMeUids.add(fe.followerUid);
      }
    }
    return _publicProfiles.where((p) {
      if (p.uid == u.uid) return false;
      final peerKey = normalizeArtistKey(p.displayName);
      return peerKey.isNotEmpty &&
          iFollowKeys.contains(peerKey) &&
          followsMeUids.contains(p.uid);
    }).toList();
  }

  int get unreadDmCount {
    final uid = _user?.uid;
    if (uid == null) return 0;
    return _directChats.where((t) => t.unreadBy.contains(uid)).length;
  }

  TasteProfile get myTasteProfile => buildTasteProfile(
        likedTrackIds: _music.likedTrackIds,
        recentlyPlayedIds: _music.recentlyPlayedIds,
        followedArtists: _music.followedArtists,
        tracks: _music.tracks,
      );

  void _init() {
    try {
      if (Firebase.apps.isEmpty) return;
      _firebaseAvailable = true;
      _subscribeCommunityFeeds();
      _authSub = FirebaseAuth.instance.authStateChanges().listen((u) {
        _user = u;
        if (u == null) {
          _docSub?.cancel();
          _directChatsSub?.cancel();
          _directChats = const [];
          _cloudReady = false;
          _lastSyncedJson = '';
          _status = CloudSyncStatus.idle;
        } else {
          _subscribeUserDoc(u.uid);
          _subscribeDirectChats(u.uid);
          publishMyPublicProfile();
        }
        notifyListeners();
      });
    } catch (e) {
      debugPrint('OzSound Firebase başlatma uyarısı: $e');
    }
  }

  void _completeInitialSync() {
    if (_initialSyncCompleter != null && !_initialSyncCompleter!.isCompleted) {
      _initialSyncCompleter!.complete();
    }
  }

  /// Giriş sonrası bulut profilinin (`users/{uid}` ve gerekirse `public_profiles/{uid}`)
  /// tam olarak yüklenmesini bekler; böylece web'de rolü zaten kayıtlı hesaplara tekrar sorulmaz.
  Future<void> waitForInitialCloudSync({
    Duration timeout = const Duration(seconds: 6),
  }) async {
    if (_cloudReady) return;
    final completer = _initialSyncCompleter;
    if (completer == null) return;
    try {
      await completer.future.timeout(timeout);
    } catch (_) {}
  }

  /// Rol veya profil seçimi yapıldığında debounce beklemeden anında Firestore'a yazar.
  Future<void> saveCloudStateNow() async {
    final uid = _user?.uid;
    if (!_firebaseAvailable || uid == null) return;
    _debounceTimer?.cancel();
    _cloudReady = true;
    final payload = {
      'likedTrackIds': _music.likedTrackIds,
      'followedArtists': _music.followedArtists,
      'recentlyPlayedIds': _music.recentlyPlayedIds,
      'playlists': _music.playlists.map((p) => p.toJson()).toList(),
      'earlyBadges': _music.earlyBadges.map((b) => b.toJson()).toList(),
      'artistProfiles': _serializeArtistProfilesForCloud(_music.artistProfiles),
      'myProfile': _music.myProfile,
    };
    final serialized = jsonEncode(payload);
    _status = CloudSyncStatus.syncing;
    notifyListeners();
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set(
        {
          'ozsound': {
            ...payload,
            'updatedAt': DateTime.now().toIso8601String(),
          },
        },
        SetOptions(merge: true),
      );
      _lastSyncedJson = serialized;
      _status = CloudSyncStatus.synced;
      await publishMyPublicProfile();
    } catch (e) {
      debugPrint('OzSound Firestore anlık kaydetme hatası: $e');
      _status = CloudSyncStatus.error;
    }
    notifyListeners();
  }

  void _subscribeUserDoc(String uid) {
    _docSub?.cancel();
    _readyTimer?.cancel();
    _cloudReady = false;
    _initialSyncCompleter = Completer<void>();

    final ref = FirebaseFirestore.instance.collection('users').doc(uid);
    _docSub = ref.snapshots().listen(
      (snap) async {
        if (!snap.exists) {
          // Kullanıcının users/{uid} belgesi henüz yoksa public_profiles/{uid} kontrol et
          try {
            final pubSnap = await FirebaseFirestore.instance
                .collection('public_profiles')
                .doc(uid)
                .get();
            if (pubSnap.exists) {
              final d = pubSnap.data() ?? const <String, dynamic>{};
              final role = (d['accountRole'] ?? '').toString().trim();
              final displayName = (d['displayName'] ?? '').toString().trim();
              if (role.isNotEmpty || displayName.isNotEmpty) {
                _music.updateMyProfile(
                  displayName: displayName.isNotEmpty ? displayName : null,
                  accountRole: role.isNotEmpty ? role : null,
                  bio: (d['bio'] ?? '').toString().trim().isNotEmpty
                      ? d['bio'].toString().trim()
                      : null,
                  avatarDataUrl: (d['avatarDataUrl'] ?? '').toString().trim().isNotEmpty
                      ? d['avatarDataUrl'].toString().trim()
                      : null,
                  ownerUid: uid,
                );
              }
            }
          } catch (_) {}
          _cloudReady = true;
          _completeInitialSync();
          return;
        }
        final raw = snap.data()?['ozsound'];
        if (raw is! Map) {
          _cloudReady = true;
          _completeInitialSync();
          return;
        }
        final data = Map<String, dynamic>.from(raw);
        final liked =
            (data['likedTrackIds'] as List?)?.map((e) => e.toString()).toList() ?? const <String>[];
        final followed =
            (data['followedArtists'] as List?)?.map((e) => e.toString()).toList() ?? const <String>[];
        final recent =
            (data['recentlyPlayedIds'] as List?)?.map((e) => e.toString()).toList() ?? const <String>[];
        final playlists = (data['playlists'] as List?)
                ?.map((e) => Playlist.fromJson(Map<String, dynamic>.from(e as Map)))
                .toList() ??
            const <Playlist>[];
        final earlyBadges = _parseEarlyBadges(data['earlyBadges']);
        final rawProfiles = data['artistProfiles'];
        final artistProfiles = <String, Map<String, String>>{};
        if (rawProfiles is Map) {
          rawProfiles.forEach((k, v) {
            if (v is Map) {
              final map = <String, String>{};
              v.forEach((ik, iv) {
                if (iv == null) return;
                final key = ik.toString();
                if (key == 'events') {
                  map['events'] = jsonEncode(_parseEventsList(iv));
                } else if (iv is List || iv is Map) {
                  map[key] = jsonEncode(iv);
                } else {
                  map[key] = iv.toString();
                }
              });
              artistProfiles[k.toString()] = map;
            }
          });
        }

        final rawMyProfile = data['myProfile'];
        final myProfile = <String, String>{};
        if (rawMyProfile is Map) {
          rawMyProfile.forEach((k, v) {
            if (v != null) myProfile[k.toString()] = v.toString();
          });
        }

        // Web'de rol public_profiles'a yazılmış ama users/{uid} içinde eksikse tamamla
        if ((myProfile['accountRole'] ?? '').trim().isEmpty) {
          try {
            final pubSnap = await FirebaseFirestore.instance
                .collection('public_profiles')
                .doc(uid)
                .get();
            if (pubSnap.exists) {
              final pubRole = (pubSnap.data()?['accountRole'] ?? '').toString().trim();
              if (pubRole.isNotEmpty) {
                myProfile['accountRole'] = pubRole;
              }
            }
          } catch (_) {}
        }

        final payload = {
          'likedTrackIds': liked,
          'followedArtists': followed,
          'recentlyPlayedIds': recent,
          'playlists': playlists.map((p) => p.toJson()).toList(),
          'earlyBadges': earlyBadges.map((b) => b.toJson()).toList(),
          'artistProfiles': artistProfiles,
          'myProfile': myProfile,
        };
        _lastSyncedJson = jsonEncode(payload);
        _cloudReady = true;
        _music.hydrateFromCloud(
          likedTrackIds: liked,
          followedArtists: followed,
          recentlyPlayedIds: recent,
          playlists: playlists,
          earlyBadges: earlyBadges,
          artistProfiles: artistProfiles,
          myProfile: myProfile,
        );
        _status = CloudSyncStatus.synced;
        _completeInitialSync();
        notifyListeners();
      },
      onError: (Object err) {
        debugPrint('OzSound Firestore dinleme hatası: $err');
        _status = CloudSyncStatus.error;
        _completeInitialSync();
        notifyListeners();
      },
    );

    _readyTimer = Timer(const Duration(milliseconds: 3500), () {
      _cloudReady = true;
      _completeInitialSync();
    });
  }

  void _schedulePush() {
    if (!_firebaseAvailable || _user == null || !_cloudReady) return;
    final payload = {
      'likedTrackIds': _music.likedTrackIds,
      'followedArtists': _music.followedArtists,
      'recentlyPlayedIds': _music.recentlyPlayedIds,
      'playlists': _music.playlists.map((p) => p.toJson()).toList(),
      'earlyBadges': _music.earlyBadges.map((b) => b.toJson()).toList(),
      'artistProfiles': _serializeArtistProfilesForCloud(_music.artistProfiles),
      'myProfile': _music.myProfile,
    };
    final serialized = jsonEncode(payload);
    if (serialized == _lastSyncedJson) return;

    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 600), () async {
      final uid = _user?.uid;
      if (uid == null) return;
      _status = CloudSyncStatus.syncing;
      notifyListeners();
      try {
        await FirebaseFirestore.instance.collection('users').doc(uid).set(
          {
            'ozsound': {
              ...payload,
              'updatedAt': DateTime.now().toIso8601String(),
            },
          },
          SetOptions(merge: true),
        );
        _lastSyncedJson = serialized;
        _status = CloudSyncStatus.synced;
        unawaited(publishMyPublicProfile());
      } catch (e) {
        debugPrint('OzSound Firestore kaydetme hatası: $e');
        _status = CloudSyncStatus.error;
      }
      notifyListeners();
    });
  }

  String _mapAuthError(FirebaseAuthException e, {bool isEn = false}) {
    switch (e.code) {
      case 'invalid-email':
        return isEn ? 'Invalid email address.' : 'Geçersiz e-posta adresi.';
      case 'user-disabled':
        return isEn ? 'This account has been disabled.' : 'Bu hesap devre dışı bırakılmış.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return isEn
            ? 'Incorrect email or password.'
            : 'E-posta veya şifre hatalı.';
      case 'email-already-in-use':
        return isEn
            ? 'This email is already registered.'
            : 'Bu e-posta adresi zaten kayıtlı.';
      case 'weak-password':
        return isEn
            ? 'Password must be at least 6 characters.'
            : 'Şifre en az 6 karakter olmalıdır.';
      case 'too-many-requests':
        return isEn
            ? 'Too many attempts. Please try again later.'
            : 'Çok fazla deneme yapıldı. Lütfen biraz sonra tekrar deneyin.';
      case 'network-request-failed':
        return isEn
            ? 'Network error. Please check your internet connection.'
            : 'Bağlantı hatası. İnternet bağlantınızı kontrol edin.';
      default:
        return isEn
            ? 'Sign-in failed (${e.code}). Please try again.'
            : 'Giriş başarısız (${e.code}). Lütfen tekrar deneyin.';
    }
  }

  Future<String?> signInWithEmail({
    required String email,
    required String password,
    bool isEn = false,
  }) async {
    if (!_firebaseAvailable) {
      return isEn ? 'Firebase is not configured yet.' : 'Firebase henüz yapılandırılmadı.';
    }
    final cleanEmail = email.trim();
    if (!cleanEmail.contains('@') || password.length < 6) {
      return isEn
          ? 'Enter a valid email and at least 6-character password.'
          : 'Geçerli bir e-posta ve en az 6 karakter şifre girin.';
    }
    _busy = true;
    notifyListeners();
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      return null;
    } on FirebaseAuthException catch (e) {
      return _mapAuthError(e, isEn: isEn);
    } catch (_) {
      return isEn
          ? 'Sign-in failed. Please try again.'
          : 'Giriş yapılamadı. Lütfen tekrar deneyin.';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<String?> registerWithEmail({
    required String email,
    required String password,
    String? displayName,
    bool isEn = false,
  }) async {
    if (!_firebaseAvailable) {
      return isEn ? 'Firebase is not configured yet.' : 'Firebase henüz yapılandırılmadı.';
    }
    final cleanEmail = email.trim();
    final cleanName = (displayName ?? '').trim();
    if (!cleanEmail.contains('@') || password.length < 6) {
      return isEn
          ? 'Enter a valid email and at least 6-character password.'
          : 'Geçerli bir e-posta ve en az 6 karakter şifre girin.';
    }
    _busy = true;
    notifyListeners();
    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      if (cleanName.isNotEmpty && cred.user != null) {
        await cred.user!.updateDisplayName(cleanName);
        await cred.user!.reload();
        _user = FirebaseAuth.instance.currentUser;
      }
      return null;
    } on FirebaseAuthException catch (e) {
      return _mapAuthError(e, isEn: isEn);
    } catch (_) {
      return isEn
          ? 'Registration failed. Please try again.'
          : 'Kayıt oluşturulamadı. Lütfen tekrar deneyin.';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<String?> sendPasswordReset(String email, {bool isEn = false}) async {
    if (!_firebaseAvailable) {
      return isEn ? 'Firebase is not configured yet.' : 'Firebase henüz yapılandırılmadı.';
    }
    final cleanEmail = email.trim();
    if (!cleanEmail.contains('@')) {
      return isEn ? 'Please enter your email address.' : 'Lütfen e-posta adresinizi girin.';
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: cleanEmail);
      return null;
    } on FirebaseAuthException catch (e) {
      return _mapAuthError(e, isEn: isEn);
    } catch (_) {
      return isEn
          ? 'Could not send reset email.'
          : 'Şifre sıfırlama e-postası gönderilemedi.';
    }
  }

  Future<String?> signInWithGoogle({bool isEn = false}) async {
    if (!_firebaseAvailable) {
      return isEn ? 'Firebase is not configured yet.' : 'Firebase henüz yapılandırılmadı.';
    }
    _busy = true;
    notifyListeners();
    try {
      final account = await _googleSignIn.signIn();
      if (account == null) return null;
      final auth = await account.authentication;
      final cred = GoogleAuthProvider.credential(
        accessToken: auth.accessToken,
        idToken: auth.idToken,
      );
      await FirebaseAuth.instance.signInWithCredential(cred);
      return null;
    } catch (e) {
      debugPrint('OzSound Google giriş hatası: $e');
      return isEn
          ? 'Google Sign-In is unavailable on this device. Please sign in with Email & Password.'
          : 'Google ile giriş bu cihazda kullanılamıyor. Lütfen E-posta ve Şifre ile giriş yapın.';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    _busy = true;
    notifyListeners();
    try {
      _cloudReady = false;
      _lastSyncedJson = '';
      await _googleSignIn.signOut();
      await FirebaseAuth.instance.signOut();
      _music.resetUserSession();
    } catch (_) {} finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Kullanıcının Firestore profilini ve Firebase Auth hesabını kalıcı olarak siler.
  Future<String?> deleteMyAccount({bool isEn = false}) async {
    final u = _user;
    if (!_firebaseAvailable || u == null) {
      return isEn ? 'No active session found.' : 'Aktif oturum bulunamadı.';
    }
    _busy = true;
    notifyListeners();
    try {
      final uid = u.uid;
      try {
        await FirebaseFirestore.instance.collection('users').doc(uid).delete();
      } catch (_) {}
      try {
        await FirebaseFirestore.instance.collection('public_profiles').doc(uid).delete();
      } catch (_) {}
      await u.delete();
      _cloudReady = false;
      _lastSyncedJson = '';
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
      _music.resetUserSession();
      return null;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        return isEn
            ? 'For security, please sign out and sign in again before deleting your account.'
            : 'Güvenlik için hesabını silmeden önce çıkış yapıp tekrar giriş yapman gerekiyor.';
      }
      return isEn
          ? 'Could not delete account (${e.code}).'
          : 'Hesap silinemedi (${e.code}).';
    } catch (e) {
      return isEn ? 'Could not delete account: $e' : 'Hesap silinemedi: $e';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  void _subscribeCommunityFeeds() {
    _publicProfilesSub = FirebaseFirestore.instance
        .collection('public_profiles')
        .snapshots()
        .listen(
      (snap) {
        final list = <PublicAccountProfile>[];
        for (final doc in snap.docs) {
          final d = doc.data();
          final name = (d['displayName'] ?? '').toString().trim();
          if (name.isEmpty) continue;
          final rawPlaylists = d['playlists'];
          final pls = <Playlist>[];
          if (rawPlaylists is List) {
            for (final item in rawPlaylists) {
              if (item is Map) {
                try {
                  pls.add(Playlist.fromJson(Map<String, dynamic>.from(item)));
                } catch (_) {}
              }
            }
          }
          list.add(
            PublicAccountProfile(
              uid: (d['uid'] ?? doc.id).toString(),
              displayName: name,
              bio: d['bio']?.toString(),
              accountRole: d['accountRole'] == 'listener' ? 'listener' : 'artist',
              avatarDataUrl: d['avatarDataUrl']?.toString(),
              bannerDataUrl: d['bannerDataUrl']?.toString(),
              instagram: d['instagram']?.toString(),
              youtube: d['youtube']?.toString(),
              website: d['website']?.toString(),
              events: _parseEventsList(d['events']),
              playlists: pls,
              tasteProfile: TasteProfile.fromDynamic(d['tasteProfile']),
              earlyBadges: _parseEarlyBadges(d['earlyBadges']),
              isVerifiedAdmin: d['isVerifiedAdmin'] == true,
            ),
          );
        }
        _publicProfiles = list;
        notifyListeners();
      },
      onError: (Object e) => debugPrint('Public profiles dinleme uyarısı: $e'),
    );

    _repostsSub = FirebaseFirestore.instance
        .collection('community_reposts')
        .orderBy('createdAtMs', descending: true)
        .limit(60)
        .snapshots()
        .listen(
      (snap) {
        _communityReposts = snap.docs.map((doc) {
          final d = doc.data();
          return {
            'id': doc.id,
            ...d,
          };
        }).toList();
        notifyListeners();
      },
      onError: (Object e) => debugPrint('Community reposts dinleme uyarısı: $e'),
    );

    _preSavesSub = FirebaseFirestore.instance
        .collection('pre_saves')
        .snapshots()
        .listen(
      (snap) {
        _preSaves = snap.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
        notifyListeners();
      },
      onError: (Object e) => debugPrint('Pre-Saves dinleme uyarısı: $e'),
    );

    _broadcastsSub = FirebaseFirestore.instance
        .collection('artist_broadcasts')
        .orderBy('createdAtMs', descending: true)
        .limit(60)
        .snapshots()
        .listen(
      (snap) {
        _artistBroadcasts = snap.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
        notifyListeners();
      },
      onError: (Object e) => debugPrint('Sanatçı duyuruları dinleme uyarısı: $e'),
    );

    _followsSub = FirebaseFirestore.instance
        .collection('artist_follows')
        .snapshots()
        .listen(
      (snap) {
        final events = <CloudFollowEvent>[];
        for (final doc in snap.docs) {
          final d = doc.data();
          final artistName = (d['artistName'] ?? '').toString();
          final key = (d['artistKey'] ?? normalizeArtistKey(artistName)).toString();
          if (key.isEmpty) continue;
          events.add(
            CloudFollowEvent(
              id: doc.id,
              followerUid: (d['followerUid'] ?? '').toString(),
              artistName: artistName,
              artistKey: key,
              createdAtMs: (d['createdAtMs'] as num?)?.toInt() ?? 0,
            ),
          );
        }
        _followEvents = events;
        notifyListeners();
      },
      onError: (Object e) => debugPrint('Follows dinleme uyarısı: $e'),
    );

    _commentsSub = FirebaseFirestore.instance
        .collection('community_comments')
        .orderBy('createdAtMs', descending: true)
        .snapshots()
        .listen(
      (snap) {
        final grouped = <String, List<TrackComment>>{};
        for (final doc in snap.docs) {
          final d = doc.data();
          final trackId = d['trackId']?.toString() ?? '';
          if (trackId.isEmpty) continue;
          grouped.putIfAbsent(trackId, () => []).add(
                TrackComment(
                  id: doc.id,
                  author: d['author']?.toString() ?? 'Dinleyici',
                  text: d['text']?.toString() ?? '',
                  timestampSec: (d['timestampSec'] as num?)?.toInt() ?? 0,
                  createdAt: d['createdAt']?.toString() ?? 'Bulut',
                ),
              );
        }
        _music.mergeCommunityComments(grouped);
      },
      onError: (Object err) => debugPrint('Topluluk yorumları uyarısı: $err'),
    );

    _tracksSub = FirebaseFirestore.instance
        .collection('community_tracks')
        .orderBy('createdAtMs', descending: true)
        .snapshots()
        .listen(
      (snap) {
        final list = snap.docs
            .where((doc) {
              final d = doc.data();
              final isDemo = d['isUnlistedDemo'] == true;
              final isOwner = _user != null && d['uid']?.toString() == _user!.uid;
              if (isDemo && !isAdmin && !isOwner) return false;
              final status = d['moderationStatus']?.toString() ?? 'approved';
              if (status == 'approved') return true;
              if (isAdmin) return true;
              return isOwner;
            })
            .map((doc) {
          final d = doc.data();
          final rawWave = (d['waveform'] as List?)?.map((e) => (e as num).toDouble()).toList();
          final rawAudioUrl = d['audioUrl']?.toString();
          final hasR2 = _isR2TrackUrl(rawAudioUrl);
          return Track(
            id: doc.id,
            title: d['title']?.toString() ?? 'İsimsiz Parça',
            artist: d['artist']?.toString() ?? 'Bağımsız Sanatçı',
            genre: d['genre']?.toString() ?? 'Indie / Alternatif',
            durationSec: (d['durationSec'] as num?)?.toInt() ?? 180,
            plays: (d['plays'] as num?)?.toInt() ?? 1,
            likes: (d['likes'] as num?)?.toInt() ?? 0,
            assetPath: hasR2 ? rawAudioUrl : 'assets/audio/gece_surusu.mp3',
            coverImageUrl: (d['coverImageUrl']?.toString().isNotEmpty ?? false)
                ? d['coverImageUrl'].toString()
                : null,
            description: d['description']?.toString() ?? 'Topluluk yayını',
            lyrics: d['lyrics']?.toString(),
            album: (d['album']?.toString().isNotEmpty ?? false) ? d['album'].toString() : null,
            tags: (d['tags'] as List?)?.map((e) => e.toString()).toList() ?? const [],
            waveform: (rawWave != null && rawWave.isNotEmpty) ? rawWave : generateWaveform(doc.id),
            comments: const [],
            createdAt: d['createdAt']?.toString() ?? '2026-12-10',
            isUserUploaded: true,
            hasCloudAudio:
                !hasR2 && (d['hasCloudAudio'] == true || ((d['chunkCount'] as num?)?.toInt() ?? 0) > 0),
            ownerUid: d['uid']?.toString(),
            isUnlistedDemo: d['isUnlistedDemo'] == true,
            demoToken: (d['demoToken']?.toString().isNotEmpty ?? false)
                ? d['demoToken'].toString()
                : null,
            releaseAtMs: ((d['releaseAtMs'] as num?)?.toInt() ?? 0) > 0
                ? (d['releaseAtMs'] as num).toInt()
                : null,
          );
        }).toList();
        _cloudTrackIds
          ..clear()
          ..addAll(list.map((t) => t.id));
        _cloudTracksLoaded = true;
        _music.mergeCommunityTracks(list);
        _backfillLocalUploadedTracks();
      },
      onError: (Object err) => debugPrint('Topluluk parçaları uyarısı: $err'),
    );
  }

  Future<void> publishCommunityComment({
    required String trackId,
    required String author,
    required String text,
    required int timestampSec,
  }) async {
    if (!_firebaseAvailable || _user == null) return;
    try {
      final now = DateTime.now();
      await FirebaseFirestore.instance.collection('community_comments').add({
        'trackId': trackId,
        'author': author.trim().isEmpty ? (_user!.displayName ?? 'Dinleyici') : author.trim(),
        'text': text.trim(),
        'timestampSec': timestampSec,
        'uid': _user!.uid,
        'createdAt': '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
        'createdAtMs': now.millisecondsSinceEpoch,
      });
    } catch (e) {
      debugPrint('Topluluk yorumu gönderme hatası: $e');
    }
  }

  Future<String?> _tryUploadAudioToR2({
    required String trackId,
    required String base64Data,
    String mime = 'audio/mpeg',
  }) async {
    final u = _user;
    if (u == null) return null;
    HttpClient? client;
    try {
      final token = await u.getIdToken();
      if (token == null || token.isEmpty) return null;
      client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
      final req = await client.postUrl(Uri.parse('$kOzSoundApiBase/api/r2-upload'));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      req.write(jsonEncode({
        'trackId': trackId,
        'mime': mime,
        'base64': base64Data,
      }));
      final res = await req.close().timeout(const Duration(seconds: 26));
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is Map &&
          decoded['uploaded'] == true &&
          decoded['audioUrl'] is String &&
          (decoded['audioUrl'] as String).startsWith('https://')) {
        return decoded['audioUrl'] as String;
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client?.close(force: true);
    }
  }

  /// Yayın öncesi tam hazırlık: 1) Cloudflare R2 veya Firestore ses yükleme 2) Gemini söz senkronu 3) Yayına alma
  Future<Track> prepareAndPublishTrack(
    Track track, {
    void Function(String status)? onStatus,
    bool useAiSync = false,
  }) async {
    if (!_firebaseAvailable || _user == null) return track;

    var hasCloudAudio = false;
    var chunkCount = 0;
    String? r2AudioUrl;

    onStatus?.call('Ses dosyası buluta hazırlanıyor...');
    if (track.filePath != null && track.filePath!.isNotEmpty) {
      final file = File(track.filePath!);
      if (file.existsSync()) {
        final bytes = await file.readAsBytes();
        if (bytes.isNotEmpty && bytes.length <= 15 * 1024 * 1024) {
          final b64 = base64Encode(bytes);
          // 1. Cloudflare R2 CDN yüklemesini dene (yapılandırılmışsa 0 çıkış maliyeti)
          r2AudioUrl = await _tryUploadAudioToR2(
            trackId: track.id,
            base64Data: b64,
            mime: 'audio/mpeg',
          );
          // 2. Yapılandırılmadıysa güvenli yedek: Firestore audio_chunks
          if (r2AudioUrl == null && bytes.length <= 12 * 1024 * 1024) {
            const chunkSize = 500000;
            chunkCount = (b64.length / chunkSize).ceil();
            final trackDoc =
                FirebaseFirestore.instance.collection('community_tracks').doc(track.id);
            for (var i = 0; i < chunkCount; i++) {
              final start = i * chunkSize;
              final end = (start + chunkSize > b64.length) ? b64.length : start + chunkSize;
              await trackDoc
                  .collection('audio_chunks')
                  .doc(i.toString().padLeft(4, '0'))
                  .set({
                'index': i,
                'data': b64.substring(start, end),
                'mime': 'audio/mpeg',
                'uid': _user!.uid,
              });
            }
            hasCloudAudio = true;
          }
        }
      }
    }

    var finalTrack = track.copyWith(
      assetPath: r2AudioUrl ?? track.assetPath,
      hasCloudAudio: hasCloudAudio,
    );
    final hasManualLyrics = track.lyrics != null && track.lyrics!.trim().isNotEmpty;
    if (useAiSync &&
        hasCloudAudio &&
        hasManualLyrics &&
        !hasTimedLyrics(track.lyrics, durationSec: track.durationSec)) {
      onStatus?.call('Yapay Zeka yazdığın sözleri saniyeliyor (~5 sn)...');
      try {
        final syncedLrc = await requestGeminiLyricSync(
          trackId: track.id,
          lyrics: track.lyrics,
          durationSec: track.durationSec,
        );
        if (syncedLrc.trim().isNotEmpty) {
          finalTrack = finalTrack.copyWith(lyrics: syncedLrc);
        }
      } catch (err) {
        debugPrint('İsteğe bağlı AI saniyeleme uyarısı: $err');
      }
      _autoSyncedLyricIds.add(track.id);
    }

    onStatus?.call(
      finalTrack.isUnlistedDemo ? 'Gizli demo hazırlanıyor...' : 'Parça yayınlanıyor...',
    );
    await FirebaseFirestore.instance.collection('community_tracks').doc(finalTrack.id).set({
      'title': finalTrack.title,
      'artist': finalTrack.artist,
      'genre': finalTrack.genre,
      'durationSec': finalTrack.durationSec,
      'plays': finalTrack.plays,
      'likes': finalTrack.likes,
      'audioUrl': r2AudioUrl ?? './audio/gece_surusu.mp3',
      'hasCloudAudio': hasCloudAudio,
      'chunkCount': chunkCount,
      'coverImageUrl': finalTrack.coverImageUrl ?? '',
      'lyrics': finalTrack.lyrics ?? '',
      'album': finalTrack.album ?? '',
      'tags': finalTrack.tags,
      'description': finalTrack.description,
      'waveform': finalTrack.waveform,
      'moderationStatus': isAdmin ? 'approved' : 'pending',
      'moderationReason': '',
      'isUnlistedDemo': finalTrack.isUnlistedDemo,
      'demoToken': finalTrack.isUnlistedDemo ? (finalTrack.demoToken ?? '') : '',
      'releaseAtMs': finalTrack.releaseAtMs ?? 0,
      'uid': _user!.uid,
      'createdAt': finalTrack.createdAt,
      'createdAtMs': DateTime.now().millisecondsSinceEpoch,
    });

    return finalTrack;
  }

  Future<void> publishCommunityTrack(Track track) async {
    if (!_firebaseAvailable || _user == null) return;
    try {
      var hasCloudAudio = false;
      var chunkCount = 0;

      // Cihazdan seçilen gerçek MP3/WAV dosyasını 500 KB parçalara bölerek buluta yükle (<= 12 MB)
      if (track.filePath != null && track.filePath!.isNotEmpty) {
        final file = File(track.filePath!);
        if (file.existsSync()) {
          final bytes = await file.readAsBytes();
          if (bytes.isNotEmpty && bytes.length <= 18 * 1024 * 1024) {
            final b64 = base64Encode(bytes);
            const chunkSize = 500000;
            chunkCount = (b64.length / chunkSize).ceil();
            final trackDoc =
                FirebaseFirestore.instance.collection('community_tracks').doc(track.id);
            final mime = track.tags.contains('reel-video') ? 'video/mp4' : 'audio/mpeg';
            for (var i = 0; i < chunkCount; i++) {
              final start = i * chunkSize;
              final end = (start + chunkSize > b64.length) ? b64.length : start + chunkSize;
              await trackDoc
                  .collection('audio_chunks')
                  .doc(i.toString().padLeft(4, '0'))
                  .set({
                'index': i,
                'data': b64.substring(start, end),
                'mime': mime,
                'uid': _user!.uid,
              });
            }
            hasCloudAudio = true;
          }
        }
      }

      await FirebaseFirestore.instance.collection('community_tracks').doc(track.id).set({
        'title': track.title,
        'artist': track.artist,
        'genre': track.genre,
        'durationSec': track.durationSec,
        'plays': track.plays,
        'likes': track.likes,
        'audioUrl': './audio/gece_surusu.mp3',
        'hasCloudAudio': hasCloudAudio,
        'chunkCount': chunkCount,
        'coverImageUrl': track.coverImageUrl ?? '',
        'lyrics': track.lyrics ?? '',
        'album': track.album ?? '',
        'tags': track.tags,
        'description': track.description,
        'waveform': track.waveform,
        'moderationStatus': isAdmin ? 'approved' : 'pending',
        'moderationReason': '',
        'isExplicit': false,
        'uid': _user!.uid,
        'createdAt': track.createdAt,
        'createdAtMs': DateTime.now().millisecondsSinceEpoch,
      });

      // Yeni yüklenen parçada söz varsa arka planda Gemini ile otomatik zamanla
      if (track.lyrics != null &&
          track.lyrics!.trim().isNotEmpty &&
          !hasTimedLyrics(track.lyrics)) {
        requestGeminiLyricSync(trackId: track.id, lyrics: track.lyrics).then((lrc) {
          _music.updateTrackLyrics(track.id, lrc);
          updateCommunityTrackLyrics(track.id, lrc);
        }).catchError((Object err) {
          debugPrint('Otomatik Gemini söz zamanlama uyarısı: $err');
        });
      }
    } catch (e) {
      debugPrint('Topluluk parçası yayınlama hatası: $e');
    }
  }

  Future<String?> fetchCommunityAudioFile(String trackId) async {
    if (!_firebaseAvailable) return null;
    try {
      final dir = await getTemporaryDirectory();
      final cacheFile = File('${dir.path}${Platform.pathSeparator}cloud_$trackId.mp3');
      if (cacheFile.existsSync() && cacheFile.lengthSync() > 0) {
        return cacheFile.path;
      }

      final snap = await FirebaseFirestore.instance
          .collection('community_tracks')
          .doc(trackId)
          .collection('audio_chunks')
          .get();
      if (snap.docs.isEmpty) return null;

      final parts = snap.docs.map((d) {
        final data = d.data();
        return (
          index: (data['index'] as num?)?.toInt() ?? 0,
          chunk: data['data']?.toString() ?? '',
        );
      }).toList()
        ..sort((a, b) => a.index.compareTo(b.index));

      final fullB64 = parts.map((p) => p.chunk).join();
      if (fullB64.isEmpty) return null;

      final bytes = base64Decode(fullB64);
      await cacheFile.writeAsBytes(bytes, flush: true);
      return cacheFile.path;
    } catch (e) {
      debugPrint('Bulut ses indirme hatası: $e');
      return null;
    }
  }

  Future<String?> fetchCommunityVideoFile(String trackId) async {
    if (!_firebaseAvailable) return null;
    try {
      final dir = await getTemporaryDirectory();
      final cacheFile = File('${dir.path}${Platform.pathSeparator}cloud_video_$trackId.mp4');
      if (cacheFile.existsSync() && cacheFile.lengthSync() > 0) {
        return cacheFile.path;
      }

      final snap = await FirebaseFirestore.instance
          .collection('community_tracks')
          .doc(trackId)
          .collection('audio_chunks')
          .get();
      if (snap.docs.isEmpty) return null;

      final parts = snap.docs.map((d) {
        final data = d.data();
        return (
          index: (data['index'] as num?)?.toInt() ?? 0,
          chunk: data['data']?.toString() ?? '',
        );
      }).toList()
        ..sort((a, b) => a.index.compareTo(b.index));

      final fullB64 = parts.map((p) => p.chunk).join();
      if (fullB64.isEmpty) return null;

      final bytes = base64Decode(fullB64);
      await cacheFile.writeAsBytes(bytes, flush: true);
      return cacheFile.path;
    } catch (e) {
      debugPrint('Bulut video indirme hatası: $e');
      return null;
    }
  }

  Future<void> deleteCommunityTrack(String trackId) async {
    if (!_firebaseAvailable || _user == null) return;
    try {
      final trackRef =
          FirebaseFirestore.instance.collection('community_tracks').doc(trackId);
      try {
        final chunks = await trackRef.collection('audio_chunks').get();
        for (final doc in chunks.docs) {
          await doc.reference.delete().catchError((_) {});
        }
      } catch (_) {}
      await trackRef.delete();
    } catch (e) {
      debugPrint('Topluluk parçası silme hatası: $e');
    }
  }

  Future<void> updateCommunityTrack(
    String trackId, {
    required String title,
    required String artist,
    required String genre,
    required String description,
    required String lyrics,
    String? coverImageUrl,
  }) async {
    if (!_firebaseAvailable || _user == null) return;
    try {
      await FirebaseFirestore.instance.collection('community_tracks').doc(trackId).set(
        {
          'title': title,
          'artist': artist,
          'genre': genre,
          'description': description,
          'lyrics': lyrics,
          'coverImageUrl': coverImageUrl ?? '',
          'updatedAt': DateTime.now().toIso8601String(),
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('Topluluk parçası güncelleme hatası: $e');
    }
  }

  Future<void> _backfillLocalUploadedTracks() async {
    if (!_firebaseAvailable || _user == null || !_cloudTracksLoaded) return;
    final missing = _music.tracks
        .where((t) =>
            t.isUserUploaded &&
            !_cloudTrackIds.contains(t.id) &&
            !_backfilledTrackIds.contains(t.id))
        .toList();
    for (final track in missing) {
      _backfilledTrackIds.add(track.id);
      await publishCommunityTrack(track);
    }
  }

  Future<void> _autoSyncUntimedLyrics() async {
    if (!_firebaseAvailable || _user == null || !_cloudTracksLoaded) return;
    final pending = _music.tracks
        .where((t) =>
            t.isUserUploaded &&
            t.lyrics != null &&
            t.lyrics!.trim().isNotEmpty &&
            !hasTimedLyrics(t.lyrics, durationSec: t.durationSec) &&
            !_autoSyncedLyricIds.contains(t.id))
        .toList();
    for (final track in pending) {
      _autoSyncedLyricIds.add(track.id);
      _syncingLyricTrackId = track.id;
      notifyListeners();
      try {
        final lrc = await requestGeminiLyricSync(
          trackId: track.id,
          lyrics: track.lyrics,
        );
        _music.updateTrackLyrics(track.id, lrc);
        await updateCommunityTrackLyrics(track.id, lrc);
      } catch (e) {
        debugPrint('Otomatik Gemini söz zamanlama uyarısı: $e');
      } finally {
        if (_syncingLyricTrackId == track.id) {
          _syncingLyricTrackId = null;
          notifyListeners();
        }
      }
    }
  }

  Future<void> updateCommunityTrackLyrics(String trackId, String lyrics) async {
    if (!_firebaseAvailable || _user == null) return;
    try {
      await FirebaseFirestore.instance.collection('community_tracks').doc(trackId).set(
        {
          'lyrics': lyrics,
          'updatedAt': DateTime.now().toIso8601String(),
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('Şarkı sözü bulut güncelleme hatası: $e');
    }
  }

  Future<void> incrementCommunityPlayCount(String trackId) async {
    if (!_firebaseAvailable || _user == null) return;
    try {
      await FirebaseFirestore.instance.collection('community_tracks').doc(trackId).update({
        'plays': FieldValue.increment(1),
      });
    } catch (_) {}
  }

  Stream<List<Map<String, dynamic>>> streamCollabPosts() {
    if (!_firebaseAvailable) return const Stream.empty();
    return FirebaseFirestore.instance
        .collection('collab_posts')
        .orderBy('createdAtMs', descending: true)
        .limit(40)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => <String, dynamic>{'id': d.id, ...d.data()})
            .toList());
  }

  Future<void> createCollabPost({
    required String title,
    required String role,
    required String genre,
    required String description,
    required String contact,
    required String authorName,
  }) async {
    if (!_firebaseAvailable || _user == null) return;
    final id = 'collab-${DateTime.now().millisecondsSinceEpoch}';
    await FirebaseFirestore.instance.collection('collab_posts').doc(id).set({
      'title': title.trim(),
      'role': role,
      'genre': genre,
      'description': description.trim(),
      'contact': contact.trim(),
      'authorName': authorName.trim().isEmpty ? 'Bağımsız Sanatçı' : authorName.trim(),
      'uid': _user!.uid,
      'createdAt': DateTime.now().toIso8601String().substring(0, 10),
      'createdAtMs': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> deleteCollabPost(String postId) async {
    if (!_firebaseAvailable || _user == null) return;
    await FirebaseFirestore.instance.collection('collab_posts').doc(postId).delete();
  }

  // --- Canlı Dinleme Odası (Listening Party) ---
  Future<void> createOrUpdateListeningRoom({
    required String code,
    required String hostName,
    required String trackId,
    required String trackTitle,
    required String trackArtist,
    required bool isPlaying,
    required int positionSec,
  }) async {
    if (!_firebaseAvailable || _user == null) return;
    final normCode = normalizeRoomCode(code);
    if (normCode.isEmpty) return;
    await FirebaseFirestore.instance.collection('listening_rooms').doc(normCode).set(
      {
        'code': normCode,
        'hostUid': _user!.uid,
        'hostName': hostName,
        'trackId': trackId,
        'trackTitle': trackTitle,
        'trackArtist': trackArtist,
        'isPlaying': isPlaying,
        'positionSec': positionSec,
        'updatedAtMs': DateTime.now().millisecondsSinceEpoch,
      },
      SetOptions(merge: true),
    );
  }

  Stream<Map<String, dynamic>?> streamListeningRoom(String code) {
    if (!_firebaseAvailable) return const Stream.empty();
    final normCode = normalizeRoomCode(code);
    if (normCode.isEmpty) return const Stream.empty();
    return FirebaseFirestore.instance
        .collection('listening_rooms')
        .doc(normCode)
        .snapshots()
        .map((snap) => snap.exists ? snap.data() : null);
  }

  Future<void> sendListeningRoomMessage({
    required String code,
    required String author,
    required String text,
  }) async {
    if (!_firebaseAvailable || _user == null) return;
    final normCode = normalizeRoomCode(code);
    if (normCode.isEmpty) return;
    final ref = FirebaseFirestore.instance.collection('listening_rooms').doc(normCode);
    final snap = await ref.get();
    if (!snap.exists) return;
    final existing = (snap.data()?['messages'] as List<dynamic>?) ?? <dynamic>[];
    final now = DateTime.now();
    final hhmm =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final trimmed = existing.length >= 30 ? existing.sublist(existing.length - 29) : existing;
    final next = [
      ...trimmed,
      {
        'id': 'm-${DateTime.now().millisecondsSinceEpoch}',
        'author': author.trim().isEmpty ? 'Dinleyici' : author.trim(),
        'text': text.trim(),
        'time': hhmm,
      },
    ];
    await ref.set(
      {'messages': next, 'updatedAtMs': DateTime.now().millisecondsSinceEpoch},
      SetOptions(merge: true),
    );
  }

  Future<void> suggestTrackToListeningRoom({
    required String code,
    required Track track,
    required String addedBy,
  }) async {
    final u = _user;
    if (!_firebaseAvailable || u == null) return;
    final normCode = normalizeRoomCode(code);
    if (normCode.isEmpty) return;
    final ref = FirebaseFirestore.instance.collection('listening_rooms').doc(normCode);
    final snap = await ref.get();
    if (!snap.exists) return;
    final existing = ((snap.data()?['queueSuggestions'] as List<dynamic>?) ?? <dynamic>[])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final idx = existing.indexWhere((s) => (s['trackId'] ?? '').toString() == track.id);
    if (idx >= 0) {
      final votes = ((existing[idx]['votes'] as List<dynamic>?) ?? const []).map((e) => e.toString()).toList();
      if (!votes.contains(u.uid)) votes.add(u.uid);
      existing[idx]['votes'] = votes;
    } else {
      final trimmed = existing.length >= 15 ? existing.sublist(existing.length - 14) : existing;
      trimmed.add({
        'id': 'sug-${DateTime.now().millisecondsSinceEpoch}',
        'trackId': track.id,
        'title': track.title,
        'artist': track.artist,
        'addedBy': addedBy.trim().isEmpty ? 'Dinleyici' : addedBy.trim(),
        'votes': [u.uid],
      });
      await ref.set(
        {'queueSuggestions': trimmed, 'updatedAtMs': DateTime.now().millisecondsSinceEpoch},
        SetOptions(merge: true),
      );
      return;
    }
    await ref.set(
      {'queueSuggestions': existing, 'updatedAtMs': DateTime.now().millisecondsSinceEpoch},
      SetOptions(merge: true),
    );
  }

  Future<void> voteListeningRoomSuggestion({
    required String code,
    required String suggestionId,
  }) async {
    final u = _user;
    if (!_firebaseAvailable || u == null) return;
    final normCode = normalizeRoomCode(code);
    if (normCode.isEmpty) return;
    final ref = FirebaseFirestore.instance.collection('listening_rooms').doc(normCode);
    final snap = await ref.get();
    if (!snap.exists) return;
    final existing = ((snap.data()?['queueSuggestions'] as List<dynamic>?) ?? <dynamic>[])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    for (final s in existing) {
      if ((s['id'] ?? '').toString() == suggestionId) {
        final votes = ((s['votes'] as List<dynamic>?) ?? const []).map((e) => e.toString()).toList();
        if (votes.contains(u.uid)) {
          votes.remove(u.uid);
        } else {
          votes.add(u.uid);
        }
        s['votes'] = votes;
      }
    }
    await ref.set(
      {'queueSuggestions': existing, 'updatedAtMs': DateTime.now().millisecondsSinceEpoch},
      SetOptions(merge: true),
    );
  }

  Future<void> removeListeningRoomSuggestion({
    required String code,
    required String suggestionId,
  }) async {
    if (!_firebaseAvailable || _user == null) return;
    final normCode = normalizeRoomCode(code);
    if (normCode.isEmpty) return;
    final ref = FirebaseFirestore.instance.collection('listening_rooms').doc(normCode);
    final snap = await ref.get();
    if (!snap.exists) return;
    final existing = ((snap.data()?['queueSuggestions'] as List<dynamic>?) ?? <dynamic>[])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where((s) => (s['id'] ?? '').toString() != suggestionId)
        .toList();
    await ref.set(
      {'queueSuggestions': existing, 'updatedAtMs': DateTime.now().millisecondsSinceEpoch},
      SetOptions(merge: true),
    );
  }

  Future<void> sendListeningRoomReaction({
    required String code,
    required String author,
    required String kind,
  }) async {
    if (!_firebaseAvailable || _user == null) return;
    final normCode = normalizeRoomCode(code);
    if (normCode.isEmpty) return;
    final ref = FirebaseFirestore.instance.collection('listening_rooms').doc(normCode);
    final snap = await ref.get();
    if (!snap.exists) return;
    final existing = (snap.data()?['reactions'] as List<dynamic>?) ?? <dynamic>[];
    final trimmed = existing.length >= 20 ? existing.sublist(existing.length - 19) : existing;
    final next = [
      ...trimmed,
      {
        'id': 'rx-${DateTime.now().millisecondsSinceEpoch}',
        'kind': kind,
        'author': author.trim().isEmpty ? 'Dinleyici' : author.trim(),
        'atMs': DateTime.now().millisecondsSinceEpoch,
      },
    ];
    await ref.set(
      {'reactions': next, 'updatedAtMs': DateTime.now().millisecondsSinceEpoch},
      SetOptions(merge: true),
    );
  }

  // --- Herkese Açık Profil, Takip ve Dinleyiciler Arası Mesajlaşma (DM) ---

  void _subscribeDirectChats(String uid) {
    _directChatsSub?.cancel();
    _directChatsSub = FirebaseFirestore.instance
        .collection('direct_chats')
        .where('participants', arrayContains: uid)
        .snapshots()
        .listen(
      (snap) {
        final list = <DirectChatThread>[];
        for (final doc in snap.docs) {
          final d = doc.data();
          final participants = (d['participants'] as List?)
                  ?.map((e) => e.toString())
                  .toList() ??
              const <String>[];
          if (participants.length != 2) continue;
          final rawNames = d['participantNames'];
          final names = <String, String>{};
          if (rawNames is Map) {
            rawNames.forEach((k, v) => names[k.toString()] = v.toString());
          }
          final rawAvatars = d['participantAvatars'];
          final avatars = <String, String>{};
          if (rawAvatars is Map) {
            rawAvatars.forEach((k, v) => avatars[k.toString()] = v.toString());
          }
          final unread = (d['unreadBy'] as List?)
                  ?.map((e) => e.toString())
                  .toList() ??
              const <String>[];
          list.add(
            DirectChatThread(
              chatId: doc.id,
              participants: participants,
              participantNames: names,
              participantAvatars: avatars,
              lastMessageText: (d['lastMessageText'] ?? '').toString(),
              lastMessageType: (d['lastMessageType'] ?? 'text').toString(),
              lastSenderUid: (d['lastSenderUid'] ?? '').toString(),
              lastMessageAtMs: (d['lastMessageAtMs'] as num?)?.toInt() ?? 0,
              unreadBy: unread,
            ),
          );
        }
        list.sort((a, b) => b.lastMessageAtMs.compareTo(a.lastMessageAtMs));
        _directChats = list;
        notifyListeners();
      },
      onError: (Object e) => debugPrint('Direkt mesajlar dinleme uyarısı: $e'),
    );
  }

  Future<void> publishMyPublicProfile() async {
    final u = _user;
    if (!_firebaseAvailable || u == null) return;
    final name = (_music.myProfile['displayName']?.trim().isNotEmpty == true)
        ? _music.myProfile['displayName']!.trim()
        : (u.displayName ?? '').trim();
    if (name.isEmpty) return;
    final bio = (_music.myProfile['bio'] ?? '').trim();
    final avatar = (_music.myProfile['avatarDataUrl'] ?? u.photoURL ?? '').trim();
    final role = _music.isListenerAccount ? 'listener' : 'artist';
    final artistCustom = _music.artistProfiles[name];
    final banner = (artistCustom?['bannerDataUrl'] ?? _music.myProfile['bannerDataUrl'] ?? '').trim();
    final instagram = (artistCustom?['instagram'] ?? _music.myProfile['instagram'] ?? '').trim();
    final youtube = (artistCustom?['youtube'] ?? _music.myProfile['youtube'] ?? '').trim();
    final website = (artistCustom?['website'] ?? _music.myProfile['website'] ?? '').trim();
    final events = _parseEventsList(artistCustom?['events']);
    try {
      await FirebaseFirestore.instance.collection('public_profiles').doc(u.uid).set(
        {
          'uid': u.uid,
          'displayName': name.length > 80 ? name.substring(0, 80) : name,
          'artistKey': normalizeArtistKey(name),
          'bio': bio.length > 240 ? bio.substring(0, 240) : bio,
          'accountRole': role,
          'avatarDataUrl': avatar,
          if (banner.isNotEmpty) 'bannerDataUrl': banner,
          'instagram': instagram.length > 200 ? instagram.substring(0, 200) : instagram,
          'youtube': youtube.length > 200 ? youtube.substring(0, 200) : youtube,
          'website': website.length > 200 ? website.substring(0, 200) : website,
          'events': events,
          'playlists': _music.playlists.take(40).map((p) => p.toJson()).toList(),
          'tasteProfile': myTasteProfile.toMap(),
          'earlyBadges': _music.earlyBadges.take(20).map((b) => b.toJson()).toList(),
          'isVerifiedAdmin': isAdmin,
          'updatedAtMs': DateTime.now().millisecondsSinceEpoch,
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('Public profile yazma uyarısı: $e');
    }
  }

  Future<void> toggleCloudArtistFollow(String artist, bool follow) async {
    final u = _user;
    if (!_firebaseAvailable || u == null) return;
    final key = normalizeArtistKey(artist);
    if (key.isEmpty) return;
    final followId = '${u.uid}__$key';
    final ref = FirebaseFirestore.instance.collection('artist_follows').doc(followId);
    try {
      if (follow) {
        await ref.set({
          'followerUid': u.uid,
          'artistName': artist.trim(),
          'artistKey': key,
          'createdAtMs': DateTime.now().millisecondsSinceEpoch,
        });
      } else {
        await ref.delete();
      }
    } catch (e) {
      debugPrint('Bulut takip güncelleme uyarısı: $e');
    }
  }

  Stream<List<DirectChatMessage>> streamDirectChatMessages(String chatId) {
    if (!_firebaseAvailable) return const Stream.empty();
    return FirebaseFirestore.instance
        .collection('direct_chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAtMs', descending: false)
        .limit(120)
        .snapshots()
        .map(
          (snap) => snap.docs.map((doc) {
            final d = doc.data();
            return DirectChatMessage(
              id: doc.id,
              senderUid: (d['senderUid'] ?? '').toString(),
              senderName: (d['senderName'] ?? 'Dinleyici').toString(),
              type: (d['type'] ?? 'text').toString(),
              text: (d['text'] ?? '').toString(),
              trackId: d['trackId']?.toString(),
              trackTitle: d['trackTitle']?.toString(),
              trackArtist: d['trackArtist']?.toString(),
              trackCoverUrl: d['trackCoverUrl']?.toString(),
              roomCode: d['roomCode']?.toString(),
              createdAtMs: (d['createdAtMs'] as num?)?.toInt() ?? 0,
            );
          }).toList(),
        );
  }

  Future<void> sendDirectMessage({
    required String peerUid,
    required String peerName,
    String? peerAvatar,
    required String type,
    required String text,
    String? trackId,
    String? trackTitle,
    String? trackArtist,
    String? trackCoverUrl,
    String? roomCode,
  }) async {
    final u = _user;
    if (!_firebaseAvailable || u == null) return;
    final myName = (_music.myProfile['displayName']?.trim().isNotEmpty == true)
        ? _music.myProfile['displayName']!.trim()
        : (u.displayName ?? 'Dinleyici').trim();
    final myAvatar = (_music.myProfile['avatarDataUrl'] ?? u.photoURL ?? '').trim();
    final chatId = buildDirectChatId(u.uid, peerUid);
    final participants =
        u.uid.compareTo(peerUid) < 0 ? [u.uid, peerUid] : [peerUid, u.uid];
    final chatRef = FirebaseFirestore.instance.collection('direct_chats').doc(chatId);
    final existing = await chatRef.get();
    final now = DateTime.now().millisecondsSinceEpoch;
    final cleanText = text.trim().length > 1000
        ? text.trim().substring(0, 1000)
        : text.trim();

    if (!existing.exists) {
      await chatRef.set({
        'participants': participants,
        'participantNames': {
          u.uid: myName.length > 80 ? myName.substring(0, 80) : myName,
          peerUid: peerName.length > 80 ? peerName.substring(0, 80) : peerName,
        },
        'participantAvatars': {
          u.uid: myAvatar,
          peerUid: peerAvatar ?? '',
        },
        'lastMessageText': '',
        'lastMessageType': 'text',
        'lastSenderUid': '',
        'lastMessageAtMs': now,
        'unreadBy': <String>[],
      });
    }

    final msgPayload = <String, dynamic>{
      'senderUid': u.uid,
      'senderName': myName.length > 80 ? myName.substring(0, 80) : myName,
      'type': type,
      'text': cleanText,
      'createdAtMs': now,
    };
    if (type == 'track') {
      msgPayload['trackId'] = trackId ?? '';
      msgPayload['trackTitle'] = trackTitle ?? '';
      msgPayload['trackArtist'] = trackArtist ?? '';
      if (trackCoverUrl != null && trackCoverUrl.isNotEmpty) {
        msgPayload['trackCoverUrl'] = trackCoverUrl;
      }
    } else if (type == 'room_invite') {
      msgPayload['roomCode'] = roomCode ?? '';
      msgPayload['trackTitle'] = trackTitle ?? '';
      msgPayload['trackArtist'] = trackArtist ?? '';
    }

    await chatRef.collection('messages').add(msgPayload);

    final preview = type == 'track'
        ? '🎵 ${trackTitle ?? 'Şarkı önerisi'}'
        : type == 'room_invite'
            ? '📻 Beraber dinle daveti (${roomCode ?? ''})'
            : cleanText;

    await chatRef.update({
      'participantNames': {
        u.uid: myName.length > 80 ? myName.substring(0, 80) : myName,
        peerUid: peerName.length > 80 ? peerName.substring(0, 80) : peerName,
      },
      'participantAvatars': {
        u.uid: myAvatar,
        peerUid: peerAvatar ?? '',
      },
      'lastMessageText': preview.length > 300 ? preview.substring(0, 300) : preview,
      'lastMessageType': type,
      'lastSenderUid': u.uid,
      'lastMessageAtMs': now,
      'unreadBy': FieldValue.arrayUnion([peerUid]),
    });
  }

  Future<void> markDirectChatRead(String chatId) async {
    final u = _user;
    if (!_firebaseAvailable || u == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('direct_chats')
          .doc(chatId)
          .update({'unreadBy': FieldValue.arrayRemove([u.uid])});
    } catch (_) {}
  }

  Future<String?> publishCommunityRepost({
    required String trackId,
    String note = '',
  }) async {
    final u = _user;
    if (!_firebaseAvailable || u == null) {
      return 'Tekrar paylaşmak için önce giriş yapın.';
    }
    final authorName = (_music.myProfile['displayName']?.trim().isNotEmpty == true)
        ? _music.myProfile['displayName']!.trim()
        : (u.displayName?.trim().isNotEmpty == true ? u.displayName!.trim() : 'Dinleyici');
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    try {
      await FirebaseFirestore.instance.collection('community_reposts').add({
        'trackId': trackId,
        'uid': u.uid,
        'authorName': authorName,
        'note': note.trim(),
        'createdAt': 'Az önce',
        'createdAtMs': nowMs,
      });
      return null;
    } catch (e) {
      return 'Tekrar paylaşım kaydedilemedi: $e';
    }
  }

  Future<void> deleteCommunityRepost(String repostId) async {
    if (!_firebaseAvailable || _user == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('community_reposts')
          .doc(repostId)
          .delete();
    } catch (_) {}
  }

  // --- Haftalık 1v1 Şarkı / Beat Düellosu (Battle Arena) ---
  Stream<List<BattleVote>> streamBattleVotes(String weekKey) {
    if (!_firebaseAvailable) return const Stream.empty();
    return FirebaseFirestore.instance
        .collection('battle_votes')
        .where('weekKey', isEqualTo: weekKey)
        .snapshots()
        .map((snap) {
      final list = <BattleVote>[];
      for (final doc in snap.docs) {
        final d = doc.data();
        final choice = (d['choice'] ?? '').toString();
        if (choice != 'A' && choice != 'B') continue;
        list.add(
          BattleVote(
            id: doc.id,
            weekKey: (d['weekKey'] ?? weekKey).toString(),
            matchId: (d['matchId'] ?? '').toString(),
            uid: (d['uid'] ?? '').toString(),
            choice: choice,
            trackId: (d['trackId'] ?? '').toString(),
            updatedAtMs: (d['updatedAtMs'] as num?)?.toInt() ?? 0,
          ),
        );
      }
      return list;
    });
  }

  Future<String?> castBattleVote({
    required String weekKey,
    required String matchId,
    required String choice,
    required String trackId,
  }) async {
    final u = _user;
    if (!_firebaseAvailable || u == null) {
      return 'Oy vermek için önce giriş yapmalısın.';
    }
    try {
      final voteId = '${weekKey}__${matchId}__${u.uid}';
      await FirebaseFirestore.instance.collection('battle_votes').doc(voteId).set({
        'weekKey': weekKey,
        'matchId': matchId,
        'uid': u.uid,
        'choice': choice,
        'trackId': trackId,
        'updatedAtMs': DateTime.now().millisecondsSinceEpoch,
      });
      return null;
    } catch (e) {
      return 'Oy kaydedilemedi: $e';
    }
  }

  Future<String?> togglePreSave(Track track) async {
    final u = _user;
    if (!_firebaseAvailable || u == null) {
      return 'Pre-Save için önce giriş yapmalısın.';
    }
    final docId = '${track.id}__${u.uid}';
    final ref = FirebaseFirestore.instance.collection('pre_saves').doc(docId);
    try {
      if (isPreSaved(track.id)) {
        await ref.delete();
      } else {
        await ref.set({
          'trackId': track.id,
          'uid': u.uid,
          'trackTitle': track.title,
          'artist': track.artist,
          'releaseAtMs': track.releaseAtMs ?? DateTime.now().millisecondsSinceEpoch,
          'createdAtMs': DateTime.now().millisecondsSinceEpoch,
        });
      }
      return null;
    } catch (e) {
      return 'Pre-Save kaydedilemedi: $e';
    }
  }

  Future<String?> publishArtistBroadcast({
    required String artistName,
    required String text,
  }) async {
    final u = _user;
    if (!_firebaseAvailable || u == null) {
      return 'Duyuru paylaşmak için önce giriş yapmalısın.';
    }
    final clean = text.trim();
    if (clean.isEmpty) return 'Duyuru metni boş olamaz.';
    try {
      await FirebaseFirestore.instance.collection('artist_broadcasts').add({
        'uid': u.uid,
        'artistName': artistName.trim(),
        'artistKey': normalizeArtistKey(artistName),
        'text': clean.length > 300 ? clean.substring(0, 300) : clean,
        'createdAtMs': DateTime.now().millisecondsSinceEpoch,
      });
      return null;
    } catch (e) {
      return 'Duyuru gönderilemedi: $e';
    }
  }

  Future<void> deleteArtistBroadcast(String id) async {
    if (!_firebaseAvailable || _user == null) return;
    try {
      await FirebaseFirestore.instance.collection('artist_broadcasts').doc(id).delete();
    } catch (_) {}
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _readyTimer?.cancel();
    _authSub?.cancel();
    _docSub?.cancel();
    _commentsSub?.cancel();
    _tracksSub?.cancel();
    _publicProfilesSub?.cancel();
    _followsSub?.cancel();
    _directChatsSub?.cancel();
    _repostsSub?.cancel();
    _preSavesSub?.cancel();
    _broadcastsSub?.cancel();
    super.dispose();
  }
}
