import 'dart:math';
import '../core/score/piano_part.dart';
import 'theory_audio.dart';
import 'theory_rhythm.dart' show TapStatus;

const rhythmSkills = ['看谱点拍', '听后模拍', '节奏听写'];

/// Two bars of **onsets**. A blank may be the tail of a note or a rest.
/// Simple meters use quarter pulses and compound meters dotted quarters.
class PulsePattern {
  final int pulses, division, bpm;
  final List<bool> cells;
  PulsePattern(this.pulses, this.division, this.bpm, Iterable<bool> pattern)
    : cells = List.unmodifiable(pattern) {
    if (pulses < 2 ||
        pulses > 4 ||
        division < 2 ||
        division > 4 ||
        bpm < 40 ||
        bpm > 120 ||
        cells.length != 2 * pulses * division ||
        !cells.contains(true)) {
      throw ArgumentError('无效节奏');
    }
  }

  factory PulsePattern.make(Random rng, int level, int bpm) {
    final n = level == 1
        ? 2
        : level == 2
        ? 4
        : 3;
    final beats = 2 + rng.nextInt(3);
    final options = switch (n) {
      2 => ['10', '11', '10', '01', '00'],
      4 => [
        '1000',
        '1001',
        '1100',
        '1010',
        '1111',
        '0010',
        '1011',
        '0110',
        '1101',
      ],
      _ => ['100', '101', '110', '111', '010', '011', '001'],
    };
    final chunks = [
      for (int i = 0; i < beats * 2; i++)
        if (i == 0)
          options[rng.nextInt(2)]
        else if (i == beats * 2 - 1)
          options.first
        else
          options[rng.nextInt(options.length)],
    ];
    if (chunks.every((v) => v == options.first)) chunks[1] = options[1];
    return PulsePattern(
      beats,
      n,
      bpm,
      chunks.join().split('').map((c) => c == '1'),
    );
  }

  int get bar => pulses * division;
  String get meter => division == 3 ? '${pulses * 3}/8' : '$pulses/4';
  String get pulseName => division == 3 ? '附点四分音符' : '四分音符';
  double get step => 60000 / bpm / division;
  int at(int cell) => (step * cell).round();
  int get intro => at(bar);
  int get end => at(cells.length);
  int get tolerance => min(100, (step * .44).round());
  int cellAt(int ms) => (ms / step).floor();
  List<int> get onsets => [
    for (int i = 0; i < cells.length; i++)
      if (cells[i]) at(i),
  ];
  String get key => '$meter/${cells.map((c) => c ? '1' : '0').join()}';

  TheoryClip clip(Iterable<int> notes) {
    return TheoryClip(
      intro + end + 500,
      [
        for (final ms in notes)
          if (ms + intro >= 0 && ms < end)
            PianoNote(72, (ms + intro).toDouble(), min(step * .72, 155.0)),
      ],
      [
        for (int i = -bar; i < cells.length; i += division)
          (at: intro + at(i), strong: i % bar == 0),
      ],
    );
  }

  PulseReport evaluate(List<int> input, {bool exact = false}) {
    final taps = <int, int>{};
    int extras = 0;
    final surplus = <int>{};
    for (final ms in input) {
      final i = (ms / step).round();
      if (i < 0 || i >= cells.length || !cells[i]) {
        extras++;
        if (i >= 0 && i < cells.length) surplus.add(i);
        continue;
      }
      final delta = ms - at(i);
      if (taps.containsKey(i)) {
        extras++;
        surplus.add(i);
      }
      if (!taps.containsKey(i) || delta.abs() < taps[i]!.abs()) taps[i] = delta;
    }
    final status = <int, TapStatus>{};
    for (int i = 0; i < cells.length; i++) {
      if (!cells[i]) continue;
      final d = taps[i];
      status[i] = d == null
          ? TapStatus.missed
          : (exact || d.abs() <= tolerance)
          ? TapStatus.onTime
          : d < 0
          ? TapStatus.early
          : TapStatus.late;
    }
    return PulseReport(status, extras, surplus);
  }
}

class PulseReport {
  final Map<int, TapStatus> status;
  final int extras;
  final Set<int> surplus;
  PulseReport(this.status, this.extras, this.surplus);
  int count(TapStatus t) => status.values.where((s) => s == t).length;
  bool get passed => extras == 0 && count(TapStatus.onTime) == status.length;
}
