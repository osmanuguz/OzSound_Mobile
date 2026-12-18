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
import 'lyric_sync_service.dart';

enum CloudSyncStatus { idle, syncing, synced, error }

class CloudSyncService extends ChangeNotifier {
  CloudSyncService(this._music) {
    _music.onCloudRelevantStateChanged = _schedulePush;
    _music.onFetchCloudAudioFile = fetchCommunityAudioFile;
    _music.onTrackPlayed = (track) {
      if (track.isUserUploaded) {
        incrementCommunityPlayCount(track.id);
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
  String _lastSyncedJson = '';

  StreamSubscription<User?>? _authSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _docSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _commentsSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _tracksSub;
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

  void _init() {
    try {
      if (Firebase.apps.isEmpty) return;
      _firebaseAvailable = true;
      _subscribeCommunityFeeds();
      _authSub = FirebaseAuth.instance.authStateChanges().listen((u) {
        _user = u;
        if (u == null) {
          _docSub?.cancel();
          _cloudReady = false;
          _lastSyncedJson = '';
          _status = CloudSyncStatus.idle;
        } else {
          _subscribeUserDoc(u.uid);
        }
        notifyListeners();
      });
    } catch (e) {
      debugPrint('OzSound Firebase başlatma uyarısı: $e');
    }
  }

  void _subscribeUserDoc(String uid) {
    _docSub?.cancel();
    _readyTimer?.cancel();
    _cloudReady = false;

    final ref = FirebaseFirestore.instance.collection('users').doc(uid);
    _docSub = ref.snapshots().listen(
      (snap) {
        if (!snap.exists) {
          _cloudReady = true;
          return;
        }
        final raw = snap.data()?['ozsound'];
        if (raw is! Map) {
          _cloudReady = true;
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
        final rawProfiles = data['artistProfiles'];
        final artistProfiles = <String, Map<String, String>>{};
        if (rawProfiles is Map) {
          rawProfiles.forEach((k, v) {
            if (v is Map) {
              artistProfiles[k.toString()] =
                  v.map((ik, iv) => MapEntry(ik.toString(), iv.toString()));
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

        final payload = {
          'likedTrackIds': liked,
          'followedArtists': followed,
          'recentlyPlayedIds': recent,
          'playlists': playlists.map((p) => p.toJson()).toList(),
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
          artistProfiles: artistProfiles,
          myProfile: myProfile,
        );
        _status = CloudSyncStatus.synced;
        notifyListeners();
      },
      onError: (Object err) {
        debugPrint('OzSound Firestore dinleme hatası: $err');
        _status = CloudSyncStatus.error;
        notifyListeners();
      },
    );

    _readyTimer = Timer(const Duration(milliseconds: 1200), () {
      _cloudReady = true;
    });
  }

  void _schedulePush() {
    if (!_firebaseAvailable || _user == null || !_cloudReady) return;
    final payload = {
      'likedTrackIds': _music.likedTrackIds,
      'followedArtists': _music.followedArtists,
      'recentlyPlayedIds': _music.recentlyPlayedIds,
      'playlists': _music.playlists.map((p) => p.toJson()).toList(),
      'artistProfiles': _music.artistProfiles,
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
      } catch (e) {
        debugPrint('OzSound Firestore kaydetme hatası: $e');
        _status = CloudSyncStatus.error;
      }
      notifyListeners();
    });
  }

  Future<String?> signInWithGoogle() async {
    if (!_firebaseAvailable) {
      return 'Firebase henüz yapılandırılmadı.';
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
      return 'Google giriş hatası: $e';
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

  void _subscribeCommunityFeeds() {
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
              final status = d['moderationStatus']?.toString() ?? 'approved';
              if (status == 'approved') return true;
              if (isAdmin) return true;
              return _user != null && d['uid']?.toString() == _user!.uid;
            })
            .map((doc) {
          final d = doc.data();
          final rawWave = (d['waveform'] as List?)?.map((e) => (e as num).toDouble()).toList();
          return Track(
            id: doc.id,
            title: d['title']?.toString() ?? 'İsimsiz Parça',
            artist: d['artist']?.toString() ?? 'Bağımsız Sanatçı',
            genre: d['genre']?.toString() ?? 'Indie / Alternatif',
            durationSec: (d['durationSec'] as num?)?.toInt() ?? 180,
            plays: (d['plays'] as num?)?.toInt() ?? 1,
            likes: (d['likes'] as num?)?.toInt() ?? 0,
            assetPath: 'assets/audio/gece_surusu.mp3',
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
            hasCloudAudio: d['hasCloudAudio'] == true || ((d['chunkCount'] as num?)?.toInt() ?? 0) > 0,
            ownerUid: d['uid']?.toString(),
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

  /// Yayın öncesi tam hazırlık: 1) Ses parçaları 2) Gemini söz senkronu (bekler) 3) Yayına alma
  Future<Track> prepareAndPublishTrack(
    Track track, {
    void Function(String status)? onStatus,
    bool useAiSync = false,
  }) async {
    if (!_firebaseAvailable || _user == null) return track;

    var hasCloudAudio = false;
    var chunkCount = 0;

    onStatus?.call('Ses dosyası buluta hazırlanıyor...');
    if (track.filePath != null && track.filePath!.isNotEmpty) {
      final file = File(track.filePath!);
      if (file.existsSync()) {
        final bytes = await file.readAsBytes();
        if (bytes.isNotEmpty && bytes.length <= 12 * 1024 * 1024) {
          final b64 = base64Encode(bytes);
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

    var finalTrack = track;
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

    onStatus?.call('Parça yayınlanıyor...');
    await FirebaseFirestore.instance.collection('community_tracks').doc(finalTrack.id).set({
      'title': finalTrack.title,
      'artist': finalTrack.artist,
      'genre': finalTrack.genre,
      'durationSec': finalTrack.durationSec,
      'plays': finalTrack.plays,
      'likes': finalTrack.likes,
      'audioUrl': './audio/gece_surusu.mp3',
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
          if (bytes.isNotEmpty && bytes.length <= 12 * 1024 * 1024) {
            final b64 = base64Encode(bytes);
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
    await FirebaseFirestore.instance.collection('listening_rooms').doc(code).set(
      {
        'code': code,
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
    return FirebaseFirestore.instance
        .collection('listening_rooms')
        .doc(code)
        .snapshots()
        .map((snap) => snap.exists ? snap.data() : null);
  }

  Future<void> sendListeningRoomMessage({
    required String code,
    required String author,
    required String text,
  }) async {
    if (!_firebaseAvailable || _user == null) return;
    final ref = FirebaseFirestore.instance.collection('listening_rooms').doc(code);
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

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _readyTimer?.cancel();
    _authSub?.cancel();
    _docSub?.cancel();
    _commentsSub?.cancel();
    _tracksSub?.cancel();
    super.dispose();
  }
}
