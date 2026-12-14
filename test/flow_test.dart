import 'dart:io';
import 'package:cello_practice/core/audio/tone_audio_service.dart';
import 'package:cello_practice/core/score/musescore_parser.dart';
import 'package:cello_practice/core/score/piano_arrangement.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_import.dart';
import 'package:cello_practice/ui/import_score_screen.dart';
import 'package:cello_practice/ui/practice_screen.dart';
import 'package:cello_practice/ui/sheet_music_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ScoreImport source;
  setUpAll(() async {
    final data = await rootBundle.load('examples/Flow.musicxml');
    source = await ScoreImport.read(
      Uint8List.sublistView(data),
      'Flow.musicxml',
    );
  });

  test('Flow retains tuplets, tempo map and accompaniment on disk', () async {
    final dir = await Directory.systemTemp.createTemp('flow-test-');
    addTearDown(() => dir.delete(recursive: true));
    final history = PracticeHistoryManager.inDirectory(dir);
    await history.initialize();
    final score = await history.addImport(source, source.parts.first);
    final opened = PracticeHistoryManager.inDirectory(dir);
    await opened.initialize();
    final restored = opened.importedScores.single;
    for (final s in [score, restored]) {
      expect(s.title, '流光');
      expect(s.totalNotesCount, 42);
      expect(s.measures, hasLength(8));
      expect(s.tempoChanges.map((p) => p.bpm), [60, 84, 66]);
      expect(s.tempoChanges.map((p) => p.beat.round()), [8, 16, 24]);
      expect(
        s.timeline.secondsBetween(0, 32, 72),
        closeTo(8 * 60 / 72 + 8 + 8 * 60 / 84 + 8 * 60 / 66, 1e-7),
      );
      expect(PianoArrangement(s).notes(PianoStyle.original), hasLength(56));
      for (final (i, m) in s.measures.indexed) {
        expect(m.startBeat, closeTo(i * 4, 1e-6));
        expect(m.actualDurationBeats, closeTo(4, 1e-6));
      }
      for (final (bar, count) in [(3, 5), (4, 6), (5, 7)]) {
        final notes = s.measures[bar - 1].notes;
        for (int j = 0; j < count; j++) {
          expect(notes[j].tupletSize, count);
          expect(notes[j].tupletIndex, j);
          expect(notes[j].tripletIndex, isNull);
          expect(notes[j].writtenBeats, closeTo(.5, 1e-8));
          expect(
            notes[j].startBeat,
            closeTo(4 * (bar - 1) + 2 * j / count, 1e-8),
          );
        }
        expect(notes.last.tupletIndex, isNull);
        expect(notes.last.writtenBeats, 2);
      }
    }
  });

  for (final count in [5, 6, 7]) {
    test(
      'MSCX $count:4 with a rest and a tempo change keeps exact boundaries',
      () {
        const chord =
            '<Chord><durationType>16th</durationType><Note><pitch>50</pitch></Note></Chord>';
        const rest = '<Rest><durationType>16th</durationType></Rest>';
        final text =
            """<museScore version="4.0"><Score><Staff id="1"><Measure><voice>
        <Tempo><tempo>1</tempo></Tempo>
        <Tuplet><normalNotes>4</normalNotes><actualNotes>$count</actualNotes><baseNote>16th</baseNote></Tuplet>
        $chord$rest<Tempo><tempo>1.5</tempo></Tempo>${chord * (count - 2)}<endTuplet/>
        <Rest><durationType>half</durationType><dots>1</dots></Rest>
        </voice></Measure></Staff></Score></museScore>""";
        final score = MuseScoreParser.parseMusicXmlString(text, 'native')!;
        expect(score.tempoChanges.single.beat, closeTo(2 / count, 1e-8));
        expect(score.tempoChanges.single.bpm, 90);
        expect(score.allNotes[1].isRest, isTrue);
        expect(score.allNotes[1].tupletIndex, 1);
        expect(score.allNotes.last.startBeat, closeTo(1, 1e-8));
        expect(
          MuseScoreParser.parseMusicXmlString(
            text.replaceFirst(rest, ''),
            'short',
          ),
          isNull,
        );
        expect(
          MuseScoreParser.parseMusicXmlString(
            text.replaceFirst('normalNotes>4', 'normalNotes>3'),
            'bad',
          ),
          isNull,
        );
      },
    );
  }

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets(
      'choosing a tempo mark moves the preview, practice reflects local BPM at $size',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        tester.platformDispatcher.textScaleFactorTestValue = 1.35;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        ToneAudioService().isAudioEnabled = false;
        addTearDown(() => ToneAudioService().isAudioEnabled = true);
        await tester.pumpWidget(
          MaterialApp(home: ImportScoreScreen(source: source, piano: true)),
        );
        await tester.pumpAndSettle();
        final segments = find.text('按原谱变速 · 点选起点试听');
        await tester.dragUntilVisible(
          segments,
          find.byType(ListView).first,
          const Offset(0, -65),
        );
        await tester.pumpAndSettle();
        final mark = find.text('第 3 小节 · 60 BPM');
        final strip = find.byKey(const ValueKey('tempo-preview'));
        await tester.ensureVisible(strip);
        await tester.pumpAndSettle();
        await tester.dragUntilVisible(mark, strip, const Offset(-97, 0));
        await tester.pumpAndSettle();
        await tester.tap(mark);
        await tester.pumpAndSettle();
        await tester.dragUntilVisible(
          find.text('第 3 小节'),
          find.byType(ListView).first,
          const Offset(0, 60),
        );
        await tester.pumpAndSettle();
        expect(find.text('第 3 小节'), findsOneWidget);
        expect(
          tester
              .widget<SheetMusicWidget>(find.byType(SheetMusicWidget))
              .activeNoteIndex,
          8,
        );
        final score = source.parts.first.score!;
        await tester.pumpWidget(
          MaterialApp(
            key: const ValueKey('practice'),
            home: PracticeScreen(
              initialScore: score,
              initialIndex: 8,
              initialRangeStart: 8,
              initialTempo: 54,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('45 BPM'), findsOneWidget);
        expect(find.text('五连音 · 1/5'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
