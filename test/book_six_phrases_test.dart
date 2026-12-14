import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/practice_bookmark.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/core/score/study_books.dart';
import 'package:flutter_test/flutter_test.dart';

const _down = BowMark.down, _up = BowMark.up, _slur = BowMark.carry;
final _history = PracticeHistoryManager();
MusicalScore _score(String id) => _history.findScore(id)!;
PhrasePlan _plan(MusicalScore score) => PhrasePlan.forScore(score)!;
List<ScoreNote> _bar(MusicalScore score, int bar) =>
    score.measures[bar - 1].notes;

List<BowMark> _bows(MusicalScore score, int bar) {
  final notes = _bar(score, bar);
  final start = score.allNotes.indexOf(notes.first);
  return _plan(score).marks.sublist(start, start + notes.length);
}

int _finger(ScoreNote n) => n.recommendedFingering!.finger.number;
String _string(ScoreNote n) => n.recommendedFingering!.string.openNoteName;

void main() {
  test(
    'All five original editions retain their indices and cover 18 phrases',
    () {
      final sixth = studyBooks[5];
      expect(sixth.pieces, hasLength(5));
      final ids = sixth.pieces.map((p) => p.scores.single).toSet();
      const expected = {
        'the_swan_theme': (11, [3, 5, 8]),
        'study_sequence': (25, [1, 2, 4]),
        'cp_six': (39, [2, 4, 6, 8]),
        'study_return': (26, [2, 4, 6, 8]),
        'cp_echo': (42, [2, 4, 6, 8]),
      };
      expect(ids, expected.keys.toSet());
      final all = {
        for (final book in studyBooks.take(6))
          for (final piece in book.pieces) ...piece.scores,
      };
      expect(studyBooks.take(6).expand((book) => book.pieces), hasLength(57));
      expect(all, hasLength(67));
      expect(all.expand((id) => _plan(_score(id)).phrases), hasLength(201));
      for (final id in ids) {
        final s = _score(id);
        final plan = _plan(s);
        final (length, ends) = expected[id]!;
        expect(s.allNotes, hasLength(length), reason: id);
        expect(plan.phrases.map((p) => p.lastBar), ends, reason: id);
        for (final (i, n) in s.allNotes.indexed) {
          final f = n.recommendedFingering!;
          expect(f.string.openMidi + f.semitonesFromNut, n.midi);
          if (plan.marks[i] != _slur) continue;
          final prior = s.allNotes[i - 1].recommendedFingering!;
          expect(
            (prior.string.index - f.string.index).abs(),
            lessThanOrEqualTo(1),
            reason: '$id, bar ${n.measureNumber}, note ${n.id}',
          );
        }
      }
    },
  );

  test(
    'An existing lesson 13 selection keeps the A-string shift in context',
    () {
      // The curriculum uses bars 2–4. Its saved range is still a custom
      // range, even though both the ascent and descent now have phrases.
      final saved = PracticeBookmark.fromJson({
        'id': 'the_swan_theme',
        'index': 3,
        'tempo': 56,
        'start': 1,
        'end': 5,
      });
      final s = _score(saved.scoreId);
      final plan = _plan(s);
      final notes = s.allNotes.getRange(saved.start, saved.end! + 1);
      expect(notes.map((n) => n.displayName), ['B3', 'D4', 'G4', 'F#4', 'E4']);
      expect(notes.map(_string), everyElement('A3'));
      expect(notes.map(_finger), [1, 4, 4, 3, 1]);
      expect(notes.map((n) => n.durationBeats), [2, 1, 3, 2, 1]);
      expect(plan.marks.sublist(saved.start, saved.end! + 1), [
        _up,
        _slur,
        _down,
        _up,
        _slur,
      ]);
      expect(plan.match(saved.start, saved.end!), isNull);
      expect(plan.containing(saved.index), same(plan.phrases.first));
      expect(plan.phrases.first.end, saved.index);
      expect(plan.marks.skip(7), [_up, _slur, _down, _up]);
    },
  );

  test(
    'Every four-sixteenth stroke lasts one beat, crossings stay in the stroke',
    () {
      final s = _score('study_sequence');
      const four = [_down, _slur, _slur, _slur, _up, _slur, _slur, _slur];
      for (final b in [1, 2, 3]) {
        final notes = _bar(s, b);
        expect(notes.map((n) => n.durationBeats), everyElement(.25));
        expect(_bows(s, b), four);
        expect(_plan(s).startingAt(8 * (b - 1) + 6)[8 * (b - 1) + 6], _up);
      }
      for (final i in [0, 4]) {
        expect(_bar(s, 1).skip(i).take(4).map(_string), [
          'D3',
          'D3',
          'A3',
          'D3',
        ]);
        expect(_bar(s, 2).skip(i).take(4).map(_string), [
          'D3',
          'A3',
          'A3',
          'A3',
        ]);
      }
      expect(_bar(s, 3).skip(4).map(_finger), [3, 4, 3, 1]);
      expect(_bar(s, 4).single.durationBeats, 2);
      expect(_bows(s, 4), [_down]);
    },
  );

  test(
    'Six eighths make two equal bows with a fourth-finger shift at the midpoint',
    () {
      final s = _score('cp_six');
      for (final m in s.measures) {
        expect((m.timeSignatureNumerator, m.timeSignatureDenominator), (6, 8));
        expect(m.actualDurationBeats, 3);
        expect(m.notes.every((n) => n.tripletIndex == null), isTrue);
        if (m.notes.length == 6) {
          expect(_bows(s, m.number), [_down, _slur, _slur, _up, _slur, _slur]);
          expect(m.notes[3].startBeat - m.startBeat, 1.5);
        }
      }
      expect(_bar(s, 3).map(_finger), [1, 1, 4, 3, 1, 1]);
      expect(_bar(s, 3).map(_string), everyElement('D3'));
      expect(_bar(s, 4).map((n) => n.durationBeats), [1.5, 1.5]);
      final shift = [..._bar(s, 5), _bar(s, 6).first];
      expect(shift.map(_string), everyElement('A3'));
      expect(shift.map(_finger), [1, 3, 4, 4, 2, 1, 2]);
      expect(shift.map((n) => n.midi), [62, 64, 65, 64, 62, 61, 62]);
      expect(_bar(s, 8).single.durationBeats, 3);
    },
  );

  test(
    'The returning B uses the same string, finger and position after high E',
    () {
      final s = _score('study_return');
      final first = _bar(s, 1), repeat = _bar(s, 3);
      expect(repeat.map((n) => n.midi), first.map((n) => n.midi + 2));
      expect(first.skip(1).map(_finger), [0, 4, 0]);
      expect(repeat.skip(1).map(_string), everyElement('A3'));
      expect(repeat.skip(1).map(_finger), [1, 1, 1]);
      expect(
        repeat.skip(1).map((n) => n.recommendedFingering!.semitonesFromNut),
        [2, 7, 2],
      );
      expect(_bows(s, 1), [_down, _up, _down, _up]);
      expect(_bows(s, 3), _bows(s, 1));
      expect(_bows(s, 5), [_down, _slur, _up, _slur]);
      expect(_bar(s, 2).last.midi, _bar(s, 4).last.midi);
    },
  );

  test('Octave replies reverse register without changing rhythm or bowing', () {
    final s = _score('cp_echo');
    for (final (question, offset) in [(1, 12), (3, 12), (5, -12)]) {
      final a = _bar(s, question), b = _bar(s, question + 1);
      expect(b.map((n) => n.midi), a.map((n) => n.midi + offset));
      expect(b.map((n) => n.durationBeats), a.map((n) => n.durationBeats));
      expect(_bows(s, question + 1), _bows(s, question));
    }
    final crossing = _bar(s, 2).skip(2).take(2);
    expect(crossing.map(_string), ['D3', 'A3']);
    expect(crossing.map(_finger), [4, 1]);
    expect(_bows(s, 2).skip(2).take(2), [_up, _slur]);
    for (final bar in [3, 4]) {
      expect(_bar(s, bar).skip(1).take(2).map(_finger), [4, 2]);
    }
    expect(_bar(s, 7).skip(2).take(2).map(_finger), [1, 4]);
    expect(_bar(s, 8).map((n) => n.durationBeats), [2, 2]);
    expect(_bar(s, 8).map((n) => n.midi), [55, 43]);
  });
}
