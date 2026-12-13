import 'package:cello_practice/core/score/cello_curriculum.dart';
import 'package:cello_practice/core/score/practice_bookmark.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/sample_scores.dart';
import 'package:cello_practice/core/score/study_books.dart';
import 'package:cello_practice/ui/curriculum_screen.dart';
import 'package:cello_practice/ui/home_screen.dart';
import 'package:cello_practice/ui/practice_screen.dart';
import 'package:cello_practice/ui/suzuki_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Inspect the destination before mounting the audio page so no device plugins
// are required for a navigation test.
class _RouteProbe extends NavigatorObserver {
  late MaterialPageRoute<dynamic> last;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is MaterialPageRoute) last = route;
  }

  Widget destination(BuildContext context) {
    final page = last.builder(context);
    navigator!.removeRoute(last);
    return page;
  }
}

void main() {
  test(
    'Every lesson selects complete bars, with a fingering for every note',
    () {
      final steps = CelloCurriculumManager.allSteps;
      expect(steps.map((s) => s.stepNumber), List.generate(24, (i) => i + 1));
      expect(
        steps.map((s) => s.score.id),
        SampleScores.allCurriculumScores.map((s) => s.id),
      );
      for (final step in steps) {
        final score = step.score;
        final phrase = score.allNotes.sublist(
          step.startIndex,
          step.endIndex + 1,
        );
        expect(
          phrase,
          step.targetMeasures.expand((bar) => bar.notes),
          reason: score.id,
        );
        expect(
          phrase.length,
          lessThan(score.allNotes.length),
          reason: score.id,
        );
        expect(
          step.targetMeasures.length,
          step.endMeasure - step.startMeasure + 1,
        );
        expect(step.prerequisite, isNotEmpty);
        expect(step.listenFor, isNotEmpty);
        for (final note in phrase.where((n) => !n.isRest)) {
          final finger = note.recommendedFingering!;
          expect(finger.string.openMidi + finger.semitonesFromNut, note.midi);
        }
      }
    },
  );

  test('Beginner focus phrases match the strings and fingers being taught', () {
    final steps = CelloCurriculumManager.allSteps;
    final longBows = steps.first.targetMeasures.expand((m) => m.notes);
    expect(longBows.map((n) => n.midi), [36, 43, 50, 57]);
    expect(longBows.every((n) => n.durationBeats == 4), isTrue);
    final twinkle = steps[1].targetMeasures.expand((m) => m.notes);
    expect(twinkle.map((n) => n.recommendedFingering!.finger.number), [
      0,
      0,
      0,
      0,
      1,
      1,
      0,
      4,
      4,
      3,
      3,
      1,
      1,
      0,
    ]);
    final change = steps[4];
    expect((change.startIndex, change.endIndex), (3, 8));
    expect(change.targetMeasures.expand((m) => m.notes).map((n) => n.midi), [
      59,
      57,
      55,
      54,
      52,
      50,
    ]);
    expect(steps[9].targetMeasures.first.isPickup, isTrue);
  });

  testWidgets(
    'Today opens companion studies and resumes exact practice bounds',
    (tester) async {
      final bookmark = PracticeBookmark.current;
      final previous = bookmark.value;
      addTearDown(() => bookmark.value = previous);
      const saved = PracticeBookmark(
        'french_folk_song',
        5,
        64.5,
        start: 3,
        end: 8,
        loop: true,
        waitForPitch: true,
      );
      bookmark.value = saved;
      final probe = _RouteProbe();
      await tester.pumpWidget(
        MaterialApp(navigatorObservers: [probe], home: const HomeScreen()),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(HomeScreen));
      expect(find.textContaining('第 2–4 小节 循环'), findsOneWidget);
      await tester.tap(find.text('继续练习'));
      final resume = probe.destination(context) as PracticeScreen;
      expect(resume.initialScore.id, saved.scoreId);
      expect(resume.initialIndex, 5);
      expect(resume.initialRangeStart, 3);
      expect(resume.initialRangeEnd, 8);
      expect(resume.initialLoop, isTrue);
      expect(resume.resumeStepByStep, isTrue);
      expect(resume.initialMode, isNull);
      expect(resume.initialTempo, 64.5);
      await tester.pumpAndSettle();
      final history = PracticeHistoryManager();
      final previousStudy = history.lastStudy;
      addTearDown(() => history.lastStudy = previousStudy);
      final piece = studyBooks[1].pieces.first;
      history.selectStudy(piece.key);
      await tester.pumpAndSettle();
      expect(find.text('上次翻到第 2 册 · ${piece.title}'), findsOneWidget);
      await tester.ensureVisible(find.text('铃木伴学'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('铃木伴学'));
      expect(probe.destination(context), isA<SuzukiScreen>());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Today reviews the last weak bar at three-quarter tempo without opening the mic',
    (tester) async {
      final bookmark = PracticeBookmark.current;
      final previous = bookmark.value;
      addTearDown(() => bookmark.value = previous);
      bookmark.value = const PracticeBookmark('open_strings_warmup', 2, 60);
      final song = SampleScores.frenchFolkSong;
      final history = PracticeHistoryManager();
      PracticeRecord record(int? start, int? end) => PracticeRecord(
        id: 'review-$start-$end',
        scoreId: song.id,
        scoreTitle: song.title,
        timestamp: DateTime.now(),
        durationSeconds: 10,
        totalNotes: 6,
        inTuneNotes: 5,
        accuracy: 83,
        stageLevel: song.stageLevel,
        primaryWeakness: '第 3 小节 G3 偏低',
        reviewStart: start,
        reviewEnd: end,
      );
      history.addRecord(record(5, 7));
      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      await tester.pumpAndSettle();

      Future<void> review() async {
        final button = find.text('复习上次难点');
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await review();
      final page = tester.widget<PracticeScreen>(find.byType(PracticeScreen));
      expect(page.initialScore.id, song.id);
      expect(page.initialIndex, 5);
      expect(page.initialRangeStart, 5);
      expect(page.initialRangeEnd, 7);
      expect(page.initialTempo, 60);
      expect(page.initialLoop, isTrue);
      expect(page.initialMode, isNull);
      expect(find.text('准备跟练'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      for (final old in [record(null, null), record(8, 999)]) {
        history.addRecord(old);
        await tester.pumpAndSettle();
        await review();
        expect(find.byType(PracticeScreen), findsNothing);
        await tester.tap(find.text('今日'));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    },
  );

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('Companion link, guide and lesson range controls fit $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final probe = _RouteProbe();
      await tester.pumpWidget(
        MaterialApp(
          navigatorObservers: [probe],
          home: const CurriculumScreen(),
        ),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(CurriculumScreen));
      await tester.tap(find.text('铃木伴学').hitTestable());
      expect(probe.destination(context), isA<SuzukiScreen>());
      await tester.pumpAndSettle();
      await tester.tap(find.text('初级进阶'));
      await tester.pumpAndSettle();
      expect(find.text('铃木伴学').hitTestable(), findsOneWidget);
      final lesson = CelloCurriculumManager.allSteps[4];
      final card = find.byKey(ValueKey(lesson.score.id));
      Finder control(String label) =>
          find.descendant(of: card, matching: find.text(label));
      Future<void> tap(String label) async {
        final button = control(label);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
      }

      for (final mode in PracticeMode.values) {
        await tap(mode.label);
        final screen = probe.destination(context) as PracticeScreen;
        expect(screen.initialScore.id, lesson.score.id);
        expect(screen.initialMode, mode);
        expect(screen.initialIndex, lesson.startIndex);
        expect(screen.initialRangeStart, lesson.startIndex);
        expect(screen.initialRangeEnd, lesson.endIndex);
        await tester.pumpAndSettle();
      }
      await tap('全曲 12 小节');
      await tester.pumpAndSettle();
      await tap('听示范');
      final full = probe.destination(context) as PracticeScreen;
      expect(full.initialIndex, 0);
      expect(full.initialRangeStart, isNull);
      expect(full.initialRangeEnd, isNull);
      await tester.pumpAndSettle();
      await tap('听辨、指法与自查');
      await tester.pumpAndSettle();
      expect(find.text(lesson.listenFor), findsOneWidget);
      expect(find.text('第 3 小节　D弦 4 3 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
