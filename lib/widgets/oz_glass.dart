import 'dart:ui';

import 'package:flutter/material.dart';

/// Web'deki `.oz-ambient-dark` arka planının Flutter karşılığı:
/// Koyu modda `#08080A` zemin + 4 köşede yumuşak turuncu ambiyans ışığı,
/// isteğe bağlı olarak bulanık albüm kapağı arka planı.
class OzAmbientBackground extends StatelessWidget {
  const OzAmbientBackground({
    super.key,
    required this.darkMode,
    required this.child,
    this.coverImage,
  });

  final bool darkMode;
  final Widget child;
  final ImageProvider? coverImage;

  @override
  Widget build(BuildContext context) {
    if (!darkMode) {
      return Container(
        decoration: const BoxDecoration(
          color: Color(0xFFFAFAFA),
          gradient: RadialGradient(
            center: Alignment(0, -1.1),
            radius: 1.1,
            colors: [Color(0x16FF5A00), Color(0xFFFAFAFA)],
          ),
        ),
        child: child,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Color(0xFF08080A)),
        // Üst-orta turuncu ambiyans
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.0, -1.05),
                radius: 0.95,
                colors: [Color(0x3DFF5A00), Color(0x0008080A)],
              ),
            ),
          ),
        ),
        // Sol-alt turuncu ambiyans
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(-0.85, 0.95),
                radius: 0.85,
                colors: [Color(0x36FF5500), Color(0x0008080A)],
              ),
            ),
          ),
        ),
        // Sağ-orta yumuşak turuncu ambiyans
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.85, -0.35),
                radius: 0.7,
                colors: [Color(0x1CFF6414), Color(0x0008080A)],
              ),
            ),
          ),
        ),
        if (coverImage != null)
          IgnorePointer(
            child: Opacity(
              opacity: 0.24,
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
                child: Image(
                  image: coverImage!,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
        if (coverImage != null)
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xB308080A),
                    Color(0x9908080A),
                    Color(0xE608080A),
                  ],
                ),
              ),
            ),
          ),
        child,
      ],
    );
  }
}

/// Web'deki `.oz-glass-card` cam kart bileşeni.
class OzGlassCard extends StatelessWidget {
  const OzGlassCard({
    super.key,
    required this.darkMode,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 22,
    this.blur = 18,
  });

  final bool darkMode;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blur;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: darkMode
                ? Colors.white.withValues(alpha: 0.045)
                : Colors.white.withValues(alpha: 0.86),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: darkMode
                  ? Colors.white.withValues(alpha: 0.10)
                  : Colors.black.withValues(alpha: 0.08),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: darkMode ? 0.36 : 0.06),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Web'deki `.oz-glass-bar` yüzen cam bar bileşeni (üst bar, mini oynatıcı, alt bar).
class OzGlassBar extends StatelessWidget {
  const OzGlassBar({
    super.key,
    required this.darkMode,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.borderRadius = 20,
    this.blur = 22,
  });

  final bool darkMode;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blur;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: darkMode
                ? const Color(0xFF0B0B10).withValues(alpha: 0.86)
                : Colors.white.withValues(alpha: 0.90),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: darkMode
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.09),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: darkMode ? 0.45 : 0.08),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}
