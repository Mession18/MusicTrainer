import 'package:cello_practice/core/audio/tone_audio_service.dart';
import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/instruments/keyboard_progress.dart';
import 'package:cello_practice/core/instruments/keyboard_study.dart';
import 'package:cello_practice/core/instruments/lessons.dart';
import 'package:cello_practice/core/score/piano_part.dart';
import 'package:cello_practice/ui/keyboard_library.dart';
import 'package:cello_practice/ui/keyboard_practice_screen.dart';
import 'package:cello_practice/ui/keyboard_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Capture the exact arguments passed to the player. Actual PCM rendering
// with the bundled sample bank is tested separately in keyboard_focus_test.
class _Audio implements ToneAudioService {
  late Invocation playback;
  @override
  Stream<Duration> get onScorePositionChanged => const Stream.empty();
  @override
  Stream<void> get onScorePlayerComplete => const Stream.empty();
  @override
  Stream<String> get onPlaybackError => const Stream.empty();
  @override
  Future<void> stop() async {}
  @override
  Future<void> playClick({bool isDownbeat = false}) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #prepareScore) return Future<void>.value();
    if (invocation.memberName == #playScore) {
      playback = invocation;
      return Future<bool>.value(true);
    }
    return super.noSuchMethod(invocation);
  }
}

