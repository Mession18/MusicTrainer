import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/instruments/keyboard_progress.dart';
import 'package:cello_practice/core/instruments/keyboard_study.dart';
import 'package:cello_practice/core/instruments/lessons.dart';
import 'package:cello_practice/ui/keyboard_practice_screen.dart';
import 'package:cello_practice/ui/keyboard_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _open(
  WidgetTester t,
  KeyboardStudy study,
  Size size, {
  double textScale = 1.4,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  // Keep the host's app data untouched. File persistence has separate tests.
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (call) async => throw PlatformException(code: 'no_directory'),
  );
  addTearDown(() {
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
    t.platformDispatcher.clearTextScaleFactorTestValue();
  });
  await t.pumpWidget(MaterialApp(home: KeyboardPracticeScreen(study: study)));
  await t.pumpAndSettle();
}

PlayableKeys _keys(WidgetTester t) =>
    t.widget<PlayableKeys>(find.byType(PlayableKeys));

Finder _key(int pitch) => find.byKey(ValueKey('key-$pitch'));

Future<TestGesture> _down(WidgetTester t, int pitch) async {
  // White keys overlap the black keys at the top of each row.
  final box = t.getRect(_key(pitch));
  final finger = await t.startGesture(
    Offset(box.center.dx, box.bottom - box.height * .2),
  );
  await t.pump();
  return finger;
}

