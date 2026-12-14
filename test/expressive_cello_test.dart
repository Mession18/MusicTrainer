import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/score/companion_scores.dart';
import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/sample_scores.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';

const _rate = scoreSampleRate;
final _bank = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());

Int16List _render(MusicalScore score, {bool natural = true, int? end}) {
  final wave = ScoreWave(
    score: score,
    cello: _bank,
    tempoBpm: score.tempoBpm,
    includeMelody: true,
    includeMetronome: false,
    expressive: natural,
    endIndex: end,
    loop: true,
  );
  final bytes = BytesBuilder(copy: false);
  wave.chunks().forEach(bytes.add);
  return Int16List.sublistView(bytes.takeBytes(), 44);
}

double _rms(Int16List pcm, double at, double seconds) {
  final first = (at * _rate).round(), last = ((at + seconds) * _rate).round();
  double power = 0;
  for (int i = first; i < last; i++) {
    power += pcm[i] * pcm[i];
  }
  return math.sqrt(power / (last - first));
}

// Use one open string so vibrato and changes in register do not obscure
// differences in dynamics. Every even beat uses the same sampled take.
MusicalScore _line({int? highAt}) => MusicalScore(
  id: 'import_line',
  title: 'D',
  composer: '',
  tempoBpm: 96,
  measures: [
    for (int bar = 0; bar < 8; bar++)
      ScoreMeasure(
        number: bar + 1,
        notes: [
          for (int i = bar * 4; i < bar * 4 + 4; i++)
            ScoreNote(
              id: i,
              midi: i == highAt ? 62 : 50,
              noteName: 'D',
              octave: i == highAt ? 4 : 3,
              durationBeats: 1,
              startBeat: i.toDouble(),
              measureNumber: bar + 1,
            ),
        ],
      ),
  ],
);

void main() {
  double level(Int16List pcm, int beat) => _rms(pcm, beat * .625 + .16, .25);

  test(
    'Imported phrases build and relax over four bars, steady mode stays level',
    () {
      final line = _line(),
          demo = _render(line),
          steady = _render(line, natural: false);
      expect(demo.length, 20 * _rate);
      expect(steady.length, demo.length);
      for (final offset in [0, 16]) {
        final levels = [
          for (int i = 0; i < 16; i += 2) level(demo, offset + i),
        ];
        for (int i = 1; i < levels.length; i++) {
          expect(
            levels[i],
            i <= 4 ? greaterThan(levels[i - 1]) : lessThan(levels[i - 1]),
          );
        }
        expect(
          levels[4],
          greaterThan(1.35 * math.max(levels.first, levels.last)),
        );
        expect(
          level(steady, offset + 8) / level(steady, offset),
          closeTo(1, .001),
        );
      }
    },
  );

  test('Moving the highest note shifts the crescendo in the same phrase', () {
    final early = _render(_line(highAt: 1)), late = _render(_line(highAt: 15));
    expect(level(early, 4), greaterThan(level(late, 4) * 1.15));
    expect(level(late, 12), greaterThan(level(early, 12) * 1.15));
    // The following phrase has its own contour.
    expect(level(early, 24), closeTo(level(late, 24), 1));
  });

  test('The Swan follows the three-bar lesson even when heard in full', () {
    final score = SampleScores.theSwanTheme;
    final phrase = PhrasePlan.forScore(score)!.phrases.first;
    expect(phrase.lastBar, 3);
    final whole = _render(score), excerpt = _render(score, end: phrase.end);
    // The last bow releases differently at an A–B cut. The lead-in to it
    // should sound identical, through the B–D slur in measure two.
    final through = (6 * 60 / score.tempoBpm * _rate).round();
    expect(
      listEquals(whole.sublist(0, through), excerpt.sublist(0, through)),
      isTrue,
    );
    expect(excerpt.length, (9 * 60 / score.tempoBpm * _rate).round());
    expect(excerpt.last, 0);
  });

  test(
    'A tie through a tempo change keeps one contour and rests clear the room',
    () {
      ScoreNote note(
        int at,
        int length, {
        bool tied = false,
        bool rest = false,
      }) => ScoreNote(
        id: at,
        midi: rest ? 0 : 50,
        noteName: rest ? 'R' : 'D',
        octave: 3,
        startBeat: at.toDouble(),
        durationBeats: length.toDouble(),
        measureNumber: 1,
        tiedFromPrevious: tied,
        isRest: rest,
      );
      Int16List play(bool split) => _render(
        MusicalScore(
          id: 'import_tie',
          title: '',
          composer: '',
          tempoBpm: 120,
          tempoChanges: const [TempoChange(1, 60)],
          measures: [
            ScoreMeasure(
              number: 1,
              notes: [
                if (split) ...[
                  note(0, 1),
                  note(1, 1, tied: true),
                ] else
                  note(0, 2),
                note(2, 1, rest: true),
                note(3, 1),
              ],
            ),
          ],
        ),
      );
      final single = play(false), tied = play(true);
      const cut = _rate * 3 ~/ 2;
      expect(tied.length, _rate * 7 ~/ 2);
      expect(listEquals(tied.sublist(0, cut), single.sublist(0, cut)), isTrue);
      expect(_rms(tied, 1.5, 1), 0);
      expect(_rms(tied, 2.6, .5), greaterThan(1000));
      expect(tied.last, 0);
    },
  );

  test('The two slur fades have complementary power across PCM blocks', () {
    // Isolate the two gains by applying them separately to the same
    // recording, then comparing their squared samples to a dry copy.
    for (final size in [617, 970, 220]) {
      Float32List take({bool enter = false, bool leave = false}) {
        final voice = _bank.stroke(
          frequency: 146.83,
          rate: _rate,
          frames: size,
          variant: 0,
          attack: enter ? size : 0,
          release: leave ? size : 0,
          gain: 1,
        );
        final output = Float32List(size);
        for (int i = 0; i < size; i += 113) {
          final block = Float32List.sublistView(
            output,
            i,
            math.min(i + 113, size),
          );
          voice.mix(block, 0, carryIn: enter, carryOut: leave);
        }
        return output;
      }

      final dry = take(), a = take(enter: true), b = take(leave: true);
      expect(a.first, 0);
      expect(b.last, 0);
      for (int i = 0; i < size; i++) {
        expect(a[i] * a[i] + b[i] * b[i], closeTo(dry[i] * dry[i], 1e-7));
      }
    }
  });

  test(
    'Fast printed slurs retain energy through finger and string changes',
    () {
      final score = CompanionScores.all.firstWhere((s) => s.id == 'cp_six');
      final marks = PhrasePlan.forScore(score)!.marks;
      final pcm = _render(score);
      final ratios = <double>[];
      for (final (i, note) in score.allNotes.indexed) {
        if (marks[i] != BowMark.carry) continue;
        final t = note.startBeat * 60 / score.tempoBpm;
        final before = _rms(pcm, t - .05, .05),
            after = _rms(pcm, t + .075, .05);
        final softest = [
          for (int ms = 0; ms < 70; ms += 5) _rms(pcm, t + ms / 1000, .015),
        ].reduce(math.min);
        ratios.add(softest / ((before + after) * .5));
      }
      ratios.sort();
      expect(ratios, hasLength(24));
      expect(ratios.first, greaterThan(.65));
      expect(ratios[ratios.length ~/ 2], greaterThan(.78));
      expect(pcm.map((s) => s.abs()).reduce(math.max), lessThan(28000));
    },
  );
}
