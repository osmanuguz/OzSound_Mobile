import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../widgets/oz_glass.dart';

const List<String> kCollabRoles = [
  'Tümü',
  'Vokal',
  'Beat / Prodüksiyon',
  'Söz Yazarı',
  'Enstrüman',
];

/// Web'deki `CollabBoardModal.tsx` ile birebir uyumlu Glass İş Birliği Panosu.
/// Herhangi bir ilana dokunulduğunda detay görünümü + tek tıkla iletişim kopyalama açılır.
class CollabBoardScreen extends StatefulWidget {
  const CollabBoardScreen({super.key});

  @override
  State<CollabBoardScreen> createState() => _CollabBoardScreenState();
}

class _CollabBoardScreenState extends State<CollabBoardScreen> {
  String _filterRole = 'Tümü';
  Map<String, dynamic>? _selectedPost;

  Future<void> _openCreateDialog(
    BuildContext context,
    bool dark,
    Color fg,
  ) async {
    final cloud = context.read<CloudSyncService>();
    final music = context.read<MusicProvider>();
    if (cloud.user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('İlan açmak için önce giriş yapın')),
      );
      return;
    }

    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final contactCtrl = TextEditingController();
    var selectedRole = 'Vokal';
    var selectedGenre = 'Indie / Alternatif';
    final dialogBg = dark ? const Color(0xFF14141A) : Colors.white;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: dialogBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Text(
            'Yeni İş Birliği İlanı',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  style: TextStyle(color: fg, fontSize: 13),
                  decoration: const InputDecoration(
                    labelText: 'Başlık (örn: Lo-Fi EP için vokal)',
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: selectedRole,
                  dropdownColor: dialogBg,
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
                  dropdownColor: dialogBg,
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
                  decoration: const InputDecoration(
                    labelText: 'İletişim (Instagram, e-posta veya kullanıcı adı)',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF5500)),
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty || descCtrl.text.trim().isEmpty) return;
                final author = (music.myProfile['displayName']?.isNotEmpty == true)
                    ? music.myProfile['displayName']!
                    : (cloud.user?.displayName ?? 'Bağımsız Sanatçı');
                await cloud.createCollabPost(
                  title: titleCtrl.text.trim(),
                  role: selectedRole,
                  genre: selectedGenre,
                  description: descCtrl.text.trim(),
                  contact: contactCtrl.text.trim().isEmpty ? author : contactCtrl.text.trim(),
                  authorName: author,
                );
                if (!ctx.mounted) return;
                Navigator.of(ctx).pop();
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
    final border = dark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B6B6B);
    const accent = Color(0xFFFF5500);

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
                        onPressed: () {
                          if (_selectedPost != null) {
                            setState(() => _selectedPost = null);
                          } else {
                            Navigator.of(context).pop();
                          }
                        },
                        icon: Icon(Icons.arrow_back_rounded, color: fg),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.handshake_outlined, color: accent, size: 17),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _selectedPost != null
                              ? 'İlan Detayı'
                              : 'İş Birliği Panosu (Collab)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: fg,
                          ),
                        ),
                      ),
                      if (_selectedPost == null)
                        FilledButton.icon(
                          onPressed: () => _openCreateDialog(context, dark, fg),
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            minimumSize: Size.zero,
                          ),
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text('İlan Aç', style: TextStyle(fontSize: 12)),
                        ),
                    ],
                  ),
                ),
              ),
              if (_selectedPost != null)
                Expanded(
                  child: _buildDetailView(_selectedPost!, cloud, dark, border, fg, muted, accent),
                )
              else ...[
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    children: kCollabRoles.map((r) {
                      final active = _filterRole == r;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(r, style: const TextStyle(fontSize: 11)),
                          selected: active,
                          selectedColor: accent,
                          backgroundColor: dark
                              ? Colors.white.withValues(alpha: 0.05)
                              : Colors.white,
                          side: BorderSide(color: active ? accent : border),
                          labelStyle: TextStyle(color: active ? Colors.white : fg),
                          onSelected: (_) => setState(() => _filterRole = r),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                Expanded(
                  child: StreamBuilder<List<Map<String, dynamic>>>(
                    stream: cloud.streamCollabPosts(),
                    builder: (context, snap) {
                      final all = snap.data ?? const <Map<String, dynamic>>[];
                      final posts = _filterRole == 'Tümü'
                          ? all
                          : all.where((p) => p['role'] == _filterRole).toList();
                      if (posts.isEmpty) {
                        return Center(
                          child: Text(
                            'Bu rolde henüz ilan yok.\nİlk iş birliği ilanını sen aç!',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: muted),
                          ),
                        );
                      }
                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                        itemCount: posts.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, idx) {
                          final p = posts[idx];
                          final isMine = cloud.user?.uid != null && p['uid'] == cloud.user!.uid;
                          return InkWell(
                            onTap: () => setState(() => _selectedPost = p),
                            borderRadius: BorderRadius.circular(20),
                            child: OzGlassCard(
                              darkMode: dark,
                              borderRadius: 20,
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: accent.withValues(alpha: 0.16),
                                          borderRadius: BorderRadius.circular(99),
                                        ),
                                        child: Text(
                                          (p['role'] ?? 'Vokal').toString(),
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: accent,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        (p['genre'] ?? '').toString(),
                                        style: TextStyle(fontSize: 11, color: muted),
                                      ),
                                      const Spacer(),
                                      if (isMine)
                                        IconButton(
                                          icon: Icon(
                                            Icons.delete_outline,
                                            size: 18,
                                            color: muted,
                                          ),
                                          onPressed: () =>
                                              cloud.deleteCollabPost((p['id'] ?? '').toString()),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                        )
                                      else
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          size: 18,
                                          color: muted,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    (p['title'] ?? '').toString(),
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: fg,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    (p['description'] ?? '').toString(),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12.5, height: 1.4, color: muted),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '${p['authorName'] ?? ''} · Detay için dokun',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: fg.withValues(alpha: 0.8),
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
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailView(
    Map<String, dynamic> p,
    CloudSyncService cloud,
    bool dark,
    Color border,
    Color fg,
    Color muted,
    Color accent,
  ) {
    final contact = (p['contact'] ?? '').toString();
    final isMine = cloud.user?.uid != null && p['uid'] == cloud.user!.uid;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
      child: OzGlassCard(
        darkMode: dark,
        borderRadius: 24,
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    (p['role'] ?? 'Vokal').toString(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: border),
                  ),
                  child: Text(
                    (p['genre'] ?? '').toString(),
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              (p['title'] ?? '').toString(),
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'İlan Sahibi: ${p['authorName'] ?? 'Bağımsız Sanatçı'}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: muted),
            ),
            const SizedBox(height: 14),
            Text(
              (p['description'] ?? '').toString(),
              style: TextStyle(fontSize: 14, height: 1.55, color: fg),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: dark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF5F5F5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'İLETİŞİM',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          contact,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: fg,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: contact));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('İletişim bilgisi kopyalandı'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      minimumSize: Size.zero,
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 15),
                    label: const Text('Kopyala', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            if (isMine) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await cloud.deleteCollabPost((p['id'] ?? '').toString());
                    if (mounted) setState(() => _selectedPost = null);
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    side: const BorderSide(color: Colors.redAccent),
                  ),
                  icon: const Icon(Icons.delete_outline, size: 17),
                  label: const Text('İlanı Sil'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
