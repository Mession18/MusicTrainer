import 'package:cello_practice/core/cello/cello_constants.dart';
import 'package:cello_practice/core/score/companion_scores.dart';
import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/core/score/study_books.dart';
import 'package:cello_practice/core/score/study_scores.dart';
import 'package:flutter_test/flutter_test.dart';

const down = BowMark.down, up = BowMark.up, slur = BowMark.carry;
final _scores = {
  for (final s in [...CompanionScores.all, ...StudyScores.all]) s.id: s,
};

extension on MusicalScore {
  PhrasePlan get plan => PhrasePlan.forScore(this)!;
  List<ScoreNote> bar(int number) => measures[number - 1].notes;
  Iterable<int> pitches(int number) => bar(number).map((n) => n.midi);
  Iterable<int> fingers(int number) =>
      bar(number).map((n) => n.recommendedFingering!.finger.number);
  Iterable<String> strings(int number) =>
      bar(number).map((n) => n.recommendedFingering!.string.openNoteName);
  Iterable<BowMark> bows(int number) =>
      plan.marks.skip(bar(number).first.id - 1).take(bar(number).length);
}

void main() {
  test(
    'Every upper volume phrase starts on a stroke and shifts between bows',
    () {
      var pitches = 0, rests = 0;
      for (final b in studyBooks.skip(7)) {
        for (final p in b.pieces) {
          final s = _scores[p.scores.single]!;
          final plan = s.plan;
          expect(plan.phrases.length, s.id == 'cp_bb_rondo' ? 6 : 4);
          for (final phrase in plan.phrases) {
            expect(
              (phrase.firstBar, phrase.lastBar),
              (phrase.number * 2 - 1, phrase.number * 2),
            );
            expect(plan.marks[phrase.start], anyOf(down, up));
          }
          for (final (i, n) in s.allNotes.indexed) {
            if (n.isRest) {
              rests++;
              continue;
            }
            pitches++;
            final f = n.recommendedFingering!;
            expect(f.string.openMidi + f.semitonesFromNut, n.midi);
            if (plan.marks[i] != slur) continue;
            final prev = s.allNotes[i - 1].recommendedFingering!;
            final where = '${s.id} bar ${n.measureNumber} index $i';
            expect(
              (prev.string.index - f.string.index).abs(),
              lessThanOrEqualTo(1),
              reason: where,
            );
            if (prev.finger != CelloFinger.open &&
                f.finger != CelloFinger.open) {
              expect(prev.position, f.position, reason: where);
            }
          }
        }
      }
      expect((pitches, rests), (364, 2));
    },
  );

  test(
    'Book eight compares a repeated motif at the same pulse with different strokes',
    () {
      final s = _scores['study_sonata_g']!;
      for (int i = 1; i <= 3; i++) {
        expect(s.pitches(i + 4).take(4), s.pitches(i));
        expect(s.bows(i), [down, slur, up, slur]);
        expect(s.bows(i + 4), [down, up, down, up, down, up, down, up]);
        expect(s.bar(i + 4)[4].startBeat - s.bar(i + 4).first.startBeat, 2);
      }
      final d = _scores['cp_drive']!;
      expect(d.pitches(2), d.pitches(5));
      expect(d.bows(2), d.bows(5));
      expect(d.fingers(3), [-1, 1, 2, -1, 1, 2, 3, 1]);
      expect(d.strings(3), everyElement('D3'));
      expect(d.bows(3), [down, slur, slur, slur, up, slur, slur, slur]);
      expect(d.pitches(6).take(4), [62, 60, 59, 62]);
      expect(d.strings(7).skip(4), everyElement('D3'));
      expect(d.fingers(7).skip(4), [4, 2, 1, 4]);
    },
  );

  test(
    'Elegy octave answer, held rests and scherzo short strokes match the cues',
    () {
      final e = _scores['cp_elegy']!;
      for (final bar in [1, 2]) {
        expect(e.pitches(bar + 4), e.pitches(bar).map((n) => n + 12));
      }
      expect(e.bows(4), [down, BowMark.rest]);
      expect(e.bar(4).last.durationBeats, 1);
      expect(e.fingers(6), [2, 1, 3, 1]);
      expect(e.bows(6), [down, slur, up, slur]);
      final s = _scores['study_spark']!;
      expect(s.plan.marks, isNot(contains(slur)));
      expect(s.fingers(2).skip(1), [1, 4, 3, 4]);
      expect(s.strings(3).skip(2), ['D3', 'A3', 'D3']);
      expect(s.fingers(3).skip(2), [4, 2, 4]);
      expect(s.fingers(5), [1, 4, 3, 1, 2]);
    },
  );

  test(
    'Book nine isolates three Cs and compares one G on different strings',
    () {
      final a = _scores['cp_c_concerto']!;
      expect(a.pitches(5), [48, 55, 60, 64, 67, 72, 67, 64]);
      expect(a.bows(5), [down, slur, up, slur, down, slur, up, slur]);
      expect(a.fingers(5).skip(4), [3, 2, 3, 1]);
      expect(a.strings(5).skip(4), ['D3', 'A3', 'D3', 'D3']);
      final b = _scores['cp_c_cantabile']!;
      expect(b.pitches(1).last, b.pitches(2).elementAt(1));
      expect(b.strings(1).last, 'A3');
      expect(b.strings(2).elementAt(1), 'D3');
      expect(b.fingers(2), [-1, 3, 2]);
      expect(b.bar(2).first.durationBeats, 1.5);
      expect(b.bar(5).first.durationBeats, 2);
      expect(b.fingers(5), [-1, 1]);
      expect(b.bows(7), [down, up, slur]);
    },
  );

  test('Fast finale keeps four sixteenths per beat through bow changes', () {
    final s = _scores['study_finale']!;
    expect(s.strings(1).take(4), ['G2', 'D3', 'A3', 'D3']);
    expect(s.bows(1), [down, slur, slur, slur, up, slur, slur, slur]);
    expect(s.fingers(5).take(4), [4, 4, 2, 4]);
    expect(s.bows(5), [down, slur, up, slur, down, up, down, up]);
    for (final i in [1, 2, 3, 5, 6]) {
      expect(s.bar(i)[4].startBeat - s.bar(i).first.startBeat, 1);
    }
    expect(
      s
          .bar(6)
          .where((n) => n.midi != 50)
          .map((n) => n.recommendedFingering!.position),
      everyElement(CelloPosition.fourth),
    );
  });

  test(
    'Book ten changes the top of the arpeggio and the direction of the dotted rhythm',
    () {
      final s = _scores['cp_bb_concerto']!;
      for (final bar in [1, 2, 3]) {
        expect(s.bar(bar)[1].midi - s.bar(bar).first.midi, 12);
        expect(s.bows(bar), [down, up, down, up]);
      }
      expect(s.fingers(5), [4, 1, 2, 1, -1, 2, 1, 4]);
      expect(s.fingers(6), [4, 1, 3, 2, 1, 3, 1, 4]);
      expect(s.bows(6), [down, up, down, slur, up, slur, down, up]);
      final a = _scores['study_adagio']!;
      for (final bar in [2, 6]) {
        expect(a.bar(bar).map((n) => n.durationBeats), [1.5, .5, 1]);
        expect(a.bows(bar).elementAt(1), slur);
        expect(a.bar(bar).last.midi, 62);
      }
      expect(a.fingers(2), [1, 3, 1]);
      expect(a.fingers(6), [4, 2, 1]);
      expect(a.pitches(8).single, a.pitches(1).first);
    },
  );

  test('Rondo reuses both bars of the theme, but changes the cadence', () {
    final s = _scores['cp_bb_rondo']!;
    for (final bar in [1, 2]) {
      expect(s.pitches(bar + 8), s.pitches(bar));
      expect(s.fingers(bar + 8), s.fingers(bar));
      expect(s.bows(bar + 8), s.bows(bar));
    }
    expect(s.bows(1), [down, slur, up, slur]);
    expect(s.bows(4), [up, BowMark.rest]);
    expect(s.bows(8), [down, up]);
    expect(s.fingers(8), [3, 2]);
    expect(s.pitches(3).elementAt(1), 58);
    expect(s.pitches(11).elementAt(1), 65);
    expect(s.bar(12).single.durationBeats, 2);
  });
}
