import 'package:flutter/material.dart';

/// Web'deki `VerifiedBadge.tsx` ile piksel piksel birebir aynı Platin Gümüş Daire + 7-bar ses dalgası rozeti.
class OzVerifiedBadge extends StatelessWidget {
  const OzVerifiedBadge({
    super.key,
    this.size = 16,
    this.tooltip = 'Doğrulanmış OzSound Hesabı',
  });

  final double size;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _OzVerifiedBadgePainter(),
        ),
      ),
    );
  }
}

class _OzVerifiedBadgePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64.0;
    final center = Offset(32 * s, 32 * s);
    final radius = 29 * s;

    final gradPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment(-0.75, -0.81),
        end: Alignment(0.75, 0.81),
        colors: [
          Color(0xFFFFFFFF),
          Color(0xFFCBD5E1),
          Color(0xFF64748B),
        ],
        stops: [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, gradPaint);

    final strokePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.70)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * s;
    canvas.drawCircle(center, radius, strokePaint);

    final barPaint = Paint()..color = const Color(0xFF09090B);
    const bars = <(double x, double y, double h)>[
      (13.5, 25.0, 14.0),
      (19.5, 20.5, 23.0),
      (25.5, 15.5, 33.0),
      (31.5, 19.5, 25.0),
      (37.5, 14.0, 36.0),
      (43.5, 18.5, 27.0),
      (49.5, 23.5, 17.0),
    ];

    for (final b in bars) {
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(b.$1 * s, b.$2 * s, 3.8 * s, b.$3 * s),
        Radius.circular(1.9 * s),
      );
      canvas.drawRRect(rrect, barPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
