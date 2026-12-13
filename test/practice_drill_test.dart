import 'package:cello_practice/core/audio/note_converter.dart';
import 'package:cello_practice/core/score/note_evidence.dart';
import 'package:cello_practice/core/score/practice_diagnostic_engine.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/practice_report_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MusicalScore _score(
  List<int> pitches, {
  double beats = 1,
  int perBar = 4,
  bool pickup = false,
  int? space,
  Set<int> ties = const {},
}) => MusicalScore(
  id: 'test',
  title: '小段练习',
  composer: '',
  measures: [
    for (var first = 0; first < pitches.length; first += perBar)
      ScoreMeasure(
        number: first ~/ perBar + 1,
        timeSignatureNumerator: pickup ? 3 : 4,
        isPickup: pickup && first == 0,
        notes: [
          for (int i = first; i < first + perBar && i < pitches.length; i++)
            ScoreNote(
              id: i + 100, // not a flat index
              midi: pitches[i],
              noteName: NoteConverter.noteNames[pitches[i] % 12],
              octave: pitches[i] ~/ 12 - 1,
              measureNumber: first ~/ perBar + 1,
              durationBeats: beats,
              startBeat: i * beats + (space != null && i >= space ? 1 : 0),
              isRest: pitches[i] == 0,
              tiedFromPrevious: ties.contains(i),
            ),
        ],
      ),
  ],
);

void _play(
  ScoreNote note, {
  double cents = 0,
  int lead = 0,
  int tail = 0,
  bool complete = true,
  NoteEvidence? stream,
}) {
  final e = stream ?? NoteEvidence();
  final frames = (note.durationBeats * 44100 / 1024).round();
  for (var i = 0; i < frames; i++) {
    final value = i < lead || i >= frames - tail ? null : cents;
    e.add(note.midi, value, wait: false);
  }
  e.finish(note, note.durationBeats * 1000, complete: complete);
  e.reset();
}

PracticeDiagnosticReport _report(
  MusicalScore score, {
  int start = 0,
  int? end,
  bool adaptive = false,
  bool wait = false,
  PracticeDiagnosticReport? previous,
}) => PracticeDiagnosticEngine.analyze(
  score,
  inTuneCount: 0,
  sharpCount: 0,
  flatCount: 0,
  missedCount: 0,
  startIndex: start,
  endIndex: end,
  adaptive: adaptive,
  waitForPitch: wait,
  tempoBpm: 60,
  previous: previous,
);

PracticeDiagnosticReport _many() {
  final score = _score(List.generate(14, (i) => i.isEven ? 52 : 53));
  const errors = <int, double>{1: 11, 4: 25, 5: 47, 8: -66, 11: 21, 13: -19};
  for (final (i, n) in score.allNotes.indexed) {
    _play(n, cents: errors[i] ?? 0);
  }
  return _report(score, adaptive: true);
}

