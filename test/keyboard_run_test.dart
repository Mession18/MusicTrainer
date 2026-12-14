import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/instruments/keyboard_progress.dart';
import 'package:cello_practice/core/instruments/keyboard_study.dart';
import 'package:cello_practice/core/instruments/lessons.dart';
import 'package:cello_practice/core/score/piano_part.dart';
import 'package:cello_practice/core/score/score_import.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter_test/flutter_test.dart';

MusicalScore _score({List<TempoChange> speeds = const []}) {
  ScoreNote note(
    int i,
    int midi,
    double duration,
    double at, {
    bool tie = false,
  }) => ScoreNote(
    id: i,
    midi: midi,
    noteName: midi == 60 ? 'C' : 'D',
    octave: 4,
    celloFingering: false,
    measureNumber: at < 4 ? 1 : 2,
    startBeat: at,
    durationBeats: duration,
    tiedFromPrevious: tie,
  );
  return MusicalScore(
    id: 'duo',
    title: 'Duo',
    composer: '',
    instrument: Instrument.piano,
    tempoBpm: 60,
    tempoChanges: speeds,
    measures: [
      ScoreMeasure(number: 1, notes: [note(0, 62, 3, 0), note(1, 60, 1, 3)]),
      ScoreMeasure(
        number: 2,
        notes: [note(2, 60, 2, 4, tie: true), note(3, 62, 2, 6)],
      ),
    ],
  );
}

/// Two physical tracks at 96 ticks per beat. Track one needs an octave
/// reduction for the melody, while its raw keyboard chords must not move.
Uint8List _twoTracks() {
  List<int> track(List<int> events) => [
    ...ascii.encode('MTrk'),
    0,
    0,
    0,
    events.length + 4,
    ...events,
    0,
    255,
    47,
    0,
  ];
  return Uint8List.fromList([
    ...ascii.encode('MThd'),
    0,
    0,
    0,
    6,
    0,
    1,
    0,
    2,
    0,
    96,
    ...track([
      0,
      0xc0,
      0,
      0,
      0xb0,
      64,
      127,
      0,
      0x90,
      84,
      72,
      0,
      0x90,
      91,
      96,
      96,
      0x80,
      84,
      0,
      0,
      0x80,
      91,
      0,
      96,
      0xb0,
      64,
      0,
      0,
      0x90,
      86,
      70,
      0,
      0x90,
      93,
      88,
      96,
      0x80,
      86,
      0,
      0,
      0x80,
      93,
      0,
    ]),
    ...track([
      0,
      0xc1,
      0,
      0,
      0x91,
      48,
      71,
      96,
      0x81,
      48,
      0,
      96,
      0x91,
      50,
      72,
      96,
      0x81,
      50,
      0,
    ]),
  ]);
}

