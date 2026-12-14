import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/score/midi_parser.dart';
import 'package:cello_practice/core/score/piano_arrangement.dart';
import 'package:cello_practice/core/score/score_import.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';

// Write only the SMF framing here. Event bytes are explicit so the tests
// exercise the real reader, including running status and malformed messages.
const _q = 480;
List<int> _word(int n) => [n >> 8, n & 255];

List<int> _delta(int n) {
  final bytes = [n & 127];
  while ((n >>= 7) != 0) {
    bytes.add(128 | (n & 127));
  }
  return bytes.reversed.toList();
}

List<int> _chunk(String tag, List<int> payload) => [
  ...ascii.encode(tag),
  ..._word(payload.length >> 16),
  ..._word(payload.length & 65535),
  ...payload,
];

Uint8List _file(
  List<List<int>> tracks, {
  int? format,
  int ppq = _q,
  int? count,
}) => Uint8List.fromList([
  ..._chunk('MThd', [
    ..._word(format ?? (tracks.length == 1 ? 0 : 1)),
    ..._word(count ?? tracks.length),
    ..._word(ppq),
  ]),
  for (final track in tracks) ..._chunk('MTrk', [...track, 0, 0xff, 0x2f, 0]),
]);

List<int> _title(String text) {
  final data = utf8.encode(text);
  return [0, 0xff, 3, ..._delta(data.length), ...data];
}

List<int> _note(int pitch, {int gap = 0, int duration = _q, int channel = 0}) =>
    [
      ..._delta(gap),
      0x90 + channel,
      pitch,
      85,
      ..._delta(duration),
      0x80 + channel,
      pitch,
      32,
    ];

List<int> _tempo(int micros, {int gap = 0}) => [
  ..._delta(gap),
  0xff,
  0x51,
  3,
  micros >> 16,
  ..._word(micros & 65535),
];

List<int> _meter(int beats, int exponent, {int gap = 0}) => [
  ..._delta(gap),
  0xff,
  0x58,
  4,
  beats,
  exponent,
  24,
  8,
];

Future<ScoreImport> _read(List<int> track) =>
    ScoreImport.read(_file([track]), 'song.mid');

Int16List _audio(
  MusicalScore s,
  CelloBank bank, {
  int start = 0,
  int? end,
  bool expressive = true,
}) {
  final bytes = BytesBuilder(copy: false);
  ScoreWave(
    score: s,
    cello: bank,
    includeMelody: true,
    includeMetronome: false,
    expressive: expressive,
    tempoBpm: s.tempoBpm,
    loop: true,
    startIndex: start,
    endIndex: end,
  ).chunks().forEach(bytes.add);
  return Int16List.sublistView(bytes.takeBytes(), 44);
}

