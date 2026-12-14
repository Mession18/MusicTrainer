import 'dart:math';
import 'package:cello_practice/theory/lesson_guide.dart';
import 'package:cello_practice/theory/rhythm_lab.dart';
import 'package:cello_practice/theory/theory_audio.dart';
import 'package:cello_practice/theory/theory_content.dart';
import 'package:cello_practice/theory/theory_path.dart';
import 'package:cello_practice/theory/theory_progress.dart';
import 'package:cello_practice/theory/theory_quiz.dart';
import 'package:cello_practice/theory/theory_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Sound extends TheoryAudio {
  late void Function(bool) finish;
  late void Function(int) tick;
  late TheoryClip last;
  @override
  Future<void> play(
    TheoryClip clip,
    void Function(int) position,
    void Function(bool) done,
  ) async {
    last = clip;
    tick = position;
    finish = done;
  }

  @override
  void stop() {}
  @override
  void dispose() {}
}

Future<void> _tap(WidgetTester t, Finder item) async {
  if (item.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      item,
      180,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await t.ensureVisible(item);
  await t.pumpAndSettle();
  await t.tap(item);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

void _narrow(WidgetTester t) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(320, 568);
  t.platformDispatcher.textScaleFactorTestValue = 1.55;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  testWidgets(
    'theory hub links to all workshops, study plan, review and placement',
    (t) async {
      _narrow(t);
      final progress = TheoryProgress.memory();
      progress.recordWorkout(LabTrack.ear, '三和弦', 1, 2, 5);
      await t.pumpWidget(MaterialApp(home: TheoryScreen(progress: progress)));
      await t.pumpAndSettle();
      for (final track in LabTrack.values) {
        await _tap(t, find.byKey(ValueKey('lab-${track.name}')));
        await t.pageBack();
        await t.pumpAndSettle();
      }
      await _tap(t, find.text('专项'));
      expect(find.text('今日专项  1 / 3'), findsOneWidget);
      expect(find.text('听音 · 三和弦'), findsOneWidget);
      await _tap(t, find.text('复习与记录'));
      await t.scrollUntilVisible(
        find.text('三和弦 · 入门'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('三和弦 · 入门'), findsOneWidget);
      await _tap(t, find.text('课程'));
      await _tap(t, find.byKey(const ValueKey('check-0')));
      expect(
        t.widget<TheoryQuiz>(find.byType(TheoryQuiz)).questions.length,
        10,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('theory-guide')),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(t, find.byKey(const ValueKey('theory-guide')));
      expect(find.byType(LessonGuide), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'all 36 lessons can play examples at both speeds and lead to a matching lab',
    (t) async {
      _narrow(t);
      final p = TheoryProgress.memory();
      for (final lesson in theoryLessons) {
        final audio = _Sound();
        await t.pumpWidget(
          MaterialApp(
            key: ValueKey(lesson.id),
            home: LessonGuide(lesson: lesson, progress: p, audio: audio),
          ),
        );
        await t.pumpAndSettle();
        await _tap(t, find.byKey(const ValueKey('lesson-play')));
        final original = audio.last;
        audio.tick(140);
        await t.pumpAndSettle();
        expect(find.text('停止'), findsOneWidget);
        audio.finish(true);
        await t.pumpAndSettle();
        await _tap(t, find.text('75% 慢速'));
        expect(audio.last.ms, greaterThan(original.ms));
        audio.finish(true);
        await t.pumpAndSettle();
        expect(find.textContaining('专项训练 ·'), findsOneWidget);
        expect(t.takeException(), isNull, reason: lesson.title);
      }
    },
  );

  testWidgets(
    'a skipped dictation can be reviewed and retried without rewriting the check result',
    (t) async {
      final p = TheoryProgress.memory();
      final audio = _Sound();
      final song = theoryQuestions['phrase2']!;
      await t.pumpWidget(
        MaterialApp(
          home: TheoryQuiz(
            title: '听写',
            progress: p,
            questions: [song],
            assessment: 4,
            audio: audio,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('知识提示'), findsNothing);
      await _tap(t, find.text('播放题目'));
      audio.finish(true);
      await t.pumpAndSettle();
      await _tap(t, find.text('还不会，加入复习'));
      expect(p.mistakes, [song]);
      expect(p.check(4)!.correct, 0);
      await _tap(t, find.text('查看本轮结果'));
      await _tap(t, find.text('重做 1 道错题'));
      expect(p.check(4)!.attempts, 1);
      expect(find.text('知识提示'), findsOneWidget);
    },
  );

  testWidgets(
    'dictated rhythm grids need a complete listen and only log the first attempt',
    (t) async {
      _narrow(t);
      final audio = _Sound();
      final records = <int>[];
      await t.pumpWidget(
        MaterialApp(
          home: RhythmLab(
            audio: audio,
            random: Random(17),
            initialSkill: '节奏听写',
            initialLevel: 3,
            onFinish: (skill, level, c, n) {
              expect(skill, '节奏听写');
              expect(level, 3);
              expect(n, 5);
              records.add(c);
            },
          ),
        ),
      );
      await _tap(t, find.text('开始训练 · 5 题'));
      for (int i = 0; i < 5; i++) {
        await _tap(t, find.text('听示范'));
        final clip = audio.last;
        audio.tick(50);
        await t.pump(const Duration(milliseconds: 125));
        audio.finish(true);
        await t.pumpAndSettle();
        final intro = clip.clicks.firstWhere((e) => e.at > 0 && e.strong).at;
        final beat = clip.clicks[1].at;
        final expected = clip.keys
            .map((note) => ((note.startBeat - intro) / beat * 3).round())
            .toList();
        for (final cell in i == 0 ? [0] : expected) {
          await _tap(t, find.byKey(ValueKey('pulse-$cell')));
        }
        await _tap(t, find.text('核对节奏'));
        expect(find.text(i == 0 ? '再对照听一遍' : '节奏正确'), findsOneWidget);
        await _tap(t, find.text(i == 4 ? '查看结果' : '下一题'));
      }
      expect(records, [4]);
      await _tap(t, find.text('再练 1 处难点'));
      await _tap(t, find.text('听示范'));
      audio.finish(true);
      await t.pumpAndSettle();
      await _tap(t, find.byKey(const ValueKey('pulse-0')));
      await _tap(t, find.text('核对节奏'));
      expect(records, [4]);
    },
  );

  testWidgets(
    'tap pad restarts after interruptions and ignores a silent take',
    (t) async {
      final audio = _Sound();
      await t.pumpWidget(
        MaterialApp(
          home: RhythmLab(
            audio: audio,
            onFinish: (_, _, _, _) => fail('not a full round'),
          ),
        ),
      );
      await _tap(t, find.text('开始训练 · 5 题'));
      await _tap(t, find.text('开始点拍'));
      final stale = audio.finish;
      audio.tick(0);
      await t.pump();
      await _tap(t, find.text('停止'));
      stale(true);
      await _tap(t, find.text('开始点拍'));
      final intro = audio.last.clicks
          .firstWhere((c) => c.strong && c.at > 0)
          .at;
      audio.tick(intro);
      await t.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('点按  ·'), findsOneWidget);
      audio.finish(true);
      await t.pumpAndSettle();
      expect(find.textContaining('没有收到点按'), findsOneWidget);
    },
  );
}
