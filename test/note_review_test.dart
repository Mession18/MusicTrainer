import 'dart:convert';
import 'dart:io';

import 'package:cello_practice/core/score/daily_plan.dart';
import 'package:cello_practice/core/score/daily_plan_store.dart';
import 'package:cello_practice/core/score/note_evidence.dart';
import 'package:cello_practice/core/score/practice_diagnostic_engine.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/sample_scores.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/daily_plan_screen.dart';
import 'package:cello_practice/ui/history_screen.dart';
import 'package:cello_practice/ui/practice_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _first = DateTime(2026, 12, 12, 23, 56);
final _second = DateTime(2026, 12, 13, 0, 3);
final _today = DateTime(2026, 12, 14, 9);

PracticeRecord _take(
  MusicalScore score,
  DateTime time, {
  int start = 0,
  int end = 2,
  int at = 1,
  double cents = 0,
  int lead = 0,
  int tail = 0,
  bool skip = false,
  bool partial = false,
  bool wait = false,
  bool drift = false,
}) {
  score.resetAllEvaluations();
  final notes = score.allNotes;
  for (var i = start; i <= end; i++) {
    final n = notes[i];
    if (n.isRest || (skip && i == at)) continue;
    final evidence = NoteEvidence();
    final frames = (n.durationBeats * 44100 / 1024).round();
    for (var j = 0; j < frames; j++) {
      final double? value = i != at
          ? 0
          : j < lead || j >= frames - tail
          ? null
          : drift && j % 3 == 0
          ? 30
          : cents;
      if (evidence.add(n.midi, value, wait: wait)) break;
    }
    evidence.finish(
      n,
      n.durationBeats * 1000,
      complete: !partial || i != at,
      wait: wait,
    );
  }
  final r = PracticeDiagnosticEngine.analyze(
    score,
    inTuneCount: 0,
    sharpCount: 0,
    flatCount: 0,
    missedCount: 0,
    startIndex: start,
    endIndex: end,
    waitForPitch: wait,
    tempoBpm: 60,
  );
  final record = PracticeRecord(
    id: '${score.id}-${time.microsecondsSinceEpoch}',
    scoreId: score.id,
    scoreTitle: score.title,
    stageLevel: score.stageLevel,
    timestamp: time,
    durationSeconds: 3,
    totalNotes: r.totalNotes,
    inTuneNotes: r.inTuneCount,
    recognizedNotes: r.recognizedCount,
    accuracy: r.overallScore,
    waitForPitch: wait,
    rangeStart: start,
    rangeEnd: end,
    rangeFinished: !partial && !skip,
    reviewStart: r.suggestedStartIndex,
    reviewEnd: r.suggestedEndIndex,
    primaryWeakness: r.focusText,
    tempoBpm: 60,
    noteReview: NoteReviewSummary.fromReport(r),
  );
  score.resetAllEvaluations();
  return record;
}

List<PracticeRecord> _repeat(MusicalScore score) => [
  _take(score, _first.toUtc(), cents: -22),
  _take(score, _second, cents: 23),
];

