import 'dart:convert';
import 'dart:io';

import 'package:cello_practice/core/score/daily_plan.dart';
import 'package:cello_practice/core/score/daily_plan_store.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/daily_plan_screen.dart';
import 'package:cello_practice/ui/home_screen.dart';
import 'package:cello_practice/ui/practice_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _today = DateTime(2026, 12, 14, 8);
final _yesterday = DateTime(2026, 12, 13, 14);
final _library = PracticeHistoryManager();

PracticeRecord _pass(
  String id,
  MusicalScore score,
  int start,
  int end, {
  DateTime? at,
  bool step = false,
  bool finished = true,
  int missed = 0,
  int accuracy = 100,
  int? rhythm,
  int? stability,
  int? gaps,
  int? reviewStart,
  int? reviewEnd,
  String? weakness,
}) {
  final count = score.allNotes
      .getRange(start, end + 1)
      .where((n) => !n.isRest)
      .length;
  return PracticeRecord(
    id: id,
    scoreId: score.id,
    scoreTitle: score.title,
    stageLevel: score.stageLevel,
    timestamp: at ?? _today,
    durationSeconds: 12,
    totalNotes: count,
    recognizedNotes: count - missed,
    inTuneNotes: ((count - missed) * accuracy / 100).round(),
    accuracy: accuracy,
    rhythmScore: rhythm,
    stabilityScore: stability,
    gapCount: gaps,
    waitForPitch: step,
    rangeStart: start,
    rangeEnd: end,
    rangeFinished: finished,
    reviewStart: reviewStart,
    reviewEnd: reviewEnd,
    primaryWeakness: weakness,
  );
}

DailyPlan _plan(
  List<PracticeRecord> records, {
  DateTime? now,
  String? choice,
}) => DailyPlan.generate(
  now: now ?? _today,
  records: records,
  findScore: _library.findScore,
  choice: choice,
);

Future<MusicalScore> _import(PracticeHistoryManager history) =>
    history.importScore(
      utf8.encode('''<score-partwise version="3.1">
  <work><work-title>我自己的长弓</work-title></work>
  <part-list><score-part id="P1"><part-name>Cello</part-name></score-part></part-list>
  <part id="P1"><measure number="1"><attributes><divisions>1</divisions>
  <time><beats>4</beats><beat-type>4</beat-type></time></attributes>
  <note><rest/><duration>4</duration></note></measure>
  ${[for (int i = 2; i <= 7; i++) '<measure number="$i"><note><pitch><step>D</step><octave>3</octave></pitch><duration>4</duration></note></measure>'].join()}
  </part></score-partwise>'''),
      'bow.musicxml',
    );

