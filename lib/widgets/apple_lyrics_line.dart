import 'package:flutter/material.dart';

/// Apple Music tarzı harf harf hafifçe yukarı çıkarak parlayan şarkı sözü satırı
class AppleLyricText extends StatelessWidget {
  const AppleLyricText({
    super.key,
    required this.text,
    required this.progress,
    required this.color,
    this.fontSize = 18,
    this.centered = false,
  });

  final String text;
  final double progress;
  final Color color;
  final double fontSize;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final chars = text.split('');
    final total = chars.isEmpty ? 1 : chars.length;

    return Wrap(
      alignment: centered ? WrapAlignment.center : WrapAlignment.start,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: List.generate(chars.length, (i) {
        final ratio = i / total;
        final lit = progress >= ratio;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          transform: Matrix4.translationValues(0, lit ? -2.2 : 0, 0),
          child: Text(
            chars[i],
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              height: 1.35,
              color: color.withValues(alpha: lit ? 1.0 : 0.32),
            ),
          ),
        );
      }),
    );
  }
}

/// İki söz arası uzun boşluklarda bekleyen 3 nokta (•••) animasyonu
class InterludeDots extends StatelessWidget {
  const InterludeDots({
    super.key,
    required this.isActive,
    required this.progress,
    required this.color,
    this.dotSize = 9,
    this.centered = false,
  });

  final bool isActive;
  final double progress;
  final Color color;
  final double dotSize;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: centered ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: List.generate(3, (dot) {
        final lit = isActive && progress >= dot / 3;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          margin: const EdgeInsets.only(right: 8),
          width: dotSize,
          height: dotSize,
          transform: Matrix4.translationValues(0, lit ? -3.0 : 0, 0),
          decoration: BoxDecoration(
            color: color.withValues(alpha: isActive ? (lit ? 0.95 : 0.25) : 0.18),
            shape: BoxShape.circle,
          ),
        );
      }),
    );
  }
}
