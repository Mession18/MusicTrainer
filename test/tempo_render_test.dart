import 'dart:io';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/note_converter.dart';
import 'package:cello_practice/core/audio/piano_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/score/piano_part.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/core/score/tempo_follower.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';

// Two bars of 4/4. At the written tempo the first 1.5 beats last 750 ms,
// then 1.5 s to beat 3, 600 ms to 4.5, 1.2 s to 6 and 1.2 s to 8.
// The first change falls inside E. G spans the bar line and two changes.
const _changes = [
  TempoChange(1.5, 60),
  TempoChange(3, 150),
  TempoChange(4.5, 75),
  TempoChange(6, 100),
];

ScoreNote _note(
  int id,
  int midi,
  double at,
  double length, {
  bool tied = false,
}) => ScoreNote(
  id: id,
  midi: midi,
  noteName: const {
    0: 'R',
    50: 'D',
    52: 'E',
    55: 'G',
    57: 'A',
    59: 'B',
    62: 'D',
  }[midi]!,
  octave: midi ~/ 12 - 1,
  startBeat: at,
  durationBeats: length,
  measureNumber: at < 4 ? 1 : 2,
  isRest: midi == 0,
  tiedFromPrevious: tied,
);

final _score = MusicalScore(
  id: 'changes',
  title: 'Moving pulse',
  composer: '',
  tempoBpm: 120,
  tempoChanges: _changes,
  measures: [
    ScoreMeasure(
      number: 1,
      notes: [
        _note(1, 50, 0, 1),
        _note(2, 52, 1, 1),
        _note(3, 0, 2, .5),
        _note(4, 55, 2.5, 1.5),
      ],
    ),
    ScoreMeasure(
      number: 2,
      notes: [
        _note(5, 55, 4, 1, tied: true),
        _note(6, 57, 5, 1),
        _note(7, 59, 6, 1),
        _note(8, 62, 7, 1),
      ],
    ),
  ],
);
final _cello = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());
final _piano = PianoBank.decode(File(PianoBank.asset).readAsBytesSync());

Int16List _pcm({
  MusicalScore? score,
  double reference = 120,
  int start = 0,
  int? end,
  bool loop = true,
  int buffer = 0,
  bool melody = false,
  bool click = false,
  List<PianoNote> piano = const [],
}) {
  final wave = ScoreWave(
    score: score ?? _score,
    tempoBpm: reference,
    startIndex: start,
    endIndex: end,
    includeMelody: melody,
    cello: melody ? _cello : null,
    includeMetronome: click,
    pianoBank: piano.isEmpty ? null : _piano,
    piano: piano,
    loop: loop,
    loopBufferSeconds: buffer,
  );
  final bufferBytes = BytesBuilder(copy: false);
  wave.chunks().forEach(bufferBytes.add);
  final bytes = bufferBytes.takeBytes();
  final header = ByteData.sublistView(bytes);
  expect(header.getUint32(24, Endian.little), 22050);
  expect(header.getUint32(40, Endian.little), bytes.length - 44);
  return Int16List.sublistView(bytes, 44);
}

bool _sounds(Int16List samples, int first, int end) =>
    samples.getRange(first, end).any((n) => n.abs() > 100);

