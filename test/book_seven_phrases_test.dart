import 'package:cello_practice/core/score/companion_scores.dart';
import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/core/score/study_books.dart';
import 'package:cello_practice/core/score/study_scores.dart';
import 'package:flutter_test/flutter_test.dart';

const _down = BowMark.down, _up = BowMark.up, _slur = BowMark.carry;
final _scores = {
  for (final s in [...CompanionScores.all, ...StudyScores.all]) s.id: s,
};

extension on MusicalScore {
  PhrasePlan get plan => PhrasePlan.forScore(this)!;
  List<ScoreNote> bar(int number) => measures[number - 1].notes;
  Iterable<BowMark> bows(int number) {
    final notes = bar(number);
    return plan.marks.skip(allNotes.indexOf(notes.first)).take(notes.length);
  }
}

int _finger(ScoreNote n) => n.recommendedFingering!.finger.number;
String _string(ScoreNote n) => n.recommendedFingering!.string.openNoteName;

void main() {
  test('Seven editions include the two existing book four studies', () {
    final seventh = studyBooks[6].pieces;
    expect(seventh, hasLength(4));
    final oldIds = studyBooks
        .take(6)
        .expand((b) => b.pieces)
        .expand((p) => p.scores)
        .toSet();
    final ids = seventh.expand((p) => p.scores).toSet();
    expect(ids.intersection(oldIds), {'cp_answer', 'study_lament'});
    const lengths = {
      'study_1009a': (186, 7),
      'study_1009b': (158, 6),
      'cp_dance': (38, 2),
      'study_accent': (31, 3),
      'cp_sway': (35, 4),
    };
    expect(ids.difference(oldIds), lengths.keys.toSet());
    for (final id in lengths.keys) {
      final s = _scores[id]!;
      final plan = s.plan;
      expect((s.allNotes.length, plan.phrases.length), lengths[id], reason: id);
      for (final (i, mark) in plan.marks.indexed) {
        if (mark != _slur) continue;
        final a = s.allNotes[i - 1].recommendedFingering!;
        final b = s.allNotes[i].recommendedFingering!;
        expect(
          (a.string.index - b.string.index).abs(),
          lessThanOrEqualTo(1),
          reason: '$id, bar ${s.allNotes[i].measureNumber}, note $i',
        );
      }
    }
    final colors = _scores['cp_answer']!.bar(6).take(2);
    final sigh = _scores['study_lament']!.bar(1);
    expect(colors.map((n) => n.midi), sigh.map((n) => n.midi));
    expect(colors.map(_finger), [4, 2]);
    expect(sigh.map(_finger), [4, 2]);
    expect(colors.first.durationBeats, 1);
    expect(sigh.first.durationBeats, 2);
  });

  test(
    'All thirteen cut-time phrases start half a pulse before the downbeat',
    () {
      for (final id in ['study_1009a', 'study_1009b']) {
        final s = _scores[id]!;
        final plan = s.plan;
        for (final p in plan.phrases) {
          final notes = s.allNotes.getRange(p.start, p.end + 1);
          expect(
            notes.last.startBeat +
                notes.last.durationBeats -
                notes.first.startBeat,
            16,
          );
          expect((p.firstBar, p.lastBar), (4 * p.number - 3, 4 * p.number + 1));
          expect(notes.take(2).map((n) => n.durationBeats), [.5, .5]);
          final m = s.measures[p.firstBar - 1];
          expect(m.beatStep, 2);
          expect(m.countInBefore(notes.first.startBeat, 1), (
            number: 2,
            duration: 1.0,
          ));
          expect(
            notes.elementAt(2).startBeat,
            s.measures[p.firstBar].startBeat,
          );
          expect(plan.marks.skip(p.start).take(3), [
            _up,
            _slur,
            _down,
          ], reason: '$id, phrase ${p.number}');
        }
      }
    },
  );

  test('Bourrée I changes bow before leaps and both fourth-finger shifts', () {
    final s = _scores['study_1009a']!;
    expect(s.bar(2).skip(3).map((n) => n.midi), [48, 60]);
    expect(s.bar(7).skip(2).take(2).map((n) => n.midi), [60, 48]);
    expect(s.bows(7).take(4), [_down, _up, _down, _up]);
    expect(s.bar(11).skip(3).take(2).map(_finger), [4, 4]);
    expect(s.bows(11).skip(3).take(2), [_slur, _down]);
    expect(s.bar(16).skip(5).map(_finger), [4, 3]);
    expect(s.bar(20).skip(4).map(_finger), [0, 4, 3, 2]);
    expect(s.bows(20).skip(4), [_down, _up, _down, _up]);
    expect(s.bar(27).skip(2).take(2).map(_string), ['D3', 'C2']);
    expect(s.bows(27).skip(2).take(2), [_up, _down]);
  });

  test('Bourrée II reattacks E flat and compares two distinct pickups', () {
    final s = _scores['study_1009b']!;
    expect(s.bar(2).take(3).map(_finger), [3, 2, 2]);
    expect(s.bar(5).last.midi, 57);
    expect(s.bar(17).last.midi, 56);
    for (final bar in [6, 18]) {
      final descent = s.bar(bar).take(3);
      expect(descent.map(_string), everyElement('D3'));
      expect(descent.map(_finger), [4, 2, 1]);
    }
    final third = s.plan.phrases[2];
    expect(s.allNotes[third.start], same(s.bar(9)[1]));
    expect(s.bar(9).map((n) => n.midi), [51, 51, 53]);
    expect(s.bows(9), [_down, _up, _slur]);
    expect(s.bar(12).take(4).map(_string), everyElement('D3'));
    expect(s.bar(12).take(4).map(_finger), [1, 4, 3, 4]);
    expect(s.bar(16).skip(6).map(_finger), [2, 1]);
    expect(s.bows(19).last, _up);
    expect(s.bows(20).first, _down);
  });

  test('The preparatory dance rests before the octave reply', () {
    final s = _scores['cp_dance']!;
    final plan = s.plan;
    expect(s.allNotes[plan.phrases.first.end].isRest, isTrue);
    expect(s.bows(5), [_down, BowMark.rest, _up, _slur]);
    expect(s.bar(6).first.midi, s.bar(2).first.midi + 12);
    expect(s.bar(6).take(3).map(_finger), [2, 4, 4]);
    expect(s.bows(6).take(3), [_down, _slur, _up]);
    expect(s.bar(9).single.durationBeats, 4);
  });

  test(
    'The gavotte carries both pickup beats into three different arrivals',
    () {
      final s = _scores['study_accent']!;
      final plan = s.plan;
      for (final (i, p) in plan.phrases.indexed) {
        final pickup = s.allNotes[p.start];
        final bar = s.measures[p.firstBar - 1];
        expect(bar.countInBefore(pickup.startBeat, 1), (
          number: 2,
          duration: 1.0,
        ));
        final arrival = s.allNotes[p.start + 2];
        expect(arrival.startBeat - pickup.startBeat, 2);
        expect(arrival.midi, [50, 57, 62][i]);
        expect(plan.marks.skip(p.start).take(3), [_up, _slur, _down]);
      }
      expect(s.bar(6).map(_finger), [4, 1, 3, 4, 1]);
      expect(s.bows(6), [_down, _up, _slur, _down, _up]);
    },
  );

  test('Two equal strokes fit the dotted 3+1+2 and 4+2 patterns in 6/8', () {
    final s = _scores['cp_sway']!;
    for (final bar in [1, 2, 3, 5, 6, 7]) {
      final notes = s.bar(bar);
      expect(notes.take(3).map((n) => 4 * n.durationBeats), [3, 1, 2]);
      expect(s.bows(bar).take(4), [_down, _slur, _slur, _up]);
      expect(notes[3].startBeat - notes.first.startBeat, 1.5);
      expect(s.bows(bar).skip(4), everyElement(_slur));
    }
    expect(s.bar(5).map(_string), everyElement('A3'));
    expect(s.bar(5).map(_finger), [1, 2, 4, 2, 1]);
    expect(s.bar(5).skip(3).map((n) => 4 * n.durationBeats), [4, 2]);
    expect(s.bar(6).map(_finger), [3, 1, 0, 4, 1]);
    expect(s.bar(7).map(_string), everyElement('D3'));
    expect(s.bar(7).map(_finger), [4, 2, 1, 0, 1, 4]);
    expect(_finger(s.bar(8).single), 2);
  });
}
