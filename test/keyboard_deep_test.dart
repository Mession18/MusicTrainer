import 'dart:async';
import 'dart:io';

import 'package:cello_practice/core/audio/tone_audio_service.dart';
import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/instruments/keyboard_progress.dart';
import 'package:cello_practice/core/instruments/keyboard_study.dart';
import 'package:cello_practice/core/score/piano_part.dart';
import 'package:cello_practice/core/score/score_import.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/keyboard_practice_screen.dart';
import 'package:cello_practice/ui/keyboard_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Drive the real screen with controllable native playback callbacks.
class _Player implements ToneAudioService {
  final completed = StreamController<void>.broadcast();
  final position = StreamController<Duration>.broadcast();
  final errors = StreamController<String>.broadcast();
  final clicks = <bool>[];
  int starts = 0, stops = 0;
  Completer<void>? preparing;
  @override
  Stream<Duration> get onScorePositionChanged => position.stream;
  @override
  Stream<void> get onScorePlayerComplete => completed.stream;
  @override
  Stream<String> get onPlaybackError => errors.stream;
  @override
  bool isAudioEnabled = false;
  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> playClick({bool isDownbeat = false}) async {
    clicks.add(isDownbeat);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #prepareScore) {
      return preparing?.future ?? Future<void>.value();
    }
    if (invocation.memberName == #playScore) {
      starts++;
      return Future<bool>.value(true);
    }
    return super.noSuchMethod(invocation);
  }
}

class _Rig {
  final WidgetTester t;
  _Rig(this.t);
  final audio = _Player();
  final progress = KeyboardProgress();
  final _midi = const MethodChannel('musictrainer/midi');
  late int owner;
  PlayableKeys get keys => t.widget<PlayableKeys>(find.byType(PlayableKeys));

