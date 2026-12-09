import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';

enum CloudSyncStatus { idle, syncing, synced, error }

class CloudSyncService extends ChangeNotifier {
  CloudSyncService(this._music) {
    _music.onCloudRelevantStateChanged = _schedulePush;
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
  Timer? _debounceTimer;
  Timer? _readyTimer;

  User? get user => _user;
  CloudSyncStatus get status => _status;
  bool get busy => _busy;
  bool get firebaseAvailable => _firebaseAvailable;

  void _init() {
    try {
      if (Firebase.apps.isEmpty) return;
      _firebaseAvailable = true;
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

        final payload = {
          'likedTrackIds': liked,
          'followedArtists': followed,
          'recentlyPlayedIds': recent,
          'playlists': playlists.map((p) => p.toJson()).toList(),
        };
        _lastSyncedJson = jsonEncode(payload);
        _cloudReady = true;
        _music.hydrateFromCloud(
          likedTrackIds: liked,
          followedArtists: followed,
          recentlyPlayedIds: recent,
          playlists: playlists,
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
      await _googleSignIn.signOut();
      await FirebaseAuth.instance.signOut();
    } catch (_) {} finally {
      _busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _readyTimer?.cancel();
    _authSub?.cancel();
    _docSub?.cancel();
    super.dispose();
  }
}