void main() {
  final clock = _score.timeline;

  test('Clock reads both sides of a mark and scales every tempo', () {
    for (final (beat, seconds, bpm) in [
      (0.0, 0.0, 120),
      (1.0, .5, 120),
      (1.5, .75, 60),
      (2.0, 1.25, 60),
      (2.5, 1.75, 60),
      (3.0, 2.25, 150),
      (4.0, 2.65, 150),
      (4.5, 2.85, 75),
      (5.0, 3.25, 75),
      (6.0, 4.05, 100),
      (7.0, 4.65, 100),
      (8.0, 5.25, 100),
    ]) {
      expect(clock.bpmAt(beat, 120), bpm);
      expect(clock.secondsBetween(0, beat, 120), closeTo(seconds, 1e-10));
      expect(clock.beatAfter(0, seconds, 120), closeTo(beat, 1e-10));
    }
    expect(clock.bpmAt(1.499, 90), 90);
    expect(clock.bpmAt(1.5, 90), 45);
    expect(clock.bpmAt(3, 90), 112.5);
    expect(clock.bpmAt(4.5, 90), 56.25);
    expect(clock.bpmAt(7, 90), 75);
    expect(clock.secondsBetween(2.5, 5, 90), closeTo(2, 1e-10));
    expect(clock.beatAfter(2.5, 2, 90), closeTo(5, 1e-10));
    expect(clock.beatAfter(5, -2, 90), closeTo(2.5, 1e-10));
    expect(clock.secondsBetween(5, 2.5, 90), closeTo(-2, 1e-10));
  });

  test(
    'Duplicate positions take the last value and redundant marks still enforce order',
    () {
      final map = TempoMap(120, const [
        TempoChange(0, 60),
        TempoChange(2, 120),
        TempoChange(2, 240),
      ]);
      expect(map.bpmAt(0, 120), 60);
      expect(map.bpmAt(2, 120), 240);
      expect(map.secondsBetween(0, 4, 120), 2.5);
      expect(map.beatAfter(0, 2.25, 120), 3);
      for (final bpm in [0.0, -1.0, double.nan, double.infinity]) {
        expect(() => TempoMap(bpm, const []), throwsArgumentError);
        expect(() => TempoMap(120, [TempoChange(1, bpm)]), throwsArgumentError);
      }
      expect(
        () => TempoMap(120, const [TempoChange(4, 120), TempoChange(2, 90)]),
        throwsArgumentError,
      );
    },
  );

  test(
    'The full piece, scaled render, single changing note and standalone tail use wall time',
    () {
      expect(_pcm().length, 115763); // 5.25 s ends halfway through a frame
      expect(_pcm(reference: 90).length, 154350); // 7 s
      expect(_pcm(reference: 60).length, 231525); // 10.5 s
      final e = _pcm(start: 1, end: 1, melody: true);
      expect(e.length, 16538); // 250 ms before the change, then 500 ms
      expect(_sounds(e, 12500, 14500), isTrue);
      final once = _pcm(start: 1, end: 1, loop: false, melody: true);
      expect(once.length, 16538 + 2756);
      expect(once.skip(16538).every((s) => s == 0), isTrue);
    },
  );

  test(
    'A–B metronome keeps the original downbeat and omits off-grid tempo marks',
    () {
      // A = 2.5, B = 7. At half speed the clicks 3, 4, 5, 6 fall at
      // 1.0, 1.8, 3.0, 4.6 s. The 4.5 tempo mark creates no extra click.
      final pcm = _pcm(start: 3, end: 6, reference: 60, click: true);
      expect(pcm.length, 127890); // 5.8 s
      const starts = [22050, 39690, 66150, 101430];
      var prior = 0;
      final peaks = <int>[];
      for (final start in starts) {
        expect(pcm.getRange(prior, start).every((s) => s == 0), isTrue);
        expect(_sounds(pcm, start, start + 80), isTrue);
        peaks.add(
          pcm
              .getRange(start, start + 600)
              .map((s) => s.abs())
              .reduce((x, y) => x > y ? x : y),
        );
        prior = start + 600;
      }
      expect(pcm.skip(prior).every((s) => s == 0), isTrue);
      expect(peaks[1], greaterThan(peaks[0]));
      expect(peaks.sublist(2), [peaks[0], peaks[0]]);
    },
  );

  test(
    'A tied G with two tempo changes sounds exactly like one sustained stroke',
    () {
      // At half tempo G lasts 3 s (A to beat 5). Compare the actual PCM
      // with a single three-beat note at 60, matching the sample variant.
      final control = MusicalScore(
        id: 'single',
        title: 'Single bow',
        composer: '',
        tempoBpm: 60,
        measures: [
          ScoreMeasure(
            number: 1,
            notes: [
              _note(1, 0, 0, .25),
              _note(2, 0, .25, .25),
              _note(3, 0, .5, .5),
              _note(4, 55, 1, 3),
            ],
          ),
        ],
      );
      final tied = _pcm(start: 3, end: 4, reference: 60, melody: true);
      final single = _pcm(
        score: control,
        start: 3,
        reference: 60,
        melody: true,
      );
      expect(tied.length, 66150);
      expect(listEquals(tied, single), isTrue);
      expect(_sounds(tied, 39500, 39900), isTrue);
      final inside = _pcm(start: 4, end: 4, reference: 60, melody: true);
      expect(inside.length, 26460); // 1.2 s from the bar line to beat 5
      expect(_sounds(inside, 500, 1800), isTrue);
    },
  );

  test(
    'Held piano keeps its sample offset, later keys and releases follow changing tempo',
    () {
      const held = PianoNote(60, 1, 3.5);
      final whole = _pcm(reference: 60, piano: const [held]);
      final section = _pcm(
        start: 3,
        end: 6,
        reference: 60,
        piano: const [
          PianoNote(81, 1.5, 1), // released exactly at A
          held,
          PianoNote(64, 5.25, .75), // 3.4 s to 4.6 s plus release
          PianoNote(84, 7, 1), // starts exactly at B
        ],
      );
      // A occurs 3.5 s (77,175 frames) into the full rendering. Exclude
      // the brief fade-in at A when comparing the recorded piano samples.
      expect(_sounds(section, 500, 1800), isTrue);
      expect(
        listEquals(
          Int16List.sublistView(section, 500, 52000),
          Int16List.sublistView(whole, 77175 + 500, 77175 + 52000),
        ),
        isTrue,
      );
      // The first note has already decayed for 4.7 s. Its quiet release
      // still produces PCM, followed by digital silence until the next key.
      expect(section.getRange(48510, 49000).any((s) => s != 0), isTrue);
      expect(section.getRange(53000, 74970).every((s) => s == 0), isTrue);
      expect(_sounds(section, 74970, 75800), isTrue);
      expect(_sounds(section, 101430, 101950), isTrue);
      expect(section.skip(106000).every((s) => s == 0), isTrue);
    },
  );

  test(
    'Mixed loop repeats byte-for-byte and the cursor wraps to A on the same frame',
    () {
      final mixed = _pcm(
        start: 3,
        end: 6,
        reference: 60,
        buffer: 12,
        click: true,
        melody: true,
        piano: const [PianoNote(60, 2, 6)],
      );
      expect(mixed.length, 255780);
      expect(
        listEquals(
          Int16List.sublistView(mixed, 0, 127890),
          Int16List.sublistView(mixed, 127890),
        ),
        isTrue,
      );
      expect(mixed[127889], 0);
      expect(mixed[127890], 0);
      double cursor(int ms, {bool loop = true}) => scoreBeatAt(
        Duration(milliseconds: ms),
        60,
        4.5,
        loop: loop,
        origin: 2.5,
        timeline: clock,
      );
      expect(cursor(0), 2.5);
      expect(cursor(1800), closeTo(4, 1e-9));
      expect(cursor(5800, loop: false), closeTo(7, 1e-9));
      expect(cursor(5800), closeTo(2.5, 1e-9));
      expect(cursor(8800), closeTo(5, 1e-9));
      // The unscaled full pass rounds to 115,763 frames. Repeating the
      // ideal 5.25-second duration instead would drift by 100 frames here.
      final after200 = Duration(
        microseconds: (200 * 115763 * 1000000 / 22050).round(),
      );
      expect(
        scoreBeatAt(after200, 120, 8, loop: true, timeline: clock),
        closeTo(0, 1e-9),
      );
    },
  );

  test(
    'Following distinguishes the written tempo marks from a player slowing down',
    () {
      final notes = [
        for (final (i, midi) in [50, 52, 55, 57, 59, 62, 59, 57].indexed)
          _note(i + 1, midi, i.toDouble(), 1),
      ];
      List<double> observed(List<int> onsets) {
        final follower = TempoFollower(notes, 0, 7, 120, timeline: clock);
        final result = <double>[];
        for (final (i, onset) in onsets.indexed) {
          final pitch = NoteConverter.frequencyToNote(
            NoteConverter.midiToFrequency(notes[i].midi),
            confidence: 1,
          );
          for (int frame = 0; frame < 3; frame++) {
            final rate = follower.observe(
              pitch: pitch,
              index: i,
              beat: i.toDouble(),
              elapsedMs: onset + 23.0 * frame,
              rate: 1,
            );
            if (rate != null) result.add(rate);
          }
        }
        return result;
      }

      expect(observed([0, 500, 1250, 2250, 2650, 3250, 4050, 4650]), isEmpty);
      final slower = observed([0, 560, 1400, 2520, 2968, 3640, 4536, 5208]);
      expect(slower, isNotEmpty);
      expect(slower, everyElement(lessThan(1)));
    },
  );
}
