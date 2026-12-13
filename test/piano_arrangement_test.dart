import 'dart:io';
import 'package:cello_practice/core/score/piano_arrangement.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_import.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/practice_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MusicalScore cello;
  setUpAll(() async {
    final src = await ScoreImport.read(
      await File('examples/Riverside.mid').readAsBytes(),
      'Riverside.mid',
    );
    final d = await Directory.systemTemp.createTemp('poly-');
    addTearDown(() => d.delete(recursive: true));
    final lib = PracticeHistoryManager.inDirectory(d);
    final saved = await lib.addImport(src, src.parts.first);
    final restored = PracticeHistoryManager.inDirectory(d);
    await restored.initialize();
    cello = restored.findScore(saved.id)!;
  });

  test('previously saved cello part recovers the piano chords on restart', () {
    final a = PianoArrangement(cello);
    expect(a.keyboards.single.label, contains('Piano'));
    final notes = a.notes(PianoStyle.original);
    expect(notes, hasLength(18));
    expect(notes.where((n) => n.startBeat == 0), hasLength(3));
    expect(a.notes(PianoStyle.chords).take(4).map((n) => n.midi % 12).toSet(), {
      2,
      6,
      9,
    });
  });

  test(
    'both styles fit every built-in meter and only accompany sounding measures',
    () {
      final library = PracticeHistoryManager().builtIns;
      expect(library.length, 102);
      for (final score in library) {
        final parts = PianoArrangement(score);
        final last = score.allNotes.last;
        for (final style in [PianoStyle.chords, PianoStyle.broken]) {
          final notes = parts.notes(style);
          expect(notes, isNotEmpty, reason: score.title);
          expect(parts.notes(style), same(notes));
          expect(
            notes.every(
              (n) =>
                  n.startBeat >= 0 &&
                  n.durationBeats > 0 &&
                  n.midi >= 21 &&
                  n.midi <= 108 &&
                  n.velocity > 0 &&
                  n.velocity <= 1 &&
                  n.startBeat + n.durationBeats <=
                      last.startBeat + last.durationBeats + 1e-7,
            ),
            isTrue,
            reason: score.id,
          );
          for (final bar in score.measures) {
            final sounding = bar.notes.where((n) => !n.isRest);
            final attacks = notes.where(
              (n) =>
                  n.startBeat >= bar.startBeat &&
                  n.startBeat < bar.startBeat + bar.actualDurationBeats - 1e-6,
            );
            if (sounding.isEmpty) {
              expect(attacks, isEmpty);
            } else {
              expect(
                attacks.first.startBeat,
                closeTo(sounding.first.startBeat, 1e-6),
                reason: score.id,
              );
            }
          }
        }
      }
    },
  );

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('piano, follow and mode switching stay usable at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(home: PracticeScreen(initialScore: cello)),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap(find.byTooltip('钢琴伴奏'));
      await tester.ensureVisible(find.text('MIDI 原轨'));
      await tester.pumpAndSettle();
      await tap(find.text('MIDI 原轨'));
      expect(find.textContaining('Piano'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('智能跟速'),
        find.byType(ListView).last,
        const Offset(0, -83),
      );
      await tester.pumpAndSettle();
      await tap(find.text('智能跟速'));
      await tap(find.text('应用设置'));
      expect(find.text('跟速 80 BPM'), findsOneWidget);
      await tap(find.text('听示范'));
      expect(find.text('跟速 80 BPM'), findsNothing);
      await tap(find.byTooltip('钢琴伴奏'));
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'MIDI 原轨'))
            .selected,
        isTrue,
      );
      await tap(find.text('应用设置'));
      await tap(find.text('逐音练'));
      expect(find.byTooltip('钢琴伴奏'), findsNothing);
      await tap(find.text('跟节拍'));
      expect(find.text('跟速 80 BPM'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