void main() {
  final catalog = studioLessons(Instrument.piano);
  final chords = KeyboardStudy.chords();
  final scale = KeyboardStudy.lesson(catalog[8], catalog[9]);

  test(
    'reversing lesson entry preserves hand-specific keys, fingers, ID and beat',
    () {
      final reverse = KeyboardStudy.lesson(catalog[9], catalog[8]);
      expect(reverse.id, scale.id);
      expect(scale.attacks, hasLength(15));
      expect(scale.attacks.first.fingers, {60: '右1', 48: '左5'});
      expect(scale.attacks[3].fingers, {65: '右1', 53: '左2'});
      expect(scale.attacks[7].fingers, {72: '右5', 60: '左1'});
      expect([scale.low, scale.high], [48, 72]);
      for (final (i, onset) in scale.attacks.indexed) {
        expect(onset.keys, reverse.attacks[i].keys);
        expect(onset.fingers, reverse.attacks[i].fingers);
        expect(onset.beat, i.toDouble());
      }
      final solo = KeyboardStudy.lesson(catalog[9]);
      expect(solo.id, isNot(scale.id));
      expect(solo.attacks.first.fingers, {48: '左5'});
    },
  );

  test('a sustained finger adds no attack while the other hand plays', () {
    final lines = KeyboardStudy.lesson(catalog[12], catalog[13]);
    expect(lines.attacks.first.keys, {64, 48});
    expect(lines.attacks[1].beat, 1);
    expect(lines.attacks[1].keys, {52});
    expect(lines.attacks[1].fingers, {52: '左3'});
    expect(lines.attacks[2].keys, {67, 55});
  });

  test('offbeat hand entry keeps the beat clear of held notes', () {
    final study = KeyboardStudy.lesson(catalog[26], catalog[27]);
    final bar = study.attacks.where((a) => a.bar == 5).toList();
    expect(bar.map((a) => a.beat), [16, 16.5, 17, 17.5, 18, 19]);
    expect(bar.map((a) => a.fingers), [
      {71: '右3'},
      {55: '左5'},
      {74: '右5'},
      {59: '左3'},
      {71: '右3', 62: '左1'},
      {67: '右1'},
    ]);
  });

  test(
    'all two-hand lessons and chord sets are completable in step and timed mode',
    () {
      final duos = [
        for (final l in catalog.where((l) => !l.leftHand))
          KeyboardStudy.lesson(
            l,
            catalog.singleWhere((p) => p.score.id == l.partnerId),
          ),
      ];
      expect(duos, hasLength(18));
      expect(chords, hasLength(greaterThanOrEqualTo(5)));
      for (final study in [...duos, ...chords]) {
        for (final timed in [false, true]) {
          final run = KeyboardRun(study, timed: timed);
          for (final (i, chord) in study.attacks.indexed) {
            final keys = chord.keys.toList();
            expect(run.index, i);
            expect(run.current, chord);
            for (final (j, pitch) in keys.indexed) {
              expect(
                run.press(pitch, pitch, run.times[i]),
                j == keys.length - 1,
              );
            }
            for (final key in keys) {
              run.release(key);
            }
          }
          expect(run.done, isTrue);
          expect(run.current, isNull);
          expect(run.accuracy, 100);
          expect(run.clean, study.attacks.length);
          expect(run.reviewBar, isNull);
          expect(run.press(1, 60, 1000), isFalse);
        }
      }
    },
  );

  test(
    'an incomplete chord or a retained common key cannot advance a second time',
    () {
      final run = KeyboardRun(chords[1]);
      expect(run.current!.keys, {60, 64, 67});
      expect(run.press(1, 60, 10), isFalse);
      expect(run.press(1, 64, 20), isFalse);
      expect(run.press(2, 64, 25), isFalse);
      run.release(1);
      expect(run.press(3, 67, 35), isFalse);
      expect(run.struck, {64, 67});
      expect(run.press(1, 60, 45), isTrue);
      expect(run.current!.keys, {60, 63, 67});
      run.release(2);
      expect(run.press(2, 63, 50), isFalse);
      expect(run.struck, {63});
      expect(run.press(4, 60, 60), isFalse);
      run.release(1);
      expect(run.press(1, 60, 70), isFalse);
      expect(run.struck, {63});
      run.release(4);
      run.release(1);
      run.release(3);
      expect(run.press(1, 60, 80), isFalse);
      expect(run.press(3, 67, 90), isTrue);
      expect(run.clean, 2);
      run.clear();
      expect(run.held, isEmpty);
      expect(run.struck, isEmpty);
      expect(run.index, 2);
    },
  );

  test(
    'wrong-key retries are recorded once and the corrected chord stays in review',
    () {
      final pair = chords.first.onlyBar(1);
      final run = KeyboardRun(pair);
      for (final pitch in [61, 61, 66]) {
        expect(run.press(1, pitch, 10), isFalse);
        run.release(1);
      }
      expect(run.wrong, {
        0: {61, 66},
      });
      expect(run.index, 0);
      for (final attack in pair.attacks) {
        for (final key in attack.keys) {
          run.press(key, key, 20);
        }
        run.clear();
      }
      expect(run.hits, {0, 1});
      expect(run.mistakes, {0});
      expect(run.clean, 1);
      expect(run.accuracy, 50);
      expect(run.reviewBar, 1);
    },
  );

  test(
    'a repeated pitch needs release even when it appears on a second MIDI channel',
    () {
      final run = KeyboardRun(
        KeyboardStudy.fromNotes('repeat', 'Repeat', '', _score(), const [
          PianoNote(60, 0, 1),
          PianoNote(60, 0, .5),
          PianoNote(60, 1, 1),
        ]),
      );
      expect(run.requiredKeys, 1);
      expect(run.press((0, 60), 60, 0), isTrue);
      expect(run.press((1, 60), 60, 5), isFalse);
      expect(run.done, isFalse);
      run.release((0, 60));
      expect(run.held, {60});
      run.release((1, 60));
      expect(run.press((0, 60), 60, 1000), isTrue);
      expect(run.done, isTrue);
    },
  );

  test(
    'a timed chord outside the spread limit is not clean; incomplete attacks expire',
    () {
      final run = KeyboardRun(chords.first.onlyBar(1), timed: true);
      expect(run.press(1, 60, 0), isFalse);
      expect(run.press(2, 64, 126), isTrue);
      expect(run.offsets, {0: 63});
      expect(run.mistakes, {0});
      run.clear();
      expect(run.press(1, 62, 2000), isFalse);
      run.advance(2176);
      expect(run.missed, {1});
      expect(run.struck, isEmpty);
      expect(run.hits, {0});
      expect(run.clean, 0);
      expect(run.done, isTrue);
      run.end();
      expect(run.held, isEmpty);
    },
  );

  test(
    'timing ignores count-in errors, catches early strikes and selects the weakest bar',
    () {
      final run = KeyboardRun(chords.first, timed: true);
      expect(run.press(1, 61, -500), isFalse);
      run.release(1);
      expect(run.mistakes, isEmpty);
      for (final i in [0, 1, 4, 5, 6, 7]) {
        if (i == 1) {
          expect(run.press(1, 62, 1200), isFalse);
          run.release(1);
        }
        for (final key in chords.first.attacks[i].keys) {
          run.press(key, key, run.times[i] - 40);
        }
        run.clear();
      }
      run.end();
      expect(run.missed, {2, 3});
      expect(run.mistakes, {1});
      expect(run.offsets[1], -40);
      expect(run.reviewBar, 2);
      final retry = KeyboardRun(run.study.onlyBar(run.reviewBar!), timed: true);
      expect(retry.times, [0, 2000]);
      expect(retry.study.range, (1, 1));
      expect(retry.study.from, 4);
      expect(retry.study.until, 8);
      expect(retry.wrong, isEmpty);
      expect(retry.hits, isEmpty);
      retry.end();
      expect(retry.missed, {0, 1});
      expect(retry.done, isTrue);
    },
  );

  test(
    'an imported single-line tie spans the bar without restriking or losing the leading delay',
    () {
      final line = KeyboardStudy.imported(_score()).single;
      expect(line.track, hasLength(3));
      expect(line.track[1].durationBeats, 3);
      expect(line.attacks.map((a) => a.beat), [0, 3, 6]);
      final section = line.onlyBar(2);
      expect(section.range, (2, 3));
      expect(section.attacks.single.keys, {62});
      expect(KeyboardRun(section, timed: true).times, [2000]);
      expect(() => line.onlyBar(3), throwsArgumentError);
    },
  );

  test(
    'clock respects accelerando, explicit resets, practice speed and a bar cut',
    () {
      final s = _score(
        speeds: const [
          TempoChange(4, 120, rampStartBeat: 0),
          TempoChange(6, 60),
        ],
      );
      final study = KeyboardStudy.fromNotes('clock', 'Clock', '', s, [
        for (int i = 0; i < 8; i++) PianoNote(60, i.toDouble(), 1),
      ]);
      for (final bpm in [30.0, 60.0, 90.0, 120.0]) {
        final run = KeyboardRun(study, timed: true, speed: bpm);
        for (int i = 0; i < 8; i++) {
          final seconds = i <= 4
              ? 4 * math.log(1 + i / 4)
              : 4 * math.log(2) + math.min(2, i - 4) / 2 + math.max(0, i - 6);
          expect(run.times[i], closeTo(seconds * 60000 / bpm, .51));
        }
        final retry = KeyboardRun(study.onlyBar(2), timed: true, speed: bpm);
        expect(retry.times, [
          for (final ms in [0, 500, 1000, 2000]) (ms * 60 / bpm).round(),
        ]);
      }
    },
  );

  test(
    'a real MIDI import keeps transposed melody and polyphonic original as separate choices',
    () async {
      final source = await ScoreImport.read(
        _twoTracks(),
        'duo.mid',
        instrument: Instrument.piano,
      );
      final score = source.parts
          .firstWhere((p) => p.label.contains('取高音'))
          .score!;
      final choices = KeyboardStudy.imported(score);
      expect(choices.map((s) => s.id).toSet(), hasLength(3));
      expect(choices.first.attacks.map((a) => a.keys.single), [79, 81]);
      final raw = choices.singleWhere((s) => s.attacks.first.keys.length == 2);
      expect(raw.attacks.map((a) => a.keys), [
        {84, 91},
        {86, 93},
      ]);
      expect(raw.attacks.map((a) => a.beat), [0, 2]);
      expect(
        raw.track.firstWhere((n) => n.midi == 91).velocity,
        closeTo(96 / 127, 1e-6),
      );
      expect(raw.track.firstWhere((n) => n.midi == 91).durationBeats, 2);
      expect(choices.last.attacks.map((a) => a.keys.single), [48, 50]);
      expect(KeyboardRun(raw, timed: true).times, [0, 1000]);
    },
  );

  test(
    'only full attempts count, with separate last and best results by input mode',
    () async {
      final dir = await Directory.systemTemp.createTemp('keyboard-takes-');
      addTearDown(() => dir.delete(recursive: true));
      final progress = KeyboardProgress(directory: dir);
      final study = chords.first;
      KeyboardRun play(
        KeyboardStudy study, {
        bool timed = false,
        int? wrongAt,
      }) {
        final run = KeyboardRun(study, timed: timed);
        for (final (i, chord) in study.attacks.indexed) {
          if (i == wrongAt) {
            run.press(1, 66, run.times[i]);
            run.release(1);
          }
          for (final key in chord.keys) {
            run.press(key, key, run.times[i]);
          }
          run.clear();
        }
        return run;
      }

      await progress.finish(KeyboardRun(study, timed: true)..end());
      await progress.finish(KeyboardRun(study)..press(1, 60, 0));
      expect(progress.total, 0);
      await progress.finish(play(study));
      await progress.finish(play(study, wrongAt: 4));
      await progress.finish(play(study, timed: true, wrongAt: 1));
      await progress.finish(play(study.onlyBar(3)));
      final restored = KeyboardProgress(directory: dir);
      await restored.initialize();
      expect(restored.total, 3);
      expect(restored.passed, 1);
      expect(restored.result(study.id), (
        attempts: 2,
        best: 100,
        last: 88,
        reviewBar: 3,
      ));
      expect(restored.result(study.id, timed: true), (
        attempts: 1,
        best: 88,
        last: 88,
        reviewBar: 1,
      ));
      expect(restored.result(chords.last.id), isNull);
    },
  );

  test('timing trend needs three clean groups and excludes spread chords', () {
    final run = KeyboardRun(chords.first, timed: true);
    void play(int delta, {int spread = 0}) {
      final start = run.times[run.index] + delta;
      final pair = run.current!.keys;
      run.press(1, pair.first, start);
      run.press(2, pair.last, start + spread);
      run.clear();
    }

    play(100);
    play(-60);
    play(-100, spread: 135);
    expect(run.timing, isNull);
    play(-61);
    play(60);
    expect(run.timing, (early: 1, centered: 2, late: 1));
    expect(KeyboardRun(chords.first).timing, isNull);
  });

  test('a partial chord is input even when no onset was completed', () {
    final run = KeyboardRun(chords.first, timed: true);
    expect(run.receivedInput, isFalse);
    run.press(1, 60, 0);
    run.end();
    expect(run.hits, isEmpty);
    expect(run.receivedInput, isTrue);
    expect(run.missed, contains(0));
  });

  test(
    'damaged progress is preserved while new results are available in memory',
    () async {
      final dir = await Directory.systemTemp.createTemp('keyboard-unreadable-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/keyboard-v1.json');
      await file.writeAsString('{"interrupted":');
      final progress = KeyboardProgress(directory: dir);
      await progress.initialize();
      expect(progress.temporary, isTrue);
      final run = KeyboardRun(chords.first, timed: true);
      run.press(1, 61, 0);
      run.end();
      await progress.finish(run);
      expect(progress.total, 1);
      expect(await file.readAsString(), '{"interrupted":');
    },
  );
}