  Future<void> open(KeyboardStudy study) async {
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => throw PlatformException(code: 'temporary'),
    );
    messenger.setMockMethodCallHandler(_midi, (call) async {
      if (call.method == 'list') {
        owner = call.arguments['session'];
        return [
          {'id': 3, 'port': 0, 'device': 'Test keys', 'label': '1'},
        ];
      }
      return null;
    });
    await t.pumpWidget(
      MaterialApp(
        home: KeyboardPracticeScreen(
          study: study,
          progress: progress,
          audio: audio,
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> midi({List<int>? keys}) async {
    final message = MethodCall(keys == null ? 'closed' : 'keys', {
      'session': owner,
      if (keys == null)
        'reason': '设备已拔出'
      else ...{
        'time': 1234000,
        'events': Uint8List.fromList(keys),
      },
    });
    await t.binding.defaultBinaryMessenger.handlePlatformMessage(
      _midi.name,
      _midi.codec.encodeMethodCall(message),
      (_) {},
    );
    await t.pump();
  }

  Future<void> connect() async {
    for (final title in ['MIDI', 'Test keys', '完成']) {
      await t.tap(find.text(title));
      await t.pumpAndSettle();
    }
  }

  Future<void> start() async {
    await t.tap(find.text('跟拍'));
    await t.pump();
    for (int i = 0; i < 10 && audio.starts == 0; i++) {
      await t.pump(const Duration(seconds: 8));
    }
    expect(audio.starts, 1);
  }
}

KeyboardStudy _one({bool pickup = false}) {
  final score = MusicalScore(
    id: 'one',
    title: '单音',
    composer: '',
    instrument: Instrument.piano,
    tempoBpm: 60,
    measures: [
      ScoreMeasure(
        number: 1,
        isPickup: pickup,
        notes: [
          ScoreNote(
            id: 0,
            midi: 60,
            noteName: 'C',
            octave: 4,
            durationBeats: pickup ? 1 : 4,
            startBeat: 0,
            measureNumber: 1,
            celloFingering: false,
          ),
        ],
      ),
    ],
  );
  return KeyboardStudy.imported(score).first;
}

void main() {
  test('一条键盘记录不完整时保留原文件，其余有效成绩仍可查看', () async {
    final dir = await Directory.systemTemp.createTemp('keyboard-mixed-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/keyboard-v1.json');
    const original =
        '{"step/solo/legacy":[3,80,70,null],"beat/solo/old":[1,75]}';
    await file.writeAsString(original);
    final progress = KeyboardProgress(directory: dir);
    await progress.initialize();
    expect(progress.result('solo/legacy')?.best, 80);
    final take = KeyboardRun(_one());
    take.press(1, 60, 0);
    await progress.finish(take);
    expect(progress.total, 4);
    expect(await file.readAsString(), original);
    expect(progress.temporary, isTrue);
  });

  test('跟拍时差容限和和弦分散容限分别取含边界值，超限时不授满分', () {
    final study = KeyboardStudy.chords().first.onlyBar(1);
    for (final spread in [119, 120, 121]) {
      for (final offset in [-176, -175, 175, 176]) {
        final run = KeyboardRun(study, timed: true);
        run.press(1, 60, 0);
        run.press(2, 64, spread);
        run.clear();
        run.press(1, 62, run.times[1] + offset);
        run.press(2, 65, run.times[1] + offset);
        run.end();
        expect(run.missed.contains(1), offset.abs() > 175);
        expect(run.mistakes.contains(0), spread > 120);
        expect(
          run.clean,
          (spread <= 120 ? 1 : 0) + (offset.abs() <= 175 ? 1 : 0),
        );
      }
    }
  });
  test('200 组的长谱中错一组不能得到满分或解锁满分成就', () async {
    final dir = await Directory.systemTemp.createTemp('keyboard-full-');
    addTearDown(() => dir.delete(recursive: true));
    final progress = KeyboardProgress(directory: dir);
    final study = KeyboardStudy.fromNotes(
      'long',
      '长谱',
      '',
      KeyboardStudy.chords().first.score,
      [for (int i = 0; i < 200; i++) PianoNote(60 + i % 2, i / 16, 1 / 16)],
    );
    for (final timed in [true, false]) {
      final run = KeyboardRun(study, timed: timed);
      for (int i = 0; i < 200; i++) {
        if (i == 185) {
          run.press(2, 66, run.times[i]);
          run.release(2);
        }
        run.press(1, 60 + i % 2, run.times[i]);
        run.release(1);
      }
      expect(run.clean, 199);
      expect(run.accuracy, 99);
      await progress.finish(run);
    }
    final saved = KeyboardProgress(directory: dir);
    await saved.initialize();
    expect(saved.total, 2);
    expect(saved.passed, 0);
  });

  test('林间列车 MIDI 高低声部与原轨各 136 种连续选段，三种速度逐组核对跨小节落键', () async {
    final input = await ScoreImport.read(
      await File('examples/ForestTrain.mid').readAsBytes(),
      'ForestTrain.mid',
      instrument: Instrument.piano,
    );
    int attempts = 0;
    for (final part in input.parts) {
      final score = input.select(part.key).score!;
      for (final study in KeyboardStudy.imported(score)) {
        for (int start = 1; start <= 16; start++) {
          for (int end = start; end <= 16; end++) {
            final excerpt = study.onlyBars(start, end);
            final selected = study.attacks
                .where((a) => a.bar >= start && a.bar <= end)
                .toList();
            expect(excerpt.attacks, selected);
            for (final rate in [.5, .75, 1.15]) {
              final run = KeyboardRun(excerpt, timed: true, speed: 80 * rate);
              for (final (i, attack) in selected.indexed) {
                final ms = ((attack.beat - (start - 1) * 4) * 750 / rate)
                    .round();
                if (run.times[i] != ms) expect(run.times[i], closeTo(ms, 1));
                for (final pitch in attack.keys.toList().reversed) {
                  run.press(pitch, pitch, ms);
                }
                attack.keys.forEach(run.release);
              }
              expect(run.done && run.clean == selected.length, isTrue);
              attempts++;
            }
          }
        }
      }
    }
    expect(attempts, 1632);
  });

  testWidgets('末组起音后保留最后长音的节拍，播放器完成才记一次成绩', (t) async {
    final rig = _Rig(t);
    await rig.open(_one());
    await rig.start();
    final before = rig.audio.stops;
    rig.keys.down(10, 60);
    await t.pump();
    expect(find.text('全曲报告'), findsNothing);
    expect(rig.audio.stops, before);
    expect(rig.keys.target, isNull);
    rig.keys.up(10);
    rig.audio.position.add(const Duration(milliseconds: 800));
    await t.pump();
    expect(rig.progress.total, 0);
    rig.audio.completed.add(null);
    rig.audio.completed.add(null);
    await t.pumpAndSettle();
    expect(find.text('全曲报告'), findsOneWidget);
    expect(rig.progress.total, 1);
    expect(rig.progress.passed, 1);
  });

  testWidgets('末组超时后仍等到乐句结束，没有输入的空轮不记成绩', (t) async {
    final rig = _Rig(t);
    await rig.open(_one());
    await rig.start();
    rig.audio.position.add(const Duration(milliseconds: 375));
    await t.pumpAndSettle();
    expect(find.text('全曲报告'), findsNothing);
    expect(rig.keys.target, isNull);
    rig.audio.completed.add(null);
    await t.pumpAndSettle();
    expect(find.textContaining('未收到按键'), findsOneWidget);
    expect(rig.progress.total, 0);
  });

  testWidgets('四四拍一拍弱起倒数，预备重拍应对准小节强拍', (t) async {
    final rig = _Rig(t);
    await rig.open(_one(pickup: true));
    await rig.start();
    expect(rig.audio.clicks, [false, true, false, false]);
    rig.audio.completed.add(null);
    await t.pumpAndSettle();
  });

  testWidgets('倒数第一拍退出页面，未完成的预备拍不遗留计时器', (t) async {
    final rig = _Rig(t);
    await rig.open(_one());
    await t.tap(find.text('跟拍'));
    await t.pump();
    expect(rig.audio.clicks, [true]);
    await t.pumpWidget(const SizedBox.shrink());
    expect(rig.audio.starts, 0);
  });

  testWidgets('和弦分通道复位保留另一通道、踏板和触屏手指，系统复位只清 MIDI', (t) async {
    final rig = _Rig(t);
    await rig.open(KeyboardStudy.chords().last);
    await rig.connect();
    rig.keys.down(1, 48);
    await rig.midi(
      keys: [0x90, 60, 100, 0x91, 64, 100, 0xB0, 64, 127, 0xB1, 64, 127],
    );
    expect(rig.keys.pressed, {48, 60, 64});
    await rig.midi(keys: [0xB1, 123, 0]);
    expect(rig.keys.pressed, {48, 60});
    expect(find.textContaining('踏板按下'), findsOneWidget);
    await rig.midi(keys: [0xFF, 0, 0]);
    expect(rig.keys.pressed, {48});
    expect(find.textContaining('踏板按下'), findsNothing);
    await rig.midi(keys: [0x90, 60, 100, 0x91, 64, 100, 0x91, 67, 100]);
    expect(rig.keys.target!.keys, {53, 60, 65, 69});
  });

  testWidgets('跟拍收到首组后 MIDI 断开，不应将后续组计为漏弹并保存', (t) async {
    final rig = _Rig(t);
    await rig.open(KeyboardStudy.chords().first);
    await rig.connect();
    await rig.start();
    await rig.midi(keys: [0x90, 60, 100, 0x90, 64, 100]);
    expect(rig.keys.target!.keys, {62, 65});
    await rig.midi();
    rig.audio.completed.add(null);
    await t.pumpAndSettle();
    expect(find.text('全曲报告'), findsNothing);
    expect(rig.progress.total, 0);
    expect(rig.keys.target!.keys, {60, 64});
    expect(rig.keys.pressed, isEmpty);
  });

  testWidgets('预渲染中退出、残留回调和重试不能启动旧示范或写入成绩', (t) async {
    final rig = _Rig(t);
    await rig.open(_one());
    final gate = rig.audio.preparing = Completer<void>();
    await t.tap(find.text('听示范'));
    await t.pumpAndSettle();
    await t.tap(find.text('停止'));
    await t.pumpAndSettle();
    gate.complete();
    rig.audio.completed.add(null);
    await t.pumpAndSettle();
    expect(rig.audio.starts, 0);
    expect(rig.progress.total, 0);
    rig.audio.preparing = null;
    await t.tap(find.text('听示范'));
    await t.pumpAndSettle();
    expect(rig.audio.starts, 1);
    rig.audio.errors.add('播放失败');
    await t.pumpAndSettle();
    expect(find.text('播放失败'), findsOneWidget);
    expect(find.text('听示范'), findsOneWidget);
  });
}
