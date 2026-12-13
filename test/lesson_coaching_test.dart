import 'package:cello_practice/core/score/note_evidence.dart';
import 'package:cello_practice/core/score/practice_diagnostic_engine.dart';
import 'package:cello_practice/core/score/sample_scores.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/practice_report_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PracticeDiagnosticReport _analyze(
  MusicalScore score, {
  PracticeDiagnosticReport? previous,
  int start = 0,
  int? end,
  bool guided = false,
  double? bpm,
}) => PracticeDiagnosticEngine.analyze(
  score,
  inTuneCount: 0,
  sharpCount: 0,
  flatCount: 0,
  missedCount: 0,
  startIndex: start,
  endIndex: end,
  waitForPitch: guided,
  previous: previous,
  tempoBpm: bpm,
);

void _play(
  ScoreNote note, {
  int lead = 0,
  int tail = 0,
  double cents = 0,
  int? frames,
  bool complete = true,
  bool guided = false,
}) {
  final evidence = NoteEvidence();
  final duration = note.durationBeats * 1000;
  final count = frames ?? (duration / 1000 * 44100 / 1024).round();
  for (var i = 0; i < count; i++) {
    final value = i < lead || i >= count - tail ? null : cents;
    if (evidence.add(note.midi, value, wait: guided)) break;
  }
  evidence.finish(note, duration, wait: guided, complete: complete);
}

