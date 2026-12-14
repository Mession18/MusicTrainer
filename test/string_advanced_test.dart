import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/instruments/lessons.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final kind in [Instrument.violin, Instrument.viola]) {
    final violin = kind == Instrument.violin;
    final course = studioLessons(kind);
    final lower = kind.openStrings[1];
    MusicalScore score(int number) => course[number - 1].score;
    List<ScoreNote> bar(int number, int measure) =>
        score(number).measures[measure - 1].notes;
    ({int string, int offset, String finger}) place(ScoreNote n) =>
        kind.placement(
          n.midi,
          preferredString: n.studioString,
          position: n.studioPosition,
        )!;

    test('$kind: every study focuses on a written third-position passage', () {
      for (final (index, lesson) in course.skip(24).indexed) {
        final number = index + 25;
        final s = lesson.score;
        expect(
          s.measures.length,
          number <= 32
              ? 8
              : number <= 35
              ? 12
              : 16,
        );
        expect(lesson.theory, inInclusiveRange(1, 10));
        final (first, last) = lesson.focusRange;
        final targets = s.allNotes.getRange(first, last + 1);
        expect(
          targets.any((n) => n.studioPosition == 3),
          isTrue,
          reason: s.title,
        );
        for (final n in s.allNotes) {
          if (n.isRest) {
            expect(n.expression.dynamicMark, isNull);
            expect(n.studioPosition, 1);
            continue;
          }
          if (n.studioPosition == 3) {
            expect(n.studioString, isNotNull);
            expect(place(n).string, n.studioString);
            expect(place(n).offset, inInclusiveRange(5, 11));
          }
        }
      }
    });

    test(
      '$kind: same-string substitution and alternate open-string unisons',
      () {
        final anchors = [for (int i = 2; i <= 4; i++) bar(25, i).first];
        expect(anchors.map((n) => n.midi), everyElement(lower + 5));
        expect(anchors.map((n) => place(n).string), everyElement(1));
        expect(anchors.map((n) => place(n).finger), ['三指', '一指', '三指']);
        expect(anchors.first.shiftsTo(anchors[1], kind), isTrue);
        final unisons = [...bar(26, 3), ...bar(26, 4)];
        expect(unisons.map((n) => n.midi), everyElement(lower + 7));
        expect(unisons.map((n) => n.durationBeats), [2, 1, 1, 2]);
        expect(unisons.map((n) => place(n).finger), ['二指', '空弦', '空弦', '二指']);
        expect(unisons.first.shiftsTo(unisons[1], kind), isFalse);
        expect(unisons[2].shiftsTo(unisons.last, kind), isFalse);
      },
    );

    test(
      '$kind: changing a half step and travelling with the first finger',
      () {
        for (final (m, offsets) in [
          (1, [5, 7, 9, 10]),
          (3, [5, 7, 8, 10]),
          (5, [5, 7, 9, 11]),
          (6, [10, 9, 7, 5]),
        ]) {
          expect(bar(27, m).map((n) => place(n).offset), offsets);
        }
        expect(place(bar(27, 3)[2]).finger, '低三指');
        expect(place(bar(27, 5).last).finger, '四指');
        expect(place(bar(27, 6).first).finger, '低四指');
        final shift = [...bar(28, 1), ...bar(28, 2)];
        expect(shift.map((n) => n.studioPosition), [1, 3, 3, 1]);
        expect(shift.map((n) => place(n).finger), everyElement('一指'));
        expect(bar(28, 4).single.midi, bar(28, 3).last.midi - 12);
        expect(bar(28, 5).first.midi, bar(28, 3).last.midi);
        expect(bar(29, 1).map((n) => place(n).finger), ['一指', '一指', '二指']);
        expect(bar(29, 3).map((n) => place(n).finger), ['一指', '二指']);
        expect(bar(29, 3).last.midi, bar(29, 1).last.midi);
      },
    );

    test('$kind: one melody contrasts strings, bows and volume in turn', () {
      // In the last four measures only one note needs the higher string.
      final lowerIndex = violin ? 1 : 0;
      final notes = score(30).allNotes.where((n) => !n.isRest);
      final first = notes.where((n) => n.measureNumber < 5);
      final repeat = notes.where((n) => n.measureNumber >= 5);
      (int, double, String?) rhythm(ScoreNote n) =>
          (n.midi, n.durationBeats, n.expression.dynamicMark);
      expect(repeat.map(rhythm), first.map(rhythm));
      expect(
        first.where((n) => place(n).string != lowerIndex).length,
        greaterThan(1),
      );
      expect(
        repeat.where((n) => place(n).string != lowerIndex).single,
        same(bar(30, 6).first),
      );
      for (final m in [1, 2]) {
        expect(bar(31, m).map(rhythm), bar(31, m + 2).map(rhythm));
        expect(bar(31, m).last.expression.slurFromPrevious, isFalse);
        expect(bar(31, m + 2).last.expression.slurFromPrevious, isTrue);
        expect(bar(31, m)[1].shiftsTo(bar(31, m).last, kind), isTrue);
      }
      final near = bar(32, 4).single;
      final far = bar(32, 6).single;
      expect(near.midi, far.midi);
      expect(place(near), place(far));
      expect(place(near).finger, '三指');
      expect(near.expression.dynamicMark, 'f');
      expect(far.expression.dynamicMark, 'p');
    });

    test(
      '$kind: four pieces apply the advanced fingerings to distinct forms',
      () {
        for (int i = 33; i <= 36; i++) {
          final s = score(i);
          expect(s.allNotes.last.noteName, s.keySignature.split(' ').first);
          final dynamics = s.allNotes
              .map((n) => n.expression.dynamicMark)
              .whereType<String>();
          expect(dynamics.toSet().length, greaterThanOrEqualTo(3));
          expect(s.hasWrittenSlurs, isTrue);
        }
        expect(bar(33, 4).first.midi, bar(33, 8).first.midi);
        if (violin) {
          expect(bar(33, 7).last.displayName, 'D6');
          expect(place(bar(33, 7).last).string, 3);
        } else {
          final g = [bar(33, 1).last, bar(33, 4).first, bar(33, 8).first];
          expect(g.map((n) => n.displayName), everyElement('G3'));
          expect(g.map((n) => place(n).finger), ['四指', '空弦', '二指']);
        }
        final leading = bar(34, 7).last;
        expect(leading.midi, bar(34, 6).first.midi + 1);
        expect(bar(34, 8).first.midi, leading.midi + 1);
        expect(place(leading).string, 2);
        expect(place(bar(34, 8).first).string, 3);
        expect(bar(35, 6).map((n) => n.expression.staccato), [
          false,
          false,
          true,
          true,
        ]);
        expect(bar(35, 7).map((n) => n.expression.staccato), [
          true,
          true,
          false,
          false,
        ]);
        final strings = score(
          36,
        ).allNotes.where((n) => !n.isRest).map((n) => place(n).string).toSet();
        expect(strings, {0, 1, 2, 3});
        for (final m in [1, 2]) {
          final original = bar(
            36,
            m,
          ).map((n) => (n.midi + 12, n.durationBeats));
          final reprise = bar(36, m + 12).map((n) => (n.midi, n.durationBeats));
          expect(reprise, original);
        }
      },
    );
  }
}