void main() {
  final library = PracticeHistoryManager();
  final song = SampleScores.twinkleLittleStar;
  final long = SampleScores.openStringsWarmup;
  NoteReviewBook book(List<PracticeRecord> records) =>
      NoteReviewBook.generate(records, library.findScore);
  DailyPlan plan(List<PracticeRecord> records, [DateTime? date]) =>
      DailyPlan.generate(
        now: date ?? _today,
        records: records,
        findScore: library.findScore,
      );

  test('two distinct local dates and the same score position are required', () {
    final a = _take(song, _first.toUtc(), cents: -21);
    final loop = _take(song, _first.add(const Duration(seconds: 5)), cents: 19);
    expect(book([loop, a, loop]).pending, isEmpty);
    expect(song.allNotes[0].displayName, song.allNotes[1].displayName);
    final neighbor = _take(song, _second, end: 0, at: 0, cents: -18);
    final other = _take(long, _second, cents: -30);
    expect(book([a, loop, neighbor, other]).pending, isEmpty);
    final b = _take(song, _second, start: 1, end: 1, cents: 24);
    final review = book([b, neighbor, loop, other, a, b]).pending.single;
    expect(
      (review.index, review.days, review.skill),
      (1, 2, ReviewSkill.pitch),
    );
    expect(review.observation, '偏高');
    expect(review.location, contains('第 1 小节第 2 拍'));
    expect((review.start, review.end, review.bpm), (0, 2, 60));
  });

  test(
    'missing, partial, guided and legacy attempts cannot correct a note',
    () {
      final r = _repeat(song);
      final good = _take(song, _today);
      final guided = _take(
        song,
        _today.add(const Duration(minutes: 1)),
        wait: true,
      );
      final silent = _take(
        song,
        _today.add(const Duration(minutes: 2)),
        skip: true,
        start: 1,
        end: 1,
      );
      final skipped = _take(
        song,
        _today.add(const Duration(minutes: 3)),
        skip: true,
      );
      final partial = _take(
        song,
        _today.add(const Duration(minutes: 4)),
        partial: true,
      );
      final legacy = PracticeRecord.fromJson(
        good.toJson()..remove('noteReview'),
      );
      expect([
        guided.noteReview,
        silent.noteReview,
        legacy.noteReview,
      ], everyElement(isNull));
      final pending = book([...r, silent, skipped, partial, guided, legacy]);
      expect(pending.pending.single.days, 2);
      expect(pending.improved, isEmpty);
      final improved = book([...r, good]);
      expect(improved.pending, isEmpty);
      expect(improved.improved.single.improvedAt, _today);
      final next = _take(song, _today.add(const Duration(hours: 1)), cents: 15);
      expect(book([...r, good, next]).pending, isEmpty);
      for (final damaged in ['1.!!!', '1.AAAAqg==', '2.AAAA', true, 0]) {
        final old = PracticeRecord.fromJson(
          good.toJson()..['noteReview'] = damaged,
        );
        expect(old.noteReview, isNull);
        expect(old.accuracy, 100);
      }
    },
  );

  test(
    'only actually retested skills improve, even if overall pitch is perfect',
    () {
      final r = [
        for (final day in [_first, _second])
          _take(long, day, lead: 43, tail: 33, cents: -22, end: 1),
      ];
      expect(
        book(r).pending.map((i) => i.skill),
        unorderedEquals([
          ReviewSkill.pitch,
          ReviewSkill.onset,
          ReviewSkill.duration,
          ReviewSkill.gap,
        ]),
      );
      final singleNote = _take(long, _today, start: 1, end: 1);
      final separate = book([...r, singleNote]);
      expect(separate.pending.single.skill, ReviewSkill.gap);
      expect(separate.improved.length, 3);
      final connected = _take(
        long,
        _today.add(const Duration(minutes: 1)),
        end: 1,
      );
      expect(book([...r, singleNote, connected]).improved.length, 4);
      final drift = [
        for (final d in [_first, _second]) _take(long, d, drift: true),
      ];
      expect(book(drift).pending.single.skill, ReviewSkill.stability);
      final short = _take(long, _today, tail: 80);
      expect(short.accuracy, 100);
      expect(
        book([...drift, short]).pending.single.skill,
        ReviewSkill.stability,
      );
    },
  );

  test(
    'second daily task is fixed for today, then retires after a measured pass',
    () {
      final records = _repeat(song);
      final task = plan(records).tasks[1];
      expect(task.title, '错音复习');
      expect(task.cue, contains('已有 2 天'));
      expect((task.start, task.end, task.bpm, task.loop), (0, 2, 60, false));
      expect(plan(records, _second).tasks[1].review, isNull);
      final corrected = _take(song, _today);
      final legacy = PracticeRecord.fromJson(
        corrected.toJson()..remove('noteReview'),
      );
      expect(plan([...records, legacy]).completed, isNot(contains(1)));
      final today = plan([...records, corrected]);
      expect(today.completed, contains(1));
      expect(today.tasks[1].review!.index, task.review!.index);
      final tomorrow = plan([...records, corrected], DateTime(2026, 12, 15));
      expect(tomorrow.tasks[1].review, isNull);
      expect(tomorrow.tasks[1].score.id, isNot(song.id));
      final stillWrong = _take(song, _today, cents: 20);
      expect(plan([...records, stillWrong]).completed, contains(1));
      expect(book([...records, stillWrong]).pending.single.days, 3);
    },
  );

  test(
    'reopening, removing and restoring an import preserves the right position',
    () async {
      final dir = await Directory.systemTemp.createTemp('note-review-');
      addTearDown(() => dir.delete(recursive: true));
      final bytes = utf8.encode('''<score-partwise><part><measure>
      <note><pitch><step>D</step><octave>3</octave></pitch><duration>1</duration></note>
      <note><pitch><step>D</step><octave>3</octave></pitch><duration>1</duration></note>
      <note><pitch><step>D</step><octave>3</octave></pitch><duration>2</duration></note>
    </measure></part></score-partwise>''');
      final h = PracticeHistoryManager.inDirectory(dir);
      final score = await h.importScore(bytes, 'practice.musicxml');
      for (final r in _repeat(score)) {
        h.addRecord(r);
      }
      await h.pendingWrites;
      expect(h.records.first.noteReview!.toJson().length, 14);
      final reopened = PracticeHistoryManager.inDirectory(dir);
      await reopened.initialize();
      expect(reopened.storageWarning, isNull);
      expect(reopened.noteReviews.pending.single.index, 1);
      var now = _today;
      final store = DailyPlanStore(reopened, now: () => now);
      addTearDown(store.dispose);
      expect(store.plan.tasks[1].review!.index, 1);
      await reopened.removeImport(score.id);
      expect(reopened.noteReviews.pending, isEmpty);
      expect(reopened.records, hasLength(2));
      expect(store.plan.tasks[1].review, isNull);
      final restored = await reopened.importScore(bytes, 'renamed.xml');
      expect(reopened.noteReviews.pending.single.score, same(restored));
      final before = store.plan.tasks[1].review!;
      expect(before.score, same(restored));
      reopened.addRecord(_take(restored, _today));
      await reopened.pendingWrites;
      expect(store.plan.tasks[1].review, same(before));
      expect(store.plan.completed, contains(1));
      expect(reopened.noteReviews.pending, isEmpty);
      now = DateTime(2026, 12, 15);
      store.refresh();
      expect(store.plan.tasks[1].review, isNull);
      final saved = PracticeHistoryManager.inDirectory(dir);
      await saved.initialize();
      expect(saved.noteReviews.improved.single.index, 1);
    },
  );

  test('prioritises the most recurring position and keeps ties together', () {
    final score = MusicalScore(
      id: 'tied',
      title: '连音',
      composer: '',
      measures: [
        for (var i = 0; i < 6; i++)
          ScoreMeasure(
            number: i + 1,
            notes: [
              ScoreNote(
                id: i,
                midi: 50,
                noteName: 'D',
                octave: 3,
                durationBeats: 1,
                startBeat: i.toDouble(),
                measureNumber: i + 1,
                tiedFromPrevious: i == 1 || i == 2 || i == 3,
              ),
            ],
          ),
      ],
    );
    final records = [
      for (final d in [_first, _second, _today])
        _take(score, d, start: 2, end: 2, at: 2, cents: -25),
      for (final d in [_first, _second])
        _take(
          score,
          d.add(const Duration(seconds: 2)),
          start: 5,
          end: 5,
          at: 5,
          cents: 26,
        ),
    ];
    final items = NoteReviewBook.generate(records, (_) => score).pending;
    expect(items.map((item) => item.index), [2, 5]);
    expect((items.first.start, items.first.end, items.first.days), (0, 3, 3));
  });

  testWidgets('growth and the second daily task both open a timed retest', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 1.25;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final record in _repeat(song)) {
      library.addRecord(record);
    }
    Future<void> tap(Finder finder) async {
      if (finder.evaluate().isEmpty) {
        await tester.scrollUntilVisible(finder, 100);
      }
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    void checkRetest() {
      final page = tester.widget<PracticeScreen>(find.byType(PracticeScreen));
      expect(page.initialScore.id, song.id);
      expect(
        (page.initialRangeStart, page.initialRangeEnd, page.initialTempo),
        (0, 2, 60),
      );
      expect(
        page.initialMode,
        isNull,
        reason: 'do not start the microphone on navigation',
      );
      expect(page.resumeStepByStep, isFalse);
      expect(page.initialLoop, isFalse);
      expect(find.text('开始'), findsOneWidget);
    }

    await tester.pumpWidget(const MaterialApp(home: PracticeHistoryScreen()));
    await tester.pumpAndSettle();
    await tap(find.text('错音复习'));
    expect(find.text('待复习 1 项 · 已改善 0 项'), findsOneWidget);
    await tap(find.text('跟拍复测 · 60 BPM'));
    checkRetest();
    await tester.pageBack();
    await tester.pumpAndSettle();
    final store = DailyPlanStore(library, now: () => _today);
    await tester.pumpWidget(
      MaterialApp(key: UniqueKey(), home: DailyPlanScreen(store)),
    );
    await tester.pumpAndSettle();
    await tap(find.byKey(const ValueKey('daily-practice-1')));
    checkRetest();
    library.addRecord(_take(song, _today));
    await tester.pumpWidget(
      MaterialApp(key: UniqueKey(), home: const PracticeHistoryScreen()),
    );
    store.dispose();
    await tester.pumpAndSettle();
    expect(find.text('待复习 0 项 · 已改善 1 项'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
