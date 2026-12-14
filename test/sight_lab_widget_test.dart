import 'package:cello_practice/theory/sight_lab.dart';
import 'package:cello_practice/theory/sight_cards.dart';
import 'package:cello_practice/theory/sight_staff.dart';
import 'package:cello_practice/theory/theory_audio.dart';
import 'package:cello_practice/theory/theory_content.dart' show spoken;
import 'package:cello_practice/ui/keyboard_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Audio extends TheoryAudio {
  void Function(int)? position;
  void Function(bool)? finish;
  TheoryClip? clip;
  @override
  Future<void> play(
    TheoryClip data,
    void Function(int) move,
    void Function(bool) done,
  ) async {
    position = move;
    finish = done;
    clip = data;
  }

  @override
  void stop() {
    position = null;
    finish = null;
  }

  @override
  void dispose() => stop();
}

typedef _Summary = (String, int, int, int);

Future<void> _open(
  WidgetTester t,
  List<_Summary> results,
  String subject, {
  int level = 3,
  double scale = 1.4,
  Size size = const Size(320, 568),
  _Audio? audio,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(
    MaterialApp(
      home: SightLab(
        initialSkill: subject,
        initialLevel: level,
        audioFactory: () => audio ?? _Audio(),
        onFinish: (s, l, c, n) => results.add((s, l, c, n)),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, String title, {bool wait = true}) async {
  final item = find.text(title);
  if (item.evaluate().isEmpty) {
    await t.scrollUntilVisible(item, 200, maxScrolls: 18);
  }
  await t.ensureVisible(item);
  if (wait) await t.pumpAndSettle();
  await t.tap(item);
  if (wait) {
    await t.pumpAndSettle();
  } else {
    await t.pump(const Duration(milliseconds: 350));
  }
}

SightCard _card(WidgetTester t) =>
    t.widget<SightStaff>(find.byType(SightStaff)).card;

Future<void> _key(WidgetTester t, int midi) async {
  final box = t.getRect(find.byKey(ValueKey('key-$midi')));
  await t.tapAt(Offset(box.center.dx, box.bottom - box.height * .15));
  await t.pump();
}

void main() {
  testWidgets(
    'wrong answers can be replayed without overwriting the initial mixed round',
    (t) async {
      final results = <_Summary>[];
      await _open(t, results, '临时记号', scale: 1.8);
      await _tap(t, '混合');
      await _tap(t, '开始练习 · 8 题');
      final first = _card(t);
      for (int i = 0; i < 8; i++) {
        final q = _card(t);
        expect(find.textContaining('正确答案'), findsNothing);
        expect(find.bySemanticsLabel(q.description), findsOneWidget);
        expect(q.description, isNot(contains(q.answer)));
        final pick = i == 0
            ? q.options.firstWhere((v) => v != q.answer)
            : q.answer;
        await _tap(t, spoken(pick));
        expect(find.text(i == 0 ? '再看一遍' : '读对了'), findsOneWidget);
        await _tap(t, i < 7 ? '下一题' : '查看成绩');
      }
      expect(results, [('临时记号', 3, 7, 8)]);
      await _tap(t, '错题重练 · 1 题');
      expect(_card(t), same(first));
      await _tap(t, spoken(first.answer));
      await _tap(t, '查看成绩');
      expect(find.text('1 / 1 题正确'), findsOneWidget);
      expect(results.length, 1);
      await _tap(t, '换一组新题');
      expect(find.textContaining('1/8'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'screen keyboard interprets all displayed phrase notes and supports undo on a narrow screen',
    (t) async {
      final results = <_Summary>[];
      await _open(t, results, '短句视奏');
      await _tap(t, '次中音');
      await _tap(t, '开始练习 · 4 题');
      for (int i = 0; i < 4; i++) {
        final q = _card(t);
        expect(q.clef, SightClef.tenor);
        final board = t.widget<PlayableKeys>(find.byType(PlayableKeys));
        expect(board.target, isNull);
        expect(board.reveal, isFalse);
        if (i == 0) {
          await _key(t, q.pitches.first);
          await _tap(t, '退一音');
          expect(t.widget<SightStaff>(find.byType(SightStaff)).focus, 0);
        }
        for (final p in q.pitches) {
          await _key(t, p);
        }
        await t.pumpAndSettle();
        expect(find.text('读对了'), findsOneWidget);
        await _tap(t, i < 3 ? '下一题' : '查看成绩');
      }
      expect(results, [('短句视奏', 3, 4, 4)]);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'MIDI picker tests are ignored, subsequent real attacks count, off messages and sustain cannot answer',
    (t) async {
      const channel = MethodChannel('musictrainer/midi');
      final messenger = t.binding.defaultBinaryMessenger;
      late int session;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'list') {
          session = call.arguments['session'];
          return [
            {'id': 4, 'port': 0, 'device': 'Key 4', 'label': 'Output'},
          ];
        }
        return null;
      });
      Future<void> send(List<int> bytes) async {
        await messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(
            MethodCall('keys', {
              'session': session,
              'time': 120000,
              'events': Uint8List.fromList(bytes),
            }),
          ),
          (_) {},
        );
        await t.pumpAndSettle();
      }

      await _open(t, [], '看谱找键', size: const Size(412, 838), scale: 1);
      await _tap(t, '低音');
      await _tap(t, '开始练习 · 8 题');
      final q = _card(t);
      await _tap(t, 'MIDI');
      await _tap(t, 'Key 4');
      await send([0x90, 50, 60]);
      await _tap(t, '完成');
      final pitch = q.pitches.single;
      await send([0x90, pitch, 0, 0xB0, 64, 127]);
      expect(find.byType(PlayableKeys), findsOneWidget);
      await send([0x90, pitch, 99, 0x80, pitch, 0]);
      expect(find.text('读对了'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'beat reading stays silent until count-in and records only an actual take',
    (t) async {
      final results = <_Summary>[];
      final a = _Audio();
      await _open(
        t,
        results,
        '短句视奏',
        size: const Size(640, 320),
        scale: 1.2,
        level: 1,
        audio: a,
      );
      await _tap(t, '跟拍视奏');
      await _tap(t, '60 BPM');
      await _tap(t, '开始练习 · 4 题');
      final q = _card(t);
      await _tap(t, '开始跟拍');
      expect(a.clip!.keys, isEmpty);
      expect(a.clip!.clicks, hasLength(8));
      a.position!(500);
      await _key(t, q.pitches.first);
      a.position!(8000);
      a.finish!(true);
      await t.pumpAndSettle();
      expect(results, isEmpty);
      expect(find.text('下一题'), findsNothing);
      await _tap(t, '开始跟拍');
      final stop = find.byTooltip('停止');
      await t.tap(stop);
      await t.pumpAndSettle();
      expect(a.position, isNull);
      await _tap(t, '开始跟拍');
      for (final (i, p) in q.pitches.indexed) {
        a.position!(4000 + i * 1000);
        await _key(t, p);
      }
      a.finish!(true);
      await t.pumpAndSettle();
      expect(find.text('读对了'), findsOneWidget);
      expect(results, isEmpty);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('remaining seconds freeze when the application is hidden', (
    t,
  ) async {
    await _open(t, [], '快速认音', scale: 1);
    await _tap(t, '限时挑战');
    await _tap(t, '开始练习 · 8 题', wait: false);
    await t.pump(const Duration(seconds: 1));
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    await t.pump(const Duration(seconds: 9));
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    await t.pumpAndSettle();
    expect(find.text('时间到'), findsNothing);
    await _tap(t, '继续挑战', wait: false);
    expect(find.text('时间到'), findsNothing);
    await t.pump(const Duration(seconds: 5));
    expect(find.text('时间到'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
