import 'package:cello_practice/theory/theory_audio.dart';
import 'package:cello_practice/theory/theory_content.dart';
import 'package:cello_practice/theory/theory_progress.dart';
import 'package:cello_practice/theory/theory_quiz.dart';
import 'package:cello_practice/theory/theory_screen.dart';
import 'package:cello_practice/theory/theory_staff.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Audio extends TheoryAudio {
  final clips = <TheoryClip>[];
  void Function(bool)? end;
  void Function(int)? position;
  int stops = 0;
  @override
  Future<void> play(
    TheoryClip clip,
    void Function(int) p,
    void Function(bool) finish,
  ) async {
    clips.add(clip);
    position = p;
    end = finish;
  }

  @override
  void stop() {
    stops++;
  }

  @override
  void dispose() {
    stops++;
  }
}

void _size(WidgetTester t, Size size) {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = 1.35;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> _tap(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) {
    await t.scrollUntilVisible(f, 100);
  }
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Finder _key(String key) => find.byKey(ValueKey(key));

Future<(_Audio, TheoryProgress)> _quiz(WidgetTester t, String id) async {
  final audio = _Audio();
  final progress = TheoryProgress.memory();
  await t.pumpWidget(
    MaterialApp(
      home: TheoryQuiz(
        key: ValueKey(id),
        title: '练习',
        progress: progress,
        audio: audio,
        questions: [theoryQuestions[id]!],
      ),
    ),
  );
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
  return (audio, progress);
}

void main() {
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('standalone switch, drill selection and return at $size', (
      t,
    ) async {
      _size(t, size);
      final p = TheoryProgress.memory();
      var switched = false;
      await t.pumpWidget(
        MaterialApp(
          home: TheoryScreen(onSwitch: () => switched = true, progress: p),
        ),
      );
      await t.pumpAndSettle();
      await _tap(t, find.text('乐理'));
      expect(switched, isTrue);
      await _tap(t, _key('theory-stage-4'));
      await _tap(t, _key('theory-lesson-write'));
      expect(find.byType(TheoryQuiz), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.byType(TheoryQuiz), findsNothing);
      expect(p.attempts, 0);
      await t.pumpWidget(const SizedBox.shrink());
    });
    testWidgets('quiz layouts at $size', (t) async {
      _size(t, size);
      for (final id in [
        'c4',
        'dot',
        'dotted',
        'whole',
        'g-major',
        'aug',
        'cadence2',
        'phrase1',
      ]) {
        await _quiz(t, id);
        await t.fling(find.byType(ListView), const Offset(0, -550), 900);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: id);
      }
    });
  }
  testWidgets(
    'a missed staff note plays the written pitch, retry clears only that mistake',
    (t) async {
      final (audio, p) = await _quiz(t, 'flat-b4');
      await _tap(t, _key('choice-B4'));
      expect((t.widget<TheoryStaff>(find.byType(TheoryStaff))).reveal, isTrue);
      expect(audio.clips.single.keys.single.midi, 70);
      expect(p.mistakes.single.id, 'flat-b4');
      await _tap(t, find.text('查看本轮结果'));
      await _tap(t, find.text('重做 1 道错题'));
      await _tap(t, _key('choice-B♭4'));
      expect(p.mistakes, isEmpty);
      expect(p.hits, 1);
      expect(p.attempts, 2);
      expect(p.mastered, 1);
    },
  );

  testWidgets('scale answer fills the staff and plays the full scale', (
    t,
  ) async {
    final (audio, p) = await _quiz(t, 'g-major');
    await _tap(t, _key('choice-F♯5'));
    expect(audio.clips.single.keys, hasLength(8));
    expect(audio.clips.single.keys[6].midi, 78);
    expect(p.passed('g-major'), isTrue);
  });

  testWidgets(
    'listening requires complete audio, stale callbacks and failures cannot award credit',
    (t) async {
      final (audio, p) = await _quiz(t, 'c-chord');
      await _tap(t, find.text('播放题目'));
      final old = audio.end!;
      await _tap(t, find.text('停止播放'));
      old(true);
      await t.pumpAndSettle();
      await _tap(t, _key('choice-大三和弦'));
      expect(p.attempts, 0);
      await _tap(t, find.text('播放题目'));
      audio.end!(false);
      await t.pumpAndSettle();
      expect(find.textContaining('播放中断'), findsOneWidget);
      expect(p.attempts, 0);
      await _tap(t, find.text('分开听'));
      audio.end!(true);
      await t.pumpAndSettle();
      await _tap(t, _key('choice-大三和弦'));
      expect(p.hits, 1);
      expect(
        audio.clips.last.keys.map((n) => n.startBeat).toSet(),
        hasLength(3),
      );
    },
  );

  testWidgets(
    'two bars of dictation can be corrected and replayed on the keyboard',
    (t) async {
      final (audio, p) = await _quiz(t, 'phrase1');
      await _tap(t, find.text('播放题目'));
      audio.end!(true);
      await t.pumpAndSettle();
      await _tap(t, _key('theory-key-72'));
      await _tap(t, find.text('撤回'));
      for (final n in theoryQuestions['phrase1']!.pitches) {
        await _tap(t, _key('theory-key-$n'));
      }
      await _tap(t, find.textContaining('核对答案'));
      expect(p.hits, 1);
      await _tap(t, find.text('听我的答案'));
      expect(
        audio.clips.last.keys.map((n) => n.midi),
        theoryQuestions['phrase1']!.pitches,
      );
      expect(find.byType(TheoryStaff), findsOneWidget);
    },
  );

  testWidgets(
    'taps align to the count-in, missing taps and replay are separate from scoring',
    (t) async {
      final (audio, p) = await _quiz(t, 'pulse');
      await _tap(t, find.text('开始点拍'));
      expect(audio.clips.single.keys, isEmpty);
      final start = theoryQuestions['pulse']!.rhythm!.countInMs;
      audio.position!(start - 750);
      await t.pump();
      await _tap(t, _key('theory-tap-pad'));
      audio.position!(start + 15);
      await t.pump();
      await _tap(t, _key('theory-tap-pad'));
      audio.position!(start + 5500);
      audio.end!(true);
      await t.pumpAndSettle();
      expect(find.textContaining('漏拍 7'), findsOneWidget);
      expect(p.attempts, 1);
      await _tap(t, find.text('回放点拍'));
      expect(audio.clips.last.keys, hasLength(1));
      audio.end!(true);
      expect(p.attempts, 1);
      await t.pumpAndSettle();
    },
  );
}
