import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../widgets/oz_glass.dart';

/// Web'deki `OpenMicModal.tsx` ile birebir uyumlu Haftalık Açık Sahne Meydan Okuması ekranı.
class OpenMicScreen extends StatelessWidget {
  const OpenMicScreen({
    super.key,
    this.onJoinChallenge,
  });

  final VoidCallback? onJoinChallenge;

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final cloud = context.watch<CloudSyncService>();
    final dark = music.darkMode;
    final isEn = music.lang == 'en';
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B6B6B);
    final border = dark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE5E5E5);
    const accent = Color(0xFFFF5500);
    final isListener = cloud.user != null && !cloud.isAdmin && music.isListenerAccount;

    final repostCounts = <String, int>{};
    for (final r in cloud.communityReposts) {
      final tid = (r['trackId'] ?? '').toString();
      if (tid.isNotEmpty) {
        repostCounts[tid] = (repostCounts[tid] ?? 0) + 1;
      }
    }

    final challengeEntries = music.tracks.where((t) {
      final text = '${t.title} ${t.description} ${t.tags.join(' ')}'.toLowerCase();
      return text.contains('aciksahne') ||
          text.contains('açıksahne') ||
          text.contains('openmic') ||
          text.contains('challenge');
    }).toList()
      ..sort((a, b) {
        final scoreB = b.likes * 3 + (repostCounts[b.id] ?? 0) * 5 + b.plays;
        final scoreA = a.likes * 3 + (repostCounts[a.id] ?? 0) * 5 + a.plays;
        return scoreB.compareTo(scoreA);
      });

    final displayEntries =
        challengeEntries.isNotEmpty ? challengeEntries : music.tracks.take(6).toList();

    return OzAmbientBackground(
      darkMode: dark,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                child: OzGlassBar(
                  darkMode: dark,
                  borderRadius: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(Icons.arrow_back_rounded, color: fg),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.local_fire_department_rounded,
                            color: accent, size: 19),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEn ? 'Weekly Open Mic Challenge' : 'Haftalık Açık Sahne',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: fg,
                              ),
                            ),
                            Text(
                              isEn
                                  ? 'Record your verse & win the spotlight!'
                                  : 'Kendi yorumunu yükle, ana sayfada öne çık!',
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                  children: [
                    // Haftalık Ücretsiz Beat & Katılım Kartı
                    OzGlassCard(
                      darkMode: dark,
                      borderRadius: 22,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: accent.withValues(alpha: 0.4)),
                                ),
                                child: Text(
                                  isEn ? 'FREE WEEKLY BEAT' : 'HAFTANIN ÜCRETSİZ BEAT\'İ',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                    color: accent,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '#aciksahne',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            isEn
                                ? 'Showcase your voice on OzSound Open Mic'
                                : 'Sesini OzSound Açık Sahne\'de Duyur',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: fg,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isEn
                                ? 'Upload your track with the #aciksahne or #openmic tag. Most liked and reposted tracks climb to the top!'
                                : 'Parçanı #aciksahne veya #openmic etiketiyle yükle. En çok beğeni ve tekrar paylaşım alan yeni sanatçılar vitrinin zirvesine çıkar!',
                            style: TextStyle(fontSize: 12.5, height: 1.45, color: muted),
                          ),
                          const SizedBox(height: 14),
                          if (!isListener && onJoinChallenge != null)
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  onJoinChallenge!();
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: const Icon(Icons.upload_rounded, size: 18),
                                label: Text(
                                  isEn ? 'Join with Your Track' : 'Parçanla Katıl (#aciksahne)',
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Icon(Icons.emoji_events_rounded, color: accent, size: 18),
                        const SizedBox(width: 6),
                        Text(
                          challengeEntries.isNotEmpty
                              ? (isEn ? 'OPEN MIC LEADERBOARD' : 'AÇIK SAHNE SIRALAMASI')
                              : (isEn ? 'FEATURED EMERGING TRACKS' : 'ÖNE ÇIKAN YENİ PARÇALAR'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ...List.generate(displayEntries.length, (i) {
                      final t = displayEntries[i];
                      final isPlayingThis = music.activeTrackId == t.id && music.isPlaying;
                      final repCount = repostCounts[t.id] ?? 0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: OzGlassCard(
                          darkMode: dark,
                          borderRadius: 18,
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: i == 0
                                      ? accent.withValues(alpha: 0.2)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: i == 0 ? accent : border,
                                  ),
                                ),
                                child: Text(
                                  '#${i + 1}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: i == 0 ? accent : muted,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: fg,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${t.artist} · ❤️ ${t.likes} · 🔁 $repCount · ${t.plays} dinlenme',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 11, color: muted),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              InkWell(
                                onTap: () => music.playTrack(t.id),
                                borderRadius: BorderRadius.circular(99),
                                child: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: const BoxDecoration(
                                    color: accent,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isPlayingThis
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
