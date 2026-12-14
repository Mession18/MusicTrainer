import 'dart:math';
import 'package:cello_practice/theory/ear_lab.dart';
import 'package:cello_practice/theory/theory_audio.dart';
import 'package:cello_practice/theory/theory_staff.dart';
import 'package:cello_practice/ui/keyboard_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAudio extends TheoryAudio {
  final clips = <TheoryClip>[];
  late void Function(bool) finish;
  int stops = 0;
  bool released = false;
  @override
  Future<void> play(
    TheoryClip clip,
    void Function(int) progress,
    void Function(bool) callback,
  ) async {
    clips.add(clip);
    finish = callback;
  }

  @override
  void stop() {
    stops++;
  }

  @override
  void dispose() {
    released = true;
  }

  List<int> get pitches => clips.last.keys.map((k) => k.midi).toList();
}

typedef _Record = (String, int, int, int);

Finder _find(String name) => find.byKey(ValueKey('ear-$name'));
Future<void> _tap(WidgetTester t, Finder target) async {
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      target,
      100,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<_FakeAudio> _open(
  WidgetTester t,
  List<_Record> scores, {
  String? skill,
  int level = 1,
  Size size = const Size(390, 850),
  double scale = 1,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final audio = _FakeAudio();
  await t.pumpWidget(
    MaterialApp(
      home: EarLab(
        key: UniqueKey(),
        audio: audio,
        random: Random(626),
        initialSkill: skill,
        initialLevel: level,
        onFinish: (a, b, c, d) => scores.add((a, b, c, d)),
      ),
    ),
  );
  await t.pumpAndSettle();
  return audio;
}

Future<void> _hear(WidgetTester t, _FakeAudio audio) async {
  await _tap(t, _find('play-question'));
  audio.finish(true);
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'stale, interrupted and hidden playback never unlocks an answer',
    (t) async {
      final scores = <_Record>[];
      final a = await _open(t, scores, skill: '七和弦', level: 3);
      await _tap(t, _find('play-demo'));
      final stale = a.finish;
      await _tap(t, _find('start'));
      stale(true);
      await _tap(t, _find('play-question'));
      final previous = a.finish;
      await _tap(t, _find('play-slow'));
      previous(true);
      await t.pumpAndSettle();
      expect(_find('answer-0'), findsNothing);
      a.finish(false);
      await t.pumpAndSettle();
      expect(find.textContaining('播放中断'), findsOneWidget);
      await _tap(t, _find('play-question'));
      final hidden = a.finish;
      final stops = a.stops;
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        t.binding.handleAppLifecycleStateChanged(s);
      }
      hidden(true);
      await t.pumpAndSettle();
      expect(a.stops, greaterThan(stops));
      expect(_find('answer-0'), findsNothing);
      await _hear(t, a);
      expect(a.clips.last.keys.map((n) => n.startBeat).toSet(), {0.0});
      expect(_find('answer-0'), findsOneWidget);
      await _tap(t, _find('answer-0'));
      await _tap(t, _find('play-split'));
      expect(a.clips.last.keys.map((n) => n.startBeat).toSet(), hasLength(4));
      final old = a.finish;
      await t.pumpWidget(const SizedBox.shrink());
      old(true);
      expect(a.released, isTrue);
      expect(scores, isEmpty);
    },
  );

  testWidgets(
    'one full round scored once, missed recordings repeat without inflating the grade',
    (t) async {
      final scores = <_Record>[];
      final a = await _open(t, scores);
      late List<int> missed;
      String direction(List<int> keys) => keys.last == keys.first
          ? '同音'
          : keys.last > keys.first
          ? '升高'
          : '降低';
      await _tap(t, _find('start'));
      for (int i = 0; i < 5; i++) {
        await _hear(t, a);
        final right = direction(a.pitches);
        if (i == 0) missed = a.pitches;
        await _tap(
          t,
          find.text(i == 0 ? (right == '同音' ? '升高' : '同音') : right),
        );
        expect(find.text(i == 0 ? '再听一听' : '答对了'), findsOneWidget);
        if (i < 4) expect(scores, isEmpty);
        await _tap(t, _find('next'));
      }
      expect(scores, [('高低方向', 1, 4, 5)]);
      await _tap(t, _find('review'));
      expect(_find('answer-0'), findsNothing);
      await _hear(t, a);
      expect(a.pitches, missed);
      await _tap(t, find.text(direction(a.pitches)));
      await _tap(t, _find('next'));
      expect(find.text('1 / 1'), findsOneWidget);
      expect(scores, hasLength(1));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(_find('start'), findsOneWidget);
    },
  );

  testWidgets(
    'pitch sequence can be repaired and replayed, incorrect notes can be heard in context',
    (t) async {
      final scores = <_Record>[];
      final a = await _open(t, scores, skill: '旋律复弹');
      await _tap(t, _find('start'));
      await _hear(t, a);
      final notes = a.pitches;
      expect(notes, hasLength(3));
      Future<void> key(int midi) async {
        final rect = t.getRect(find.byKey(ValueKey('key-$midi')));
        await t.tapAt(Offset(rect.center.dx, rect.bottom - 10));
        await t.pumpAndSettle();
      }

      expect(t.widget<FilledButton>(_find('submit')).onPressed, isNull);
      final firstRect = t.getRect(find.byType(PlayableKeys));
      for (final n in [62, ...notes.skip(1)]) {
        await key(n);
        expect(t.getRect(find.byType(PlayableKeys)), firstRect);
        expect(find.byType(TheoryStaff), findsNothing);
      }
      await _tap(t, _find('tone-0'));
      await key(60);
      await _tap(t, _find('play-mine'));
      expect(a.pitches, notes);
      a.finish(true);
      await t.pumpAndSettle();
      await _tap(t, _find('submit'));
      expect(find.text('答对了'), findsOneWidget);
      await _tap(t, _find('next'));
      await _hear(t, a);
      final target = a.pitches;
      for (final n in [60, 72, target.last]) {
        await key(n);
      }
      await _tap(t, _find('submit'));
      expect(find.textContaining('第 2 音'), findsOneWidget);
      expect(find.byType(TheoryStaff), findsOneWidget);
      await _tap(t, _find('play-correction'));
      expect(a.pitches, target);
      await _tap(t, _find('play-mine'));
      expect(a.pitches, [60, 72, target.last]);
      expect(scores, isEmpty);
    },
  );

  testWidgets(
    'locating a black key can replace the previous pitch before submission',
    (t) async {
      final scores = <_Record>[];
      final a = await _open(t, scores, skill: '听音找键', level: 3);
      await _tap(t, _find('start'));
      await _hear(t, a);
      final target = a.pitches.last;
      for (final n in [61, target]) {
        final key = find.byKey(ValueKey('key-$n'));
        final box = t.getRect(key);
        await t.tapAt(Offset(box.center.dx, box.bottom - 9));
        await t.pumpAndSettle();
      }
      await _tap(t, _find('play-mine'));
      expect(a.pitches, [67, target]);
      a.finish(true);
      await t.pumpAndSettle();
      await _tap(t, _find('submit'));
      expect(find.text('答对了'), findsOneWidget);
    },
  );

  testWidgets('all ten teaching examples fit large text on narrow phones', (
    t,
  ) async {
    for (final skill in earSkills) {
      final a = await _open(
        t,
        [],
        skill: skill,
        level: 3,
        size: const Size(320, 568),
        scale: 1.85,
      );
      await _tap(t, _find('play-demo'));
      a.finish(true);
      await t.pumpAndSettle();
      await _tap(t, _find('start'));
      await _hear(t, a);
      await t.drag(find.byType(ListView).first, const Offset(0, -600));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: skill);
    }
  });

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets(
      'large-text skill selection, setup, listening and keyboard $size',
      (t) async {
        final scores = <_Record>[];
        final a = await _open(t, scores, size: size, scale: 1.6);
        await _tap(t, _find('level-3'));
        await _tap(t, _find('topic'));
        await _tap(t, _find('topic-echo'));
        await _tap(t, _find('start'));
        await _hear(t, a);
        expect(a.pitches, hasLength(8));
        await t.scrollUntilVisible(find.byType(PlayableKeys), 98);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(scores, isEmpty);
      },
    );
  }
}
