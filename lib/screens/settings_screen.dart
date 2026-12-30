import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/music_models.dart';
import '../providers/music_provider.dart';
import '../services/cloud_sync_service.dart';
import '../widgets/oz_glass.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final cloud = context.watch<CloudSyncService>();
    final dark = music.darkMode;
    final isEn = music.lang == 'en';
    final bg = dark ? const Color(0xFF0C0C0C) : const Color(0xFFFAFAFA);
    final border = dark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B6B6B);
    const accent = Color(0xFFFF5500);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        title: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.equalizer_rounded, size: 16, color: accent),
            ),
            const SizedBox(width: 10),
            Text(
              AppStrings.of(music.lang, 'settings'),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: fg),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OzGlassCard(
              darkMode: dark,
              borderRadius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Dil / Language',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
                  ),
                  InkWell(
                    onTap: music.toggleLang,
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: accent.withValues(alpha: 0.45)),
                      ),
                      child: Text(
                        music.lang == 'tr' ? 'Türkçe (TR)' : 'English (EN)',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            OzGlassCard(
              darkMode: dark,
              borderRadius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isEn ? 'Theme' : 'Tema',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
                  ),
                  InkWell(
                    onTap: music.toggleDarkMode,
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: accent.withValues(alpha: 0.45)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            dark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                            size: 14,
                            color: accent,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            dark
                                ? (isEn ? 'Dark Mode' : 'Koyu Tema')
                                : (isEn ? 'Light Mode' : 'Açık Tema'),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            OzGlassCard(
              darkMode: dark,
              borderRadius: 16,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  isEn ? 'Smooth Transition (Fade-In)' : 'Yumuşak Geçiş (Fade-In)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
                ),
                subtitle: Text(
                  isEn
                      ? 'Smoothly fades volume in when a track starts'
                      : 'Parça başlarken sesi yumuşakça yükseltir',
                  style: TextStyle(fontSize: 11, color: muted),
                ),
                value: music.crossfadeEnabled,
                activeThumbColor: accent,
                onChanged: (_) => music.toggleCrossfade(),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isEn ? 'DEFAULT AUDIO PROFILE' : 'VARSAYILAN SES PROFİLİ',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: muted,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: SpatialMode.values.map((m) {
                final active = music.spatialMode == m;
                return ChoiceChip(
                  label: Text(m.label),
                  selected: active,
                  selectedColor: accent,
                  backgroundColor: dark
                      ? Colors.white.withValues(alpha: 0.05)
                      : const Color(0xFFF3F3F5),
                  side: BorderSide(color: active ? accent : border),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: active ? Colors.white : fg,
                  ),
                  onSelected: (_) => music.setSpatialMode(m),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Text(
                  isEn ? '5-BAND MANUAL EQ' : '5-BANT MANUEL EQ',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: muted,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () {
                    final flatKey = MusicProvider.eqPresets.keys.first;
                    music.applyEqPreset(flatKey);
                  },
                  icon: const Icon(Icons.refresh_rounded, size: 14, color: accent),
                  label: Text(
                    isEn ? 'Reset' : 'Sıfırla',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: MusicProvider.eqPresets.keys.map((preset) {
                final active = music.eqPreset == preset;
                return ChoiceChip(
                  label: Text(preset, style: const TextStyle(fontSize: 11)),
                  selected: active,
                  selectedColor: accent,
                  backgroundColor: dark
                      ? Colors.white.withValues(alpha: 0.05)
                      : const Color(0xFFF3F3F5),
                  side: BorderSide(color: active ? accent : border),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: active ? Colors.white : fg,
                  ),
                  onSelected: (_) => music.applyEqPreset(preset),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            OzGlassCard(
              darkMode: dark,
              borderRadius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(5, (i) {
                  final val = music.eqBands[i];
                  return Expanded(
                    child: Column(
                      children: [
                        Text(
                          '${val > 0 ? '+' : ''}${val.round()} dB',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: val == 0 ? muted : accent,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SizedBox(
                          height: 136,
                          child: RotatedBox(
                            quarterTurns: 3,
                            child: SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 4,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 7,
                                ),
                                overlayShape: const RoundSliderOverlayShape(
                                  overlayRadius: 14,
                                ),
                              ),
                              child: Slider(
                                value: val,
                                min: -12,
                                max: 12,
                                divisions: 24,
                                activeColor: accent,
                                inactiveColor: dark
                                    ? Colors.white.withValues(alpha: 0.12)
                                    : const Color(0xFFE5E5E5),
                                onChanged: (v) => music.setEqBand(i, v),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          MusicProvider.eqLabels[i],
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: fg,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
            if (cloud.user != null)
              Padding(
                padding: const EdgeInsets.only(top: 22),
                child: Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final nav = Navigator.of(context);
                          await cloud.signOut();
                          if (nav.mounted) nav.pop();
                        },
                        icon: const Icon(
                          Icons.logout_rounded,
                          size: 18,
                          color: Colors.redAccent,
                        ),
                        label: Text(
                          isEn ? 'Sign Out' : 'Hesaptan Çık',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Colors.redAccent,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.redAccent.withValues(alpha: 0.12),
                          side: BorderSide(
                            color: Colors.redAccent.withValues(alpha: 0.45),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton.icon(
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final nav = Navigator.of(context);
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (dlgCtx) => AlertDialog(
                              backgroundColor:
                                  dark ? const Color(0xFF131316) : Colors.white,
                              title: Text(
                                isEn ? 'Delete Account' : 'Hesabı Kalıcı Sil',
                                style: TextStyle(color: fg, fontWeight: FontWeight.w800),
                              ),
                              content: Text(
                                isEn
                                    ? 'Are you sure you want to permanently delete your OzSound account? This cannot be undone.'
                                    : 'OzSound hesabını kalıcı olarak silmek istediğine emin misin? Bu işlem geri alınamaz.',
                                style: TextStyle(color: muted, fontSize: 13),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(dlgCtx).pop(false),
                                  child: Text(isEn ? 'Cancel' : 'İptal'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.of(dlgCtx).pop(true),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.redAccent,
                                  ),
                                  child: Text(
                                    isEn ? 'Delete' : 'Kalıcı Sil',
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          );
                          if (ok != true) return;
                          final err = await cloud.deleteMyAccount(isEn: isEn);
                          if (nav.mounted) nav.pop();
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                err ??
                                    (isEn
                                        ? 'Your account has been permanently deleted.'
                                        : 'Hesabın kalıcı olarak silindi.'),
                              ),
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.delete_forever_rounded,
                          size: 16,
                          color: Colors.redAccent,
                        ),
                        label: Text(
                          isEn ? 'Delete Account Permanently' : 'Hesabı Kalıcı Sil',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.redAccent,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
