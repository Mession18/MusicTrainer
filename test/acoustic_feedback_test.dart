import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cello_practice/core/audio/audio_recorder_service.dart';
import 'package:cello_practice/core/audio/note_converter.dart';
import 'package:cello_practice/core/score/note_evidence.dart';
import 'package:cello_practice/core/score/practice_diagnostic_engine.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/practice_report_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MusicalScore _score(List<int> midi, {double beats = 1, int? tie, int? gap}) =>
    MusicalScore(
      id: 'feedback',
      title: '听一听',
      composer: '',
      tempoBpm: 60,
      measures: [
        ScoreMeasure(
          number: 1,
          notes: [
            for (var i = 0; i < midi.length; i++)
              ScoreNote(
                id: i,
                midi: midi[i],
                noteName: NoteConverter.noteNames[midi[i] % 12],
                octave: midi[i] ~/ 12 - 1,
                startBeat: i * beats + (gap != null && i >= gap ? 1 : 0),
                durationBeats: beats,
                measureNumber: 1,
                isRest: midi[i] == 0,
                tiedFromPrevious: i == tie,
              ),
          ],
        ),
      ],
    );

PracticeDiagnosticReport _report(
  MusicalScore score, {
  int start = 0,
  int? end,
  bool wait = false,
}) => PracticeDiagnosticEngine.analyze(
  score,
  startIndex: start,
  endIndex: end,
  waitForPitch: wait,
  inTuneCount: 0,
  sharpCount: 0,
  flatCount: 0,
  missedCount: 0,
);

void _play(
  ScoreNote note, {
  int lead = 0,
  int tail = 0,
  double cents = 0,
  int? frames,
  bool complete = true,
  bool wait = false,
  double? Function(int)? detector,
}) {
  final evidence = NoteEvidence();
  final count = frames ?? (note.durationBeats * 44100 / 1024).round();
  for (var i = 0; i < count; i++) {
    final value = i < lead || i >= count - tail
        ? null
        : detector != null
        ? detector(i)
        : cents;
    if (evidence.add(note.midi, value, wait: wait)) break;
  }
  evidence.finish(
    note,
    note.durationBeats * 1000,
    wait: wait,
    complete: complete,
  );
}

