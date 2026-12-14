import 'dart:typed_data';
import 'package:cello_practice/core/audio/practice_take.dart';
import 'package:cello_practice/core/score/pitch_trace.dart';
import 'package:cello_practice/core/score/note_evidence.dart';
import 'package:cello_practice/core/score/practice_diagnostic_engine.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/measure_review_screen.dart';
import 'package:cello_practice/ui/practice_report_dialog.dart';
import 'package:cello_practice/ui/sheet_music_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MusicalScore _score(int count, {Set<int> ties = const {}, int? silentBar}) =>
    MusicalScore(
      id: 'review',
      title: '乐句复习',
      composer: '',
      measures: [
        for (var bar = 0; bar < count; bar++)
          ScoreMeasure(
            number: bar + 1,
            notes: [
              for (var j = 0; j < 2; j++)
                ScoreNote(
                  id: bar * 2 + j + 101,
                  midi: 50,
                  noteName: 'D',
                  octave: 3,
                  durationBeats: 2,
                  startBeat: bar * 4.0 + j * 2,
                  measureNumber: bar + 1,
                  isRest: silentBar == bar + 1,
                  tiedFromPrevious: ties.contains(bar * 2 + j),
                ),
            ],
          ),
      ],
    );

void _play(
  ScoreNote n, {
  double cents = 0,
  int lead = 0,
  int tail = 0,
  bool complete = true,
}) {
  final evidence = NoteEvidence();
  for (var i = 0; i < 86; i++) {
    evidence.add(
      n.midi,
      i < lead || i >= 86 - tail ? null : cents,
      wait: false,
    );
  }
  evidence.finish(n, 2000, complete: complete);
}

PracticeDiagnosticReport _analyze(
  MusicalScore score, {
  int start = 0,
  int? end,
  bool guided = false,
  int aggregate = 0,
}) {
  final report = PracticeDiagnosticEngine.analyze(
    score,
    inTuneCount: aggregate,
    sharpCount: 0,
    flatCount: 0,
    missedCount: 0,
    startIndex: start,
    endIndex: end,
    waitForPitch: guided,
  );
  // Details must still describe this take if the same score is reused.
  score.resetAllEvaluations();
  return report;
}

Future<void> _press(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(target, 90);
  }
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Finder _bar(int n) => find.byKey(ValueKey('review-bar-$n'));
Finder _filter(String name) => find.byKey(ValueKey('review-filter-$name'));

Future<List<String>> _open(
  WidgetTester tester,
  PracticeDiagnosticReport report, {
  bool recorded = false,
  PracticeTake? take,
  bool returnToPhrase = false,
}) async {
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
              onPracticeRange: (a, b) => events.add('loop $a-$b'),
              onRetestRange: (a, b) => events.add('normal $a-$b'),
              onReturnToPhrase: returnToPhrase
                  ? () => events.add('return')
                  : null,
              take: take,
              onReplay: recorded
                  ? () async => events.add('play')
                  : take?.replay,
              onStopReplay: () => events.add('stop'),
            ),
            child: const Text('打开'),
          ),
        ),
      ),
    ),
  );
  await _press(tester, find.text('打开'));
  await _press(tester, find.text('小节复盘'));
  expect(find.byType(MeasureReviewScreen), findsOneWidget);
  return events;
}

class _MemoryTake extends PracticeTake {
  final requests = <TakeClip?>[];

  @override
  Future<void> replay([TakeClip? clip]) async {
    requests.add(clip);
    position.value = (clip: clip, elapsed: const Duration(milliseconds: 55));
  }
}