void main() {
  final empty = _plan([]);
  final warm = empty.tasks.first.score;
  final lesson = empty.tasks.last;
  final song = _library.findScore('french_folk_song')!;

  test(
    'The first day has playable warm-up, string changes and a short lesson',
    () {
      expect(empty.completed, isEmpty);
      expect(empty.next, 0);
      expect(empty.tasks.map((t) => t.bars), [
        '第 1–4 小节',
        '第 5–7 小节',
        '第 1–4 小节',
      ]);
      expect(lesson.score.id, 'twinkle_little_star');
      for (final task in empty.tasks) {
        expect(task.cue, isNotEmpty);
        expect(
          task.score.allNotes
              .getRange(task.start, task.end + 1)
              .any((n) => !n.isRest),
          isTrue,
        );
      }
      for (final score in _library.builtIns) {
        final plan = _plan([], choice: score.id);
        expect(plan.tasks.last.score.id, score.id);
        final task = plan.tasks.last;
        expect(
          task.score.allNotes
              .getRange(task.start, task.end + 1)
              .any((n) => !n.isRest),
          isTrue,
          reason: score.id,
        );
      }
    },
  );

  test(
    'Only completed timed passes with evidence for this score and section count',
    () {
      final r = _pass('full', warm, 0, 3);
      final other = [
        _pass('skipped', warm, 0, 3, finished: false),
        _pass('guided', warm, 0, 3, step: true),
        _pass('missed', warm, 0, 3, missed: 1),
        _pass('short', warm, 1, 3, reviewStart: 0, reviewEnd: 3),
        _pass('another', song, 0, 3),
        _pass('before', warm, 0, 3, at: _yesterday),
        _pass('future', warm, 0, 3, at: DateTime(2026, 12, 15)),
        PracticeRecord.fromJson(r.toJson()..remove('rangeFinished')),
      ];
      expect(_plan(other).completed, isEmpty);
      final full = _pass(
        'all',
        warm,
        0,
        warm.allNotes.length - 1,
        accuracy: 30,
      );
      expect(_plan([full, full]).completed, {0});
      final longerWarmup = _pass('longer-warmup', warm, 0, 6);
      expect(_plan([full, longerWarmup]).completed, {0, 1});
      expect(_plan([longerWarmup, full]).completed, {0, 1});
      final done = _plan([
        full,
        r,
        _pass('song', lesson.score, lesson.start, lesson.end),
        ...other,
      ]);
      expect(done.completed, {0, 1, 2});
      expect(done.next, isNull);
      expect(done.tasks.map((t) => t.title), empty.tasks.map((t) => t.title));
    },
  );

  test(
    'Selections use earlier timed evidence, targeted measures and a slower loop',
    () {
      final guided = _pass(
        'step',
        warm,
        0,
        3,
        step: true,
        at: DateTime(2026, 12, 13, 22),
        gaps: 9,
      );
      final cases = [
        ('音准', _pass('pitch', song, 3, 8, at: _yesterday, accuracy: 50)),
        (
          '节奏',
          _pass(
            'rhythm',
            song,
            3,
            8,
            at: _yesterday,
            accuracy: 83,
            rhythm: 40,
            stability: 89,
          ),
        ),
        ('长音', _pass('stable', song, 3, 8, at: _yesterday, stability: 66)),
        (
          '衔接',
          _pass(
            'gap',
            song,
            3,
            8,
            at: _yesterday,
            gaps: 2,
            weakness: '两音之间约 250 毫秒未识别到音高。',
          ),
        ),
      ];
      expect(_plan([guided]).tasks[1].title, empty.tasks[1].title);
      for (final (skill, prior) in cases) {
        final r = PracticeRecord.fromJson(
          prior.toJson()..addAll({'reviewStart': 4, 'reviewEnd': 5}),
        );
        final plan = _plan([guided, r, _pass('new', warm, 0, 3, accuracy: 25)]);
        final task = plan.tasks[1];
        expect(task.title, '$skill复习');
        expect(task.cue, isNot(contains('。。')));
        expect((task.start, task.end, task.score.id), (4, 5, song.id));
        expect(task.loop, isTrue);
        expect(task.bpm, song.tempoBpm * .75);
        expect(_plan([r, _pass('hit', song, 4, 5)]).completed, {1});
      }
      final old = PracticeRecord.fromJson(
        cases.first.$2.toJson()
          ..remove('rangeFinished')
          ..remove('rangeStart')
          ..remove('rangeEnd')
          ..addAll({
            'reviewStart': 0,
            'reviewEnd': 900,
            'primaryWeakness': '第 3 小节 长音偏短',
          }),
      );
      final fallback = _plan([old], choice: 'unavailable');
      expect(fallback.tasks[1].title, '长音复习');
      expect(fallback.tasks[1].bars, '第 3 小节');
      expect(fallback.tasks[1].end, lessThan(song.allNotes.length));
      expect(fallback.custom, isFalse);
    },
  );

  test(
    'An unfinished selection resumes, while a completed lesson advances the next day',
    () {
      final r = _pass('lesson', lesson.score, lesson.start, lesson.end);
      final today = _plan([r]);
      expect(today.tasks.last.score.id, lesson.score.id);
      expect(today.completed, {2});
      final tomorrow = _plan([r], now: DateTime(2026, 12, 15));
      expect(tomorrow.tasks.last.title, '第 3 课');
      expect(tomorrow.completed, isEmpty);
      final resume = _plan([
        _pass('unfinished', song, 3, 6, at: _yesterday, finished: false),
      ]).tasks.last;
      expect((resume.score.id, resume.start, resume.end), (song.id, 3, 6));
    },
  );

  test(
    'A local import is selectable, survives reopening and advances after midnight',
    () async {
      final dir = await Directory.systemTemp.createTemp();
      addTearDown(() => dir.delete(recursive: true));
      final history = PracticeHistoryManager.inDirectory(dir);
      final imported = await _import(history);
      var now = _today;
      final first = DailyPlanStore(history, now: () => now);
      await first.initialize(directory: dir);
      await first.choose(imported.id);
      final part = first.plan.tasks.last;
      expect(part.bars, '第 2–5 小节');
      expect(first.temporary, isFalse);
      history.addRecord(
        _pass('intro', imported, part.start, part.end, at: _today.toUtc()),
      );
      expect(first.plan.completed, {2});
      await history.pendingWrites;
      first.dispose();
      final reopened = PracticeHistoryManager.inDirectory(dir);
      await reopened.initialize();
      final store = DailyPlanStore(reopened, now: () => now);
      addTearDown(store.dispose);
      await store.initialize(directory: dir);
      expect(store.plan.custom, isTrue);
      expect(store.plan.tasks.last.score.id, imported.id);
      expect(store.plan.completed, {2});
      now = DateTime(2026, 12, 15);
      store.refresh();
      expect(store.plan.completed, isEmpty);
      expect(store.plan.custom, isFalse);
      expect(store.plan.tasks.last.bars, '第 6–7 小节');
      await store.choose(lesson.score.id);
      await store.choose(null);
      expect(store.plan.tasks.last.score.id, imported.id);
    },
  );

  testWidgets(
    'Home plan opens practice silently and reflects a completed pass on return',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('每日计划'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('daily-practice-0')));
      await tester.pumpAndSettle();
      final screen = tester.widget<PracticeScreen>(find.byType(PracticeScreen));
      expect(screen.initialScore.id, warm.id);
      expect((screen.initialRangeStart, screen.initialRangeEnd), (0, 3));
      expect(screen.initialMode, isNull);
      expect(screen.resumeStepByStep, isFalse);
      expect(find.text('准备跟练'), findsOneWidget);
      PracticeHistoryManager().addRecord(
        _pass('actual', warm, 0, 3, at: DateTime.now()),
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.textContaining('已完成 1/3 项'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('1/3'), findsOneWidget);
      expect(find.text('下一项 · 换弦与节拍'), findsOneWidget);
    },
  );

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('Search, replace and restore a daily piece at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final dir = await tester.runAsync(
        () => Directory.systemTemp.createTemp(),
      );
      addTearDown(() => dir!.delete(recursive: true));
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async {
          expect(call.method, 'getApplicationSupportDirectory');
          return dir!.path;
        },
      );
      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('每日计划'), 100);
      await tester.pumpAndSettle();
      expect(find.text('每日计划').hitTestable(), findsOneWidget);
      final history = PracticeHistoryManager.inDirectory(dir!);
      final imported = await tester.runAsync(() => _import(history));
      final store = DailyPlanStore(history);
      await tester.pumpWidget(MaterialApp(home: DailyPlanScreen(store)));
      await tester.pumpAndSettle();
      Future<void> openPicker() async {
        final button = find.text('换一首');
        await tester.scrollUntilVisible(button, 150);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await openPicker();
      await tester.enterText(find.byType(TextField), '自己的长弓');
      await tester.pumpAndSettle();
      final result = find.text(imported!.title);
      await tester.ensureVisible(result);
      await tester.pumpAndSettle();
      await tester.tap(result);
      await tester.pumpAndSettle();
      expect(store.plan.tasks.last.score.id, imported.id);
      final play = find.byKey(const ValueKey('daily-practice-2'));
      await tester.scrollUntilVisible(play, 100);
      await tester.pumpAndSettle();
      await tester.tap(play);
      await tester.pumpAndSettle();
      final page = tester.widget<PracticeScreen>(find.byType(PracticeScreen));
      expect(page.initialScore.id, imported.id);
      expect(page.initialRangeStart, store.plan.tasks.last.start);
      expect(page.initialRangeEnd, store.plan.tasks.last.end);
      expect(page.initialMode, isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await openPicker();
      await tester.tap(find.text('恢复推荐'));
      await tester.pumpAndSettle();
      expect(store.plan.custom, isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
      store.dispose();
      expect(tester.takeException(), isNull);
    });
  }
}
