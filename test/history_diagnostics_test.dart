import 'dart:convert';
import 'dart:io';

import 'package:cello_practice/core/audio/note_converter.dart';
import 'package:cello_practice/core/score/practice_diagnostic_engine.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/sample_scores.dart';
import 'package:cello_practice/ui/practice_report_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Per-note practice results', () {
    test(
      'silence cannot imply mastery, pitch direction or a physical cause',
      () {
        for (final score in [
          SampleScores.openStringsWarmup,
          SampleScores.twinkleLittleStar,
        ]) {
          for (final note in score.allNotes) {
            note.isEvaluated = true;
          }
          final report = PracticeDiagnosticEngine.analyze(
            score,
            inTuneCount: 0,
            sharpCount: 0,
            flatCount: 0,
            missedCount: score.totalNotesCount,
          );
          expect(report.hasEvidence, isFalse);
          expect(report.diagnostics, isEmpty);
          expect(report.suggestedStartIndex, isNull);
          expect(report.completionScore, 0);
        }
      },
    );

    test(
      'loop totals cannot inflate results and skipped notes reduce coverage',
      () {
        final score = SampleScores.openStringsWarmup;
        score.allNotes.last
          ..isEvaluated = true
          ..evaluationStatus = PitchStatus.inTune;
        final report = PracticeDiagnosticEngine.analyze(
          score,
          inTuneCount: 18,
          sharpCount: 0,
          flatCount: 0,
          missedCount: 0,
        );
        expect(report.recognizedCount, 1);
        expect(report.overallScore, 100);
        expect(report.completionScore, (100 / score.totalNotesCount).round());
        expect(report.missedCount, score.totalNotesCount - 1);
        expect(report.diagnostics, isEmpty);
      },
    );

    test('measure retry stays within inclusive practice bounds', () {
      final score = SampleScores.twinkleLittleStar;
      for (final note in score.allNotes) {
        note.isEvaluated = true;
        note.evaluationStatus = PitchStatus.inTune;
      }
      score.allNotes[1]
        ..evaluationStatus = PitchStatus.flat
        ..detectedCents = -25;
      final report = PracticeDiagnosticEngine.analyze(
        score,
        startIndex: 1,
        endIndex: 2,
        inTuneCount: 99,
        sharpCount: 0,
        flatCount: 0,
        missedCount: 0,
      );
      expect(report.totalNotes, 2);
      expect(report.overallScore, 50);
      expect(report.completionScore, 100);
      expect(report.flatCount, 1);
      expect(report.suggestedStartIndex, 1);
      expect(report.suggestedEndIndex, 2);
      expect(report.focusText, contains('偏低 25 音分'));
    });
  });

  group('Practice data on disk', () {
    late Directory dir;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('practice-data-');
    });
    tearDown(() async {
      await dir.delete(recursive: true);
    });

    test(
      'guided passes survive restart without inflating timed intonation',
      () async {
        final history = PracticeHistoryManager.inDirectory(dir);
        await history.initialize();
        PracticeRecord attempt(bool wait) => PracticeRecord(
          id: 'guided-$wait',
          scoreId: 'study',
          scoreTitle: '练习曲',
          timestamp: DateTime.now(),
          durationSeconds: 10,
          totalNotes: 4,
          inTuneNotes: wait ? 4 : 1,
          accuracy: wait ? 100 : 25,
          stageLevel: '初级',
          waitForPitch: wait,
        );
        history.addRecord(attempt(true));
        await history.pendingWrites;
        final reopened = PracticeHistoryManager.inDirectory(dir);
        await reopened.initialize();
        expect(reopened.records.single.waitForPitch, isTrue);
        expect(reopened.hasTimedPractice, isFalse);
        expect(reopened.allBadges.where((b) => b.isUnlocked).map((b) => b.id), [
          'badge_first_note',
        ]);
        reopened.addRecord(attempt(false));
        expect(reopened.totalPracticeSeconds, 20);
        expect(reopened.averageAccuracy, 25);
        expect(reopened.hasTimedPractice, isTrue);
        await reopened.pendingWrites;
      },
    );

    test(
      'empty first launch, serialized saves, weighted accuracy and no fake mastery',
      () async {
        final history = PracticeHistoryManager.inDirectory(dir);
        await history.initialize();
        expect(history.records, isEmpty);
        expect(history.allBadges.where((b) => b.isUnlocked), isEmpty);
        for (final count in [1, 9]) {
          history.addRecord(
            PracticeRecord(
              id: 'test-$count',
              scoreId: 'bach_minuet_1',
              scoreTitle: '小步舞曲',
              timestamp: DateTime.now(),
              durationSeconds: count,
              totalNotes: 10,
              recognizedNotes: count,
              inTuneNotes: count == 1 ? 1 : 0,
              accuracy: count == 1 ? 100 : 0,
              stageLevel: '初级进阶',
            ),
          );
        }
        await history.pendingWrites;
        final reopened = PracticeHistoryManager.inDirectory(dir);
        await reopened.initialize();
        expect(reopened.storageWarning, isNull);
        expect(reopened.records.map((r) => r.id), ['test-9', 'test-1']);
        expect(reopened.totalPracticeSeconds, 10);
        expect(reopened.totalNotesPracticed, 10);
        expect(reopened.averageAccuracy, 10);
        expect(reopened.allBadges.where((b) => b.isUnlocked).map((b) => b.id), [
          'badge_first_note',
        ]);
        expect(reopened.findScore('no_existing_score'), isNull);
      },
    );

    test(
      'reimporting the same MusicXML preserves its identity across restarts',
      () async {
        final history = PracticeHistoryManager.inDirectory(dir);
        final bytes = utf8.encode('''<score-partwise version="3.1">
        <work><work-title>长弓</work-title></work>
        <part-list><score-part id="P1"><part-name>Cello</part-name></score-part></part-list>
        <part id="P1"><measure number="1">
          <attributes><divisions>1</divisions><time><beats>4</beats><beat-type>4</beat-type></time><clef><sign>F</sign><line>4</line></clef></attributes>
          <note><pitch><step>D</step><octave>3</octave></pitch><duration>4</duration><type>whole</type></note>
        </measure></part></score-partwise>''');
        final original = await history.importScore(bytes, 'study.musicxml');
        final reopened = PracticeHistoryManager.inDirectory(dir);
        await reopened.initialize();
        expect(reopened.findScore(original.id)?.title, '长弓');
        expect(
          (await reopened.importScore(bytes, 'another-name.musicxml')).id,
          original.id,
        );
        expect(reopened.importedScores, hasLength(1));
        expect(reopened.findScore(original.id)?.allNotes.single.midi, 50);
      },
    );
  });

  testWidgets(
    'silent report hides percentage and stops playback before retry',
    (tester) async {
      final score = SampleScores.openStringsWarmup;
      final report = PracticeDiagnosticEngine.analyze(
        score,
        inTuneCount: 0,
        sharpCount: 0,
        flatCount: 0,
        missedCount: score.totalNotesCount,
      );
      final events = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => PracticeReportDialog.show(
                  context,
                  report: report,
                  onRetry: () => events.add('retry'),
                  onReplay: () async {
                    events.add('play');
                  },
                  onStopReplay: () => events.add('stop'),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.textContaining('%'), findsNothing);
      await tester.tap(find.text('听本轮录音'));
      await tester.tap(find.text('再练一遍'));
      await tester.pumpAndSettle();
      expect(events, ['play', 'stop', 'retry']);
    },
  );
}
