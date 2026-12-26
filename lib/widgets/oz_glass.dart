import 'package:flutter/material.dart';

/// Referans M1 (Mat Koyu Minimal — Web 2A'nın Mobil Kardeşi) ortak renk sabitleri.
class OzM1Colors {
  static const Color bg = Color(0xFF0B0B0D);
  static const Color surface = Color(0xFF131316);
  static const Color surfaceElevated = Color(0xFF18181C);
  static const Color bar = Color(0xFF0E0E11);
  static const Color hairline = Color(0xFF1E1E22);
  static const Color border = Color(0xFF242429);
  static const Color borderHover = Color(0xFF3F3F46);
  static const Color accent = Color(0xFFFF5500);
}

/// Referans M1 düz mat arka plan (sıfır neon glow, sıfır blur yükü).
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
    return ColoredBox(
      color: darkMode ? OzM1Colors.bg : const Color(0xFFFAFAFA),
      child: child,
    );
  }
}

/// Referans M1 düz mat kart (`#131316` + `1px #242429` keskin kenarlık).
class OzGlassCard extends StatelessWidget {
  const OzGlassCard({
    super.key,
    required this.darkMode,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 16,
    this.blur = 0,
  });

  final bool darkMode;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blur;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: darkMode ? OzM1Colors.surface : Colors.white,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: darkMode
              ? OzM1Colors.border
              : Colors.black.withValues(alpha: 0.08),
        ),
      ),
      child: child,
    );
  }
}

/// Referans M1 düz mat bar (`#0E0E11` + `1px #1E1E22` kenarlık, sıfır bulanıklık).
class OzGlassBar extends StatelessWidget {
  const OzGlassBar({
    super.key,
    required this.darkMode,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.borderRadius = 14,
    this.blur = 0,
  });

  final bool darkMode;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blur;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: darkMode ? OzM1Colors.bar : Colors.white,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: darkMode
              ? OzM1Colors.hairline
              : Colors.black.withValues(alpha: 0.09),
        ),
      ),
      child: child,
    );
  }
}
