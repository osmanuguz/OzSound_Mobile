import 'package:flutter/material.dart';

class _IntroSlide {
  const _IntroSlide({
    required this.badge,
    required this.icon,
    required this.title,
    required this.description,
    required this.highlights,
  });

  final String badge;
  final IconData icon;
  final String title;
  final String description;
  final List<String> highlights;
}

const List<_IntroSlide> _kIntroSlides = [
  _IntroSlide(
    badge: '01 / 03',
    icon: Icons.graphic_eq_rounded,
    title: 'Yeni Başlayan Sanatçılara Açık Sahne',
    description:
        'OzSound; sesini duyurmak isteyen yeni ve bağımsız sanatçıların önünü açmak için kuruldu. İlk şarkını ücretsiz yayınla, profilini oluştur ve gerçek dinleyicilere ulaş.',
    highlights: [
      'Ücretsiz MP3 / WAV Yayınlama & Keşfedilme',
      '10 Onaylı Şarkıda Gümüş Doğrulanmış Rozet',
      'Takipçi Kazanma, Tekrar Paylaşım & Konser Takvimi',
    ],
  ),
  _IntroSlide(
    badge: '02 / 03',
    icon: Icons.headphones_rounded,
    title: '3D Atmos, 5-Bant EQ ve Sürüş Modu',
    description:
        'Kulaklıkla 3D Atmos (HRTF), 5 bant manuel ekolayzer, satıra dokunup sarılabilen zamanlı şarkı sözleri ve dev butonlu Sürüş Modu ile dinle.',
    highlights: [
      '3D Atmos & Konser Salonu',
      'Zamanlı Şarkı Sözleri & A-B Tekrar',
      'Ekran Kapalıyken Arka Planda Çalma',
    ],
  ),
  _IntroSlide(
    badge: '03 / 03',
    icon: Icons.radio_rounded,
    title: 'Canlı Dinleme Odası ve İş Birliği',
    description:
        'Arkadaşlarınla aynı saniyede şarkı dinleyip sohbet et, Collab panosunda müzisyenlerle buluş, Instagram Story, QR ve Embed ile her yerde paylaş.',
    highlights: [
      'Canlı Dinleme Odası (Listening Party)',
      'Müzisyen İş Birliği Panosu (Collab)',
      'Instagram Story, QR & Embed Paylaşım',
    ],
  ),
];

class WelcomeIntroScreen extends StatefulWidget {
  const WelcomeIntroScreen({
    super.key,
    required this.darkMode,
    required this.onFinish,
  });

  final bool darkMode;
  final VoidCallback onFinish;

  @override
  State<WelcomeIntroScreen> createState() => _WelcomeIntroScreenState();
}

class _WelcomeIntroScreenState extends State<WelcomeIntroScreen> {
  final _pageCtrl = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.darkMode;
    final bg = dark ? const Color(0xFF0C0C0C) : const Color(0xFFFAFAFA);
    final surface = dark ? const Color(0xFF141414) : Colors.white;
    final border = dark ? const Color(0xFF262626) : const Color(0xFFE5E5E5);
    final fg = dark ? const Color(0xFFF5F5F5) : const Color(0xFF171717);
    final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF6B6B6B);
    final isLast = _page == _kIntroSlides.length - 1;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            // Üst Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.asset(
                      'assets/icon/ozsound_icon.png',
                      width: 26,
                      height: 26,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'OzSound',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: widget.onFinish,
                    child: Text(
                      'Atla',
                      style: TextStyle(fontSize: 13, color: muted),
                    ),
                  ),
                ],
              ),
            ),

            // Slaytlar
            Expanded(
              child: PageView.builder(
                controller: _pageCtrl,
                itemCount: _kIntroSlides.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (_, idx) {
                  final slide = _kIntroSlides[idx];
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF5500).withValues(alpha: 0.12),
                                border: Border.all(
                                  color: const Color(0xFFFF5500).withValues(alpha: 0.35),
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                slide.icon,
                                color: const Color(0xFFFF5500),
                                size: 26,
                              ),
                            ),
                            Text(
                              slide.badge,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: muted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        Text(
                          slide.title,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                            color: fg,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          slide.description,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.55,
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: 24),
                        ...slide.highlights.map(
                          (item) => Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: surface,
                              border: Border.all(color: border),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFFF5500),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    item,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: fg,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),

            // Alt Noktalar & İleri / Başla
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: Row(
                children: [
                  Row(
                    children: List.generate(_kIntroSlides.length, (i) {
                      final active = i == _page;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(right: 6),
                        width: active ? 22 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: active ? const Color(0xFFFF5500) : border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                  const Spacer(),
                  if (_page > 0)
                    TextButton(
                      onPressed: () => _pageCtrl.previousPage(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOut,
                      ),
                      child: Text('Geri', style: TextStyle(color: muted)),
                    ),
                  const SizedBox(width: 6),
                  FilledButton.icon(
                    onPressed: () {
                      if (isLast) {
                        widget.onFinish();
                      } else {
                        _pageCtrl.nextPage(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                        );
                      }
                    },
                    icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                    label: Text(isLast ? 'Keşfetmeye Başla' : 'İleri'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFF5500),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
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
