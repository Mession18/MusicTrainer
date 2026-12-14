import 'package:cello_practice/core/score/note_evidence.dart';
import 'package:cello_practice/core/score/practice_diagnostic_engine.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/measure_review_screen.dart';
import 'package:cello_practice/ui/practice_report_dialog.dart';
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
              onReplay: recorded ? () async => events.add('play') : null,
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

void main() {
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
