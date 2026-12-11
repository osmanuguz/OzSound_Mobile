import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';

const List<String> kCollabRoles = [
  'Tümü',
  'Vokal',
  'Beat / Prodüksiyon',
  'Söz Yazarı',
  'Enstrüman',
];

class CollabBoardScreen extends StatefulWidget {
  const CollabBoardScreen({super.key});

  @override
  State<CollabBoardScreen> createState() => _CollabBoardScreenState();
}

class _CollabBoardScreenState extends State<CollabBoardScreen> {
  String _filterRole = 'Tümü';

  Future<void> _openCreateDialog(
    BuildContext context,
    bool dark,
    Color surface,
    Color fg,
  ) async {
    final cloud = context.read<CloudSyncService>();
    final music = context.read<MusicProvider>();
    if (cloud.user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('İlan açmak için önce Google ile giriş yapın')),
      );
      return;
    }

    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final contactCtrl = TextEditingController();
    var selectedRole = 'Vokal';
    var selectedGenre = 'Indie / Alternatif';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: surface,
          title: Text('Yeni İş Birliği İlanı', style: TextStyle(fontSize: 16, color: fg)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  style: TextStyle(color: fg, fontSize: 13),
                  decoration: const InputDecoration(labelText: 'Başlık (örn: Lo-Fi EP için vokal)'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: selectedRole,
                  dropdownColor: surface,
                  style: TextStyle(color: fg, fontSize: 13),
                  decoration: const InputDecoration(labelText: 'Aranan Rol'),
                  items: kCollabRoles
                      .skip(1)
                      .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedRole = v);
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: selectedGenre,
                  dropdownColor: surface,
                  style: TextStyle(color: fg, fontSize: 13),
                  decoration: const InputDecoration(labelText: 'Müzik Türü'),
                  items: kTrackGenres
                      .where((g) => g != 'Tümü')
                      .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedGenre = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  style: TextStyle(color: fg, fontSize: 13),
                  decoration: const InputDecoration(labelText: 'Detay / BPM / Tarz'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: contactCtrl,
                  style: TextStyle(color: fg, fontSize: 13),
                  decoration: const InputDecoration(labelText: 'İletişim (@instagram / e-posta)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('İptal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF5500)),
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty || descCtrl.text.trim().isEmpty) return;
                final author = (music.myProfile['displayName']?.isNotEmpty == true)
                    ? music.myProfile['displayName']!
                    : (cloud.user?.displayName ?? 'Bağımsız Sanatçı');
                await cloud.createCollabPost(
                  title: titleCtrl.text,
                  role: selectedRole,
                  genre: selectedGenre,
                  description: descCtrl.text,
                  contact: contactCtrl.text.trim().isEmpty ? author : contactCtrl.text,
                  authorName: author,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Yayınla'),
            ),
          ],
        ),
      ),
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

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        title: const Text('İş Birliği Panosu (Collab)', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        actions: [
          TextButton.icon(
            onPressed: () => _openCreateDialog(context, dark, surface, fg),
            icon: const Icon(Icons.add_rounded, size: 17, color: Color(0xFFFF5500)),
            label: const Text(
              'İlan Aç',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFFFF5500)),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: border),
        ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              scrollDirection: Axis.horizontal,
              itemCount: kCollabRoles.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final role = kCollabRoles[i];
                final active = _filterRole == role;
                return InkWell(
                  onTap: () => setState(() => _filterRole = role),
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: active ? const Color(0xFFFF5500) : surface,
                      border: Border.all(color: active ? const Color(0xFFFF5500) : border),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      role,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: active ? Colors.white : muted,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: cloud.streamCollabPosts(),
              builder: (context, snap) {
                final all = snap.data ?? const [];
                final posts = _filterRole == 'Tümü'
                    ? all
                    : all.where((p) => p['role'] == _filterRole).toList();
                if (posts.isEmpty) {
                  return Center(
                    child: Text(
                      'Bu kategoride henüz ilan yok.\nSağ üstten ilk iş birliği ilanını açabilirsiniz.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: posts.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final p = posts[i];
                    final isMine = cloud.user != null && p['uid'] == cloud.user!.uid;
                    return Container(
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
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFF5500).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  (p['role'] ?? 'Vokal').toString(),
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFFF5500),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                (p['genre'] ?? '').toString(),
                                style: TextStyle(fontSize: 11, color: muted),
                              ),
                              const Spacer(),
                              Text(
                                (p['createdAt'] ?? '').toString(),
                                style: TextStyle(fontSize: 10, color: muted),
                              ),
                              if (isMine)
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  icon: Icon(Icons.delete_outline_rounded, size: 17, color: muted),
                                  onPressed: () => cloud.deleteCollabPost(p['id'].toString()),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            (p['title'] ?? '').toString(),
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: fg),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            (p['description'] ?? '').toString(),
                            style: TextStyle(fontSize: 12, color: muted, height: 1.4),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${p['authorName'] ?? ''} · İletişim: ${p['contact'] ?? ''}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFFF5500),
                            ),
                          ),
                        ],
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