Future<void> _play(WidgetTester t, Iterable<KeyAttack> groups) async {
  for (final group in groups) {
    expect(_keys(t).target!.keys, group.keys);
    final fingers = [for (final pitch in group.keys) await _down(t, pitch)];
    for (final finger in fingers.reversed) {
      await finger.up();
    }
    await t.pump();
  }
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

Future<void> _tap(WidgetTester t, Finder target) async {
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(target, 100, maxScrolls: 8);
  }
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('小屏双音需同时按下，错音报告可复习小节并重练全曲', (t) async {
    final study = KeyboardStudy.chords().first;
    await _open(t, study, const Size(320, 600));
    final progress = KeyboardProgress.shared;
    final before = progress.result(study.id)?.attempts ?? 0;
    expect(_keys(t).target!.keys, {60, 64});
    await _tap(t, find.byTooltip('隐藏琴键提示'));
    expect(_keys(t).reveal, isFalse);
    await _tap(t, find.byTooltip('显示琴键提示'));
    expect(_keys(t).reveal, isTrue);

    final wrong = await _down(t, 62);
    expect(find.text('刚按下 D4'), findsOneWidget);
    await wrong.up();
    final c = await _down(t, 60);
    expect(_keys(t).pressed, {60});
    await c.cancel();
    final e = await _down(t, 64);
    expect(_keys(t).pressed, {64});
    expect(_keys(t).target!.keys, {60, 64});
    final freshC = await _down(t, 60);
    expect(_keys(t).target!.keys, {62, 65});
    await freshC.up();
    await e.up();
    await t.pump();
    expect(_keys(t).pressed, isEmpty);

    await _play(t, study.attacks.skip(1));
    expect(find.text('全曲报告'), findsOneWidget);
    expect(find.text('88% · 7 / 8 组一次弹对'), findsOneWidget);
    final score = progress.result(study.id)!;
    expect(score.attempts, before + 1);
    expect(score.last, 88);
    expect(score.reviewBar, 1);
    await t.scrollUntilVisible(find.text('误按 D4'), 100, maxScrolls: 8);
    expect(find.text('误按 D4'), findsOneWidget);
    await _tap(t, find.text('重点复习第 1 小节'));
    expect(find.text('单练 · 第 1 小节'), findsOneWidget);
    await _play(t, study.onlyBar(1).attacks);
    expect(find.text('小节练习报告'), findsOneWidget);
    expect(find.text('100% · 2 / 2 组一次弹对'), findsOneWidget);
    expect(progress.result(study.id), score);

    await _tap(t, find.text('回到全曲'));
    expect(_keys(t).pressed, isEmpty);
    await _tap(t, find.text('全曲 · 第 1 小节'));
    await _tap(t, find.text('上次逐组难点 · 第 1 小节'));
    expect(find.text('单练 · 第 1 小节'), findsOneWidget);
    await _tap(t, find.text('单练 · 第 1 小节'));
    await _tap(t, find.text('回到全曲'));
    await _play(t, study.attacks);
    expect(find.text('100% · 8 / 8 组一次弹对'), findsOneWidget);
    expect(progress.result(study.id)!.attempts, before + 2);
    expect(progress.result(study.id)!.best, 100);
    await _tap(t, find.text('再练一遍'));
    expect(find.text('第 1 / 8 组'), findsOneWidget);
    expect(_keys(t).pressed, isEmpty);
  });

  testWidgets('横屏大字三和弦，黑键换音后共同音须松开重按', (t) async {
    final study = KeyboardStudy.chords()[1];
    await _open(t, study, const Size(600, 320), textScale: 1.6);
    final c = await _down(t, 60);
    final g = await _down(t, 67);
    expect(_keys(t).target!.keys, {60, 64, 67});
    final e = await _down(t, 64);
    expect(_keys(t).target!.keys, {60, 63, 67});
    await e.up();
    final eb = await _down(t, 63);
    expect(_keys(t).pressed, {60, 63, 67});
    expect(_keys(t).target!.keys, {60, 63, 67});
    await c.up();
    await g.up();
    final newC = await _down(t, 60);
    final newG = await _down(t, 67);
    expect(_keys(t).target!.keys, {60, 64, 67});
    await eb.up();
    await newG.up();
    await newC.up();
    await t.pump();
    expect(_keys(t).pressed, isEmpty);
    await _play(t, study.attacks.skip(2));
    expect(find.text('100% · 8 / 8 组一次弹对'), findsOneWidget);
    await _tap(t, find.text('再练一遍'));
    expect(_keys(t).pressed, isEmpty);
    expect(_keys(t).target!.keys, {60, 64, 67});
  });

  testWidgets('双手琴谱能跨两排弹奏，变速、选小节、重新开始均重置按键', (t) async {
    final lessons = studioLessons(Instrument.piano);
    final study = KeyboardStudy.lesson(lessons[8], lessons[9]);
    await _open(t, study, const Size(320, 568), textScale: 1.6);
    expect(find.byType(KeyboardScore), findsOneWidget);
    for (int pitch = study.low; pitch <= study.high; pitch++) {
      expect(_key(pitch), findsOneWidget);
    }
    expect(t.getCenter(_key(60)).dy, lessThan(t.getCenter(_key(48)).dy));
    expect(_keys(t).target!.fingers, {48: '左5', 60: '右1'});
    await _play(t, study.attacks.take(3));
    expect(_keys(t).target!.fingers, {53: '左2', 65: '右1'});

    await _tap(t, find.byTooltip('练习速度'));
    final bpm = (study.score.tempoBpm * .75).round();
    await _tap(t, find.text('75% · $bpm BPM'));
    expect(find.text('$bpm BPM ▾'), findsOneWidget);
    expect(_keys(t).target!.keys, {48, 60});
    await _tap(t, find.text('全曲 · 第 1 小节'));
    await _tap(t, find.text('第 2 小节'));
    final excerpt = study.onlyBar(2);
    expect(find.text('单练 · 第 2 小节'), findsOneWidget);
    await _play(t, excerpt.attacks.take(1));
    final held = await _down(t, excerpt.attacks[1].keys.first);
    expect(_keys(t).pressed, isNotEmpty);
    await _tap(t, find.byTooltip('重新开始'));
    expect(_keys(t).target!.keys, excerpt.attacks.first.keys);
    expect(_keys(t).pressed, isEmpty);
    await held.up();
    await _play(t, excerpt.attacks);
    expect(find.text('小节练习报告'), findsOneWidget);
    expect(find.textContaining('100%'), findsOneWidget);
  });

  testWidgets('低音与三和弦需四指同时按住，前后台切换清除未完成的和弦', (t) async {
    final study = KeyboardStudy.chords().last;
    await _open(t, study, const Size(320, 568), textScale: 2);
    final bass = await _down(t, 48);
    final c = await _down(t, 60);
    final e = await _down(t, 64);
    expect(_keys(t).pressed, {48, 60, 64});
    expect(_keys(t).target!.keys, {48, 60, 64, 67});
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    await t.pumpAndSettle();
    expect(_keys(t).pressed, isEmpty);
    final g = await _down(t, 67);
    expect(_keys(t).pressed, {67});
    expect(_keys(t).target!.keys, {48, 60, 64, 67});
    await g.up();
    await bass.up();
    await c.up();
    await e.up();
    await t.pump();
    await _play(t, study.attacks);
    expect(find.text('100% · 8 / 8 组一次弹对'), findsOneWidget);
  });

  testWidgets('MIDI 调试不计分，弹窗期间松键、设备断开及改用触屏', (t) async {
    const channel = MethodChannel('musictrainer/midi');
    final messenger = t.binding.defaultBinaryMessenger;
    late int session;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'list') {
        session = call.arguments['session'];
        return [
          {'id': 3, 'port': 0, 'device': 'Piano 88', 'label': 'USB'},
        ];
      }
      return null;
    });
    Future<void> send(String method, Map<String, Object> fields) async {
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(
          MethodCall(method, {'session': session, ...fields}),
        ),
        (_) {},
      );
      await t.pumpAndSettle();
    }

    Future<void> midi(List<int> bytes) =>
        send('keys', {'time': 120000, 'events': Uint8List.fromList(bytes)});

    final study = KeyboardStudy.chords().first;
    await _open(t, study, const Size(412, 860), textScale: 1);
    await _tap(t, find.text('MIDI'));
    await _tap(t, find.text('Piano 88'));
    await midi([0x90, 60, 100, 0x90, 64, 95]);
    await _tap(t, find.text('完成'));
    expect(find.text('已连接'), findsOneWidget);
    expect(_keys(t).target!.keys, {60, 64});
    expect(_keys(t).pressed, isEmpty);

    await midi([0x90, 60, 100, 0xB0, 64, 127]);
    expect(_keys(t).pressed, {60});
    expect(find.textContaining('踏板按下'), findsOneWidget);
    await _tap(t, find.text('全曲 · 第 1 小节'));
    await midi([0x90, 64, 100, 0x80, 60, 0, 0xB0, 64, 0]);
    await t.tapAt(const Offset(12, 12));
    await t.pumpAndSettle();
    expect(_keys(t).target!.keys, {60, 64});
    expect(_keys(t).pressed, isEmpty);
    expect(find.textContaining('踏板按下'), findsNothing);

    await midi([0x90, 60, 100, 0x90, 64, 95]);
    expect(_keys(t).target!.keys, {62, 65});
    await send('closed', {'reason': '键盘断开'});
    expect(_keys(t).pressed, isEmpty);
    expect(find.text('MIDI'), findsOneWidget);
    await _play(t, study.attacks.skip(1));
    expect(find.text('100% · 8 / 8 组一次弹对'), findsOneWidget);
  });
}
