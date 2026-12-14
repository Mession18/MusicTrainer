import 'dart:io';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/practice_bookmark.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/core/score/study_books.dart';
import 'package:cello_practice/core/score/triplet_editions.dart';
import 'package:cello_practice/ui/home_screen.dart';
import 'package:cello_practice/ui/practice_screen.dart';
import 'package:cello_practice/ui/suzuki_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PracticeRecord _take(MusicalScore s, int start, int end) {
  final count = s.allNotes
      .getRange(start, end + 1)
      .where((n) => !n.isRest)
      .length;
  return PracticeRecord(
    id: s.id,
    scoreId: s.id,
    scoreTitle: s.title,
    stageLevel: s.stageLevel,
    timestamp: DateTime.now(),
    durationSeconds: 15,
    totalNotes: count,
    inTuneNotes: count - 1,
    accuracy: ((count - 1) * 100 / count).round(),
    rangeStart: start,
    rangeEnd: end,
    reviewStart: start,
    reviewEnd: end,
  );
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  final history = PracticeHistoryManager();
  for (final (id, groups) in [
    ('rep_witch', [(7, 1, 45), (7, 2, 57)]),
    ('rep_gren', [(2, 3, 60), (6, 3, 60), (6, 4, 59)]),
  ]) {
    final editionId = '${id}_triplets';
    final piece = studyBooks[1].pieces.singleWhere(
      (p) => p.scores.contains(id),
    );
    test(
      '$id only replaces the documented eighth-sixteenth-sixteenth groups',
      () {
        final source = history.findScore(id)!;
        final s = history.findScore(editionId)!;
        expect(TripletEdition.choices(piece.scores), [
          id,
          editionId,
          ...piece.scores.skip(1),
        ]);
        expect(
          PracticeHistoryManager.forInstrument(
            Instrument.violin,
          ).findScore(s.id),
          isNull,
        );
        expect(history.builtIns.any((b) => b.id == s.id), isFalse);
        expect(
          s.allNotes.map((n) => n.midi),
          source.allNotes.map((n) => n.midi),
        );
        expect(
          s.allNotes.where((n) => n.tripletIndex != null).length,
          3 * groups.length,
        );
        for (final (bar, beat, midi) in groups) {
          final m = s.measures[bar - 1];
          final first = m.startBeat + beat - 1;
          final index = s.allNotes.indexWhere((n) => n.startBeat == first);
          final old = source.allNotes.sublist(index, index + 3);
          final triplet = s.allNotes.sublist(index, index + 3);
          expect(old.map((n) => n.durationBeats), [.5, .25, .25]);
          expect(old.every((n) => n.tripletIndex == null), isTrue);
          expect(triplet.first.midi, midi);
          expect(triplet.map((n) => n.tripletIndex), [0, 1, 2]);
          for (final (i, n) in triplet.indexed) {
            expect(n.startBeat, closeTo(first + i / 3, 1e-8));
            expect(n.durationBeats, 1 / 3);
            expect(n.writtenBeats, .5);
          }
          expect(s.allNotes[index + 3].startBeat, first + 1);
        }
        for (final (i, n) in s.allNotes.indexed) {
          final original = source.allNotes[i];
          expect(n, isNot(same(original)));
          if (n.tripletIndex == null) {
            expect(n.durationBeats, original.durationBeats);
            expect(n.startBeat, original.startBeat);
          }
        }
        final oldPlan = PhrasePlan.forScore(source)!;
        final newPlan = PhrasePlan.forScore(s)!;
        expect(
          newPlan.phrases.map((p) => (p.start, p.end)),
          oldPlan.phrases.map((p) => (p.start, p.end)),
        );
        expect(newPlan.marks, oldPlan.marks);
      },
    );

    test('$id every isolated triplet loop sounds for exactly one beat', () {
      final s = history.findScore(editionId)!;
      final bank = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());
      for (final (bar, beat, _) in groups) {
        final first = s.measures[bar - 1].startBeat + beat - 1;
        final i = s.allNotes.indexWhere((n) => n.startBeat == first);
        for (final expressive in [false, true]) {
          final chunks = ScoreWave(
            score: s,
            cello: bank,
            expressive: expressive,
            includeMelody: true,
            includeMetronome: false,
            startIndex: i,
            endIndex: i + 2,
            tempoBpm: s.tempoBpm,
            loop: true,
          ).chunks();
          final bytes = BytesBuilder(copy: false);
          chunks.forEach(bytes.add);
          final pcm = Int16List.sublistView(bytes.takeBytes(), 44);
          expect(pcm.length, (scoreSampleRate * 60 / s.tempoBpm).round());
          for (int j = 0; j < 3; j++) {
            final center = (pcm.length * (j + .5) / 3).round();
            expect(
              pcm
                  .getRange(center - 120, center + 120)
                  .any((v) => v.abs() > 150),
              isTrue,
            );
          }
        }
      }
    });

    test('$id phrase picks and passes survive restart independently', () async {
      final dir = await Directory.systemTemp.createTemp('study-triplets-');
      addTearDown(() => dir.delete(recursive: true));
      final local = PracticeHistoryManager.inDirectory(dir);
      await local.initialize();
      final normal = local.findScore(id)!;
      final triplets = local.findScore(editionId)!;
      final a = PhrasePlan.forScore(normal)!,
          b = PhrasePlan.forScore(triplets)!;
      final p = a.phrases.first;
      local.choosePhrase(id, p);
      local.addRecord(_take(normal, p.start, p.end));
      local.chooseEdition(piece.key, editionId);
      local.choosePhrase(editionId, b.phrases.last);
      await local.pendingWrites;
      final restored = PracticeHistoryManager.inDirectory(dir);
      await restored.initialize();
      expect(restored.studyEdition(piece.key), editionId);
      expect(restored.selectedPhrase(id, a)?.number, 1);
      expect(restored.selectedPhrase(editionId, b)?.number, 2);
      expect(restored.completePass(id, p), isNotNull);
      expect(restored.completePass(editionId, b.phrases.first), isNull);
    });

    testWidgets('$id search and switch rhythm without replacing the original', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: SuzukiScreen()));
      await tester.pumpAndSettle();
      await _tap(tester, find.byTooltip('搜索十册'));
      await tester.enterText(find.byType(TextField), '三连音版');
      await tester.pumpAndSettle();
      await _tap(tester, find.widgetWithText(Card, piece.title));
      final next = history.findScore(editionId)!;
      await _tap(tester, find.text(next.title));
      expect(history.studyEdition(piece.key), editionId);
      expect(find.text(next.teachingFocus), findsOneWidget);
      await _tap(tester, find.text(history.findScore(id)!.title));
      expect(history.studyEdition(piece.key), id);
    });

    testWidgets(
      '$id bookmark and weak-spot buttons keep the variant and indices',
      (tester) async {
        final s = history.findScore(editionId)!;
        final i = s.allNotes.indexWhere((n) => n.tripletIndex == 0);
        final previous = PracticeBookmark.current.value;
        addTearDown(() => PracticeBookmark.current.value = previous);
        final saved = PracticeBookmark(
          s.id,
          i + 1,
          55,
          start: i,
          end: i + 2,
          loop: true,
        );
        PracticeBookmark.current.value = PracticeBookmark.fromJson(
          saved.toJson(),
        );
        history.addRecord(_take(s, i, i + 2));
        await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
        await tester.pumpAndSettle();
        for (final (action, index, bpm) in [
          ('继续练习', i + 1, 55.0),
          ('复习上次难点', i, s.tempoBpm * .75),
        ]) {
          await _tap(tester, find.text(action));
          final page = tester.widget<PracticeScreen>(
            find.byType(PracticeScreen),
          );
          expect(page.initialScore.id, editionId);
          expect(page.initialIndex, index);
          expect(page.initialRangeStart, i);
          expect(page.initialRangeEnd, i + 2);
          expect(page.initialLoop, isTrue);
          expect(page.initialTempo, bpm);
          expect(page.initialScore.allNotes[i].tripletIndex, 0);
          await tester.pageBack();
          await tester.pumpAndSettle();
        }
      },
    );
  }
}