void main() {
  testWidgets(
    'whole take follows actual visits across bars and tapping the score isolates one note',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 600);
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final score = _score(3);
      final take = _MemoryTake()
        ..add(Uint8List(8820), noteIndex: 0)
        ..add(Uint8List(17640), noteIndex: 1)
        ..add(Uint8List(8820), noteIndex: 2)
        ..interrupt()
        ..add(Uint8List(17640), noteIndex: 1)
        ..add(Uint8List(8820), noteIndex: 2);
      final trace = PitchTraceBuilder();
      for (int i = 0; i < 3; i++) {
        _play(score.allNotes[i]);
        for (int j = 0; j < 60; j++) {
          trace.add(
            i,
            j < 20
                ? -12.0
                : j >= 40
                ? 12.0
                : 0.0,
          );
        }
      }
      final report = PracticeDiagnosticEngine.analyze(
        score,
        inTuneCount: 0,
        sharpCount: 0,
        flatCount: 0,
        missedCount: 0,
        trace: trace.snapshot(),
      );
      await _open(tester, report, take: take);
      await _press(tester, find.byTooltip('回听整轮录音'));
      final staff = find.byKey(const ValueKey('review-sheet'));
      SheetMusicWidget sheet() => tester.widget<SheetMusicWidget>(staff);
      Future<void> move(int ms) async {
        take.position.value = (clip: null, elapsed: Duration(milliseconds: ms));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      double? marker(int index) {
        final plot = tester.widget<CustomPaint>(
          find.descendant(
            of: find.byKey(ValueKey('trace-note-$index')),
            matching: find.byKey(const ValueKey('trace-plot')),
          ),
        );
        final canvas = TestRecordingCanvas();
        plot.painter!.paint(canvas, const Size(106, 106));
        for (final call in canvas.invocations) {
          final args = call.invocation.positionalArguments;
          if (call.invocation.memberName == #drawLine &&
              ((args.last as Paint).strokeWidth - 1.8).abs() < .01) {
            return (args.first as Offset).dx;
          }
        }
        return null;
      }

      expect(sheet().activeNoteIndex, 0);
      expect(marker(0), closeTo(58, .02));
      expect(find.textContaining('音尾比音头高 24 音分'), findsOneWidget);
      await move(150);
      expect(sheet().activeNoteIndex, 1);
      expect(find.textContaining('未同步音准轨迹'), findsOneWidget);
      expect(marker(1), isNull);
      await move(350);
      expect(sheet().rangeStart, 2);
      expect(sheet().activeNoteIndex, 2);
      expect(marker(2), isNull);
      await move(450);
      expect(sheet().rangeStart, 0);
      expect(sheet().activeNoteIndex, 1);
      expect(marker(1), closeTo(28, .01));
      await move(550);
      expect(marker(1), closeTo(78, .01));
      await move(650);
      expect(sheet().rangeStart, 2);
      expect(marker(2), closeTo(53, .01));

      await _press(tester, _bar(1));
      expect(take.position.value, isNull);
      await tester.ensureVisible(staff);
      await tester.pumpAndSettle();
      await tester.tapAt(
        tester.getTopLeft(staff) +
            const Offset(
              ScoreCanvasPainter.firstX + ScoreCanvasPainter.noteSpacing,
              60,
            ),
      );
      await tester.pumpAndSettle();
      expect(take.requests.last, take.clip(1, 1));
      expect(take.requests.last!.from, 35280);
      expect(sheet().activeNoteIndex, 1);
      expect(marker(1), closeTo(30.5, .01));
      take.stop();
      await tester.pumpAndSettle();
      expect(marker(1), isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'an unfinished attempt can keep its trace without becoming a baseline',
    (tester) async {
      final score = _score(1);
      PracticeDiagnosticReport analyze(
        double cents, {
        PracticeDiagnosticReport? previous,
      }) {
        score.resetAllEvaluations();
        final trace = PitchTraceBuilder();
        for (int i = 0; i < 2; i++) {
          _play(
            score.allNotes[i],
            cents: cents,
            complete: previous != null || i == 1,
          );
          for (int j = 0; j < 86; j++) {
            trace.add(i, cents);
          }
        }
        return PracticeDiagnosticEngine.analyze(
          score,
          inTuneCount: 0,
          sharpCount: 0,
          flatCount: 0,
          missedCount: 0,
          trace: trace.snapshot(),
          previous: previous,
        );
      }

      final report = analyze(-3, previous: analyze(22));
      score.resetAllEvaluations();
      expect(report.previousTrace![0], hasLength(86));
      expect(report.previousTrace!.profile(0), isNull);
      expect(report.previousTrace!.profile(1)!.centerCents, 22);
      await _open(tester, report);
      expect(find.text('中段偏差 -3 音分'), findsOneWidget);
      expect(find.textContaining('中段比上轮'), findsNothing);
      await _press(tester, find.byKey(const ValueKey('trace-note-1')));
      expect(find.text('中段比上轮更接近目标音 19 音分'), findsOneWidget);
    },
  );

  testWidgets(
    'selected bar controls use the current clip, stop on navigation and respect missing audio',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 600);
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final score = _score(3);
      final take = _MemoryTake()
        ..add(Uint8List(8820), noteIndex: 0)
        ..add(Uint8List(8820), noteIndex: 1)
        ..add(Uint8List(17640), noteIndex: 2)
        ..interrupt();
      await _open(tester, _analyze(score), take: take);
      final control = find.byKey(const ValueKey('bar-replay'));
      await _press(tester, control);
      expect(find.text('停止回听'), findsOneWidget);
      expect(take.requests.single, take.clip(0, 1));
      await _press(tester, _bar(2));
      expect(take.position.value, isNull);
      expect(find.textContaining('片段 · '), findsOneWidget);
      await _press(tester, control);
      expect(take.requests.last, take.clip(2, 3));
      await _press(tester, control);
      expect(take.position.value, isNull);
      await _press(tester, _bar(3));
      expect(control, findsNothing);
      expect(find.textContaining('没有足够的录音'), findsOneWidget);
      await _press(tester, _bar(1));
      await _press(tester, control);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(take.position.value, isNull);
    },
  );

  testWidgets(
    'a slower retest aligns the same excerpt without needing a recording',
    (tester) async {
      final score = _score(3);
      final builder = PitchTraceBuilder();
      PracticeDiagnosticReport analyze(
        int start,
        int end,
        double cents, {
        PracticeDiagnosticReport? previous,
        bool guided = false,
        bool adaptive = false,
      }) {
        score.resetAllEvaluations();
        builder.clear();
        for (int i = start; i <= end; i++) {
          _play(score.allNotes[i], cents: cents);
          for (int j = 0; j < (previous == null ? 44 : 58); j++) {
            builder.add(i, cents);
          }
        }
        return PracticeDiagnosticEngine.analyze(
          score,
          inTuneCount: 0,
          sharpCount: 0,
          flatCount: 0,
          missedCount: 0,
          waitForPitch: guided,
          adaptive: adaptive,
          startIndex: start,
          endIndex: end,
          tempoBpm: previous == null ? 84 : 63,
          previous: previous,
          trace: builder.snapshot(),
        );
      }

      final first = analyze(0, 5, 27);
      final second = analyze(2, 3, 4, previous: first);
      expect(second.previousTrace?[2], hasLength(44));
      expect(second.trace[2], hasLength(58));
      expect(analyze(0, 1, 4, previous: second).previousTrace, isNull);
      expect(
        analyze(2, 3, 4, previous: first, adaptive: true).previousTrace,
        isNull,
      );
      expect(
        analyze(2, 3, 4, previous: first, guided: true).trace.isEmpty,
        isTrue,
      );
      score.resetAllEvaluations();
      await _open(tester, second);
      expect(find.text('音准轨迹'), findsOneWidget);
      expect(find.textContaining('上轮 +27'), findsOneWidget);
      expect(find.textContaining('本轮 +4'), findsOneWidget);
      expect(find.byKey(const ValueKey('bar-replay')), findsNothing);
    },
  );

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('filter and loop a clipped original bar at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final score = _score(4, silentBar: 3);
      final notes = score.allNotes;
      _play(notes[0], cents: -47);
      _play(notes[1], cents: 26);
      _play(notes[2], tail: 43);
      _play(notes[3], lead: 23);
      _play(notes[6], cents: -39, complete: false);
      final events = await _open(
        tester,
        _analyze(score, start: 1, end: 6),
        recorded: true,
      );
      expect(find.text('本轮 4 小节 · 2 小节有反馈'), findsOneWidget);
      expect(find.text('复练第 2 小节'), findsOneWidget);
      expect(find.text('音准 1 节'), findsOneWidget);
      expect(find.text('时值 1 节'), findsOneWidget);
      expect(find.text('起音 1 节'), findsOneWidget);
      expect(find.text('衔接 1 节'), findsOneWidget);
      await _press(tester, find.byTooltip('回听整轮录音'));
      await _press(tester, _bar(3));
      expect(find.text('这段只有休止符，不参与评分。'), findsOneWidget);
      expect(find.text('75% 循环'), findsNothing);
      expect(find.text('原速跟练'), findsNothing);
      await _press(tester, _bar(4));
      expect(find.text('复练第 4 小节选段'), findsOneWidget);
      await tester.scrollUntilVisible(find.textContaining('仅有部分拾音'), 100);
      expect(find.textContaining('偏低'), findsNothing);
      await _press(tester, _filter('pitch'));
      expect(_bar(2), findsNothing);
      expect(_bar(1), findsOneWidget);
      expect(find.text('第 1 小节 · 仅选段'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('偏高 26 音分'), 90);
      expect(find.byKey(const ValueKey('review-note-0')), findsNothing);
      await _press(tester, find.text('75% 循环'));
      expect(events, ['play', 'stop', 'loop 1-1']);
      expect(find.byType(PracticeReportDialog), findsNothing);
    });
  }

  testWidgets('long scores page by twelve and jump by original number', (
    tester,
  ) async {
    final score = _score(1200);
    _play(score.allNotes[1950], cents: -22);
    final events = await _open(tester, _analyze(score));
    expect(find.text('复练第 976 小节'), findsOneWidget);
    expect(_bar(1), findsNothing);
    expect(_bar(976), findsOneWidget);
    await _press(tester, find.byTooltip('下一组小节'));
    expect(_bar(985), findsOneWidget);
    expect(_bar(984), findsNothing);
    await _press(tester, find.textContaining('小节 · 跳转'));
    await tester.enterText(find.byType(TextField), '0');
    await _press(tester, find.text('跳转'));
    expect(find.text('请选择本轮范围内的小节'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '1197');
    await _press(tester, find.text('跳转'));
    expect(find.text('复练第 1197 小节'), findsOneWidget);
    expect(_bar(1197), findsOneWidget);
    expect(_bar(976), findsNothing);
    await _press(tester, find.text('原速跟练'));
    expect(events, ['stop', 'normal 2392-2393']);
  });

  testWidgets('ties extend across printed bars only inside the selected take', (
    tester,
  ) async {
    for (final clipped in [false, true]) {
      final score = _score(3, ties: {2, 4});
      _play(score.allNotes[2], cents: 25);
      final r = _analyze(score, start: clipped ? 2 : 0, end: clipped ? 3 : 5);
      final events = await _open(tester, r);
      expect(
        find.textContaining('包含跨小节延音'),
        clipped ? findsNothing : findsOneWidget,
      );
      await _press(tester, find.text('原速跟练'));
      expect(events, ['stop', clipped ? 'normal 2-3' : 'normal 1-4']);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('a silent pass offers a retry without assigning an error', (
    tester,
  ) async {
    final r = _analyze(_score(2));
    final events = await _open(tester, r);
    expect(find.text('本轮 2 小节 · 0 小节有反馈'), findsOneWidget);
    expect(find.text('未识别或跳过'), findsNWidgets(2));
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.byTooltip('回听整轮录音'), findsNothing);
    await _press(tester, _bar(2));
    await _press(tester, find.text('原速跟练'));
    expect(events, ['stop', 'normal 2-3']);
  });

  testWidgets('a guided drill keeps its return-to-phrase action intact', (
    tester,
  ) async {
    final score = _score(2);
    _play(score.allNotes.first);
    final r = _analyze(score, end: 1, guided: true);
    final events = await _open(tester, r, returnToPhrase: true);
    expect(find.textContaining('只看音高达标进度'), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.text('原速跟练'), findsNothing);
    expect(find.text('75% 循环'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(events, isEmpty);
    await _press(tester, find.text('回到原段跟练'));
    expect(events, ['stop', 'return']);
  });

  test('legacy counters alone cannot locate any bar', () {
    final report = _analyze(_score(2), aggregate: 3);
    expect(report.hasEvidence, isTrue);
    expect(MeasureReviewScreen.available(report), isFalse);
  });
}
