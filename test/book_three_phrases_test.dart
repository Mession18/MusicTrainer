import 'dart:io';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/cello/cello_constants.dart';
import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/core/score/study_books.dart';
import 'package:cello_practice/core/score/study_notation.dart';
import 'package:flutter_test/flutter_test.dart';

final _history = PracticeHistoryManager();
MusicalScore _score(String id) => _history.findScore(id)!;

Set<String> _ids(Iterable<StudyBook> books) => {
  for (final book in books)
    for (final piece in book.pieces) ...piece.scores,
};

List<ScoreNote> _bar(String id, int number) =>
    _score(id).measures[number - 1].notes;

void main() {
  final third = _ids([studyBooks[2]]);
  test('Book 3 reuses two editions without double counting shared phrases', () {
    int count(Set<String> ids) => ids.fold(
      0,
      (n, id) => n + PhrasePlan.forScore(_score(id))!.phrases.length,
    );
    final earlier = _ids(studyBooks.take(2));
    final all = _ids(studyBooks.take(3));
    expect(studyBooks[2].pieces, hasLength(12));
    expect(third.intersection(earlier), {'cp_moon', 'study_114'});
    expect((earlier.length, count(earlier)), (42, 117));
    expect((third.length, count(third)), (13, 45));
    expect((all.length, count(all)), (53, 150));
  });

  test('Same-finger shifts move one whole step then a half on each string', () {
    final s = _score('cp_shift');
    final plan = PhrasePlan.forScore(s)!;
    expect(plan.phrases.map((p) => p.firstBar), [1, 3, 5, 7]);
    for (final (bar, string) in [
      (1, CelloString.stringII),
      (5, CelloString.stringI),
    ]) {
      final notes = s.measures.skip(bar - 1).take(4).expand((m) => m.notes);
      final fingers = notes.map((n) => n.recommendedFingering!);
      expect(fingers.map((f) => f.string), everyElement(string));
      expect(fingers.map((f) => f.finger.number), [
        1,
        1,
        1,
        1,
        1,
        1,
        1,
        1,
        1,
        0,
      ]);
      expect(fingers.map((f) => f.semitonesFromNut), [
        2,
        4,
        5,
        4,
        2,
        4,
        5,
        4,
        2,
        0,
      ]);
      expect(notes.map((n) => n.durationBeats), [2, 2, 2, 2, 1, 1, 1, 1, 2, 2]);
    }
    expect(plan.marks, [
      for (int i = 0; i < s.allNotes.length; i++)
        i.isEven ? BowMark.down : BowMark.up,
    ]);
  });

  test('Lullaby keeps the four short notes on G under one bow', () {
    final s = _score('cp_lullaby');
    final group = _bar(s.id, 2).sublist(2, 7);
    final fingers = group.map((n) => n.recommendedFingering!);
    expect(group.map((n) => n.displayName), ['D3', 'C3', 'B2', 'C3', 'D3']);
    expect(fingers.map((f) => f.string), everyElement(CelloString.stringIII));
    expect(fingers.map((f) => f.position), everyElement(CelloPosition.second));
    expect(fingers.map((f) => f.finger.number), [4, 2, 1, 2, 4]);
    final plan = PhrasePlan.forScore(s)!;
    final marks = group.map((n) => plan.marks[s.allNotes.indexOf(n)]);
    expect(marks, [
      BowMark.down,
      BowMark.carry,
      BowMark.carry,
      BowMark.carry,
      BowMark.up,
    ]);
    expect(_bar(s.id, 1)[2].recommendedFingering!.finger, CelloFinger.open);
  });

  test('Cued shifts land on the intended string and finger', () {
    for (final (id, bar, start, string, semitones, fingers) in [
      ('study_lift', 7, 1, 50, [4, 7, 2], [1, 4, 1]),
      ('study_trip', 3, 2, 50, [7, 5, 3, 2], [3, 1, 2, 1]),
      ('study_trip', 6, 2, 50, [7, 5, 3, 2], [3, 1, 2, 1]),
      ('study_little', 7, 1, 50, [5, 2, 4], [1, 1, 3]),
      ('study_round', 2, 2, 50, [3, 1, 0], [3, 1, 0]),
      ('study_115', 1, 1, 57, [6, 5, 3], [3, 2, 2]),
      ('study_115', 9, 1, 57, [6, 5, 3], [3, 2, 2]),
      ('study_115', 19, 1, 57, [6, 3, 5, 6, 3], [4, 2, 4, 4, 2]),
      ('study_smile', 5, 1, 50, [5, 4, 2, 0], [4, 3, 1, 0]),
      ('study_old', 5, 2, 50, [7, 5, 2], [3, 1, 1]),
      ('study_old', 7, 3, 43, [2, 1, 2], [2, 1, 2]),
      ('study_duet', 7, 5, 50, [5, 4, 5], [2, 1, 2]),
    ]) {
      final sequence = _score(id).measures
          .skip(bar - 1)
          .expand((m) => m.notes)
          .skip(start - 1)
          .take(fingers.length)
          .map((n) => n.recommendedFingering!);
      expect(
        sequence.map((f) => f.string.openMidi),
        everyElement(string),
        reason: id,
      );
      expect(sequence.map((f) => f.semitonesFromNut), semitones, reason: id);
      expect(sequence.map((f) => f.finger.number), fingers, reason: id);
    }
  });

  test(
    'A local fingering overrides a pitch default and rejects invalid placements',
    () {
      MusicalScore parse(int bar, int note) => StudyNotation.score(
        3,
        'positions',
        'Positions',
        'C Major',
        60,
        '',
        'D3 D3 R G2',
        positions: const {50: CelloPosition.open},
        notePositions: {(bar, note): CelloPosition.second},
      );
      final notes = parse(1, 2).allNotes;
      expect(notes[0].recommendedFingering!.position, CelloPosition.open);
      expect(notes[1].recommendedFingering!.position, CelloPosition.second);
      expect(() => parse(1, 3), throwsFormatException); // rest
      expect(() => parse(1, 5), throwsFormatException); // missing note
      expect(() => parse(2, 1), throwsFormatException); // missing bar
      expect(
        () => StudyNotation.score(
          3,
          'impossible',
          'C',
          'C Major',
          60,
          '',
          'C2w',
          notePositions: const {(1, 1): CelloPosition.second},
        ),
        throwsFormatException,
      );
    },
  );

  test(
    'Both the opening half-bar and the later half-beat pickup lead into a down-bow',
    () {
      final lift = _score('study_lift');
      final plan = PhrasePlan.forScore(lift)!;
      expect(plan.phrases.map((p) => p.firstBar), [1, 3, 5]);
      for (final phrase in plan.phrases) {
        expect(plan.marks.skip(phrase.start).take(3), [
          BowMark.up,
          BowMark.carry,
          BowMark.down,
        ]);
      }
      final skip = _score('cp_skip');
      final pickup = PhrasePlan.forScore(skip)!;
      final i = pickup.phrases[1].start;
      expect(skip.measures.first.isPickup, isFalse);
      expect(skip.allNotes[i - 1].isRest, isTrue);
      expect(skip.allNotes[i], same(skip.measures[3].notes.last));
      expect(skip.measures[3].countInBefore(skip.allNotes[i].startBeat, 1), (
        number: 2,
        duration: .5,
      ));
      expect(pickup.marks.skip(i).take(2), [BowMark.up, BowMark.down]);
    },
  );

  test(
    'Every third-book phrase loops with its exact length, including written rests',
    () {
      final bank = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());
      for (final id in third) {
        final s = _score(id);
        for (final phrase in PhrasePlan.forScore(s)!.phrases) {
          final notes = s.allNotes.sublist(phrase.start, phrase.end + 1);
          final output = BytesBuilder(copy: false);
          ScoreWave(
            score: s,
            cello: bank,
            expressive: true,
            includeMelody: true,
            includeMetronome: false,
            loop: true,
            startIndex: phrase.start,
            endIndex: phrase.end,
            tempoBpm: s.tempoBpm,
          ).chunks().forEach(output.add);
          final pcm = Int16List.sublistView(output.takeBytes(), 44);
          int sample(double beat) =>
              ((beat - notes.first.startBeat) *
                      60 *
                      scoreSampleRate /
                      s.tempoBpm)
                  .round();
          final where = '$id phrase ${phrase.number}';
          expect(
            pcm.length,
            sample(notes.last.startBeat + notes.last.durationBeats),
            reason: where,
          );
          for (final n in notes) {
            final center = sample(n.startBeat + n.durationBeats / 2);
            expect(
              pcm
                  .getRange(center - 100, center + 100)
                  .any((n) => n.abs() > 100),
              !n.isRest,
              reason: '$where note ${n.id}',
            );
          }
        }
      }
    },
  );
}
