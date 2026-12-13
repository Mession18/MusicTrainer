import 'dart:io';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/core/score/study_books.dart';
import 'package:flutter_test/flutter_test.dart';

final _history = PracticeHistoryManager();
MusicalScore _score(String id) => _history.findScore(id)!;
PhrasePlan _plan(String id) => PhrasePlan.forScore(_score(id))!;
Set<String> _ids(Iterable<StudyBook> books) => {
  for (final book in books)
    for (final piece in book.pieces) ...piece.scores,
};

List<BowMark> _bows(String id, int bar) {
  final score = _score(id);
  final notes = score.measures[bar - 1].notes;
  final start = score.allNotes.indexOf(notes.first);
  return _plan(id).marks.sublist(start, start + notes.length);
}

void main() {
  const first = 'study_1007a', second = 'study_1007b';
  const down = BowMark.down, up = BowMark.up, slur = BowMark.carry;
  final fourth = _ids([studyBooks[3]]);

  test(
    'Book 4 includes the shared duet and warmup without duplicating progress',
    () {
      expect(studyBooks[3].pieces, hasLength(5));
      expect(fourth.intersection(_ids(studyBooks.take(3))), {'study_duet'});
      expect(
        {for (final id in fourth) id: _plan(id).phrases.length},
        {
          first: 6,
          second: 6,
          'cp_sonata': 4,
          'cp_answer': 2,
          'study_duet': 2,
          'open_strings_warmup': 2,
          'study_lament': 2,
        },
      );
      final all = _ids(studyBooks.take(4));
      expect(all, hasLength(59));
      expect(all.expand((id) => _plan(id).phrases), hasLength(172));
    },
  );

  test(
    'Minuet I leaves low E in phrase four, picking up phrase five on an up-bow',
    () {
      final score = _score(first);
      final plan = _plan(first);
      expect(plan.phrases.map((p) => p.firstBar), [1, 5, 9, 13, 16, 21]);
      expect(plan.phrases.map((p) => p.lastBar), [4, 8, 12, 16, 20, 24]);
      final start = plan.phrases[4].start;
      expect(plan.phrases[3].end, start - 1);
      final transition = score.allNotes.getRange(start - 1, start + 4);
      expect(transition.map((n) => n.displayName), [
        'E2',
        'E3',
        'D3',
        'C3',
        'B2',
      ]);
      expect(transition.map((n) => n.durationBeats), [1.5, .5, .5, .5, .5]);
      expect(plan.marks.sublist(start - 1, start + 4), [
        down,
        up,
        slur,
        slur,
        down,
      ]);
      expect(plan.startingAt(start + 1)[start + 1], up);
      expect(_bows(first, 1), [down, slur, up, down, slur, slur]);
      expect(_bows(first, 7).take(3), [down, slur, slur]);
      expect(_bows(first, 8), [up, down, up]);
    },
  );

  test(
    'Minuet II repeats the opening but gives the second cadence three strokes',
    () {
      final plan = _plan(second);
      expect(plan.phrases.map((p) => p.firstBar), [1, 5, 9, 13, 17, 21]);
      expect(plan.phrases.map((p) => plan.marks[p.start]), everyElement(down));
      expect(_bows(second, 1), [down, slur, up, slur, down, slur]);
      expect(_bows(second, 5), _bows(second, 1));
      expect(_bows(second, 8), [up, down, up]);
      final last = _score(second).measures[7].notes.last;
      expect((last.displayName, last.durationBeats), ('F#3', 2.0));
      expect(_bows(second, 24), [down]);
    },
  );

  test('Slurs do not skip a string, even on leaps within one beat', () {
    for (final id in fourth) {
      final score = _score(id);
      final marks = _plan(id).marks;
      for (final (i, n) in score.allNotes.indexed) {
        if (n.isRest) continue;
        final f = n.recommendedFingering!;
        expect(f.string.openMidi + f.semitonesFromNut, n.midi);
        if (marks[i] != slur) continue;
        final previous = score.allNotes[i - 1].recommendedFingering!;
        expect(
          (previous.string.index - f.string.index).abs(),
          lessThanOrEqualTo(1),
          reason: '$id, measure ${n.measureNumber}, ${n.displayName}',
        );
      }
    }
    for (final (id, bar, index) in [
      (first, 12, 1),
      (first, 14, 3),
      (first, 23, 5),
      (second, 8, 1),
      (second, 23, 1),
    ]) {
      expect(_bows(id, bar)[index], isNot(slur));
    }
  });

  test('The printed fingers follow each shift and the changes of mode', () {
    for (final (id, bar, start, open, fingers) in [
      (first, 11, 3, 50, [3, 4]),
      (first, 13, 1, 50, [1, 4]),
      (first, 22, 6, 57, [3, 1]),
      (second, 1, 1, 57, [1, 0, 1]),
      (second, 1, 4, 50, [0, 1]),
      (second, 9, 5, 57, [3, 2, 3, 1]),
      (second, 11, 3, 50, [1, 4]),
      (second, 15, 2, 57, [3, 2, 1]),
      (second, 17, 4, 50, [3, 2, 2]),
      (second, 22, 5, 50, [4, 1]),
      ('cp_sonata', 3, 3, 57, [2, 3, 1, 1]),
      ('cp_answer', 1, 1, 43, [0, 3]),
      ('cp_answer', 5, 1, 43, [0, 2]),
      ('study_lament', 7, 1, 43, [4, 2, 4, 0]),
    ]) {
      final segment = _score(id).measures
          .skip(bar - 1)
          .expand((m) => m.notes)
          .skip(start - 1)
          .take(fingers.length)
          .map((n) => n.recommendedFingering!);
      expect(
        segment.map((f) => f.string.openMidi),
        everyElement(open),
        reason: '$id $bar',
      );
      expect(segment.map((f) => f.finger.number), fingers, reason: '$id $bar');
    }
    expect(_bows('cp_answer', 1), [down, slur, up]);
    expect(_bows('cp_answer', 5), _bows('cp_answer', 1));
    expect(_bows('cp_sonata', 4), [down, slur, up]);
    expect(_bows('cp_sonata', 5).first, down);
    expect(_bows('cp_sonata', 8), [down, BowMark.rest]);
    expect(_bows('study_lament', 7)[1], slur);
    expect(_bows('study_lament', 7)[2], isNot(slur));
  });

  test(
    'Each fourth-book phrase renders exactly one loop including rests and pickups',
    () {
      final bank = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());
      for (final id in fourth) {
        final score = _score(id);
        for (final phrase in _plan(id).phrases) {
          final notes = score.allNotes.getRange(phrase.start, phrase.end + 1);
          final output = BytesBuilder(copy: false);
          ScoreWave(
            score: score,
            cello: bank,
            expressive: true,
            includeMelody: true,
            includeMetronome: false,
            loop: true,
            startIndex: phrase.start,
            endIndex: phrase.end,
            tempoBpm: score.tempoBpm,
          ).chunks().forEach(output.add);
          final pcm = Int16List.sublistView(output.takeBytes(), 44);
          final framesPerBeat = 60 * scoreSampleRate / score.tempoBpm;
          final beats = notes.fold(0.0, (n, note) => n + note.durationBeats);
          expect(pcm, hasLength((beats * framesPerBeat).round()), reason: id);
          for (final note in notes) {
            final beat =
                note.startBeat - notes.first.startBeat + note.durationBeats / 2;
            final center = (beat * framesPerBeat).round();
            expect(
              pcm
                  .getRange(center - 100, center + 100)
                  .any((n) => n.abs() > 100),
              !note.isRest,
              reason: '$id, phrase ${phrase.number}, note ${note.id}',
            );
          }
        }
      }
    },
  );
}
