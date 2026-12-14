import 'dart:convert';
import 'dart:typed_data';

import 'package:cello_practice/core/score/midi_parser.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter_test/flutter_test.dart';

const _ppq = 480;
List<int> _delta(int value) =>
    value < 128 ? [value] : [0x80 | (value >> 7), value & 127];

MusicalScore _melody(
  List<int> lengths, {
  int pickup = 0,
  int gap = 0,
  bool pedal = false,
  int beats = 4,
}) {
  final data = [
    0,
    0xff,
    0x58,
    4,
    beats,
    2,
    24,
    8,
    if (pedal) ...[0, 0xb0, 64, 127],
    for (final (i, d) in lengths.indexed) ...[
      ..._delta(
        i == 0
            ? pickup
            : i == 1
            ? gap
            : 0,
      ),
      0x90,
      50 + i,
      86,
      ..._delta(d),
      0x80,
      50 + i,
      0,
    ],
    0,
    0xff,
    47,
    0,
  ];
  final bytes = Uint8List.fromList([
    ...ascii.encode('MThd'),
    0,
    0,
    0,
    6,
    0,
    0,
    0,
    1,
    _ppq >> 8,
    _ppq & 255,
    ...ascii.encode('MTrk'),
    0,
    0,
    0,
    data.length,
    ...data,
  ]);
  return MidiParser.parse(bytes, 'group.mid').single.score!;
}

void main() {
  test('Only contiguous exact 3:2 attacks receive triplet engraving', () {
    for (final ticks in [80, 160, 320, 640]) {
      final score = _melody(List.filled(6, ticks));
      expect(score.allNotes.map((n) => n.tripletIndex), [0, 1, 2, 0, 1, 2]);
      for (final (i, n) in score.allNotes.indexed) {
        expect(n.midi, 50 + i);
        expect(n.startBeat, closeTo(i * ticks / _ppq, 1e-9));
        expect(n.durationBeats, closeTo(ticks / _ppq, 1e-9));
        expect(n.writtenBeats, closeTo(ticks * 1.5 / _ppq, 1e-9));
        expect(n.recommendedFingering, isNotNull);
      }
    }
  });

  test(
    'Alignment restarts at the written bar, including odd-length meters',
    () {
      final notes = _melody(
        [320, 320, 320],
        pickup: 3 * _ppq,
        beats: 3,
      ).allNotes;
      expect(notes.first.isRest, isTrue);
      expect(notes.first.tripletIndex, isNull);
      expect(notes.skip(1).map((n) => n.tripletIndex), [0, 1, 2]);
      expect(notes[1].measureNumber, 2);
      final mixed = _melody([240, 80, 80, 80, 480]).allNotes;
      expect(mixed.map((n) => n.tripletIndex), [null, 0, 1, 2, null]);
    },
  );

  test(
    'Plain rhythms, shortened releases, pedal, gaps and bar-line ties remain unmarked',
    () {
      final cases = [
        _melody([480, 480, 480]),
        _melody([240, 240, 240]),
        _melody([160, 159, 161]),
        _melody([160, 160]),
        _melody([160, 160, 160], pickup: 240),
        _melody([160, 160, 160], gap: 160),
        // The parser normally closes this one-tick release gap.
        _melody([159, 160, 160], gap: 1),
        _melody([160, 160, 160], pedal: true),
        _melody([320, 320, 320], pickup: 960, beats: 3),
        _melody([160, 160, 320], pickup: 1440),
        _melody([2080, 160, 160]),
      ];
      for (final score in cases) {
        expect(score.allNotes.every((n) => n.tripletIndex == null), isTrue);
      }
      expect(cases.last.allNotes.any((n) => n.tiedFromPrevious), isTrue);
    },
  );
}
