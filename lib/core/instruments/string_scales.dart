import '../score/score_model.dart';
import 'instrument.dart';

/// Degree numbers are one-based. A second beat on the last tonic completes
/// the four-beat bar without repeating the top note at the turn.
enum StringPattern {
  roundTrip('往返', [
    1,
    2,
    3,
    4,
    5,
    6,
    7,
    8,
    7,
    6,
    5,
    4,
    3,
    2,
    1,
  ], '最高音只拉一次。下行回到主音时拉足两拍。'),
  up('上行', [1, 2, 3, 4, 5, 6, 7, 8], '每拍一个音，第二小节从第五级开始，唱到高八度。'),
  down('下行', [8, 7, 6, 5, 4, 3, 2, 1], '高音起弓前先在心里唱出下一个音。每拍一音，下行时提前准备低指。'),
  arpeggio('琶音', [
    1,
    3,
    5,
    8,
    5,
    3,
    1,
    2,
    5,
    7,
    5,
    8,
    5,
    3,
    1,
  ], '主和弦先上后下，第二小节末留两拍。第三小节转到属音上的和弦，再回到主和弦。');

  const StringPattern(this.label, this.degrees, this.rhythm);
  final String label, rhythm;
  final List<int> degrees;

  double duration(int index) => switch (this) {
    roundTrip when index == 14 => 2,
    arpeggio when index == 6 => 2,
    _ => 1,
  };
}

enum _Mode {
  major('大调', [0, 2, 4, 5, 7, 9, 11, 12]),
  natural('自然小调', [0, 2, 3, 5, 7, 8, 10, 12]),
  harmonic('和声小调', [0, 2, 3, 5, 7, 8, 11, 12]);

  const _Mode(this.label, this.steps);
  final String label;
  final List<int> steps;
}

/// Deliberately choose a register in the first hand frame on each instrument.
const _majorRoots = {
  Instrument.violin: ['D4', 'G3', 'A4', 'C4', 'F4', 'Bb3'],
  Instrument.viola: ['G3', 'C3', 'D4', 'F3', 'Bb3', 'Eb3'],
};
const _minorRoots = {
  Instrument.violin: ['E4', 'A4', 'D4'],
  Instrument.viola: ['A3', 'D4', 'G3'],
};

typedef _Pitch = ({int midi, String name, int octave});

/// Spell by scale degree. For example, the third degree of G minor is Bb
/// and the raised seventh of E minor is D#, each on the proper staff line.
List<_Pitch> _octave(String root, _Mode mode) {
  const letters = 'CDEFGAB';
  const naturals = [0, 2, 4, 5, 7, 9, 11];
  final letter = letters.indexOf(root[0]);
  final octave = int.parse(root[root.length - 1]);
  final tonic =
      (octave + 1) * 12 + naturals[letter] - (root.contains('b') ? 1 : 0);
  return List.generate(8, (i) {
    final midi = tonic + mode.steps[i];
    final line = (letter + i) % 7;
    final oct = octave + (letter + i) ~/ 7;
    final accidental = switch (midi - ((oct + 1) * 12 + naturals[line])) {
      0 => '',
      1 => '#',
      -1 => 'b',
      _ => throw FormatException('无法拼写 $root 的第 ${i + 1} 级'),
    };
    return (midi: midi, name: letters[line] + accidental, octave: oct);
  });
}

class StringScale {
  StringScale._(this.key, this.pattern, this.degrees, this.hint, this.score);
  final String key;
  final StringPattern pattern;
  final List<String> degrees;
  final String hint;
  final MusicalScore score;
}

StringScale _exercise(
  Instrument kind,
  String root,
  _Mode mode,
  StringPattern pattern,
  List<_Pitch> octave,
) {
  final key = '${octave.first.name} ${mode.label}';
  final guide = switch (mode) {
    _Mode.major =>
      '唱准两对半音，${octave[2].name} 到 ${octave[3].name}、${octave[6].name} 到 ${octave[7].name}。',
    _Mode.natural =>
      '唱准 ${octave[1].name} 到 ${octave[2].name}、${octave[4].name} 到 ${octave[5].name} 这两对半音。第七级 ${octave[6].name} 到主音相隔全音。',
    _Mode.harmonic =>
      '把自然小调第七级升高半音。${octave[5].name} 到 ${octave[6].name} 相隔三个半音，再走半音回主音。',
  };
  final clef = kind == Instrument.violin ? ScoreClef.treble : ScoreClef.alto;
  final measures = <ScoreMeasure>[];
  var notes = <ScoreNote>[];
  double beat = 0;
  for (final (i, degree) in pattern.degrees.indexed) {
    final p = octave[degree - 1];
    final length = pattern.duration(i);
    notes.add(
      ScoreNote(
        id: i,
        midi: p.midi,
        noteName: p.name,
        octave: p.octave,
        startBeat: beat,
        durationBeats: length,
        measureNumber: measures.length + 1,
        clef: clef,
        celloFingering: false,
      ),
    );
    beat += length;
    if (beat % 4 == 0) {
      measures.add(
        ScoreMeasure(number: measures.length + 1, notes: notes, clef: clef),
      );
      notes = <ScoreNote>[];
    }
  }
  assert(notes.isEmpty);
  final score = MusicalScore(
    // Persist the exercise itself. Tempo and A–B settings live in bookmarks.
    id: '${kind.name}_scale_${root}_${mode.name}_${pattern.name}',
    instrument: kind,
    title: '$key · ${pattern.label}',
    composer: 'MusicTrainer',
    stageLevel: '音阶与琶音',
    keySignature: '${octave.first.name} ${mode == _Mode.major ? "大调" : "小调"}',
    teachingFocus: pattern.rhythm,
    tempoBpm: 64,
    measures: measures,
  );
  return StringScale._(
    key,
    pattern,
    List.unmodifiable(octave.map((p) => p.name)),
    guide,
    score,
  );
}

Iterable<StringScale> stringScales(Instrument kind) sync* {
  if (!_majorRoots.containsKey(kind)) return;
  for (final mode in _Mode.values) {
    final roots = mode == _Mode.major ? _majorRoots[kind]! : _minorRoots[kind]!;
    for (final root in roots) {
      final notes = _octave(root, mode);
      for (final pattern in StringPattern.values) {
        yield _exercise(kind, root, mode, pattern, notes);
      }
    }
  }
}
