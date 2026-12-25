import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';

class ListeningRoomScreen extends StatefulWidget {
  const ListeningRoomScreen({super.key, this.initialRoomCode});

  final String? initialRoomCode;

  @override
  State<ListeningRoomScreen> createState() => _ListeningRoomScreenState();
}

class _ListeningRoomScreenState extends State<ListeningRoomScreen> {
  final _codeCtrl = TextEditingController();
  final _chatCtrl = TextEditingController();
  String? _roomCode;
  StreamSubscription<Map<String, dynamic>?>? _roomSub;
  Map<String, dynamic>? _roomData;
  String? _error;
  bool _busy = false;
  String? _lastSyncedTrackId;
  String? _hostLastSentKey;
  MusicProvider? _attachedMusic;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialRoomCode != null
        ? normalizeRoomCode(widget.initialRoomCode!)
        : null;
    if (initial != null && initial.isNotEmpty) {
      _roomCode = initial;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _subscribeRoom(initial);
      });
    }
  }

  void _onHostMusicChanged() {
    final code = _roomCode;
    final data = _roomData;
    if (!mounted || code == null || data == null) return;
    final cloud = context.read<CloudSyncService>();
    final music = context.read<MusicProvider>();
    if (cloud.user == null || data['hostUid'] != cloud.user!.uid) return;
    final track = music.activeTrack;
    if (track == null) return;
    final key = '${track.id}|${music.isPlaying}';
    if (key == _hostLastSentKey) return;
    _hostLastSentKey = key;
    unawaited(_syncNow());
  }

  @override
  void dispose() {
    _attachedMusic?.removeListener(_onHostMusicChanged);
    _roomSub?.cancel();
    _codeCtrl.dispose();
    _chatCtrl.dispose();
    super.dispose();
  }

  void _subscribeRoom(String code) {
    final norm = normalizeRoomCode(code);
    if (norm.isEmpty) return;
    _roomSub?.cancel();
    final cloud = context.read<CloudSyncService>();
    final music = context.read<MusicProvider>();
    if (_attachedMusic != music) {
      _attachedMusic?.removeListener(_onHostMusicChanged);
      _attachedMusic = music;
      music.addListener(_onHostMusicChanged);
    }

    _roomSub = cloud.streamListeningRoom(norm).listen((data) {
      if (!mounted) return;
      if (data == null) {
        setState(() {
          _error = '"$code" kodlu oda bulunamadı.';
          _roomCode = null;
          _roomData = null;
        });
        return;
      }
      setState(() {
        _roomData = data;
        _error = null;
      });

      final isHost = cloud.user != null && data['hostUid'] == cloud.user!.uid;
      if (!isHost) {
        final trackId = (data['trackId'] ?? '').toString();
        final shouldPlay = data['isPlaying'] == true;
        final posSec = (data['positionSec'] as num?)?.toInt() ?? 0;

        if (trackId.isNotEmpty &&
            trackId != _lastSyncedTrackId &&
            music.tracks.any((t) => t.id == trackId)) {
          _lastSyncedTrackId = trackId;
          music.playTrack(trackId).then((_) {
            if (posSec > 0) music.seek(Duration(seconds: posSec));
            if (!shouldPlay && music.isPlaying) music.togglePlayPause();
          });
        } else if (trackId == music.activeTrackId) {
          if (shouldPlay != music.isPlaying) {
            music.togglePlayPause();
          }
          if ((music.position.inSeconds - posSec).abs() > 4) {
            music.seek(Duration(seconds: posSec));
          }
        }
      }
    });
  }

  Future<void> _createRoom() async {
    final cloud = context.read<CloudSyncService>();
    final music = context.read<MusicProvider>();
    if (cloud.user == null) {
      setState(() => _error = 'Oda kurmak için önce Google ile giriş yapın.');
      return;
    }
    final track = music.activeTrack ?? music.tracks.first;
    final code = 'OZ-${1000 + Random().nextInt(9000)}';
    final hostName = (music.myProfile['displayName']?.isNotEmpty == true)
        ? music.myProfile['displayName']!
        : (cloud.user?.displayName ?? 'Bağımsız Sanatçı');

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await cloud.createOrUpdateListeningRoom(
        code: code,
        hostName: hostName,
        trackId: track.id,
        trackTitle: track.title,
        trackArtist: track.artist,
        isPlaying: music.isPlaying,
        positionSec: music.position.inSeconds,
      );
      setState(() => _roomCode = code);
      _subscribeRoom(code);
    } catch (e) {
      setState(() => _error = 'Oda oluşturulamadı: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _joinRoom() async {
    final code = normalizeRoomCode(_codeCtrl.text);
    if (code.isEmpty) return;
    setState(() {
      _roomCode = code;
      _error = null;
    });
    _subscribeRoom(code);
  }

  Future<void> _syncNow() async {
    if (_roomCode == null) return;
    final cloud = context.read<CloudSyncService>();
    final music = context.read<MusicProvider>();
    final track = music.activeTrack ?? music.tracks.first;
    final hostName = (music.myProfile['displayName']?.isNotEmpty == true)
        ? music.myProfile['displayName']!
        : (cloud.user?.displayName ?? 'Bağımsız Sanatçı');
    await cloud.createOrUpdateListeningRoom(
      code: _roomCode!,
      hostName: hostName,
      trackId: track.id,
      trackTitle: track.title,
      trackArtist: track.artist,
      isPlaying: music.isPlaying,
      positionSec: music.position.inSeconds,
    );
  }

  Future<void> _sendMessage() async {
    if (_roomCode == null || _chatCtrl.text.trim().isEmpty) return;
    final cloud = context.read<CloudSyncService>();
    final music = context.read<MusicProvider>();
    if (cloud.user == null) return;
    final author = (music.myProfile['displayName']?.isNotEmpty == true)
        ? music.myProfile['displayName']!
        : (cloud.user?.displayName ?? 'Dinleyici');
    final text = _chatCtrl.text.trim();
    _chatCtrl.clear();
    await cloud.sendListeningRoomMessage(
      code: _roomCode!,
      author: author,
      text: text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final cloud = context.watch<CloudSyncService>();
    final dark = music.darkMode;
    final bg = dark ? const Color(0xFF0C0C0C) : const Color(0xFFFAFAFA);
    final surface = dark ? const Color(0xFF141414) : Colors.white;
    final border = dark ? const Color(0xFF242424) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);

    final isHost = _roomData != null &&
        cloud.user != null &&
        _roomData!['hostUid'] == cloud.user!.uid;
    final messages = (_roomData?['messages'] as List<dynamic>?)
            ?.whereType<Map>()
            .toList() ??
        const <Map>[];

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        title: const Text('Canlı Dinleme Odası', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: border),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_error != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.12),
                border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(_error!, style: const TextStyle(fontSize: 12, color: Colors.redAccent)),
            ),
          if (_roomData == null) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: surface,
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Yeni Oda Kur', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: fg)),
                  const SizedBox(height: 4),
                  Text(
                    'Şu anki parçayla (${music.activeTrack?.title ?? 'Parça'}) oda başlatın ve kodu paylaşın.',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _busy ? null : _createRoom,
                    icon: const Icon(Icons.radio_rounded, size: 17),
                    label: Text(_busy ? 'Oluşturuluyor...' : 'Oda Kur'),
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF5500)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: surface,
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Odaya Katıl', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: fg)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _codeCtrl,
                          textCapitalization: TextCapitalization.characters,
                          style: TextStyle(color: fg, fontFamily: 'monospace', fontSize: 13),
                          decoration: InputDecoration(
                            hintText: 'OZ-1234',
                            hintStyle: TextStyle(color: muted),
                            isDense: true,
                            border: OutlineInputBorder(borderSide: BorderSide(color: border)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _joinRoom,
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF5500)),
                        child: const Text('Katıl'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: surface,
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        (_roomData!['code'] ?? _roomCode ?? '').toString(),
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFFF5500),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Kodu Kopyala',
                        icon: Icon(Icons.copy_rounded, size: 17, color: muted),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: _roomCode ?? ''));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Oda kodu kopyalandı')),
                          );
                        },
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          _roomSub?.cancel();
                          setState(() {
                            _roomCode = null;
                            _roomData = null;
                          });
                        },
                        child: const Text('Ayrıl', style: TextStyle(color: Colors.redAccent)),
                      ),
                    ],
                  ),
                  Text(
                    'Kurucu: ${_roomData!['hostName'] ?? ''}',
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                  const Divider(height: 20),
                  Row(
                    children: [
                      Icon(
                        _roomData!['isPlaying'] == true
                            ? Icons.play_circle_filled_rounded
                            : Icons.pause_circle_filled_rounded,
                        color: const Color(0xFFFF5500),
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (_roomData!['trackTitle'] ?? '').toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
                            ),
                            Text(
                              '${_roomData!['trackArtist'] ?? ''} · ${formatTime((_roomData!['positionSec'] as num?)?.toInt() ?? 0)}',
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                          ],
                        ),
                      ),
                      if (isHost)
                        FilledButton(
                          onPressed: _syncNow,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFFFF5500),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          ),
                          child: const Text('Eşitle', style: TextStyle(fontSize: 12)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: surface,
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'CANLI ODA SOHBETİ (${messages.length})',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (messages.isEmpty)
                    Text('Henüz mesaj yok.', style: TextStyle(fontSize: 12, color: muted))
                  else
                    ...messages.map((m) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    (m['author'] ?? '').toString(),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFFF5500),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    (m['time'] ?? '').toString(),
                                    style: TextStyle(fontSize: 10, color: muted),
                                  ),
                                ],
                              ),
                              Text(
                                (m['text'] ?? '').toString(),
                                style: TextStyle(fontSize: 13, color: fg),
                              ),
                            ],
                          ),
                        )),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _chatCtrl,
                          enabled: cloud.user != null,
                          style: TextStyle(color: fg, fontSize: 13),
                          decoration: InputDecoration(
                            hintText: cloud.user != null
                                ? 'Odaya mesaj yaz...'
                                : 'Mesaj için giriş yapın',
                            hintStyle: TextStyle(color: muted, fontSize: 12),
                            isDense: true,
                            border: OutlineInputBorder(borderSide: BorderSide(color: border)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: cloud.user != null ? _sendMessage : null,
                        icon: const Icon(Icons.send_rounded, color: Color(0xFFFF5500)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
