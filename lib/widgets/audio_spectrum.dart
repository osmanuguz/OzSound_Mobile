import 'dart:math';

import 'package:flutter/material.dart';

/// Çalan müziğe tepki veren minimalist ince çizgili ses spektrumu
class AudioSpectrum extends StatefulWidget {
  const AudioSpectrum({
    super.key,
    required this.isPlaying,
    required this.darkMode,
    required this.peaks,
    required this.progress,
  });

  final bool isPlaying;
  final bool darkMode;
  final List<double> peaks;
  final double progress;

  @override
  State<AudioSpectrum> createState() => _AudioSpectrumState();
}

class _AudioSpectrumState extends State<AudioSpectrum>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    if (widget.isPlaying) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant AudioSpectrum oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.isPlaying && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const barCount = 28;
    return SizedBox(
      height: 34,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) {
          final phase = _ctrl.value * 2 * pi;
          final basePeak = widget.peaks.isEmpty
              ? 0.5
              : widget.peaks[(widget.progress * (widget.peaks.length - 1))
                  .round()
                  .clamp(0, widget.peaks.length - 1)];

          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(barCount, (i) {
              final norm = widget.isPlaying
                  ? ((0.28 +
                              basePeak * 0.35 +
                              0.26 * sin(phase + i * 0.55) +
                              0.16 * cos(phase * 1.4 - i * 0.3))
                          .clamp(0.12, 0.96))
                  : 0.14;
              final color = norm > 0.58
                  ? const Color(0xFFFF5500)
                  : (widget.darkMode
                      ? Colors.white.withValues(alpha: 0.38)
                      : Colors.black.withValues(alpha: 0.32));
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1.5),
                  child: FractionallySizedBox(
                    heightFactor: norm,
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}
