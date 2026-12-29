import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';

Future<void> showAddToPlaylistSheet(BuildContext context, Track track) async {
  final ctrl = TextEditingController();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return Consumer<MusicProvider>(
        builder: (ctx, music, _) {
          final dark = music.darkMode;
          final isEn = music.lang == 'en';
          final surface = dark ? const Color(0xFF131316) : Colors.white;
          final border = dark ? const Color(0xFF242429) : const Color(0xFFE5E5E5);
          final fg = dark ? const Color(0xFFF4F4F5) : const Color(0xFF111111);
          final muted = dark ? const Color(0xFFA1A1AA) : const Color(0xFF6B7280);
          const accent = Color(0xFFFF5500);

          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.72,
              ),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                border: Border(top: BorderSide(color: border)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: muted.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 14, 10),
                      child: Row(
                        children: [
                          const Icon(Icons.playlist_add_rounded, color: accent, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isEn ? 'Add to Playlist' : 'Çalma Listesine Ekle',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: fg,
                                  ),
                                ),
                                Text(
                                  '${track.title} · ${track.artist}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, color: muted),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            icon: Icon(Icons.close_rounded, color: muted, size: 20),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: border),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: ctrl,
                              style: TextStyle(fontSize: 13, color: fg),
                              decoration: InputDecoration(
                                hintText: isEn
                                    ? 'New playlist name...'
                                    : 'Yeni çalma listesi adı...',
                                hintStyle: TextStyle(fontSize: 12.5, color: muted),
                                isDense: true,
                                filled: true,
                                fillColor: dark
                                    ? const Color(0xFF1A1A1F)
                                    : const Color(0xFFF4F4F6),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(color: border),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: const BorderSide(color: accent),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () {
                              final name = ctrl.text.trim();
                              if (name.isEmpty) return;
                              music.createPlaylist(name);
                              if (music.playlists.isNotEmpty) {
                                music.toggleTrackInPlaylist(
                                  music.playlists.first.id,
                                  track.id,
                                );
                              }
                              ctrl.clear();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isEn
                                        ? 'Created "$name" & added track'
                                        : '"$name" oluşturuldu ve parça eklendi',
                                  ),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: accent,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(
                              isEn ? 'Create' : 'Oluştur',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (music.playlists.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          isEn
                              ? 'No playlists yet. Create one above.'
                              : 'Henüz çalma listen yok. Yukarıdan yeni bir liste oluştur.',
                          style: TextStyle(fontSize: 12.5, color: muted),
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 14),
                          itemCount: music.playlists.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 4),
                          itemBuilder: (_, i) {
                            final pl = music.playlists[i];
                            final included = pl.trackIds.contains(track.id);
                            return ListTile(
                              dense: true,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                                side: BorderSide(
                                  color: included
                                      ? accent.withValues(alpha: 0.5)
                                      : border,
                                ),
                              ),
                              tileColor: included
                                  ? accent.withValues(alpha: 0.1)
                                  : Colors.transparent,
                              leading: Icon(
                                included
                                    ? Icons.check_circle_rounded
                                    : Icons.playlist_play_rounded,
                                color: included ? accent : muted,
                                size: 20,
                              ),
                              title: Text(
                                pl.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: included ? accent : fg,
                                ),
                              ),
                              subtitle: Text(
                                '${pl.trackIds.length} ${isEn ? 'tracks' : 'parça'}',
                                style: TextStyle(fontSize: 11, color: muted),
                              ),
                              trailing: Text(
                                included
                                    ? (isEn ? 'Added' : 'Eklendi')
                                    : (isEn ? 'Add' : 'Ekle'),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: included ? accent : muted,
                                ),
                              ),
                              onTap: () {
                                music.toggleTrackInPlaylist(pl.id, track.id);
                              },
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
  ctrl.dispose();
}