void main() {
  test('issues retain printed pickup positions and survive a score reset', () {
    final score = _score([50, 52, 53, 55], beats: .5, pickup: true);
    final n = score.allNotes;
    _play(n[0], cents: -45);
    _play(n[1], cents: 24.5);
    _play(n[2]);
    _play(n[3], cents: -31, complete: false);
    final r = _report(score, start: 1);
    final issue = r.noteIssues.single;
    expect((issue.index, issue.measureNumber, issue.beat), (1, 1, 2));
    expect(issue.location, '第 1 小节第 2 拍第 2 音');
    expect(issue.noteName, 'E3');
    expect(issue.cents, 24.5);
    expect(issue.detail, contains('偏高 25 音分'));
    expect(issue.tip, contains('弦枕'));
    final drill = r.drills.single;
    expect((drill.start, drill.end), (1, 2));
    expect(drill.focus, same(issue));
    expect(_report(score, wait: true).noteIssues, isEmpty);
    expect(_report(score, wait: true).drills, isEmpty);
    score.resetAllEvaluations();
    expect(_report(score).noteIssues, isEmpty);
    expect(drill.title, 'E3 → F3');
    expect(r.noteIssues.single.cents, 24.5);
    expect(r.noteIssues.clear, throwsUnsupportedError);
    expect(r.drills.clear, throwsUnsupportedError);
  });

  test(
    'three distinct local exercises prioritise clear errors and retain score order in the log',
    () {
      final r = _many();
      expect(r.noteIssues.map((e) => e.index), [1, 4, 5, 8, 11, 13]);
      expect(r.drills.map((d) => d.focus.index), [8, 5, 11]);
      expect(r.drills.first.tip, contains('核对用弦'));
      expect(r.noteIssues.last.tip, contains('琴码'));
      final used = <int>{};
      for (final d in r.drills) {
        expect(d.focus.index, inInclusiveRange(d.start, d.end));
        expect(d.end - d.start + 1, inInclusiveRange(1, 4));
        for (int i = d.start; i <= d.end; i++) {
          expect(used.add(i), isTrue);
        }
      }
      expect(r.transition, isNotNull);
    },
  );

  test(
    'rests, missing notes, timeline gaps and resumed takes separate drills',
    () {
      for (final kind in ['rest', 'unheard', 'space', 'resume']) {
        final score = _score([
          50,
          kind == 'rest' ? 0 : 52,
          53,
        ], space: kind == 'space' ? 2 : null);
        final stream = NoteEvidence();
        _play(score.allNotes[0], stream: stream);
        if (kind != 'unheard') _play(score.allNotes[1], stream: stream);
        if (kind == 'resume') {
          _play(score.allNotes[2], stream: stream, complete: false);
        }
        _play(score.allNotes[2], cents: -26, stream: stream);
        final d = _report(score).drills.single;
        expect((d.start, d.end), (2, 2), reason: kind);
      }
    },
  );

  test('a tied continuation never becomes a separate attack', () {
    final score = _score([50, 50, 52], ties: {1}, perBar: 1);
    _play(score.allNotes[0]);
    _play(score.allNotes[1], cents: 22);
    _play(score.allNotes[2]);
    final r = _report(score);
    expect(r.transition, isNull);
    expect((r.drills.single.start, r.drills.single.end), (0, 2));
    expect(r.drills.single.tip, contains('不重新起音'));
    final clipped = _report(score, start: 1);
    expect(clipped.noteIssues.single.index, 1);
    expect(clipped.drills, isEmpty);
    final long = _score(List.filled(5, 50), ties: {1, 2, 3, 4});
    for (final n in long.allNotes) {
      _play(n, cents: 20);
    }
    expect(_report(long).drills, isEmpty);
  });

  test(
    'several observations on one note are one issue, without double counting',
    () {
      final score = _score([50, 52], beats: 2);
      _play(score.allNotes.first);
      _play(score.allNotes.last, cents: -23, lead: 21, tail: 20);
      final issue = _report(score).noteIssues.single;
      expect((issue.cents, issue.late, issue.short), (-23, true, true));
      expect(issue.gapMs, greaterThan(200));
      for (final text in ['偏低 23 音分', '起音偏晚', '长音偏短', '未识别到音高']) {
        expect(issue.detail, contains(text));
      }
      _play(score.allNotes.first, tail: 5);
      _play(score.allNotes.last, lead: 5);
      final gap = _report(score);
      expect(gap.noteIssues.single.cents, isNull);
      expect((gap.drills.single.start, gap.drills.single.end), (0, 1));
      expect(_report(score, start: 1).noteIssues, isEmpty);
    },
  );

  test('only compare like-for-like adaptive attempts', () {
    final score = _score([50, 52]);
    _play(score.allNotes.first);
    _play(score.allNotes.last);
    final timed = _report(score);
    final adaptive = _report(score, adaptive: true, previous: timed);
    expect(adaptive.previousPass, isNull);
    expect(_report(score, previous: adaptive).previousPass, isNull);
    expect(_report(score, previous: timed).previousPass, isNotNull);
    expect(
      _report(score, adaptive: true, previous: adaptive).previousPass,
      isNotNull,
    );
    expect(adaptive.noteIssues, isEmpty);
    expect(adaptive.drills, isEmpty);
  });

  test(
    'unsteady sound without pitch direction cannot create a wrong-note drill',
    () {
      final score = _score([52], beats: 2);
      final evidence = NoteEvidence();
      for (var i = 0; i < 86; i++) {
        evidence.add(52, i.isEven ? -25 : 25, wait: false);
      }
      evidence.finish(score.allNotes.single, 2000);
      final r = _report(score);
      expect(r.hasEvidence, isFalse);
      expect(r.noteIssues.single.stability, 0);
      expect(r.noteIssues.single.cents, isNull);
      expect(r.noteIssues.single.detail, '长音稳定 0%');
      expect(r.drills, isEmpty);
    },
  );

  test(
    'silence and legacy aggregate counters cannot invent note locations',
    () {
      final score = _score([50, 52]);
      final aggregate = PracticeDiagnosticEngine.analyze(
        score,
        inTuneCount: 0,
        sharpCount: 2,
        flatCount: 0,
        missedCount: 0,
      );
      expect(aggregate.sharpCount, 2);
      expect(aggregate.noteIssues, isEmpty);
      expect(aggregate.drills, isEmpty);
      _play(score.allNotes.first, lead: 50);
      _play(score.allNotes.last, cents: -30, complete: false);
      final partial = _report(score);
      expect(partial.noteIssues, isEmpty);
      expect(partial.drills, isEmpty);
      _play(score.allNotes.last, cents: 10.1);
      expect(_report(score).noteIssues.single.detail, '偏高超过 10 音分');
    },
  );

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('choose a specific exercise and close replay once at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final r = _many();
      final events = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => PracticeReportDialog.show(
                  context,
                  report: r,
                  onRetry: () {},
                  onPracticeTransition: (_, _) => events.add('pair'),
                  onStopReplay: () => events.add('stop'),
                  onPracticeDrill: (d) =>
                      events.add('${d.focus.index} ${d.start}-${d.end}'),
                ),
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      );
      Future<void> press(Finder target) async {
        if (target.evaluate().isEmpty) {
          await tester.scrollUntilVisible(target, 80);
        }
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await press(find.text('打开'));
      expect(find.textContaining('跟速 · 基准 60 BPM'), findsOneWidget);
      final button = find.text('逐音反馈 6 处 · 专项练习 3 组');
      await press(button);
      expect(find.text('逐音反馈 · 6 处'), findsOneWidget);
      await press(find.byTooltip('返回报告'));
      expect(events, isEmpty);
      expect(find.text('逐音拆练这两音'), findsOneWidget);
      await press(button);
      final target = find.byKey(const ValueKey('drill-4-6'));
      await tester.scrollUntilVisible(
        target,
        75,
        scrollable: find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await press(target);
      expect(events, ['stop', '5 4-6']);
      expect(find.byType(PracticeReportDialog), findsNothing);
    });
  }
}