void main() {
  test(
    'polyphonic backing keeps velocity and pedal; excludes both variants of the selected line',
    () async {
      final file = _file([
        [0, 0xc0, 42, ..._note(50, duration: 4 * _q)],
        [
          0,
          0xc0,
          0,
          0,
          0xb0,
          64,
          127,
          0,
          0x90,
          60,
          96,
          0,
          0x90,
          64,
          61,
          ..._delta(_q),
          0x80,
          60,
          0,
          0,
          0x80,
          64,
          0,
          ..._delta(_q),
          0x90,
          60,
          48,
          ..._delta(_q),
          0x80,
          60,
          0,
          ..._delta(_q),
          0xb0,
          64,
          0,
        ],
        [0, 0xc0, 1, ..._note(36, duration: 2 * _q)],
        [..._note(42, channel: 9)],
      ]);
      final src = await ScoreImport.read(file, 'song.mid');
      final settings = PianoArrangement(src.parts.first.score!);
      expect(settings.tracks, hasLength(2));
      expect(settings.keyboards, hasLength(2));
      final together = settings.notes(PianoStyle.original);
      expect(together.map((n) => n.midi), unorderedEquals([36, 60, 64, 60]));
      final right = settings.notes(PianoStyle.original, '1-0');
      expect(right.map((n) => n.durationBeats), [4, 2, 2]);
      expect(right.map((n) => n.velocity), [61 / 127, 96 / 127, 48 / 127]);
      expect(right.last.startBeat, 2);
      for (final p in src.parts.where((p) => p.key.startsWith('midi-1-'))) {
        final alt = PianoArrangement(p.score!);
        expect(alt.tracks.map((e) => e.key), ['0-0', '2-0']);
        expect(alt.notes(PianoStyle.original).single.midi, 36);
        expect(alt.notes(PianoStyle.original, '0-0').single.midi, 50);
      }
    },
  );
  test(
    'format 0 backing follows separate channels even for a shared track',
    () async {
      final src = await _read([
        0,
        0xc0,
        42,
        0,
        0xc1,
        0,
        0,
        0x90,
        50,
        90,
        0,
        0x91,
        57,
        80,
        ..._delta(_q),
        0x80,
        50,
        0,
        0,
        0x81,
        57,
        0,
      ]);
      final backing = PianoArrangement(src.parts.first.score!);
      expect(backing.defaultTrack, '0-1');
      expect(backing.notes(PianoStyle.original).single.midi, 57);
      expect(backing.notes(PianoStyle.off), isEmpty);
    },
  );
  test(
    'SMF 0 reads multi-byte deltas, running note-on/off and zero velocity',
    () async {
      final input = _file([
        [
          ..._title('  低音\n声部  '),
          0, 0xf0, 3, 1, 2, 0xf7, // SysEx
          0, 0xf7, 2, 1, 2, // escaped block
          0, 0xc2, 42, // program, one data byte
          0, 0xd2, 32, 0, 42, // channel pressure and its running status
          0, 0xb2, 7, 100, // volume
          0, 0x92, 50, 96,
          0x83, 0x60, 50, 0, // one quarter, note-on with zero velocity
          0, 52, 100, // running note-on
          0x81, 0x70, 0x82, 52, 64, // eighth note, explicit off
          0, 53, 64, // stray off under running status
          ..._note(54, gap: _q ~/ 2),
        ],
      ]);
      // The last note uses a different channel in the same track.
      final file = await ScoreImport.read(input, '练习.MiDi');
      expect(file.parts.map((p) => p.key), ['midi-0-2-solo', 'midi-0-0-solo']);
      final part = file.select('midi-0-2-solo');
      expect(part.label, contains('通道 3'));
      expect(part.label, contains('低音 声部'));
      expect(part.label, contains('大提琴'));
      final score = part.score!;
      expect(score.title, '练习');
      expect(score.tempoBpm, 120);
      expect(
        score.allNotes.map((n) => (n.midi, n.startBeat, n.durationBeats)),
        [(50, 0.0, 1.0), (52, 1.0, .5)],
      );
      final last = file.parts.last.score!;
      expect(last.allNotes.first.isRest, isTrue);
      expect(last.allNotes.last.startBeat, 2);
      expect(last.allNotes.last.displayName, 'F#3');
    },
  );

  test(
    'SMF 1 conductor clock is shared but channels with the same number remain independent',
    () async {
      final bytes = _file([
        [..._title('合奏'), ..._tempo(750000), ..._meter(3, 2)],
        [..._title('旋律'), 0, 0xc0, 42, ..._note(43), ..._note(46, channel: 9)],
        [0, 0xc0, 41, ..._note(58, gap: _q ~/ 2)],
        [0, 0xb0, 11, 90], // controller-only track
      ]);
      final file = await ScoreImport.read(bytes, 'one.MID');
      expect(file.parts.map((p) => p.key), ['midi-1-0-solo', 'midi-2-0-solo']);
      expect(file.parts.first.label, contains('大提琴'));
      expect(file.parts.last.label, contains('中提琴'));
      expect(file.parts.map((p) => p.score!.allNotes.last.midi), [43, 58]);
      for (final part in file.parts) {
        expect(part.score!.title, '合奏');
        expect(part.score!.tempoBpm, 80);
        expect(part.score!.measures.single.timeSignatureNumerator, 3);
      }
      expect(() => file.select(null), throwsFormatException);
      expect(() => file.select('midi-1-9-solo'), throwsFormatException);
      final reopened = await ScoreImport.read(bytes, 'renamed.mid');
      expect(file.parts.map(file.idFor), reopened.parts.map(reopened.idFor));
      expect(file.parts.map(file.idFor).toSet(), hasLength(2));
      expect(() => file.idFor(reopened.parts.first), throwsFormatException);
    },
  );

  test(
    'Each side of a chord is selectable and a stronger later onset clips the other voice',
    () async {
      final file = await _read([
        0, 0x90, 48, 70, 0, 60, 90, // same onset
        ..._delta(_q), 48, 0, 0, 60, 0,
        0, 55, 90, // sustained middle pitch
        ..._delta(_q), 64, 90, // overlapping higher pitch
        ..._delta(_q), 55, 0, 0, 64, 0,
        ..._note(50),
      ]);
      final high = file.select('midi-0-0-high');
      final low = file.select('midi-0-0-low');
      expect(high.score!.allNotes.map((n) => n.midi), [60, 55, 64, 50]);
      expect(low.score!.allNotes.map((n) => n.midi), [48, 55, 50]);
      expect(high.score!.allNotes[1].durationBeats, 1);
      expect(low.score!.allNotes[1].durationBeats, 2);
      expect(high.notice, contains('高音'));
      expect(low.notice, contains('低音'));
      expect(file.idFor(high), isNot(file.idFor(low)));
    },
  );

  test(
    'Small release overlaps and gaps keep the attack grid and written rests',
    () async {
      final file = await _read([
        0,
        0x90,
        50,
        80,
        ..._delta(_q),
        52,
        85,
        8,
        50,
        0,
        ..._delta(_q - 8 - 10),
        52,
        0,
        10,
        55,
        86,
        ..._delta(_q),
        55,
        0,
        ..._note(57, gap: _q),
      ]);
      final score = file.select(null).score!;
      expect(score.allNotes.map((n) => n.midi), [50, 52, 55, 0, 57]);
      expect(score.allNotes.map((n) => n.startBeat), [0, 1, 2, 3, 4]);
      expect(score.allNotes.map((n) => n.durationBeats), everyElement(1));
      expect(score.allNotes[3].isRest, isTrue);
      expect(score.allNotes[3].recommendedFingering, isNull);
    },
  );

  test(
    'Changing meters cut a sustained note into ties, using the tempo and key at entry',
    () async {
      final file = await ScoreImport.read(
        _file([
          [
            ..._meter(3, 2), ..._tempo(500000),
            ..._tempo(600000, gap: _q), 0, 0xff, 0x59, 2, 255, 1, // D minor
            ..._meter(6, 3, gap: 2 * _q), ..._tempo(750000),
            ..._meter(2, 2, gap: 3 * _q),
          ],
          [..._note(58, gap: _q, duration: 7 * _q)],
        ]),
        'meters.mid',
      );
      final part = file.select(null);
      final score = part.score!;
      expect(score.tempoBpm, 100);
      expect(score.keySignature, 'D minor');
      expect(part.notice, contains('2 处变速'));
      expect(score.tempoChanges.map((p) => (p.beat, p.bpm)), [
        (0, 120),
        (1, 100),
        (3, 80),
      ]);
      expect(
        score.timeline.secondsBetween(0, 8, 100),
        closeTo(.5 + 2 * .6 + 5 * .75, 1e-8),
      );
      expect(
        score.measures.map(
          (m) => (m.timeSignatureNumerator, m.timeSignatureDenominator),
        ),
        [(3, 4), (6, 8), (2, 4)],
      );
      expect(score.measures[1].clickBeats, [3, 3.5, 4, 4.5, 5, 5.5]);
      expect(score.allNotes.map((n) => n.displayName), [
        '休止',
        'Bb3',
        'Bb3',
        'Bb3',
      ]);
      expect(score.allNotes.map((n) => n.startBeat), [0, 1, 3, 6]);
      expect(score.allNotes.map((n) => n.durationBeats), [1, 2, 3, 2]);
      expect(score.allNotes.map((n) => n.tiedFromPrevious), [
        false,
        false,
        true,
        true,
      ]);
    },
  );

  test(
    'MIDI tempos use ticks, coalesce duplicate events and stop with each line',
    () async {
      final file = await ScoreImport.read(
        _file([
          [
            ..._tempo(500000, gap: 30), // same as the default
            ..._tempo(600000, gap: 90),
            ..._tempo(750000), // same tick, last event wins
            ..._tempo(750000, gap: 120),
            ..._tempo(500000, gap: 240),
            ..._tempo(600000, gap: 480),
          ],
          _note(50, duration: 2 * _q),
          _note(55),
        ]),
        'conductor.mid',
      );
      final longer = file.parts.first.score!;
      expect(longer.tempoBpm, 120);
      expect(longer.tempoChanges.map((p) => (p.beat, p.bpm)), [
        (.25, 80),
        (1, 120),
      ]);
      expect(longer.allNotes.single.durationBeats, 2);
      expect(file.parts.last.score!.tempoChanges.map((p) => p.beat), [.25]);
      final constant = (await _read([
        ..._tempo(600000),
        ..._note(60),
        ..._tempo(750000),
      ])).parts.single;
      expect(constant.score!.tempoChanges, isEmpty);
      expect(constant.notice, isNull);
    },
  );

  test(
    'Dense or overlong tempo maps retain an otherwise playable MIDI',
    () async {
      for (final (tempo, duration, reason) in [
        (
          [
            for (var i = 0; i < 4200; i++)
              ..._tempo(i.isEven ? 600000 : 500000, gap: 1),
          ],
          4300,
          '过密',
        ),
        (_tempo(6000000, gap: _q), _q * 640, '一小时'),
      ]) {
        final part = (await ScoreImport.read(
          _file([tempo, _note(48, duration: duration)]),
          'dense.mid',
        )).parts.single;
        expect(part.score!.tempoBpm, 120);
        expect(part.score!.tempoChanges, isEmpty);
        expect(part.notice, contains(reason));
      }
    },
  );

  test(
    'A new meter partway through a bar keeps an incomplete bar and a separate repeated attack',
    () async {
      final score = (await _read([
        0,
        0x90,
        55,
        80,
        ..._meter(2, 2, gap: 5 * _q ~/ 2),
        ..._delta(_q ~/ 2),
        0x80,
        55,
        0,
        ..._note(55, duration: 3 * _q ~/ 2),
      ])).select(null).score!;
      expect(score.measures.map((m) => m.actualDurationBeats), [2.5, 2]);
      expect(score.allNotes.map((n) => n.tiedFromPrevious), [
        false,
        true,
        false,
      ]);
      expect(score.allNotes.map((n) => n.durationBeats), [2.5, .5, 1.5]);
    },
  );

  test(
    'Whole-octave shifts preserve intervals and render from C2 through C6',
    () async {
      final bank = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());
      for (final (pitches, expected) in [
        ([24, 26, 72], [36, 38, 84]),
        ([60, 85, 96], [48, 73, 84]),
        ([36, 84], [36, 84]),
        ([0, 12], [36, 48]),
        ([126, 127], [78, 79]),
      ]) {
        final part = (await _read([
          for (final p in pitches) ..._note(p),
        ])).select(null);
        expect(part.score!.allNotes.map((n) => n.midi), expected);
        if (pitches.first != expected.first) {
          expect(part.notice, contains('八度'));
        }
        final pcm = _audio(part.score!, bank);
        for (final note in part.score!.allNotes) {
          final center = ((note.startBeat + .5) * scoreSampleRate / 2).round();
          expect(
            pcm.getRange(center - 100, center + 100).any((n) => n.abs() > 100),
            isTrue,
            reason: note.displayName,
          );
          // Hand positions in the mapper currently stop at D5. The audio
          // bank also serves higher notes, for which a fingering is optional.
          final f = note.recommendedFingering;
          if (note.midi <= 74) expect(f, isNotNull, reason: note.displayName);
          if (f != null) {
            expect(f.string.openMidi + f.semitonesFromNut, note.midi);
          }
        }
      }
      // This interval fits 48 semitones in width but not by whole octaves.
      await expectLater(
        _read([..._note(35), ..._note(83)]),
        throwsFormatException,
      );
    },
  );

  test(
    'An invalid line leaves other tracks selectable but cannot receive an import id',
    () async {
      final file = await ScoreImport.read(
        _file([
          [0, 0x90, 53, 80], // no note-off
          [..._note(24), ..._note(100)], // excessive range
          _note(50),
        ]),
        'mixed.mid',
      );
      expect(file.parts, hasLength(3));
      expect(file.parts.first.error, contains('结束'));
      expect(file.parts[1].error, contains('音域'));
      expect(file.select(null).score!.allNotes.single.midi, 50);
      for (final bad in file.parts.take(2)) {
        expect(bad.score, isNull);
        expect(() => file.idFor(bad), throwsFormatException);
      }
    },
  );

  test(
    'Pitch bend warnings stay with a track and channel, excluding percussion and centered bends',
    () async {
      final file = await ScoreImport.read(
        _file([
          [
            0,
            0xe9,
            1,
            65,
            ..._note(38, channel: 9),
            0,
            0xe0,
            0,
            64,
            ..._note(50),
            0,
            0xe1,
            7,
            72,
            ..._note(55, channel: 1),
          ],
          _note(53, channel: 1),
        ]),
        'expression.mid',
      );
      expect(file.parts, hasLength(3));
      expect(file.select('midi-0-0-solo').notice, isNull);
      expect(file.select('midi-0-1-solo').notice, contains('弯音'));
      expect(file.select('midi-1-1-solo').notice, isNull);
    },
  );

  test('Extreme tempos are clamped and identified in the preview', () async {
    for (final (micros, bpm) in [(100000, 300), (12000000, 10)]) {
      final part = (await _read([
        ..._tempo(micros),
        ..._note(60),
      ])).select(null);
      expect(part.score!.tempoBpm, bpm);
      expect(part.notice, contains('$bpm BPM'));
    }
  });

  test(
    'Invalid headers, sizes, event lengths and running status fail with FormatException',
    () async {
      final note = _note(50);
      final valid = _file([note]);
      final malformed = <String, Uint8List>{
        'wrong magic': Uint8List.fromList(valid)..[0] = 0,
        'header too short': Uint8List.fromList(valid)..[7] = 4,
        'truncated track': Uint8List.sublistView(valid, 0, valid.length - 1),
        'track size overflow': Uint8List.fromList(valid)..[18] = 255,
        'unsupported type': _file([note], format: 2),
        'type 0 with two tracks': _file([note, note], format: 0),
        'no tracks': _file([]),
        'no PPQ': _file([note], ppq: 0),
        'SMPTE': _file([note], ppq: 0xe728),
        'missing track': _file([note], format: 1, count: 2),
        'five-byte delta': _file([
          [128, 128, 128, 128, 0, ...note],
        ]),
        'no running status': _file([
          [0, 60, 88, ...note],
        ]),
        'data with high bit': _file([
          [0, 0x90, 60, 145, ...note],
        ]),
        'corrupt meta length': _file([
          [0, 0xff, 3, 127, ...note],
        ]),
        'zero tempo': _file([
          [..._tempo(0), ...note],
        ]),
        'meter numerator': _file([
          [..._meter(0, 2), ...note],
        ]),
        'meter denominator': _file([
          [..._meter(4, 6), ...note],
        ]),
        'non-empty end marker': _file([
          [...note, 0, 0xff, 47, 1, 0],
        ]),
        'bad system status': _file([
          [0, 0xf4, ...note],
        ]),
        'metadata interrupts status': _file([
          [0, 0x90, 60, 88, ..._title('M'), 0, 60, 0, ...note],
        ]),
        'SysEx interrupts status': _file([
          [0, 0x90, 60, 88, 0, 0xf0, 1, 0xf7, 0, 60, 0, ...note],
        ]),
      };
      for (final row in malformed.entries) {
        expect(
          () => MidiParser.parse(row.value, 'bad.mid'),
          throwsFormatException,
          reason: row.key,
        );
      }
      await expectLater(
        ScoreImport.read(valid, 'notes.mp3'),
        throwsFormatException,
      );
      await expectLater(
        ScoreImport.read(Uint8List(0), 'empty.mid'),
        throwsFormatException,
      );
      await expectLater(_read(_note(40, channel: 9)), throwsFormatException);
      await expectLater(_read([0, 0x90, 60, 88]), throwsFormatException);
      await expectLater(_read([0, 0xb0, 1, 5]), throwsFormatException);
    },
  );

  test(
    'Reject sub-sample note, rest, or tie fragment before rendering',
    () async {
      const division = 32767;
      for (final note in [
        _note(52, duration: 1),
        _note(52, gap: 1),
        _note(52, duration: division * 4 + 1),
      ]) {
        final input = _file([
          [..._tempo(200000), ...note],
        ], ppq: division);
        await expectLater(
          ScoreImport.read(input, 'small.mid'),
          throwsA(
            isA<FormatException>().having(
              (e) => e.message,
              'reason',
              contains('过短'),
            ),
          ),
        );
      }
    },
  );

  test(
    'Preview limits apply to file size, counts, duration and expanded silences',
    () async {
      await expectLater(
        ScoreImport.read(Uint8List(ScoreImport.maxBytes + 1), 'large.mid'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'reason',
            contains('12 MB'),
          ),
        ),
      );
      final tooLong = throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'reason',
          contains('太长'),
        ),
      );
      await expectLater(
        ScoreImport.read(_file([], format: 1, count: 257), 'many.mid'),
        tooLong,
      );
      await expectLater(_read(_note(60, duration: 7201 * _q)), tooLong);
      await expectLater(
        _read([..._meter(1, 5), ..._note(52, duration: _q * 513)]),
        tooLong,
      );
      // 4,000 bars of rest per line fit the line budget. Their combined
      // expansion must fail even though the source contains just 16 notes.
      final sparse = _file([
        [..._meter(1, 5)],
        for (var t = 0; t < 16; t++)
          _note(48, gap: _q * 500, duration: _q ~/ 8),
      ]);
      await expectLater(ScoreImport.read(sparse, 'sparse.mid'), tooLong);
      // These exceed the worker threshold and exercise error propagation
      // across the same isolate boundary as a larger real import.
      await expectLater(
        _read([
          for (var n = 0; n < 50001; n++) ...[0, 0x90, 60, 88],
        ]),
        tooLong,
      );
      await expectLater(
        _read([
          for (var n = 0; n < 250000; n++) ...[0, 0xc0, 42],
          ..._note(50),
        ]),
        tooLong,
      );
    },
  );

  test(
    'Large valid previews can return multiple parts from the parser isolate',
    () async {
      final bytes = _file([
        [
          for (int i = 0; i < 6000; i++) ...[0, 0xb0, 1, 65],
          ..._note(60),
        ],
        _note(65, channel: 1),
      ]);
      expect(bytes.length, greaterThan(16384));
      final file = await ScoreImport.read(bytes, 'worker.mid');
      expect(file.parts.map((p) => p.score!.allNotes.single.midi), [60, 65]);
      expect(file.idFor(file.select('midi-1-1-solo')), startsWith('import_'));
    },
  );

  test(
    'Real cello PCM is identical across ties, but deliberate repeated notes attack again',
    () async {
      final bank = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());
      Future<MusicalScore> line(int meter, List<int> notes) async =>
          (await _read([..._meter(meter, 2), ...notes])).select(null).score!;
      final held = _note(55, gap: _q, duration: 7 * _q);
      final split = await line(3, held);
      final whole = await line(8, held);
      final struck = await line(3, [
        ..._note(55, gap: _q, duration: 2 * _q),
        ..._note(55, duration: 3 * _q),
        ..._note(55, duration: 2 * _q),
      ]);
      expect(split.allNotes.map((n) => n.tiedFromPrevious), [
        false,
        false,
        true,
        true,
      ]);
      expect(struck.allNotes.every((n) => !n.tiedFromPrevious), isTrue);
      for (final expressive in [false, true]) {
        final pcm = _audio(split, bank, expressive: expressive);
        final reference = _audio(whole, bank, expressive: expressive);
        expect(listEquals(pcm, reference), isTrue);
        expect(
          listEquals(pcm, _audio(struck, bank, expressive: expressive)),
          isFalse,
        );
        const beat = scoreSampleRate ~/ 2; // 120 BPM
        expect(pcm.length, 8 * beat);
        expect(pcm.take(beat).every((sample) => sample == 0), isTrue);
        for (final barline in [3 * beat, 6 * beat]) {
          expect(
            pcm
                .getRange(barline - 100, barline + 100)
                .any((v) => v.abs() > 150),
            isTrue,
          );
        }
        // A selection that starts on the continuation must still attack.
        final middle = _audio(
          split,
          bank,
          start: 2,
          end: 2,
          expressive: expressive,
        );
        expect(middle.length, 3 * beat);
        expect(middle.take(beat ~/ 4).any((v) => v.abs() > 150), isTrue);
      }
    },
  );
}
