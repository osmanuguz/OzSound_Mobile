import 'dart:io';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../utils/timed_lyrics.dart';
import '../widgets/add_to_playlist_sheet.dart';
import '../widgets/auth_sheet.dart';
import '../widgets/oz_verified_badge.dart';
import 'artist_profile_screen.dart';
import 'track_detail_screen.dart';

class ReelsScreen extends StatefulWidget {
  const ReelsScreen({super.key});

  @override
  State<ReelsScreen> createState() => _ReelsScreenState();
}

class _ReelsScreenState extends State<ReelsScreen> {
  final PageController _pageCtrl = PageController();
  int _currentIndex = 0;
  String? _lastAutoStartedId;

  VideoPlayerController? _videoCtrl;
  String? _videoTrackId;
  bool _videoLoading = false;
  bool _videoMuted = false;

  bool _isVideoReel(Track tr) => tr.tags.contains('reel-video');

  List<Track> _orderedTracks(List<Track> tracks) {
    final copy = List<Track>.from(tracks);
    copy.sort((a, b) {
      final vidA = _isVideoReel(a) ? 10 : 0;
      final vidB = _isVideoReel(b) ? 10 : 0;
      if (vidB != vidA) return vidB.compareTo(vidA);
      final scoreA = ((a.lyrics?.trim().isNotEmpty ?? false) ? 2 : 0) +
          ((a.coverImageUrl?.trim().isNotEmpty ?? false) ? 1 : 0);
      final scoreB = ((b.lyrics?.trim().isNotEmpty ?? false) ? 2 : 0) +
          ((b.coverImageUrl?.trim().isNotEmpty ?? false) ? 1 : 0);
      if (scoreB != scoreA) return scoreB.compareTo(scoreA);
      return b.plays.compareTo(a.plays);
    });
    return copy;
  }

  int _chorusStartFor(Track tr) {
    if (tr.durationSec < 45) return 0;
    final start = (tr.durationSec * 0.28).round();
    return start.clamp(15, tr.durationSec - 20);
  }

  Future<void> _disposeVideo() async {
    final old = _videoCtrl;
    _videoCtrl = null;
    _videoTrackId = null;
    if (old != null) {
      await old.dispose();
    }
  }

  Future<void> _loadAndPlayVideoReel(MusicProvider music, Track tr) async {
    if (music.isPlaying) {
      music.togglePlayPause();
    }
    if (_videoTrackId == tr.id && _videoCtrl != null && _videoCtrl!.value.isInitialized) {
      await _videoCtrl!.play();
      if (mounted) setState(() {});
      return;
    }

    await _disposeVideo();
    if (!mounted) return;
    setState(() {
      _videoTrackId = tr.id;
      _videoLoading = true;
    });

    try {
      String? localPath;
      if (tr.filePath != null && tr.filePath!.isNotEmpty && File(tr.filePath!).existsSync()) {
        localPath = tr.filePath;
      } else if (tr.hasCloudAudio) {
        final cloud = context.read<CloudSyncService>();
        localPath = await cloud.fetchCommunityVideoFile(tr.id);
      }
      if (!mounted || _videoTrackId != tr.id) return;
      if (localPath == null || !File(localPath).existsSync()) {
        setState(() => _videoLoading = false);
        return;
      }

      final ctrl = VideoPlayerController.file(File(localPath));
      await ctrl.initialize();
      await ctrl.setLooping(true);
      await ctrl.setVolume(_videoMuted ? 0.0 : 1.0);
      if (!mounted || _videoTrackId != tr.id) {
        await ctrl.dispose();
        return;
      }
      _videoCtrl = ctrl;
      setState(() => _videoLoading = false);
      await ctrl.play();
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('Video reel oynatma hatası: $e');
      if (mounted) setState(() => _videoLoading = false);
    }
  }

  Future<void> _activateReelAt(MusicProvider music, Track tr) async {
    _lastAutoStartedId = tr.id;
    if (_isVideoReel(tr)) {
      await _loadAndPlayVideoReel(music, tr);
      return;
    }

    await _disposeVideo();
    if (!mounted) return;
    final startSec = _chorusStartFor(tr);
    if (music.activeTrackId != tr.id) {
      await music.playTrack(tr.id);
      if (startSec > 0) {
        Future<void>.delayed(const Duration(milliseconds: 350), () {
          if (mounted && music.activeTrackId == tr.id) {
            music.seek(Duration(seconds: startSec));
          }
        });
      }
    } else {
      music.seek(Duration(seconds: startSec));
      if (!music.isPlaying) {
        music.togglePlayPause();
      }
    }
  }

