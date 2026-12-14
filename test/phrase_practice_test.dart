import 'dart:io';

import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/study_books.dart';
import 'package:cello_practice/ui/history_screen.dart';
import 'package:cello_practice/ui/practice_screen.dart';
import 'package:cello_practice/ui/sheet_music_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _SpyBank implements CelloBank {
  final delegate = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());
  final strokes = <({int index, bool connected, bool short})>[];
  @override
  CelloVoice stroke({
    required double frequency,
    required int rate,
    required int frames,
    required int variant,
    required int attack,
    required int release,
    required double gain,
    bool short = false,
    bool legato = false,
    bool reattack = false,
    bool vibrato = false,
    bool swell = false,
    double brightness = .6,
  }) {
    strokes.add((index: variant, connected: legato, short: short));
    return delegate.stroke(
      frequency: frequency,
      rate: rate,
      frames: frames,
      variant: variant,
      attack: attack,
      release: release,
      gain: gain,
      short: short,
      legato: legato,
      reattack: reattack,
      vibrato: vibrato,
      swell: swell,
      brightness: brightness,
    );
  }
}

void main() {
  final history = PracticeHistoryManager();
  test(
    'Four count-in clicks align with the downbeat after fractional and full pickups',
    () {
      for (final (id, step, gap) in [
        ('cp_farmer', 1.0, .5),
        ('rep_hunt', 1.0, .5),
        ('rep_808', 2.0, 2.0),
        ('rep_bour', 1.0, 1.0),
        ('cp_spring', .5, .5),
        ('study_1009a', 2.0, 1.0),
        ('study_1009b', 2.0, 1.0),
        ('cp_dance', 1.0, 1.0),
      ]) {
        final s = history.findScore(id)!;
        for (final p in PhrasePlan.forScore(s)!.phrases) {
          final note = s.allNotes[p.start];
          final m = s.measures.firstWhere(
            (m) => m.number == note.measureNumber,
          );
          final clicks = [
            for (int i = 4; i > 0; i--) m.countInBefore(note.startBeat, i),
          ];
          expect(
            clicks.take(3).every((c) => c.duration == step),
            isTrue,
            reason: id,
          );
          expect(clicks.last.duration, gap, reason: id);
          // On-beat entries use the last metronome click of the bar as
          // their first played note. Off-beat entries follow that click.
          expect(
            clicks.last.number,
            m.timeSignatureNumerator - (gap == step ? 1 : 0),
            reason: id,
          );
        }
      }
    },
  );

  for (final (volume, count) in [
    (5, 13),
    (6, 18),
    (7, 26),
    (8, 16),
    (9, 12),
    (10, 14),
  ]) {
    test(
      'Book $volume plays every loop with the printed strokes and exact beat length',
      () {
        final bank = _SpyBank();
        var loops = 0;
        for (final piece in studyBooks[volume - 1].pieces) {
          for (final id in piece.scores) {
            final s = history.findScore(id)!;
            final plan = PhrasePlan.forScore(s)!;
            for (final phrase in plan.phrases) {
              bank.strokes.clear();
              final wave = ScoreWave(
                score: s,
                cello: bank,
                expressive: true,
                includeMelody: true,
                includeMetronome: false,
                loop: true,
                startIndex: phrase.start,
                endIndex: phrase.end,
                tempoBpm: s.tempoBpm,
              );
              final frames =
                  (wave.chunks().fold<int>(0, (n, c) => n + c.length) - 44) ~/
                  2;
              final notes = s.allNotes.getRange(phrase.start, phrase.end + 1);
              final beats = notes.fold(
                0.0,
                (n, note) => n + note.durationBeats,
              );
              expect(
                frames,
                (beats * scoreSampleRate * 60 / s.tempoBpm).round(),
              );
              expect(
                bank.strokes.map((n) => (n.index, n.connected)),
                [
                  for (var i = phrase.start; i <= phrase.end; i++)
                    if (!s.allNotes[i].isRest)
                      (i, plan.marks[i] == BowMark.carry),
                ],
                reason: '$id phrase ${phrase.number}',
              );
              loops++;
            }
          }
        }
        expect(loops, count);
      },
    );
  }

  test(
    'Expressive audio follows slurs even on fast notes and reattacks at a cut',
    () {
      final bank = _SpyBank();
      final s = history.findScore('rep_822')!;
      final plan = PhrasePlan.forScore(s)!;
      final carry = plan.marks.indexOf(BowMark.carry);
      expect(carry, greaterThan(0));
      for (final start in [0, carry]) {
        for (final expressive in [true, false]) {
          bank.strokes.clear();
          final wave = ScoreWave(
            cello: bank,
            score: s,
            startIndex: start,
            endIndex: plan.phrases.first.end,
            includeMelody: true,
            includeMetronome: false,
            tempoBpm: 160,
            expressive: expressive,
            loop: true,
          );
          final chunks = wave.chunks().toList();
          expect(chunks.last.last, 0);
          expect(bank.strokes.first.index, start);
          expect(bank.strokes.first.connected, isFalse);
          expect(bank.strokes.last.index, plan.phrases.first.end);
          for (final stroke in bank.strokes) {
            expect(
              stroke.connected,
              expressive &&
                  plan.startingAt(start)[stroke.index] == BowMark.carry,
            );
            if (stroke.connected) expect(stroke.short, isFalse);
          }
        }
      }
    },
  );

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets(
      'Phrase selection, slur visibility, and return to full score at $size',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        tester.platformDispatcher.textScaleFactorTestValue = 1.35;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final score = history.findScore('rep_822')!;
        final plan = PhrasePlan.forScore(score)!;
        await tester.pumpWidget(
          MaterialApp(home: PracticeScreen(initialScore: score)),
        );
        await tester.pumpAndSettle();
        Future<void> tap(Finder f) async {
          await tester.ensureVisible(f);
          await tester.pumpAndSettle();
          await tester.tap(f);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        SheetMusicWidget staff() =>
            tester.widget(find.byType(SheetMusicWidget));
        expect(staff().bowMarks, plan.marks);
        await tap(find.byTooltip('第一句'));
        expect(staff().rangeEnd, plan.phrases.first.end);
        await tap(find.byTooltip('下一句'));
        expect(staff().activeNoteIndex, plan.phrases[1].start);
        expect(history.selectedPhrase(score.id, plan)?.number, 2);
        await tap(find.text('第 2 句 · 第 5–8 小节'));
        final scrollable = find.byType(ListView).last;
        await tester.dragUntilVisible(
          find.text('显示建议弓法'),
          scrollable,
          const Offset(0, -100),
        );
        await tap(find.text('显示建议弓法'));
        Navigator.of(tester.element(find.text('显示建议弓法'))).pop();
        await tester.pumpAndSettle();
        expect(staff().bowMarks, isNull);
        expect(staff().rangeStart, plan.phrases[1].start);
        await tap(find.byTooltip('上一句'));
        await tap(find.byTooltip('回到全谱'));
        expect(staff().rangeEnd, score.allNotes.length - 1);
        expect(history.selectedPhrase(score.id, plan), isNull);
        expect(find.text('开始'), findsOneWidget);
        expect(history.records, isEmpty);
      },
    );
  }

  testWidgets(
    'History reopens the played phrase and mode without starting the mic',
    (tester) async {
      final s = history.findScore('cp_row')!;
      final phrase = PhrasePlan.forScore(s)!.phrases[1];
      history.addRecord(
        PracticeRecord(
          id: 'phrase-test',
          scoreId: s.id,
          scoreTitle: s.title,
          timestamp: DateTime.now(),
          durationSeconds: 12,
          totalNotes: 15,
          inTuneNotes: 15,
          accuracy: 100,
          stageLevel: s.stageLevel,
          waitForPitch: true,
          rangeStart: phrase.start,
          rangeEnd: phrase.end,
          reviewStart: 0,
          reviewEnd: 1,
          tempoBpm: 66,
        ),
      );
      await tester.pumpWidget(const MaterialApp(home: PracticeHistoryScreen()));
      await tester.pumpAndSettle();
      final play = find.byTooltip('再次练习此曲目');
      await tester.dragUntilVisible(
        play,
        find.byType(ListView).first,
        const Offset(0, -150),
      );
      await tester.ensureVisible(play);
      await tester.pumpAndSettle();
      await tester.tap(play);
      await tester.pumpAndSettle();
      final staff = tester.widget<SheetMusicWidget>(
        find.byType(SheetMusicWidget),
      );
      expect((staff.rangeStart, staff.rangeEnd), (phrase.start, phrase.end));
      expect(
        tester.widget<PracticeScreen>(find.byType(PracticeScreen)).initialTempo,
        66,
      );
      expect(find.text('设置'), findsOneWidget);
      expect(find.text('开始'), findsOneWidget);
    },
  );
}
