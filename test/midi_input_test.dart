import 'dart:async';

import 'package:cello_practice/core/instruments/midi_input.dart';
import 'package:cello_practice/ui/midi_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('musictrainer/midi');
  const port = {'id': 7, 'port': 1, 'device': 'Stage 88', 'label': 'USB'};
  late MidiInput input;
  late List<MethodCall> calls;
  late List<MidiInputEvent> events;
  late int owner;
  Completer<void>? opening;

  Future<void> send(String method, Map<String, Object> fields) async {
    await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(
        MethodCall(method, {'session': owner, ...fields}),
      ),
      (_) {},
    );
  }

  Future<void> open() async {
    await input.refresh();
    expect(input.ports.single.description, '输出 2 · USB');
    await input.connect(input.ports.single);
    expect(input.name, 'Stage 88');
    expect(calls[1].arguments, {'session': owner, 'id': 7, 'port': 1});
  }

  setUp(() {
    input = MidiInput();
    calls = [];
    events = [];
    opening = null;
    owner = -1;
    input.events.listen(events.add);
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'list') {
        owner = call.arguments['session'];
        return [port];
      }
      if (call.method == 'open') await opening?.future;
      return null;
    });
  });
  tearDown(() {
    input.dispose();
    messenger.setMockMethodCallHandler(channel, null);
  });

  test(
    'MIDI routes channel, velocity, timestamp, damper and zero velocity releases',
    () async {
      expect(calls, isEmpty);
      await open();
      await send('keys', {
        'time': 9001234567,
        'events': Uint8List.fromList([
          0x90,
          60,
          127,
          0x9f,
          64,
          117,
          0xb1,
          64,
          64,
          0x90,
          60,
          0,
          0x8f,
          64,
          83,
          0xb1,
          64,
          63,
          0xb1,
          121,
          0,
          0xb1,
          123,
          0,
          0xff,
          0,
          0,
          0x90,
          3,
        ]),
      });
      await Future<void>.delayed(Duration.zero);
      expect(events.map((e) => e.type), [
        MidiInputType.noteOn,
        MidiInputType.noteOn,
        MidiInputType.sustain,
        MidiInputType.noteOff,
        MidiInputType.noteOff,
        MidiInputType.sustain,
        MidiInputType.sustain,
        MidiInputType.reset,
        MidiInputType.reset,
      ]);
      expect(events.map((e) => e.channel), [1, 16, 2, 1, 16, 2, 2, 2, 0]);
      expect(events.first.note, 60);
      expect(events[4].velocity, 83);
      expect(events[2].sustain, isTrue);
      expect(events[5].sustain, isFalse);
      expect(events.map((e) => e.timestampMicros), everyElement(9001234567));
    },
  );
  test(
    'disconnect clears pending keys and ignores stale MIDI callbacks',
    () async {
      await open();
      await input.disconnect();
      expect(input.connected, isFalse);
      await send('keys', {
        'time': 1,
        'events': Uint8List.fromList([0x90, 60, 67]),
      });
      expect(events.single.type, MidiInputType.reset);
      expect(calls.last.method, 'close');
      await input.connect(input.ports.single);
      await send('closed', {'reason': '键盘已拔出'});
      await send('ports', {'ports': []});
      expect(input.error, '键盘已拔出');
      expect(events, hasLength(2));
      expect(input.ports, isEmpty);
      expect(input.connected, isFalse);
      await send('ports', {
        'ports': [port],
      });
      expect(input.ports.single.device, 'Stage 88');
      expect(input.connected, isFalse);
    },
  );

  test('pending open cannot resurrect an unplugged device', () async {
    await input.refresh();
    opening = Completer<void>();
    final pending = input.connect(input.ports.single);
    expect(input.busy, isTrue);
    await send('closed', {'reason': '设备已移除'});
    opening!.complete();
    await pending;
    expect(input.connected, isFalse);
    expect(input.error, '设备已移除');
    expect(input.busy, isFalse);
  });

  test(
    'switching pages releases old keys and ignores callbacks from their session',
    () async {
      await open();
      final old = owner;
      final another = MidiInput();
      await another.refresh();
      expect(input.connected, isFalse);
      expect(events.single.type, MidiInputType.reset);
      expect(owner, isNot(old));
      await another.connect(another.ports.first);
      await send('closed', {'session': old, 'reason': '上一页'});
      await input.disconnect();
      expect(another.connected, isTrue);
      another.dispose();
      expect(calls.last.method, 'detach');
    },
  );

  test(
    'unsupported MIDI platform reports unavailable without blocking the page',
    () async {
      messenger.setMockMethodCallHandler(channel, null);
      await input.refresh();
      expect(input.error, contains('屏幕琴键'));
      expect(input.connected, isFalse);
      expect(input.busy, isFalse);
    },
  );

  testWidgets(
    'live picker fits a narrow screen, hardware disconnect and pedal per channel',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: MidiPicker(input: input)),
        ),
      );
      await tester.tap(find.text('MIDI'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stage 88'));
      await tester.pumpAndSettle();
      expect(input.connected, isTrue);
      await send('keys', {
        'time': 40,
        'events': Uint8List.fromList([0x90, 60, 88]),
      });
      await tester.pumpAndSettle();
      expect(find.textContaining('C4 · 力度 88 · 通道 1'), findsOneWidget);
      await send('keys', {
        'time': 50,
        'events': Uint8List.fromList([0xb2, 64, 127]),
      });
      await tester.pumpAndSettle();
      expect(find.textContaining('延音踏板踩下 · 通道 3'), findsOneWidget);
      await send('closed', {'reason': '键盘已拔出'});
      await send('ports', {'ports': []});
      await tester.pumpAndSettle();
      expect(find.text('键盘已拔出'), findsOneWidget);
      expect(find.text('断开键盘'), findsNothing);
      await tester.tap(find.text('完成'));
      await tester.pumpAndSettle();
      expect(find.text('MIDI'), findsOneWidget);
    },
  );
}
