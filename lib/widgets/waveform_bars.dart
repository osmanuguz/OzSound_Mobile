import 'package:flutter/material.dart';

class WaveformBars extends StatelessWidget {
  const WaveformBars({
    super.key,
    required this.peaks,
    required this.progress,
    required this.darkMode,
    this.height = 36,
    this.onSeekFraction,
  });

  final List<double> peaks;
  final double progress;
  final bool darkMode;
  final double height;
  final ValueChanged<double>? onSeekFraction;

  void _handleTouch(Offset localPos, double width) {
    if (onSeekFraction == null || width <= 0) return;
    final frac = (localPos.dx / width).clamp(0.0, 1.0);
    onSeekFraction!(frac);
  }

  @override
  Widget build(BuildContext context) {
    final activeIdx = (progress.clamp(0.0, 1.0) * peaks.length).floor();
    final inactiveColor =
        darkMode ? const Color(0xFF333333) : const Color(0xFFD4D4D4);

    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _handleTouch(d.localPosition, constraints.maxWidth),
          onHorizontalDragUpdate: (d) =>
              _handleTouch(d.localPosition, constraints.maxWidth),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(peaks.length, (i) {
                final isPlayed = i <= activeIdx && progress > 0;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 0.8),
                    child: FractionallySizedBox(
                      heightFactor: peaks[i].clamp(0.18, 1.0),
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        decoration: BoxDecoration(
                          color: isPlayed
                              ? const Color(0xFFFF5500)
                              : inactiveColor,
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        );
      },
    );
  }
}
