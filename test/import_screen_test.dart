import 'dart:io';

import 'package:cello_practice/core/score/import_part.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_import.dart';
import 'package:cello_practice/ui/import_score_screen.dart';
import 'package:cello_practice/ui/sheet_music_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ScoreImport source;
  setUpAll(() async {
    source = await ScoreImport.read(
      await File('examples/Riverside.mid').readAsBytes(),
      'Riverside.mid',
    );
  });

  test('Riverside saves three distinct parts across a restart', () async {
    final dir = await Directory.systemTemp.createTemp('cello-midi-');
    addTearDown(() => dir.delete(recursive: true));
    final library = PracticeHistoryManager.inDirectory(dir);
    expect(source.parts, hasLength(3));
    final cello = source.parts.first.score!;
    expect(cello.title, '溪边散步');
    expect(cello.measures, hasLength(6));
    expect(cello.tempoBpm, 80);
    expect(cello.allNotes.where((n) => n.tiedFromPrevious), hasLength(1));
    for (final part in source.parts) {
      await library.addImport(source, part);
    }
    final low = source.parts.last;
    final lowId = source.idFor(low);
    expect(
      (await library.importScore(
        source.bytes,
        'renamed.midi',
        partKey: low.key,
      )).id,
      lowId,
    );
    final restored = PracticeHistoryManager.inDirectory(dir);
    await restored.initialize();
    expect(restored.importedScores, hasLength(3));
    for (final part in source.parts) {
      final score = restored.findScore(source.idFor(part))!;
      expect(score.composer, part.label);
      expect(
        score.allNotes.map((n) => n.displayName),
        part.score!.allNotes.map((n) => n.displayName),
      );
    }
    await restored.removeImport(lowId);
    final after = PracticeHistoryManager.inDirectory(dir);
    await after.initialize();
    expect(after.findScore(lowId), isNull);
    expect(after.importedScores, hasLength(2));
  });

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('preview selects a different MIDI melody on $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      ImportPart? chosen;
      final link = size.width > size.height;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  chosen = await Navigator.of(context).push<ImportPart>(
                    MaterialPageRoute(
                      builder: (_) =>
                          ImportScoreScreen(source: source, link: link),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Cello'), findsOneWidget);
      final switcher = find.textContaining('点击切换旋律');
      await tester.ensureVisible(switcher);
      await tester.pumpAndSettle();
      await tester.tap(switcher);
      await tester.pumpAndSettle();
      final low = find.textContaining('取低音');
      await tester.dragUntilVisible(
        low,
        find.byType(ListView).last,
        const Offset(0, -85),
      );
      await tester.pumpAndSettle();
      await tester.tap(low);
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.byType(SheetMusicWidget),
        find.byType(ListView).first,
        const Offset(0, -100),
      );
      await tester.pumpAndSettle();
      final preview = tester.widget<SheetMusicWidget>(
        find.byType(SheetMusicWidget),
      );
      expect(preview.score, same(source.parts.last.score));
      await tester.tap(find.text(link ? '导入并关联' : '导入并练习'));
      await tester.pumpAndSettle();
      expect(chosen, same(source.parts.last));
      expect(tester.takeException(), isNull);
    });
  }
}
