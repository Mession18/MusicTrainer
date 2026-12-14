/// Each column is one eighth note. x = attack, - = sustain, . = rest.
class RhythmPattern {
  final int beats;
  final String cells;
  const RhythmPattern(this.beats, this.cells);
  static const beatMs = 750, unitMs = 375;
  int get countInMs => beats * beatMs;
  int get durationMs => cells.length * unitMs;
  List<int> get attacks => [
    for (int i = 0; i < cells.length; i++)
      if (cells[i] == 'x') i * unitMs,
  ];

  /// Choose the nearest tap in each non-overlapping half-cell window.
  /// A double tap is an extra attack; it never cancels another missed note.
  RhythmReview evaluate(List<int> taps) {
    final deltas = <int, int>{};
    for (final ms in taps) {
      final index = (ms / unitMs).round();
      if (index < 0 || index >= cells.length || cells[index] != 'x') continue;
      final offset = ms - index * unitMs;
      if (!deltas.containsKey(index) || deltas[index]!.abs() > offset.abs()) {
        deltas[index] = offset;
      }
    }
    final hits = [
      for (int i = 0; i < cells.length; i++)
        if (cells[i] == 'x') RhythmHit(i, deltas[i]),
    ];
    return RhythmReview(hits, taps.length - deltas.length);
  }
}

enum TapStatus {
  early('抢拍'),
  late('拖拍'),
  missed('漏拍'),
  onTime('合拍');

  final String label;
  const TapStatus(this.label);
}

class RhythmHit {
  final int index;
  final int? deltaMs;
  const RhythmHit(this.index, this.deltaMs);

  TapStatus get status => switch (deltaMs) {
    null => TapStatus.missed,
    < -100 => TapStatus.early,
    > 100 => TapStatus.late,
    _ => TapStatus.onTime,
  };
}

class RhythmReview {
  final List<RhythmHit> hits;
  final int extras;
  const RhythmReview(this.hits, this.extras);
  int count(TapStatus status) => hits.where((v) => v.status == status).length;
  bool get correct => extras == 0 && count(TapStatus.onTime) == hits.length;
}