  Future<void> _openVideoUploadSheet() async {
    final cloud = context.read<CloudSyncService>();
    final music = context.read<MusicProvider>();
    if (cloud.user == null) {
      final ok = await showAuthSheet(context);
      if (!mounted || !ok || cloud.user == null) return;
    }

    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String selectedGenre = 'Akustik';
    String? pickedPath;
    String? pickedName;
    int pickedSizeBytes = 0;
    String? errorMsg;
    bool uploading = false;

    final isEn = music.lang == 'en';
    const accent = Color(0xFFFF5500);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF131316),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  border: Border(top: BorderSide(color: Color(0xFF242429))),
                ),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.videocam_rounded, color: accent, size: 22),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                isEn ? 'Upload Video Reel' : 'Video Performans Reel Yükle',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: uploading ? null : () => Navigator.of(ctx).pop(),
                              icon: const Icon(Icons.close_rounded, color: Color(0xFFA1A1AA)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        InkWell(
                          onTap: uploading
                              ? null
                              : () async {
                                  final res = await FilePicker.platform.pickFiles(
                                    type: FileType.video,
                                  );
                                  final f = res?.files.firstOrNull;
                                  if (f == null || f.path == null) return;
                                  final file = File(f.path!);
                                  final len = await file.length();
                                  if (len > 18 * 1024 * 1024) {
                                    setSheetState(() {
                                      errorMsg = isEn
                                          ? 'Video must be under 18 MB.'
                                          : 'Video en fazla 18 MB olabilir (15-45 sn ideal).';
                                    });
                                    return;
                                  }
                                  setSheetState(() {
                                    pickedPath = f.path;
                                    pickedName = f.name;
                                    pickedSizeBytes = len;
                                    errorMsg = null;
                                    if (titleCtrl.text.trim().isEmpty) {
                                      titleCtrl.text = f.name
                                          .replaceAll(RegExp(r'\.[^/.]+$'), '')
                                          .replaceAll(RegExp(r'[_-]+'), ' ');
                                    }
                                  });
                                },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0B0B0D),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: pickedPath != null ? accent : const Color(0xFF34343B),
                              ),
                            ),
                            child: Column(
                              children: [
                                const Icon(Icons.upload_file_rounded, color: accent, size: 26),
                                const SizedBox(height: 6),
                                Text(
                                  pickedName != null
                                      ? '$pickedName (${(pickedSizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB)'
                                      : (isEn
                                          ? 'Pick guitar / stage video (MP4, max 18 MB)'
                                          : 'Gitar / sahne videosu seç (MP4, maks. 18 MB)'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: titleCtrl,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                          decoration: InputDecoration(
                            hintText: isEn
                                ? 'Title (e.g. Acoustic Guitar Improv)'
                                : 'Başlık (örn. Akustik Gitar Doğaçlama)',
                            hintStyle: const TextStyle(color: Color(0xFF71717A), fontSize: 12.5),
                            filled: true,
                            fillColor: const Color(0xFF0B0B0D),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFF242429)),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue: selectedGenre,
                          dropdownColor: const Color(0xFF131316),
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: const Color(0xFF0B0B0D),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFF242429)),
                            ),
                          ),
                          items: kTrackGenres
                              .where((g) => g != 'Tümü')
                              .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setSheetState(() => selectedGenre = v);
                          },
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: descCtrl,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                          decoration: InputDecoration(
                            hintText: isEn
                                ? 'Short caption (optional)...'
                                : 'Kısa açıklama (isteğe bağlı)...',
                            hintStyle: const TextStyle(color: Color(0xFF71717A), fontSize: 12.5),
                            filled: true,
                            fillColor: const Color(0xFF0B0B0D),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFF242429)),
                            ),
                          ),
                        ),
                        if (errorMsg != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            errorMsg!,
                            style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                          ),
                        ],
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed: uploading
                              ? null
                              : () async {
                                  if (pickedPath == null) {
                                    setSheetState(() {
                                      errorMsg = isEn
                                          ? 'Please pick a video first.'
                                          : 'Önce bir video seç.';
                                    });
                                    return;
                                  }
                                  final cleanTitle = titleCtrl.text.trim();
                                  if (cleanTitle.isEmpty) {
                                    setSheetState(() {
                                      errorMsg = isEn
                                          ? 'Please enter a title.'
                                          : 'Lütfen bir başlık yaz.';
                                    });
                                    return;
                                  }
                                  setSheetState(() {
                                    uploading = true;
                                    errorMsg = null;
                                  });
                                  try {
                                    final reelId = 'reel-${DateTime.now().millisecondsSinceEpoch}';
                                    final docs = await getApplicationDocumentsDirectory();
                                    final vidDir = Directory(
                                      '${docs.path}${Platform.pathSeparator}reels_videos',
                                    );
                                    if (!vidDir.existsSync()) {
                                      await vidDir.create(recursive: true);
                                    }
                                    final savedFile = File(
                                      '${vidDir.path}${Platform.pathSeparator}$reelId.mp4',
                                    );
                                    await File(pickedPath!).copy(savedFile.path);

                                    final artistName =
                                        (music.myProfile['displayName'] ?? '').trim().isNotEmpty
                                            ? (music.myProfile['displayName'] ?? '').trim()
                                            : (cloud.user?.displayName ?? 'Sanatçı');
                                    final newReel = Track(
                                      id: reelId,
                                      title: cleanTitle,
                                      artist: artistName,
                                      genre: selectedGenre,
                                      durationSec: 30,
                                      plays: 1,
                                      likes: 0,
                                      filePath: savedFile.path,
                                      description: descCtrl.text.trim().isEmpty
                                          ? 'Canlı Video Performans'
                                          : descCtrl.text.trim(),
                                      waveform: generateWaveform(reelId),
                                      comments: const [],
                                      createdAt: DateTime.now().toIso8601String().substring(0, 10),
                                      isUserUploaded: true,
                                      hasCloudAudio: true,
                                      ownerUid: cloud.user?.uid,
                                      tags: const ['reel-video'],
                                    );

                                    music.publishTrack(newReel);
                                    await cloud.publishCommunityTrack(newReel);
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                    if (mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            cloud.isAdmin
                                                ? 'Video Reel yayınlandı!'
                                                : 'Video Reel yüklendi! Onay sonrası herkese görünecek.',
                                          ),
                                        ),
                                      );
                                      setState(() => _currentIndex = 0);
                                      _pageCtrl.jumpToPage(0);
                                      _activateReelAt(music, newReel);
                                    }
                                  } catch (e) {
                                    setSheetState(() {
                                      uploading = false;
                                      errorMsg = 'Yükleme hatası: $e';
                                    });
                                  }
                                },
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            uploading
                                ? (isEn ? 'Uploading Video...' : 'Video Yükleniyor...')
                                : (isEn ? 'Publish Video Reel' : 'Video Reel Yayınla'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    titleCtrl.dispose();
    descCtrl.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final music = context.read<MusicProvider>();
      final list = _orderedTracks(music.tracks);
      if (list.isNotEmpty && _lastAutoStartedId != list.first.id) {
        _activateReelAt(music, list.first);
      }
    });
  }

  @override
  void dispose() {
    _videoCtrl?.dispose();
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final cloud = context.watch<CloudSyncService>();
    final isEn = music.lang == 'en';
    final isListener = cloud.user != null && !cloud.isAdmin && music.isListenerAccount;
    final tracks = _orderedTracks(music.tracks);
    const accent = Color(0xFFFF5500);

    if (tracks.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF0B0B0D),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          title: const Text('Reels'),
        ),
        body: Center(
          child: Text(
            isEn ? 'No tracks available for Reels.' : 'Reels akışı için parça bulunamadı.',
            style: const TextStyle(color: Color(0xFFA1A1AA)),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0D),
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageCtrl,
            scrollDirection: Axis.vertical,
            itemCount: tracks.length,
            onPageChanged: (idx) {
              setState(() => _currentIndex = idx);
              _activateReelAt(music, tracks[idx]);
            },
            itemBuilder: (ctx, idx) {
              final tr = tracks[idx];
              final isVideo = _isVideoReel(tr);
              final isVideoActive = isVideo && _videoTrackId == tr.id && _videoCtrl != null && _videoCtrl!.value.isInitialized;
              final isCurr = music.activeTrackId == tr.id;
              final playingThis = isVideo
                  ? (isVideoActive && _videoCtrl!.value.isPlaying)
                  : (isCurr && music.isPlaying);
              final isFollowed = music.followedArtists.contains(tr.artist);
              final coverImg = decodeDataUrlImage(tr.coverImageUrl);
              final totalSec = isCurr && music.duration.inSeconds > 0
                  ? music.duration.inSeconds
                  : tr.durationSec;
              final shownSec = isCurr ? music.position.inSeconds : _chorusStartFor(tr);
              final progress =
                  totalSec > 0 ? (shownSec / totalSec).clamp(0.0, 1.0) : 0.0;

              final parsedLyrics = parseTimedLyricsWithInterludes(tr.lyrics, totalSec);
              final activeLineIdx = isCurr && parsedLyrics.isNotEmpty
                  ? getActiveLyricIndex(parsedLyrics, shownSec.toDouble())
                  : -1;
              final activeLine =
                  activeLineIdx >= 0 ? parsedLyrics[activeLineIdx] : null;
              final nextLine = (activeLineIdx >= 0 &&
                      activeLineIdx + 1 < parsedLyrics.length)
                  ? parsedLyrics[activeLineIdx + 1]
                  : parsedLyrics.where((l) => !l.isInterlude).firstOrNull;

              return Stack(
                fit: StackFit.expand,
                children: [
                  if (isVideo && isVideoActive)
                    FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: _videoCtrl!.value.size.width,
                        height: _videoCtrl!.value.size.height,
                        child: VideoPlayer(_videoCtrl!),
                      ),
                    )
                  else if (coverImg != null)
                    ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                      child: Opacity(
                        opacity: 0.42,
                        child: Image(image: coverImg, fit: BoxFit.cover),
                      ),
                    )
                  else
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xFF2B1408),
                            Color(0xFF121216),
                            Color(0xFF0B0B0D),
                          ],
                        ),
                      ),
                    ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: isVideo && isVideoActive
                            ? [
                                Colors.black.withValues(alpha: 0.45),
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.85),
                              ]
                            : [
                                Colors.black.withValues(alpha: 0.52),
                                Colors.black.withValues(alpha: 0.30),
                                Colors.black.withValues(alpha: 0.90),
                              ],
                      ),
                    ),
                  ),
                  // Orta dokunma alanı
                  GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () {
                      if (isVideo) {
                        if (isVideoActive) {
                          if (_videoCtrl!.value.isPlaying) {
                            _videoCtrl!.pause();
                          } else {
                            if (music.isPlaying) music.togglePlayPause();
                            _videoCtrl!.play();
                          }
                          setState(() {});
                        } else {
                          _loadAndPlayVideoReel(music, tr);
                        }
                      } else if (isCurr) {
                        music.togglePlayPause();
                      } else {
                        _activateReelAt(music, tr);
                      }
                    },
                    child: Center(
                      child: isVideo
                          ? (_videoLoading && _videoTrackId == tr.id
                              ? const CircularProgressIndicator(color: accent)
                              : (!playingThis
                                  ? Container(
                                      width: 58,
                                      height: 58,
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.9),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.play_arrow_rounded,
                                        color: Colors.white,
                                        size: 34,
                                      ),
                                    )
                                  : const SizedBox.shrink()))
                          : Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 28),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AnimatedScale(
                                    scale: playingThis ? 1.0 : 0.94,
                                    duration: const Duration(milliseconds: 220),
                                    child: Container(
                                      width: 204,
                                      height: 204,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.16),
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: 0.55),
                                            blurRadius: 28,
                                            offset: const Offset(0, 12),
                                          ),
                                        ],
                                        image: coverImg != null
                                            ? DecorationImage(
                                                image: coverImg,
                                                fit: BoxFit.cover,
                                              )
                                            : null,
                                        gradient: coverImg == null
                                            ? const LinearGradient(
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                                colors: [accent, Color(0xFF1E100A)],
                                              )
                                            : null,
                                      ),
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          if (coverImg == null)
                                            Text(
                                              tr.title.length >= 2
                                                  ? tr.title.substring(0, 2).toUpperCase()
                                                  : tr.title.toUpperCase(),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 40,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          if (!playingThis)
                                            Container(
                                              width: 54,
                                              height: 54,
                                              decoration: const BoxDecoration(
                                                color: accent,
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.play_arrow_rounded,
                                                color: Colors.white,
                                                size: 32,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 22),
                                  SizedBox(
                                    height: 76,
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        if (activeLine != null && !activeLine.isInterlude) ...[
                                          Text(
                                            activeLine.text,
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 17,
                                              fontWeight: FontWeight.w800,
                                              height: 1.25,
                                            ),
                                          ),
                                          if (nextLine != null &&
                                              !nextLine.isInterlude &&
                                              nextLine.text != activeLine.text) ...[
                                            const SizedBox(height: 5),
                                            Text(
                                              nextLine.text,
                                              textAlign: TextAlign.center,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: Colors.white.withValues(alpha: 0.5),
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ] else if (nextLine != null && !nextLine.isInterlude)
                                          Text(
                                            nextLine.text,
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Colors.white.withValues(alpha: 0.78),
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          )
                                        else
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.music_note_rounded,
                                                size: 16,
                                                color: accent,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                '${tr.genre} · ${formatTime(tr.durationSec)}',
                                                style: TextStyle(
                                                  color: Colors.white.withValues(alpha: 0.65),
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                  // Sağ Dikey Aksiyon Şeridi
                  Positioned(
                    right: 14,
                    bottom: 118,
                    child: Column(
                      children: [
                        _reelActionBtn(
                          icon: tr.likedByMe
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          label: '${tr.likes}',
                          active: tr.likedByMe,
                          onTap: () => music.toggleLike(tr.id),
                        ),
                        const SizedBox(height: 14),
                        _reelActionBtn(
                          icon: Icons.playlist_add_rounded,
                          label: isEn ? 'List' : 'Liste',
                          onTap: () => showAddToPlaylistSheet(context, tr),
                        ),
                        const SizedBox(height: 14),
                        _reelActionBtn(
                          icon: isFollowed
                              ? Icons.person_remove_outlined
                              : Icons.person_add_alt_1_outlined,
                          label: isFollowed
                              ? (isEn ? 'Following' : 'Takipte')
                              : (isEn ? 'Follow' : 'Takip'),
                          active: isFollowed,
                          onTap: () => music.toggleFollowArtist(tr.artist),
                        ),
                        const SizedBox(height: 14),
                        _reelActionBtn(
                          icon: Icons.share_outlined,
                          label: isEn ? 'Share' : 'Paylaş',
                          onTap: () {
                            Clipboard.setData(
                              ClipboardData(
                                text:
                                    'https://ozsound.com/?track=${Uri.encodeComponent(tr.id)}',
                              ),
                            );
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Parça bağlantısı kopyalandı'),
                                duration: Duration(seconds: 1),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  // Alt Bilgi
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 24,
                    child: SafeArea(
                      top: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(right: 68),
                            child: Row(
                              children: [
                                Flexible(
                                  child: InkWell(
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
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const OzVerifiedBadge(size: 15),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    tr.genre,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tr.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isVideo && tr.description.isNotEmpty
                                          ? tr.description
                                          : '${formatTime(shownSec)} / ${formatTime(totalSec)} · ${tr.plays} ${isEn ? 'plays' : 'dinlenme'}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.68),
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (!isVideo) ...[
                                const SizedBox(width: 10),
                                FilledButton.icon(
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => TrackDetailScreen(track: tr),
                                    ),
                                  ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: accent,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                      vertical: 8,
                                    ),
                                    shape: const StadiumBorder(),
                                  ),
                                  icon: Icon(
                                    playingThis
                                        ? Icons.graphic_eq_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                  label: Text(
                                    isEn ? 'Full Track' : 'Tamamını Dinle',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (!isVideo) ...[
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 3,
                                backgroundColor: Colors.white.withValues(alpha: 0.2),
                                valueColor: const AlwaysStoppedAnimation<Color>(accent),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          // Yüzen Üst Bar (Geri + Reels Rozeti + Video Paylaş + Ses/Sayaç)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withValues(alpha: 0.45),
                      ),
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.video_library_rounded,
                            size: 14,
                            color: accent,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _isVideoReel(tracks[_currentIndex.clamp(0, tracks.length - 1)])
                                ? (isEn ? 'Video Reel' : 'Video Performans')
                                : (isEn ? 'Chorus Reels' : 'Reels'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (_isVideoReel(tracks[_currentIndex.clamp(0, tracks.length - 1)]))
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: IconButton(
                          onPressed: () {
                            setState(() => _videoMuted = !_videoMuted);
                            _videoCtrl?.setVolume(_videoMuted ? 0.0 : 1.0);
                          },
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black.withValues(alpha: 0.45),
                          ),
                          icon: Icon(
                            _videoMuted
                                ? Icons.volume_off_rounded
                                : Icons.volume_up_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    if (!isListener)
                      FilledButton.icon(
                        onPressed: _openVideoUploadSheet,
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(Icons.videocam_rounded, size: 15, color: Colors.white),
                        label: Text(
                          isEn ? '+ Video' : '+ Video',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reelActionBtn({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
  }) {
    const accent = Color(0xFFFF5500);
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active
                  ? accent.withValues(alpha: 0.25)
                  : Colors.black.withValues(alpha: 0.48),
              border: Border.all(
                color: active ? accent : Colors.white.withValues(alpha: 0.16),
              ),
            ),
            child: Icon(
              icon,
              size: 21,
              color: active ? accent : Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
