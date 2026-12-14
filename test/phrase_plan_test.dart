import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/core/score/study_books.dart';
import 'package:flutter_test/flutter_test.dart';

// Use the same resolver as the practice screen, including extra arrangements
// attached to a piece and pieces repeated across different volumes.
MusicalScore _score(String id) {
  final score = PracticeHistoryManager().findScore(id);
  expect(score, isNotNull, reason: 'Unknown built-in score: $id');
  return score!;
}

PhrasePlan _plan(MusicalScore score) {
  final plan = PhrasePlan.forScore(score);
  expect(plan, isNotNull, reason: 'No plan for ${score.id}');
  return plan!;
}

void main() {
  final books = studyBooks.take(7);
  final ids = {
    for (final book in books)
      for (final piece in book.pieces) ...piece.scores,
  };

  test('Every piece in the first seven volumes has playable scores', () {
    expect(books.map((book) => book.number), [1, 2, 3, 4, 5, 6, 7]);
    expect(books.expand((b) => b.pieces), hasLength(61));
    expect(ids, hasLength(72));
    expect(ids.expand((id) => _plan(_score(id)).phrases), hasLength(223));
    for (final book in books) {
      expect(book.pieces, isNotEmpty);
      for (final piece in book.pieces) {
        expect(piece.scores, isNotEmpty, reason: piece.key);
        for (final id in piece.scores) {
          expect(_score(id).totalNotesCount, greaterThan(0), reason: piece.key);
        }
      }
    }
  });

  test(
    'Phrases cover every note and rest once with a cue and printed bar span',
    () {
      for (final id in ids) {
        final score = _score(id);
        final notes = score.allNotes;
        final plan = _plan(score);
        expect(plan.phrases, isNotEmpty, reason: id);
        var next = 0;
        for (final (index, phrase) in plan.phrases.indexed) {
          final where = '$id phrase ${index + 1}';
          expect(phrase.number, index + 1, reason: where);
          expect(phrase.cue.trim(), isNotEmpty, reason: where);
          expect(phrase.start, next, reason: where);
          expect(
            phrase.end,
            inInclusiveRange(next, notes.length - 1),
            reason: where,
          );
          expect(
            notes.getRange(next, phrase.end + 1).any((n) => !n.isRest),
            isTrue,
            reason: where,
          );
          expect(phrase.firstBar, notes[next].measureNumber, reason: where);
          expect(
            phrase.lastBar,
            notes[phrase.end].measureNumber,
            reason: where,
          );
          expect(plan.match(next, phrase.end), same(phrase), reason: where);
          expect(plan.match(next, phrase.end - 1), isNull, reason: where);
          for (int i = next; i <= phrase.end; i++) {
            expect(plan.containing(i), same(phrase), reason: '$where note $i');
          }
          next = phrase.end + 1;
        }
        expect(next, notes.length, reason: id);
      }
    },
  );

  test('Slurs never cross a rest, repetition, silence, barline or phrase', () {
    for (final id in ids) {
      final score = _score(id);
      final plan = _plan(score);
      final notes = score.allNotes;
      expect(plan.marks.length, notes.length, reason: id);
      for (final (i, mark) in plan.marks.indexed) {
        final note = notes[i];
        final where = '$id bar ${note.measureNumber} note $i';
        expect(mark == BowMark.rest, note.isRest, reason: where);
        if (mark != BowMark.carry) continue;
        expect(i, greaterThan(plan.containing(i).start), reason: where);
        final previous = notes[i - 1];
        expect(previous.isRest, isFalse, reason: where);
        expect(previous.midi, isNot(note.midi), reason: where);
        expect(previous.measureNumber, note.measureNumber, reason: where);
        expect(
          previous.startBeat + previous.durationBeats,
          closeTo(note.startBeat, 1e-7),
          reason: where,
        );
      }
    }
  });

  test(
    'Open strings and repeated notes have distinct, alternating strokes',
    () {
      final warmup = _score('open_strings_warmup');
      final plan = _plan(warmup);
      expect(plan.phrases.first.bars, '第 1–4 小节');
      expect(plan.phrases.first.end, 3);
      expect(warmup.allNotes.take(4).map((n) => n.midi), [36, 43, 50, 57]);
      expect(plan.marks, [
        for (var i = 0; i < warmup.allNotes.length; i++)
          i.isEven ? BowMark.down : BowMark.up,
      ]);
      final theme = _plan(_score('twinkle_little_star'));
      expect(theme.marks.take(4), [
        BowMark.down,
        BowMark.up,
        BowMark.down,
        BowMark.up,
      ]);
    },
  );

  test(
    'A pickup at the end of a printed bar belongs to the following phrase',
    () {
      for (final (id, pitches) in [
        ('cp_farmer', [43]),
        ('cp_children', [50]),
        ('cp_spring', [48]),
        ('cp_bounce', [50, 52]),
        ('rep_hunt', [45]),
        ('rep_808', [62, 64, 60]),
        ('rep_gren', [52]),
      ]) {
        final score = _score(id);
        final plan = _plan(score);
        expect(score.measures.first.isPickup, isTrue, reason: id);
        expect(plan.marks.first, BowMark.up, reason: id);
        final first = plan.phrases.first, second = plan.phrases[1];
        expect((first.lastBar, second.firstBar), (5, 5), reason: id);
        final pickup = score.allNotes
            .skip(second.start)
            .takeWhile((n) => n.measureNumber == 5);
        expect(pickup.map((n) => n.midi), pitches, reason: id);
        final downbeat = score.measures[5].startBeat;
        expect(
          downbeat - pickup.first.startBeat,
          score.measures.first.actualDurationBeats,
          reason: id,
        );
        expect(plan.marks[second.start], isNot(BowMark.carry), reason: id);
        if (id == 'cp_bounce') {
          expect(plan.marks.take(3), [BowMark.up, BowMark.carry, BowMark.down]);
          expect(plan.marks[second.start + 1], BowMark.carry);
        } else if (id != 'rep_hunt' && id != 'rep_808') {
          expect(score.allNotes[first.end].isRest, isTrue, reason: id);
          expect(plan.marks[second.start], BowMark.up, reason: id);
          expect(plan.marks[second.start + 1], BowMark.down, reason: id);
        }
      }
    },
  );

  test('Each Musette pickup fills one half-note pulse in cut time', () {
    final score = _score('rep_808');
    final plan = _plan(score);
    expect(score.measures.first.timeSignatureDenominator, 2);
    expect(plan.phrases.map((p) => p.firstBar), [1, 5, 9, 13]);
    for (final p in plan.phrases) {
      final pickup = score.allNotes
          .skip(p.start)
          .takeWhile((n) => n.measureNumber == p.firstBar);
      expect(pickup.map((n) => n.durationBeats), [1, .5, .5]);
      expect(plan.marks[p.start + 1], isNot(BowMark.carry));
      expect(plan.marks[p.start + 2], BowMark.carry);
      expect(plan.marks[p.start + 3], isNot(BowMark.carry));
    }
  });

  test('Starting inside a multi-note slur restores only the first attack', () {
    final score = _score('cp_spring');
    final plan = _plan(score);
    final original = List.of(plan.marks);
    // In bar 3 the repeated G starts a fresh stroke before E and C.
    final attack = score.allNotes.indexOf(score.measures[2].notes[1]);
    expect(original[attack], anyOf(BowMark.down, BowMark.up));
    expect(original.skip(attack + 1).take(2), [BowMark.carry, BowMark.carry]);
    for (final first in [attack + 1, attack + 2]) {
      final selected = plan.startingAt(first);
      expect(selected, List.of(original)..[first] = original[attack]);
      expect(plan.marks, original);
    }
    expect(plan.startingAt(attack), original);
    expect(plan.startingAt(plan.marks.indexOf(BowMark.rest)), original);
  });

  test('An imported score with identical music and title inherits no plan', () {
    final known = _score('twinkle_little_star');
    final imported = MusicalScore(
      id: 'import_twinkle_little_star',
      title: known.title,
      composer: known.composer,
      stageLevel: '我的导入',
      measures: known.measures,
    );
    expect(PhrasePlan.forScore(imported), isNull);
    final truncated = MusicalScore(
      id: known.id,
      title: known.title,
      composer: known.composer,
      measures: known.measures.take(2).toList(),
    );
    expect(PhrasePlan.forScore(truncated), isNull);
  });
}
