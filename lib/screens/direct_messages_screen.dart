import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../utils/taste_match.dart';
import 'listening_room_screen.dart';

ImageProvider? _decodePeerAvatar(String? dataUrl) {
  if (dataUrl == null || dataUrl.isEmpty) return null;
  if (dataUrl.startsWith('https://')) {
    return NetworkImage(dataUrl);
  }
  try {
    final idx = dataUrl.indexOf(',');
    final b64 = idx >= 0 ? dataUrl.substring(idx + 1) : dataUrl;
    return MemoryImage(base64Decode(b64));
  } catch (_) {
    return null;
  }
}

String _formatClock(int ms) {
  if (ms <= 0) return '';
  final dt = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
}

class DirectMessagesScreen extends StatefulWidget {
  const DirectMessagesScreen({super.key, this.initialPeerUid});

  final String? initialPeerUid;

  @override
  State<DirectMessagesScreen> createState() => _DirectMessagesScreenState();
}

class _DirectMessagesScreenState extends State<DirectMessagesScreen> {
  final _searchCtrl = TextEditingController();
  bool _openedInitial = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_openedInitial && widget.initialPeerUid != null) {
      _openedInitial = true;
      final cloud = context.read<CloudSyncService>();
      final peerUid = widget.initialPeerUid!;
      final prof = cloud.publicProfiles.where((p) => p.uid == peerUid).firstOrNull;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DirectChatRoomScreen(
              peerUid: peerUid,
              peerName: prof?.displayName ?? 'Dinleyici',
              peerAvatar: prof?.avatarDataUrl,
              peerRole: prof?.accountRole ?? 'listener',
            ),
          ),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final cloud = context.watch<CloudSyncService>();
    final dark = music.darkMode;
    final isEn = music.lang == 'en';
    final bg = dark ? const Color(0xFF0B0B0D) : const Color(0xFFFAFAFA);
    final surface = dark ? const Color(0xFF131316) : Colors.white;
    final border = dark ? const Color(0xFF242429) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);

    final user = cloud.user;
    final mutuals = cloud.mutualProfiles;
    final mutualUidSet = mutuals.map((p) => p.uid).toSet();
    final profileByUid = {for (final p in cloud.publicProfiles) p.uid: p};

    final contacts = <({
      String uid,
      String displayName,
      String? avatarDataUrl,
      String accountRole,
      bool isMutual,
      DirectChatThread? thread,
    })>[];

    if (user != null) {
      final seen = <String>{};
      for (final t in cloud.directChats) {
        final peerUid = t.participants.firstWhere(
          (id) => id != user.uid,
          orElse: () => '',
        );
        if (peerUid.isEmpty || seen.contains(peerUid)) continue;
        seen.add(peerUid);
        final prof = profileByUid[peerUid];
        contacts.add((
          uid: peerUid,
          displayName: prof?.displayName ?? t.participantNames[peerUid] ?? 'Dinleyici',
          avatarDataUrl: prof?.avatarDataUrl ?? t.participantAvatars[peerUid],
          accountRole: prof?.accountRole ?? 'listener',
          isMutual: mutualUidSet.contains(peerUid),
          thread: t,
        ));
      }
      for (final p in mutuals) {
        if (p.uid == user.uid || seen.contains(p.uid)) continue;
        seen.add(p.uid);
        contacts.add((
          uid: p.uid,
          displayName: p.displayName,
          avatarDataUrl: p.avatarDataUrl,
          accountRole: p.accountRole,
          isMutual: true,
          thread: null,
        ));
      }
    }

    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = contacts.where((c) {
      if (q.isEmpty) return true;
      return c.displayName.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) {
        final ams = a.thread?.lastMessageAtMs ?? 0;
        final bms = b.thread?.lastMessageAtMs ?? 0;
        if (ams != bms) return bms.compareTo(ams);
        return a.displayName.compareTo(b.displayName);
      });

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        title: Text(
          isEn ? 'Messages & Listen Together' : 'Mesajlar & Beraber Dinle',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: user == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.forum_outlined, size: 46, color: Color(0xFFFF5500)),
                    const SizedBox(height: 12),
                    Text(
                      isEn ? 'Sign in to message friends' : 'Mesajlaşmak için giriş yapın',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: fg),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isEn
                          ? 'Sign in with Google and mutually follow friends to chat, share songs, and listen together.'
                          : 'Google ile giriş yapıp arkadaşlarınızla karşılıklı takipleştikten sonra sohbet edebilir, şarkı önerebilir ve beraber dinleyebilirsiniz.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(fontSize: 13, color: fg),
                    decoration: InputDecoration(
                      hintText: isEn ? 'Search mutual followers...' : 'Arkadaş ara...',
                      hintStyle: TextStyle(fontSize: 13, color: muted),
                      prefixIcon: Icon(Icons.search_rounded, size: 18, color: muted),
                      filled: true,
                      fillColor: surface,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: border),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.people_outline_rounded, size: 44, color: muted),
                                const SizedBox(height: 10),
                                Text(
                                  isEn ? 'No mutual followers yet' : 'Henüz karşılıklı takip yok',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: fg,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isEn
                                      ? 'You can message friends when you follow each other. Follow profiles to unlock chat & Listen Together!'
                                      : 'Mesajlaşmak için karşılıklı takipleşmeniz gerekir. Profillerden birbirinizi takip edin!',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12, color: muted),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 6),
                          itemBuilder: (context, i) {
                            final c = filtered[i];
                            final hasUnread = c.thread?.unreadBy.contains(user.uid) == true;
                            final avatarImg = _decodePeerAvatar(c.avatarDataUrl);
                            return ListTile(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(color: border),
                              ),
                              tileColor: surface,
                              leading: CircleAvatar(
                                backgroundColor: const Color(0xFFFF5500).withValues(alpha: 0.2),
                                backgroundImage: avatarImg,
                                child: avatarImg == null
                                    ? Text(
                                        c.displayName.substring(0, 1).toUpperCase(),
                                        style: const TextStyle(
                                          color: Color(0xFFFF5500),
                                          fontWeight: FontWeight.w700,
                                        ),
                                      )
                                    : null,
                              ),
                              title: Text(
                                c.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: fg,
                                ),
                              ),
                              subtitle: Text(
                                (c.thread?.lastMessageText.isNotEmpty == true)
                                    ? c.thread!.lastMessageText
                                    : (isEn
                                        ? 'Mutual follower · Start chatting'
                                        : 'Karşılıklı takip · Sohbet başlat'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  if (c.thread != null && c.thread!.lastMessageAtMs > 0)
                                    Text(
                                      _formatClock(c.thread!.lastMessageAtMs),
                                      style: TextStyle(fontSize: 10, color: muted),
                                    ),
                                  if (hasUnread) ...[
                                    const SizedBox(height: 4),
                                    Container(
                                      width: 9,
                                      height: 9,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFFF5500),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => DirectChatRoomScreen(
                                      peerUid: c.uid,
                                      peerName: c.displayName,
                                      peerAvatar: c.avatarDataUrl,
                                      peerRole: c.accountRole,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

class DirectChatRoomScreen extends StatefulWidget {
  const DirectChatRoomScreen({
    super.key,
    required this.peerUid,
    required this.peerName,
    this.peerAvatar,
    this.peerRole = 'listener',
  });

  final String peerUid;
  final String peerName;
  final String? peerAvatar;
  final String peerRole;

  @override
  State<DirectChatRoomScreen> createState() => _DirectChatRoomScreenState();
}

class _DirectChatRoomScreenState extends State<DirectChatRoomScreen> {
  final _msgCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  bool _sending = false;

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendText() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    final cloud = context.read<CloudSyncService>();
    setState(() => _sending = true);
    _msgCtrl.clear();
    try {
      await cloud.sendDirectMessage(
        peerUid: widget.peerUid,
        peerName: widget.peerName,
        peerAvatar: widget.peerAvatar,
        type: 'text',
        text: text,
      );
    } catch (e) {
      if (mounted) {
        _msgCtrl.text = text;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Mesaj gönderilemedi: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _inviteListenTogether() async {
    if (_sending) return;
    final cloud = context.read<CloudSyncService>();
    final music = context.read<MusicProvider>();
    final isEn = music.lang == 'en';
    if (music.tracks.isEmpty || cloud.user == null) return;

    final track = music.activeTrack ?? music.tracks.first;
    final code = 'OZ-${1000 + Random().nextInt(9000)}';
    final hostName = (music.myProfile['displayName']?.trim().isNotEmpty == true)
        ? music.myProfile['displayName']!.trim()
        : (cloud.user?.displayName ?? 'Dinleyici');

    setState(() => _sending = true);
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
      await cloud.sendDirectMessage(
        peerUid: widget.peerUid,
        peerName: widget.peerName,
        peerAvatar: widget.peerAvatar,
        type: 'room_invite',
        text: isEn
            ? 'Join my live listening room!'
            : 'Canlı dinleme odama katıl, beraber dinleyelim!',
        roomCode: code,
        trackTitle: track.title,
        trackArtist: track.artist,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isEn
                  ? 'Room $code invite sent!'
                  : '$code canlı dinleme daveti gönderildi!',
            ),
          ),
        );
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ListeningRoomScreen(initialRoomCode: code),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _openTrackPicker() {
    final music = context.read<MusicProvider>();
    final cloud = context.read<CloudSyncService>();
    final dark = music.darkMode;
    final isEn = music.lang == 'en';
    final bg = dark ? const Color(0xFF131316) : Colors.white;
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);
    final border = dark ? const Color(0xFF242429) : const Color(0xFFE5E5E5);

    final searchCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final q = searchCtrl.text.trim().toLowerCase();
            final list = music.tracks.where((t) {
              if (q.isEmpty) return true;
              return t.title.toLowerCase().contains(q) ||
                  t.artist.toLowerCase().contains(q);
            }).toList();
            final active = music.activeTrack;
            final ordered = (q.isEmpty && active != null)
                ? [active, ...list.where((t) => t.id != active.id)]
                : list;

            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Container(
                height: MediaQuery.of(ctx).size.height * 0.65,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  border: Border(top: BorderSide(color: border)),
                ),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isEn ? 'Recommend a Track' : 'Şarkı Öner',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: fg,
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: Icon(Icons.close, size: 20, color: muted),
                        ),
                      ],
                    ),
                    TextField(
                      controller: searchCtrl,
                      onChanged: (_) => setModalState(() {}),
                      style: TextStyle(fontSize: 13, color: fg),
                      decoration: InputDecoration(
                        hintText: isEn ? 'Search track or artist...' : 'Şarkı veya sanatçı ara...',
                        hintStyle: TextStyle(fontSize: 12, color: muted),
                        prefixIcon: Icon(Icons.search, size: 18, color: muted),
                        isDense: true,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: noteCtrl,
                      maxLength: 140,
                      style: TextStyle(fontSize: 13, color: fg),
                      decoration: InputDecoration(
                        hintText: isEn ? 'Optional note...' : 'Kısa not (isteğe bağlı)...',
                        hintStyle: TextStyle(fontSize: 12, color: muted),
                        isDense: true,
                        counterText: '',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ListView.builder(
                        itemCount: ordered.length > 30 ? 30 : ordered.length,
                        itemBuilder: (_, idx) {
                          final Track tr = ordered[idx];
                          final isNow = active?.id == tr.id;
                          return ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                            leading: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF5500).withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.music_note_rounded,
                                size: 18,
                                color: Color(0xFFFF5500),
                              ),
                            ),
                            title: Text(
                              isNow ? '${tr.title} • ${isEn ? 'Now' : 'Çalıyor'}' : tr.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: fg,
                              ),
                            ),
                            subtitle: Text(
                              tr.artist,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                            trailing: FilledButton(
                              onPressed: () async {
                                Navigator.of(ctx).pop();
                                await cloud.sendDirectMessage(
                                  peerUid: widget.peerUid,
                                  peerName: widget.peerName,
                                  peerAvatar: widget.peerAvatar,
                                  type: 'track',
                                  text: noteCtrl.text.trim(),
                                  trackId: tr.id,
                                  trackTitle: tr.title,
                                  trackArtist: tr.artist,
                                  trackCoverUrl: tr.coverImageUrl,
                                );
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFFF5500),
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                minimumSize: const Size(0, 30),
                              ),
                              child: Text(
                                isEn ? 'Send' : 'Öner',
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final cloud = context.watch<CloudSyncService>();
    final dark = music.darkMode;
    final isEn = music.lang == 'en';
    final bg = dark ? const Color(0xFF0B0B0D) : const Color(0xFFFAFAFA);
    final surface = dark ? const Color(0xFF131316) : Colors.white;
    final border = dark ? const Color(0xFF242429) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);

    final myUid = cloud.user?.uid;
    final isMutual = cloud.mutualProfiles.any((p) => p.uid == widget.peerUid);
    final peerProfile = cloud.publicProfiles
        .where((p) => p.uid == widget.peerUid)
        .firstOrNull;
    final tasteMatch = computeTasteMatch(
      mine: cloud.myTasteProfile,
      peer: peerProfile?.tasteProfile,
      lang: music.lang,
    );
    final chatId = myUid != null ? buildDirectChatId(myUid, widget.peerUid) : null;

    if (chatId != null) {
      cloud.markDirectChatRead(chatId);
    }

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: const Color(0xFFFF5500).withValues(alpha: 0.2),
              backgroundImage: _decodePeerAvatar(widget.peerAvatar),
              child: _decodePeerAvatar(widget.peerAvatar) == null
                  ? Text(
                      widget.peerName.substring(0, 1).toUpperCase(),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFFF5500),
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          widget.peerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (tasteMatch != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF5500).withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            '%${tasteMatch.score} ${isEn ? 'Match' : 'Uyum'}',
                            style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFFF5500),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    widget.peerRole == 'listener'
                        ? (isEn ? 'Listener' : 'Dinleyici')
                        : (isEn ? 'Artist' : 'Sanatçı'),
                    style: TextStyle(fontSize: 10, color: muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (isMutual)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: FilledButton.icon(
                onPressed: _sending ? null : _inviteListenTogether,
                icon: const Icon(Icons.radio_rounded, size: 15),
                label: Text(
                  isEn ? 'Listen' : 'Beraber Dinle',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFF5500),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 32),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: chatId == null
                ? const SizedBox.shrink()
                : StreamBuilder<List<DirectChatMessage>>(
                    stream: cloud.streamDirectChatMessages(chatId),
                    builder: (context, snap) {
                      final messages = snap.data ?? const <DirectChatMessage>[];
                      if (messages.isEmpty) {
                        return Center(
                          child: Text(
                            isEn
                                ? 'No messages yet. Say hi or recommend a track!'
                                : 'Henüz mesaj yok. Merhaba de veya bir şarkı öner!',
                            style: TextStyle(fontSize: 12, color: muted),
                          ),
                        );
                      }
                      return ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        itemCount: messages.length,
                        itemBuilder: (_, idx) {
                          final m = messages[idx];
                          final mine = m.senderUid == myUid;
                          return Align(
                            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(11),
                              constraints: BoxConstraints(
                                maxWidth: MediaQuery.of(context).size.width * 0.8,
                              ),
                              decoration: BoxDecoration(
                                color: mine ? const Color(0xFFFF5500) : surface,
                                borderRadius: BorderRadius.circular(16),
                                border: mine ? null : Border.all(color: border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (m.type == 'track') ...[
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      margin: const EdgeInsets.only(bottom: 6),
                                      decoration: BoxDecoration(
                                        color: mine
                                            ? Colors.black.withValues(alpha: 0.2)
                                            : bg,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.music_note_rounded,
                                            size: 20,
                                            color: Colors.amber,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  m.trackTitle ?? 'Şarkı',
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: mine ? Colors.white : fg,
                                                  ),
                                                ),
                                                Text(
                                                  m.trackArtist ?? '',
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: mine
                                                        ? Colors.white70
                                                        : muted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (m.trackId != null && m.trackId!.isNotEmpty)
                                            IconButton(
                                              visualDensity: VisualDensity.compact,
                                              onPressed: () {
                                                music.playTrack(m.trackId!);
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      '${isEn ? 'Playing' : 'Çalınıyor'}: ${m.trackTitle ?? ''}',
                                                    ),
                                                    duration: const Duration(seconds: 2),
                                                  ),
                                                );
                                              },
                                              icon: Icon(
                                                Icons.play_circle_fill_rounded,
                                                color: mine
                                                    ? Colors.white
                                                    : const Color(0xFFFF5500),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  if (m.type == 'room_invite') ...[
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      margin: const EdgeInsets.only(bottom: 6),
                                      decoration: BoxDecoration(
                                        color: mine
                                            ? Colors.black.withValues(alpha: 0.22)
                                            : bg,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                isEn
                                                    ? 'LIVE LISTENING ROOM'
                                                    : 'CANLI DİNLEME ODASI',
                                                style: const TextStyle(
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w800,
                                                  color: Colors.amber,
                                                ),
                                              ),
                                              Text(
                                                m.roomCode ?? '',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color: mine ? Colors.white : fg,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            m.trackTitle ?? 'OzSound',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: mine ? Colors.white : fg,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          SizedBox(
                                            width: double.infinity,
                                            child: FilledButton.icon(
                                              onPressed: () {
                                                if (m.roomCode == null ||
                                                    m.roomCode!.isEmpty) {
                                                  return;
                                                }
                                                Navigator.of(context).push(
                                                  MaterialPageRoute<void>(
                                                    builder: (_) => ListeningRoomScreen(
                                                      initialRoomCode: m.roomCode,
                                                    ),
                                                  ),
                                                );
                                              },
                                              icon: const Icon(
                                                Icons.headphones_rounded,
                                                size: 15,
                                              ),
                                              label: Text(
                                                isEn
                                                    ? 'Join & Listen Together'
                                                    : 'Katıl ve Beraber Dinle',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              style: FilledButton.styleFrom(
                                                backgroundColor: mine
                                                    ? Colors.white
                                                    : const Color(0xFFFF5500),
                                                foregroundColor: mine
                                                    ? const Color(0xFFFF5500)
                                                    : Colors.white,
                                                minimumSize: const Size(0, 32),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  if (m.text.isNotEmpty)
                                    Text(
                                      m.text,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: mine ? Colors.white : fg,
                                      ),
                                    ),
                                  const SizedBox(height: 3),
                                  Align(
                                    alignment: Alignment.bottomRight,
                                    child: Text(
                                      _formatClock(m.createdAtMs),
                                      style: TextStyle(
                                        fontSize: 9,
                                        color: mine ? Colors.white70 : muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
          if (!isMutual)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: surface,
                border: Border(top: BorderSide(color: border)),
              ),
              child: Text(
                isEn
                    ? 'You can only send messages when you follow each other.'
                    : 'Mesaj gönderebilmek için birbirinizi karşılıklı takip etmeniz gerekir.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: muted),
              ),
            )
          else
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                decoration: BoxDecoration(
                  color: surface,
                  border: Border(top: BorderSide(color: border)),
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: isEn ? 'Recommend a track' : 'Şarkı Öner',
                      onPressed: _openTrackPicker,
                      icon: const Icon(
                        Icons.music_note_rounded,
                        color: Color(0xFFFF5500),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _msgCtrl,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendText(),
                        style: TextStyle(fontSize: 13, color: fg),
                        decoration: InputDecoration(
                          hintText: isEn ? 'Write a message...' : 'Mesaj yaz...',
                          hintStyle: TextStyle(fontSize: 13, color: muted),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(color: border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(color: border),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(
                      onPressed: _sending ? null : _sendText,
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFFF5500),
                      ),
                      icon: const Icon(Icons.send_rounded, size: 18, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
