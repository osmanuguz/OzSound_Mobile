class TimedLyricLine {
  const TimedLyricLine({
    required this.timeSec,
    required this.endSec,
    required this.text,
    this.isInterlude = false,
  });

  final double timeSec;
  final double endSec;
  final String text;
  final bool isInterlude;
}

String formatLrcTag(double sec) {
  final s = sec < 0 ? 0.0 : sec;
  final mm = (s ~/ 60).toString().padLeft(2, '0');
  final rem = (s % 60).toStringAsFixed(2).padLeft(5, '0');
  return '[$mm:$rem]';
}

List<TimedLyricLine> parseRawTimedLyrics(String? raw, int durationSec) {
  if (raw == null || raw.trim().isEmpty) return const [];
  final rawLines = raw
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  if (rawLines.isEmpty) return const [];

  final tsRegex = RegExp(r'^\[(\d{1,2}):(\d{2}(?:\.\d+)?)\]\s*(.*)$');
  final hasTs = rawLines.any((l) => tsRegex.hasMatch(l));

  final base = <({double timeSec, String text})>[];
  if (hasTs) {
    var lastSec = 0.0;
    for (final line in rawLines) {
      final m = tsRegex.firstMatch(line);
      if (m != null) {
        lastSec = int.parse(m.group(1)!) * 60.0 + double.parse(m.group(2)!);
        final text = (m.group(3) ?? '').trim();
        if (text.isNotEmpty) base.add((timeSec: lastSec, text: text));
      } else {
        base.add((timeSec: lastSec, text: line));
      }
    }
  } else {
    final totalDur = durationSec > rawLines.length * 3 ? durationSec : rawLines.length * 3;
    final introSec = (totalDur * 0.06).floor().clamp(0, 12);
    final outroSec = (totalDur * 0.05).floor().clamp(0, 10);
    final usableDur = (totalDur - introSec - outroSec).clamp(rawLines.length * 2, totalDur);
    final weights = rawLines.map((l) => l.length < 8 ? 8 : l.length).toList();
    final totalWeight = weights.fold<int>(0, (a, b) => a + b);

    var acc = introSec.toDouble();
    for (var i = 0; i < rawLines.length; i++) {
      final sec = acc.clamp(0.0, durationSec > 0 ? (durationSec - 1).toDouble() : acc);
      base.add((timeSec: sec, text: rawLines[i]));
      acc += (weights[i] / totalWeight) * usableDur;
    }
  }

  return [
    for (var i = 0; i < base.length; i++)
      TimedLyricLine(
        timeSec: base[i].timeSec,
        endSec: (i + 1 < base.length
                ? base[i + 1].timeSec
                : (durationSec > base[i].timeSec + 4 ? durationSec.toDouble() : base[i].timeSec + 4.5))
            .clamp(base[i].timeSec + 0.8, 99999.0),
        text: base[i].text,
      ),
  ];
}

List<TimedLyricLine> parseTimedLyricsWithInterludes(String? raw, int durationSec) {
  final base = parseRawTimedLyrics(raw, durationSec);
  if (base.isEmpty) return const [];

  final out = <TimedLyricLine>[];

  if (base.first.timeSec >= 5.0) {
    out.add(TimedLyricLine(
      timeSec: 0,
      endSec: base.first.timeSec,
      text: '•••',
      isInterlude: true,
    ));
  }

  for (var i = 0; i < base.length; i++) {
    final curr = base[i];
    final next = i + 1 < base.length ? base[i + 1] : null;
    if (next != null) {
      final gap = next.timeSec - curr.timeSec;
      if (gap >= 8.0) {
        final lineEnd = curr.timeSec + (gap * 0.45 < 4.5 ? gap * 0.45 : 4.5);
        out.add(TimedLyricLine(timeSec: curr.timeSec, endSec: lineEnd, text: curr.text));
        out.add(TimedLyricLine(
          timeSec: lineEnd,
          endSec: next.timeSec,
          text: '•••',
          isInterlude: true,
        ));
      } else {
        out.add(TimedLyricLine(timeSec: curr.timeSec, endSec: next.timeSec, text: curr.text));
      }
    } else {
      final end = (durationSec > curr.timeSec + 4.5 && durationSec < curr.timeSec + 7)
          ? durationSec.toDouble()
          : curr.timeSec + 5.0;
      out.add(TimedLyricLine(timeSec: curr.timeSec, endSec: end, text: curr.text));
    }
  }
  return out;
}

int getActiveLyricIndex(List<TimedLyricLine> lines, double currentSec) {
  var active = -1;
  for (var i = 0; i < lines.length; i++) {
    if (currentSec >= lines[i].timeSec) {
      active = i;
    } else {
      break;
    }
  }
  return active;
}
