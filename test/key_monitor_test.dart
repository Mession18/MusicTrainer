import 'dart:io';

import 'package:cello_practice/core/audio/key_monitor.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('musictrainer/keys');
  late KeyMonitor monitor;
  late List<MethodCall> calls;
  late Uint8List wav;
  late String file;
  bool success = true;
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    monitor = KeyMonitor();
    calls = [];
    success = true;
    messenger.setMockMethodCallHandler(channel, (c) async {
      calls.add(c);
      if (c.method == 'prepare') {
        file = c.arguments['path'];
        wav = File(file).readAsBytesSync();
        return success;
      }
      return null;
    });
  });
  tearDown(() {
    monitor.dispose();
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });
  test(
    'live monitor preloads both original layers once per root and limits eight simultaneous peaks',
    () async {
      final ready = monitor.prepare(List.generate(88, (i) => i + 21));
      monitor.play(60, 90);
      await ready;
      expect(calls.single.method, 'prepare');
      final int size = calls.single.arguments['size'];
      final List indices = calls.single.arguments['indices'];
      expect(indices.toSet(), hasLength(44));
      expect(wav.length, size * 44);
      expect(File(file).existsSync(), isFalse);
      expect(wav.length, lessThan(1600000));
      final bytes = ByteData.sublistView(wav);
      for (int base = 0; base < wav.length; base += size) {
        expect(String.fromCharCodes(wav, base, base + 4), 'RIFF');
        expect(bytes.getUint32(base + 4, Endian.little), size - 8);
        expect(bytes.getUint32(base + 24, Endian.little), 22050);
        int peak = 0;
        for (int i = base + 44; i < base + size; i += 2) {
          final value = bytes.getInt16(i, Endian.little).abs();
          if (value > peak) peak = value;
        }
        expect(peak, greaterThan(2000));
        expect(peak * 8, lessThan(32767));
        expect(bytes.getInt16(base + 44, Endian.little), 0);
        expect(bytes.getInt16(base + size - 2, Endian.little), 0);
      }
      for (final note in [21, 36, 48, 52, 55, 60, 61, 108]) {
        monitor.play(note, note == 60 ? 65 : 127);
      }
      monitor.play(55, 0);
      monitor.play(120, 80);
      monitor.stop();
      expect(calls.last.method, 'stop');
      final played = calls
          .where((c) => c.method == 'play')
          .map((c) => c.arguments)
          .toList();
      expect(played, hasLength(8));
      expect(played[5]['index'], 120);
      expect(played[6]['index'], 121);
      expect(played[6]['gain'], greaterThan(played[5]['gain']));
      for (final args in played) {
        expect(indices, contains(args['index']));
        expect(args['rate'], inInclusiveRange(.5, 2.0));
      }
      monitor.dispose();
      monitor.play(60, 90);
      expect(calls.last.method, 'release');
    },
  );
  test('failed preload is silent and temporary data is cleaned', () async {
    success = false;
    await monitor.prepare([60]);
    monitor.play(60, 127);
    expect(calls.single.method, 'prepare');
    expect(File(file).existsSync(), isFalse);
  });
  test(
    'switching pages invalidates a pending monitor before it reaches hardware',
    () async {
      final loading = monitor.prepare([60, 62]);
      final other = KeyMonitor();
      await other.prepare([56]);
      await loading;
      monitor.play(60, 96);
      other.play(56, 96);
      other.dispose();
      expect(calls.where((c) => c.method == 'prepare'), hasLength(1));
      final play = calls.where((c) => c.method == 'play').single;
      expect(play.arguments['index'], 113);
      expect(calls.last.method, 'release');
    },
  );
  test('unsupported platforms do not touch SoundPool', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await monitor.prepare([60]);
    monitor.play(60, 127);
    monitor.stop();
    monitor.dispose();
    expect(calls, isEmpty);
  });
}