Future<void> _open(
  WidgetTester t,
  KeyboardStudy study,
  Size size, {
  double textScale = 1.4,
  void Function(BuildContext)? openLesson,
  KeyboardProgress? progress,
  ToneAudioService? audio,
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
  if (openLesson == null) {
    await t.pumpWidget(
      MaterialApp(
        home: KeyboardPracticeScreen(
          study: study,
          progress: progress,
          audio: audio,
        ),
      ),
    );
  } else {
    await t.pumpWidget(const MaterialApp(home: Scaffold()));
    openLesson(t.element(find.byType(Scaffold)));
  }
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
  testWidgets('分听只播放所选声部，跟拍只播节拍，可在播放中恢复全曲', (t) async {
    final lessons = studioLessons(Instrument.piano);
    final study = KeyboardStudy.lesson(lessons[16], lessons[17]);
    final excerpt = study.onlyBars(5, 6);
    final audio = _Audio();
    await _open(t, study, const Size(390, 760), audio: audio);
    await _tap(t, find.text('全曲 · 第 1 小节'));
    await _tap(t, find.text('自选起止小节'));
    await _tap(t, find.text('第 5 小节').last);
    await _tap(t, find.text('第 6 小节').last);
    for (final (label, source) in [
      ('只听右手', excerpt.handDemo(leftHand: false)!),
      ('只听左手', excerpt.handDemo(leftHand: true)!),
      ('听双手', excerpt),
    ]) {
      await _tap(t, find.text('听示范'));
      await _tap(t, find.text(label));
      final args = audio.playback.namedArguments;
      expect(audio.playback.positionalArguments.single, source.score);
      expect((args[#startIndex], args[#endIndex]), source.range);
      expect(args[#includeMelody], isFalse);
      expect(args[#includeMetronome], isFalse);
      expect(
        (args[#piano] as List<PianoNote>).map((n) => (n.midi, n.startBeat)),
        source.track.map((n) => (n.midi, n.startBeat)),
      );
      if (label == '只听右手') {
        expect(_keys(t).target, isNull);
        expect(find.text('休止 · 等待起音'), findsOneWidget);
      } else {
        expect(_keys(t).target!.keys, {55});
      }
      await _tap(t, find.text('停止'));
      expect(_keys(t).target!.keys, excerpt.attacks.first.keys);
    }
    await _tap(t, find.text('跟拍'));
    await t.pump(const Duration(seconds: 20));
    final args = audio.playback.namedArguments;
    expect((args[#startIndex], args[#endIndex]), excerpt.range);
    expect(args[#includeMetronome], isTrue);
    expect(args[#piano], isEmpty);
    await _tap(t, find.text('选段 · 第 5–6 小节'));
    await _tap(t, find.text('回到全曲'));
    expect(_keys(t).target!.keys, study.attacks.first.keys);
  });

  testWidgets('从左手课直达合手重点段，分听菜单、重练和恢复全曲', (t) async {
    final lessons = studioLessons(Instrument.piano);
    final study = KeyboardStudy.lesson(lessons[17], lessons[16]);
    await _open(
      t,
      study,
      const Size(320, 568),
      textScale: 1.6,
      openLesson: (context) =>
          playLessonOnKeys(context, lessons[17], both: true, focus: true),
    );
    final progress = KeyboardProgress.shared;
    final before = progress.result(study.id);
    final focus = study.focus!;
    expect(find.text('重点段 · 第 4–5 小节'), findsOneWidget);
    expect(
      find.text('${(study.score.tempoBpm * .75).round()} BPM ▾'),
      findsOneWidget,
    );
    await _tap(t, find.text('听示范'));
    expect(find.text('听双手'), findsOneWidget);
    expect(find.text('只听左手'), findsOneWidget);
    expect(find.text('只听右手'), findsOneWidget);
    await t.tapAt(const Offset(12, 12));
    await t.pumpAndSettle();
    await _play(t, focus.attacks);
    expect(find.text('小节练习报告'), findsOneWidget);
    expect(progress.result(study.id), before);
    await _tap(t, find.text('再练一遍'));
    expect(_keys(t).target!.keys, focus.attacks.first.keys);
    await _tap(t, find.text('重点段 · 第 4–5 小节'));
    await _tap(t, find.text('回到全曲'));
    expect(find.text('全曲 · 第 1 小节'), findsOneWidget);
    expect(find.text('${study.score.tempoBpm.round()} BPM ▾'), findsOneWidget);
    expect(_keys(t).target!.keys, study.attacks.first.keys);
    await _tap(t, find.text('全曲 · 第 1 小节'));
    await _tap(t, find.text('重点段 · 第 4–5 小节'));
    expect(_keys(t).target!.keys, focus.attacks.first.keys);
  });

  testWidgets('从单手重点段转到自选起止小节，保留速度并连续练习', (t) async {
    final lesson = studioLessons(Instrument.piano)[8];
    final study = KeyboardStudy.lesson(lesson);
    await _open(
      t,
      study,
      const Size(360, 640),
      openLesson: (context) => playLessonOnKeys(context, lesson, focus: true),
    );
    await _tap(t, find.text('重点段 · 第 1–2 小节'));
    await _tap(t, find.text('自选起止小节'));
    expect(find.text('选择起始小节'), findsOneWidget);
    await _tap(t, find.text('第 2 小节').last);
    expect(find.text('从第 2 小节起，选择结束小节'), findsOneWidget);
    await _tap(t, find.text('第 4 小节').last);
    expect(find.text('选段 · 第 2–4 小节'), findsOneWidget);
    expect(find.text('45 BPM ▾'), findsOneWidget);
    await _play(t, study.onlyBars(2, 4).attacks);
    await _tap(t, find.text('回到全曲'));
    expect(find.text('全曲 · 第 1 小节'), findsOneWidget);
    expect(find.text('60 BPM ▾'), findsOneWidget);
  });

  testWidgets('横屏从分句入口按指定范围和倍速合手，能切回全曲', (t) async {
    final lessons = studioLessons(Instrument.piano);
    final study = KeyboardStudy.lesson(lessons[8], lessons[9]);
    await _open(
      t,
      study,
      const Size(600, 320),
      textScale: 1.6,
      openLesson: (context) => playLessonOnKeys(
        context,
        lessons[8],
        both: true,
        bars: (from: 2, to: 3),
        speed: .5,
      ),
    );
    expect(find.text('30 BPM ▾'), findsOneWidget);
    expect(_keys(t).target!.keys, study.onlyBar(2).attacks.first.keys);
    await _tap(t, find.byTooltip('选择小节'));
    await _tap(t, find.text('回到全曲'));
    expect(_keys(t).target!.keys, study.attacks.first.keys);
    expect(t.takeException(), isNull);
  });

  testWidgets('小屏双音需同时按下，错音报告可复习小节并重练全曲', (t) async {
    final study = KeyboardStudy.chords().first;
    // The store's initial load must run on the current fake clock.
    final progress = KeyboardProgress();
    await _open(t, study, const Size(320, 600), progress: progress);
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