void main() {
  test('long note evidence separates pitch from the amount of sound', () {
    final score = SampleScores.openStringsWarmup;
    _play(score.allNotes.first, tail: 86);
    final r = _analyze(score, end: 0);
    expect(r.overallScore, 100);
    expect(r.completionScore, 100);
    expect(r.timedCount, 1);
    expect(r.shortCount, 1);
    expect(r.lateCount, 0);
    expect(r.focusText, contains('长音偏短'));
    expect(r.focusTip, contains('约有 2.0 拍'));
    expect(r.suggestedStartIndex, 0);
    expect(r.suggestedEndIndex, 0);
    score.resetAllEvaluations();
    expect(score.allNotes.first.timing, isNull);
  });

  test('late sound uses the metrical location including a pickup', () {
    final pickup = ScoreNote(
      id: 1,
      midi: 50,
      noteName: 'D',
      octave: 3,
      durationBeats: 1,
      startBeat: 0,
      measureNumber: 1,
    );
    final score = MusicalScore(
      id: 'pickup',
      title: '弱起',
      composer: '',
      measures: [
        ScoreMeasure(
          number: 1,
          notes: [pickup],
          isPickup: true,
          timeSignatureNumerator: 3,
        ),
      ],
    );
    _play(pickup, lead: 13);
    final r = _analyze(score);
    expect(r.lateCount, 1);
    expect(r.shortCount, 0);
    expect(r.focusTip, contains('第 3 拍'));
    expect(r.focusText, contains('较晚听到琴声'));
  });

  test('no timing inference on paused, sparse, silent, or guided data', () {
    final score = SampleScores.openStringsWarmup;
    final notes = score.allNotes;
    _play(notes[0], tail: 78, complete: false);
    _play(notes[1], frames: 60);
    _play(notes[2], lead: 172);
    _play(notes[3], lead: 120, guided: true);
    final r = _analyze(score);
    expect(r.timedCount, 0);
    expect(r.recognizedCount, 3);
    expect(r.focusText, isNull);
    expect(r.lateCount, 0);
    expect(r.shortCount, 0);
    _play(notes[0], tail: 76);
    expect(_analyze(score, guided: true).timedCount, 0);
    expect(_analyze(score, guided: true).focusText, isNull);
  });

  test(
    'pitch guidance considers open string, stopped note and wrong pitch',
    () {
      final score = SampleScores.twinkleLittleStar;
      _play(score.allNotes.first, cents: -19);
      expect(_analyze(score).focusTip, contains('调音器'));
      _play(score.allNotes[4], cents: 27);
      _play(score.allNotes[5], cents: 18);
      final r = _analyze(score);
      expect(r.suggestedStartIndex, 4);
      expect(r.suggestedEndIndex, 6);
      expect(r.focusText, contains('第 1 拍'));
      expect(r.diagnostics.first.recommendedPositionIndex, 1);
      expect(r.focusTip, contains('弦枕'));
      _play(score.allNotes[4], cents: -26);
      expect(_analyze(score).focusTip, contains('琴码'));
      _play(score.allNotes[4], cents: -110);
      expect(_analyze(score).focusTip, contains('核对用弦'));
    },
  );

  test('comparison snapshots prior results for exactly the retried bar', () {
    final score = SampleScores.twinkleLittleStar;
    _play(score.allNotes.first);
    _play(score.allNotes[4], cents: 35);
    _play(score.allNotes[6], tail: 40);
    final first = _analyze(score);
    score.resetAllEvaluations();
    for (var i = 4; i <= 6; i++) {
      _play(score.allNotes[i]);
    }
    final second = _analyze(score, start: 4, end: 6, previous: first, bpm: 57);
    final prior = second.previousPass!;
    expect(prior.tempoBpm, score.tempoBpm);
    expect(prior.accuracy, 50);
    expect(prior.coverage, 67);
    expect(prior.shortCount, 1);
    expect(second.overallScore, 100);
    expect(second.completionScore, 100);
    expect(second.tempoBpm, 57);
    final original = _analyze(score, start: 4, end: 6, previous: second);
    expect(original.previousPass!.tempoBpm, 57);
    expect(original.tempoBpm, score.tempoBpm);
  });

  test('comparisons reject missing evidence, changed mode, range or score', () {
    final score = SampleScores.openStringsWarmup;
    _play(score.allNotes[0]);
    final first = _analyze(score, end: 1);
    expect(_analyze(score, previous: first).previousPass, isNull);
    expect(
      _analyze(score, guided: true, end: 1, previous: first).previousPass,
      isNull,
    );
    final other = SampleScores.twinkleLittleStar;
    _play(other.allNotes[0]);
    expect(_analyze(other, end: 0, previous: first).previousPass, isNull);
    score.resetAllEvaluations();
    expect(_analyze(score, end: 1, previous: first).previousPass, isNull);
    _play(score.allNotes[1]);
    expect(
      _analyze(score, start: 1, end: 1, previous: first).previousPass,
      isNull,
    );
  });

  testWidgets('tuner pauses replay and returns to the open-string report', (
    tester,
  ) async {
    final score = SampleScores.openStringsWarmup;
    _play(score.allNotes[0], cents: 16);
    final result = _analyze(score, end: 0);
    int stops = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => PracticeReportDialog.show(
                context,
                report: result,
                onRetry: () {},
                onStopReplay: () => stops++,
              ),
              child: const Text('查看'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('查看'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('去调音'));
    await tester.tap(find.text('去调音'));
    await tester.pumpAndSettle();
    expect(stops, 1);
    expect(find.text('空弦调音'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.textContaining('偏高 16 音分'), findsOneWidget);
    await tester.tap(find.text('完成练习'));
    await tester.pumpAndSettle();
  });

  for (final guided in [false, true]) {
    testWidgets(
      'comparison and review controls on small screens, guided=$guided',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 568);
        tester.platformDispatcher.textScaleFactorTestValue = 1.35;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        final score = SampleScores.twinkleLittleStar;
        _play(score.allNotes[4], guided: guided);
        final first = _analyze(score, guided: guided);
        score.resetAllEvaluations();
        _play(score.allNotes[4], guided: guided);
        _play(score.allNotes[5], cents: guided ? 1 : 24, guided: guided);
        _play(score.allNotes[6], guided: guided);
        final next = _analyze(
          score,
          start: 4,
          end: 6,
          guided: guided,
          bpm: 57,
          previous: first,
        );
        final calls = <(String, int, int)>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => PracticeReportDialog.show(
                    context,
                    report: next,
                    waitForPitch: guided,
                    onRetry: () {},
                    onPracticeRange: (a, b) => calls.add(('loop', a, b)),
                    onRetestRange: (a, b) => calls.add(('retest', a, b)),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        );
        for (final (label, action) in [
          if (!guided) ('75% 速度循环', 'loop'),
          (guided ? '原速跟练' : '原速复测', 'retest'),
        ]) {
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
          expect(find.textContaining('上轮 → 本轮'), findsOneWidget);
          if (guided) {
            expect(find.textContaining('音准率  '), findsNothing);
            expect(find.textContaining('BPM'), findsNothing);
            expect(find.textContaining('1 → 3'), findsOneWidget);
          } else {
            expect(find.textContaining('76 → 57 BPM'), findsOneWidget);
            expect(find.textContaining('100% → 67%'), findsOneWidget);
          }
          final button = find.text(label);
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(calls.last, (action, 4, 6));
          expect(tester.takeException(), isNull);
        }
      },
    );
  }
}