void main() {
  test('late and short on one note count only once, independent of pitch', () {
    final score = _score([50, 52], beats: 2);
    _play(score.allNotes.first, lead: 5, cents: 25);
    _play(score.allNotes.last, lead: 21, tail: 20, cents: -22);
    final r = _report(score);
    expect((r.overallScore, r.rhythmScore, r.rhythmSamples), (0, 50, 2));
    expect((r.shortCount, r.lateCount), (1, 1));
    expect((r.stabilityScore, r.stabilitySamples), (100, 1));
    expect((r.gapCount, r.gapSamples), (1, 1));
    expect(_report(score, end: 0).rhythmScore, isNull);
    expect(_report(score, start: 1).gapCount, isNull);
    expect(_report(score, wait: true).hasSoundFeedback, isFalse);
  });

  test('a pitch change can arrive late with no silent gap', () {
    final score = _score([50, 52]);
    _play(score.allNotes.first);
    _play(score.allNotes.last, detector: (i) => i < 12 ? -200 : 0);
    final r = _report(score);
    expect((r.rhythmScore, r.gapCount, r.overallScore), (50, 0, 100));
    expect(r.gapDetail, isNull);
    _play(score.allNotes.last, lead: 6);
    expect(_report(score).rhythmScore, 100, reason: 'modest capture latency');
    _play(score.allNotes.last, cents: -200);
    expect(_report(score).rhythmScore, isNull, reason: 'one sustained pitch');
  });

  test('long-tone stability ignores edges, not drift through the middle', () {
    final score = _score([50, 52], beats: 2);
    _play(score.allNotes.first, detector: (i) => i < 9 || i > 75 ? 30 : 0);
    _play(score.allNotes.last, detector: (i) => i % 3 == 0 ? 25 : 0);
    final r = _report(score);
    expect(r.overallScore, 100);
    expect(_report(score, end: 0).stabilityScore, 100);
    expect(_report(score, start: 1).stabilityScore, 67);
    expect((r.stabilitySamples, r.stabilityScore), (2, 84));
    expect(r.focusText, contains('E3 长音中段'));
    expect((r.suggestedStartIndex, r.suggestedEndIndex), (1, 1));
    score.resetAllEvaluations();
    expect(_report(score).hasSoundFeedback, isFalse);
    expect(score.allNotes.first.soundWindow, isNull);
    _play(score.allNotes.first, detector: (i) => i.isEven ? 25 : -25);
    final unstable = _report(score);
    expect(unstable.hasEvidence, isFalse);
    expect(unstable.stabilityScore, 0);
    expect(unstable.performanceGrade, contains('未计算音准率'));
  });

  test('one sustained pitch cannot earn credit for multiple clear attacks', () {
    final score = _score([50, 50]);
    _play(score.allNotes.first);
    _play(score.allNotes.last);
    final held = _report(score);
    expect((held.rhythmSamples, held.rhythmScore, held.gapCount), (1, null, 0));
    _play(score.allNotes.first, tail: 5);
    _play(score.allNotes.last, lead: 5);
    final r = _report(score);
    expect((r.rhythmScore, r.gapCount), (100, 1));
    expect(r.gapDetail, contains('D3 → D3'));
    expect(r.gapDetail, contains('232 毫秒'));
    expect(r.focusText, r.gapDetail);
    expect((r.suggestedStartIndex, r.suggestedEndIndex), (0, 1));
    expect(r.transition, isNull);
  });

  test('ties preserve pitch results but do not ask for a bow change', () {
    final score = _score([50, 50], tie: 1);
    _play(score.allNotes.first, tail: 7);
    _play(score.allNotes.last, lead: 14, cents: -23);
    final r = _report(score);
    expect((r.flatCount, r.overallScore), (1, 50));
    expect((r.timedCount, r.lateCount, r.rhythmSamples), (1, 0, 1));
    expect((r.gapCount, r.gapSamples, r.transition), (null, 0, null));
    expect(r.focusText, contains('偏低'));
  });

  test('gaps never bridge rests, written spaces, pauses or missing data', () {
    for (final score in [
      _score([50, 0, 52]),
      _score([50, 52], gap: 1),
      _score([50, 50, 52]),
    ]) {
      _play(score.allNotes.first, tail: 6);
      _play(score.allNotes.last, lead: 6);
      if (score.allNotes.length == 3) {
        _play(score.allNotes[1], complete: false);
      }
      expect(_report(score).gapCount, isNull);
    }
  });

  test('restarting a paused note cannot splice two unrelated edges', () {
    final score = _score([50, 52, 54]);
    final evidence = NoteEvidence();
    void take(int index, {int lead = 0, int tail = 0, bool full = true}) {
      final note = score.allNotes[index];
      for (var i = 0; i < 43; i++) {
        final silent = i < lead || i >= 43 - tail;
        evidence.add(note.midi, silent ? null : 0, wait: false);
      }
      evidence.finish(note, 1000, complete: full);
      evidence.reset();
    }

    take(0, tail: 7);
    take(1, full: false);
    take(1, lead: 8);
    expect(_report(score).gapCount, isNull);
    take(2);
    final result = _report(score);
    expect((result.gapCount, result.gapSamples), (0, 1));
    expect(result.recognizedCount, 3);
  });

  test('weak, truncated, guided and fast notes are not assigned zeroes', () {
    final score = _score([50, 52, 54, 55, 57, 59], beats: 2);
    final n = score.allNotes;
    _play(n[0], detector: (i) => i % 6 < 3 ? 0 : null);
    _play(n[1], detector: (_) => double.nan);
    _play(n[2], frames: 40);
    _play(n[3], complete: false);
    _play(n[4], wait: true);
    _play(n[5], detector: (i) => i < 26 ? 0 : null);
    final r = _report(score);
    expect(r.hasEvidence, isTrue);
    expect(r.hasSoundFeedback, isFalse);
    expect(r.timedCount, 0);
    final fast = _score([50, 52], beats: .25);
    for (final note in fast.allNotes) {
      _play(note);
    }
    expect(_report(fast).hasSoundFeedback, isFalse);
  });

  test('PCM detector observes a break across adjacent same-pitch windows', () {
    final score = _score([50, 50]);
    const rate = 44100;
    final pcm = Int16List(rate * 2);
    final frequency = NoteConverter.midiToFrequency(50);
    for (var i = 0; i < pcm.length; i++) {
      if ((i - rate).abs() < rate * .16) continue;
      pcm[i] = (15000 * math.sin(2 * math.pi * frequency * i / rate)).round();
    }
    final processor = PcmPitchProcessor();
    final evidence = NoteEvidence();
    for (var i = 0; i < 2; i++) {
      final note = score.allNotes[i];
      processor.add(pcm.buffer.asUint8List(i * rate * 2, rate * 2), (pitch) {
        final cents = pitch == null
            ? null
            : NoteConverter.evaluateAgainstTarget(
                pitch.frequency,
                note.midi,
              ).cents;
        evidence.add(note.midi, cents, wait: false);
      });
      evidence.finish(note, 1000);
      evidence.reset();
    }
    final report = _report(score);
    expect((report.recognizedCount, report.gapCount), (2, 1));
    expect(report.gapDetail, contains('D3 → D3'));
  });

  testWidgets('score explanations fit a small phone and expose sample counts', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final score = _score([50, 52], beats: 2);
    _play(score.allNotes.first);
    _play(score.allNotes.last);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PracticeReportDialog(report: _report(score), onRetry: () {}),
        ),
      ),
    );
    expect(find.text('跟拍 100%'), findsOneWidget);
    expect(find.text('长音稳定 100%'), findsOneWidget);
    expect(find.text('衔接间隙 0 次'), findsOneWidget);
    final summary = find.text('查看计算依据');
    await tester.ensureVisible(summary);
    await tester.pumpAndSettle();
    await tester.tap(summary);
    await tester.pumpAndSettle();
    expect(find.textContaining('取 2 个能分辨起音'), findsOneWidget);
    expect(find.textContaining('取 2 个长音'), findsOneWidget);
    expect(find.textContaining('1 处相邻音'), findsOneWidget);
    expect(find.textContaining('无法判断运弓动作'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
