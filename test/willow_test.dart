import 'dart:io';

import 'package:cello_practice/core/score/piano_arrangement.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_import.dart';
import 'package:cello_practice/ui/import_score_screen.dart';
import 'package:cello_practice/ui/practice_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ScoreImport source;
  setUpAll(() async {
    final bytes = await rootBundle.load('examples/Willow.musicxml');
    source = await ScoreImport.read(
      Uint8List.sublistView(bytes),
      'Willow.musicxml',
    );
  });

  test(
    'bundled Willow keeps both hands, the selected part and groups after reopen',
    () async {
      final dir = await Directory.systemTemp.createTemp('willow-');
      addTearDown(() => dir.delete(recursive: true));
      final first = PracticeHistoryManager.inDirectory(dir);
      await first.initialize();
      final part = source.parts.firstWhere((p) => p.label.contains('Cello'));
      final original = await first.addImport(source, part);
      final reopened = PracticeHistoryManager.inDirectory(dir);
      await reopened.initialize();
      final score = reopened.importedScores.single;
      expect(score.id, original.id);
      expect(score.title, '柳岸');
      expect(score.measures, hasLength(8));
      expect(score.tempoBpm, 72);
      expect(score.allNotes.where((n) => n.tripletIndex == 0), hasLength(10));
      expect(score.allNotes.take(3).map((n) => n.tripletIndex), [0, 1, 2]);
      expect(score.allNotes[2].startBeat, closeTo(2 / 3, .000001));
      expect(score.allNotes[3].startBeat, closeTo(1, .000001));
      expect(score.allNotes.last.startBeat, closeTo(28, .000001));
      final piano = PianoArrangement(score).notes(PianoStyle.original);
      expect(piano, hasLength(56));
      for (final m in score.measures) {
        expect(m.actualDurationBeats, closeTo(4, .000001));
        final hands = piano.where((n) => n.startBeat == m.startBeat);
        expect(hands.where((n) => n.durationBeats == 4), hasLength(1));
        expect(hands.where((n) => n.durationBeats == 2), hasLength(3));
      }
    },
  );

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('Willow can start with piano and show triplets at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      bool? chosen;
      await tester.pumpWidget(
        MaterialApp(
          home: ImportScoreScreen(
            source: source,
            piano: true,
            onPiano: (value) => chosen = value,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.text('加入原谱钢琴'),
        find.byType(ListView).first,
        const Offset(0, -67),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
      await tester.tap(find.text('导入并练习'));
      await tester.pumpAndSettle();
      expect(chosen, isTrue);
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('practice'),
          home: PracticeScreen(
            initialScore: source.parts.first.score!,
            initialPiano: chosen!,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('钢琴伴奏'));
      await tester.pumpAndSettle();
      final selected = find.widgetWithText(ChoiceChip, '原谱钢琴');
      await tester.ensureVisible(selected);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(selected).selected, isTrue);
      expect(find.text('MIDI 原轨'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
