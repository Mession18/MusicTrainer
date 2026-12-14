import 'dart:io';

import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/core/score/study_books.dart';
import 'package:flutter_test/flutter_test.dart';

final _history = PracticeHistoryManager();
MusicalScore _score(String id) => _history.findScore(id)!;
PhrasePlan _plan(String id) => PhrasePlan.forScore(_score(id))!;

List<ScoreNote> _bar(String id, int number) =>
    _score(id).measures[number - 1].notes;

List<BowMark> _bows(String id, int bar) {
  final notes = _bar(id, bar);
  final start = _score(id).allNotes.indexOf(notes.first);
  return _plan(id).marks.sublist(start, start + notes.length);
}

// Open-string MIDI number, position offset in semitones, and finger.
(int, int, int) _hand(ScoreNote note) {
  final f = note.recommendedFingering!;
  return (f.string.openMidi, f.position.shiftFromOpen, f.finger.number);
}

void main() {
  const down = BowMark.down, up = BowMark.up, slur = BowMark.carry;
  const sonata = 'cp_minor', dance = 'cp_bounce', line = 'cp_line';
  const rondo = 'study_rondo';

  test('Book 5 shares only the dance with earlier volumes', () {
    Set<String> scores(Iterable<StudyBook> books) => {
      for (final book in books)
        for (final piece in book.pieces) ...piece.scores,
    };
    final fifth = scores([studyBooks[4]]);
    expect(studyBooks[4].pieces, hasLength(4));
    expect(fifth.intersection(scores(studyBooks.take(4))), {dance});
    expect(
      {for (final id in fifth) id: _plan(id).phrases.length},
      {sonata: 4, dance: 2, line: 2, rondo: 5},
    );
    final all = scores(studyBooks.take(5));
    expect(all, hasLength(62));
    expect(all.expand((id) => _plan(id).phrases), hasLength(183));
    for (final id in fifth) {
      final notes = _score(id).allNotes;
      final marks = _plan(id).marks;
      for (final (i, note) in notes.indexed) {
        if (note.isRest) continue;
        final f = note.recommendedFingering!;
        expect(f.string.openMidi + f.semitonesFromNut, note.midi);
        if (marks[i] == slur) {
          final previous = notes[i - 1].recommendedFingering!;
          expect(
            (previous.string.index - f.string.index).abs(),
            lessThanOrEqualTo(1),
            reason: '$id measure ${note.measureNumber}',
          );
        }
      }
    }
  });

  test(
    'A saved book 2 pickup still opens on D and leads to a down-bow in book 5',
    () async {
      final folder = await Directory.systemTemp.createTemp(
        'musictrainer-pickup-',
      );
      addTearDown(() => folder.delete(recursive: true));
      await File('${folder.path}/studies.json').writeAsString('''
      {"links": {}, "done": ["2-cp_bounce"], "last": "2-cp_bounce",
       "phrases": {"cp_bounce": 15}, "editions": {"2-cp_bounce": "cp_bounce"}}
    ''');
      final h = PracticeHistoryManager.inDirectory(folder);
      await h.initialize();
      expect(h.storageWarning, isNull);
      expect(h.reviewed('2-cp_bounce'), isTrue);
      expect(h.reviewed('5-cp_bounce'), isFalse);
      final id = studyFor('5-cp_bounce')!.scores.single;
      expect(id, h.studyEdition('2-cp_bounce'));
      final plan = _plan(id);
      expect(h.selectedPhrase(id, plan), same(plan.phrases.last));
      expect(plan.phrases.map((p) => (p.start, p.end)), [(0, 14), (15, 28)]);
      expect(_score(id).allNotes[15].displayName, 'D3');
      for (final p in plan.phrases) {
        expect(plan.marks.skip(p.start).take(3), [up, slur, down]);
      }
      expect(_bows(id, 5), [down, up, slur]);
      expect(_hand(_bar(id, 6).first), (50, 2, 2));
    },
  );

  test(
    'E minor keeps the pulse through the rest and both leading-tone resolutions',
    () {
      final plan = _plan(sonata);
      expect(plan.phrases.map((p) => p.firstBar), [1, 3, 5, 7]);
      expect(_bows(sonata, 2), [down, slur, up, slur]);
      expect(_bows(sonata, 4), [down, BowMark.rest]);
      expect(_bar(sonata, 4).last.durationBeats, 1);
      expect(_bar(sonata, 5).map((n) => n.durationBeats), List.filled(8, .5));
      expect(_bows(sonata, 5), [down, slur, up, slur, down, slur, up, slur]);
      for (final bar in [3, 7]) {
        final notes = _bar(sonata, bar);
        final group = [
          ...notes.skip(notes.length - 2),
          _bar(sonata, bar + 1).first,
        ];
        expect(group.map((n) => n.displayName), ['F#3', 'D#3', 'E3']);
        expect(group.map(_hand), [(50, 1, 4), (50, 1, 1), (50, 1, 2)]);
        expect(
          group.map((n) => n.durationBeats),
          bar == 3 ? [2, 2, 3] : [.5, .5, 4],
        );
      }
      expect(_hand(_bar(sonata, 6).last), (57, 5, 3));
      expect(_hand(_bar(sonata, 7).first), (57, 5, 2));
      expect(_bows(sonata, 6).last, down);
      expect(_bows(sonata, 7).take(2), [up, down]);
    },
  );

  test(
    'The two four-bar lines use different strings for the same A–B flat',
    () {
      final plan = _plan(line);
      expect(plan.phrases.map((p) => p.firstBar), [1, 5]);
      final one = [_bar(line, 1).last, _bar(line, 2).first];
      final two = _bar(line, 5).skip(1);
      expect(one.map((n) => n.midi), [57, 58]);
      expect(two.map((n) => n.midi), [57, 58]);
      expect(one.map(_hand), [(50, 5, 3), (50, 5, 4)]);
      expect(two.map(_hand), [(57, 0, 0), (57, 1, 1)]);
      expect(_bar(line, 2).take(2).map((n) => n.durationBeats), [1.5, .5]);
      expect(_bows(line, 2), [down, slur, up, slur]);
      expect(_bar(line, 7).map(_hand), [
        (50, 5, 1),
        (50, 5, 4),
        (50, 5, 3),
        (50, 5, 1),
      ]);
      expect(_bows(line, 7), [down, slur, up, slur]);
      expect(_hand(_bar(line, 8).single), (50, 2, 2));
      expect(_bar(line, 8).single.durationBeats, 4);
    },
  );

  test('Both episodes lead back to the identical two-bar rondo theme', () {
    final score = _score(rondo);
    final plan = _plan(rondo);
    expect(plan.phrases.map((p) => p.firstBar), [1, 3, 5, 7, 9]);
    for (final index in [0, 2, 4]) {
      final p = plan.phrases[index];
      final notes = score.allNotes.getRange(p.start, p.end + 1);
      expect(notes.map((n) => n.midi), [50, 59, 57, 55, 54, 57, 55]);
      expect(notes.map(_hand), [
        (50, 0, 0),
        (57, 2, 1),
        (57, 0, 0),
        (50, 4, 2),
        (50, 4, 1),
        (50, 4, 4),
        (50, 4, 2),
      ]);
      expect(plan.marks.sublist(p.start, p.end + 1), [
        down,
        slur,
        up,
        slur,
        down,
        slur,
        up,
      ]);
    }
    expect(_bar(rondo, 3).take(2).map(_hand), [(43, 4, 1), (43, 4, 4)]);
    expect(_bar(rondo, 4).last.displayName, 'A3');
    expect(_bows(rondo, 7), [down, slur, slur, slur]);
    expect(_bows(rondo, 8), [up, down, up]);
    expect(_bar(rondo, 8).last.midi - _bar(rondo, 9).first.midi, 12);
  });
}
