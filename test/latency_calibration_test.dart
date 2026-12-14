import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cello_practice/core/audio/latency_calibration.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:flutter_test/flutter_test.dart';

const _rate = 44100;
const _origin = 1743.25;
const _step = 750;

// Use the production metronome, including its attack, limiter, two pitches,
// startup pulse and trailing silence. Drop only the WAV header.
final _metronome = () {
  final chunks = ScoreWave(
    score: LatencyProbe.score,
    sampleRate: _rate,
    includeMetronome: true,
    includeMelody: false,
    tempoBpm: 80,
  ).chunks();
  final pcm = BytesBuilder(copy: false);
  for (final chunk in chunks.skip(1)) {
    pcm.add(chunk);
  }
  return pcm.takeBytes();
}();

LatencyProbe _capture(
  int delay, {
  List<int> packets = const [1023, 4081, 512, 2117, 939],
  double gain = 1,
  int noise = 0,
  int jitter = 0,
  double clockRate = 1,
  Set<int> missing = const {},
  Map<int, int> late = const {},
}) {
  const beatBytes = _rate * 2 * _step ~/ 1000;
  final lead = (delay * _rate / 1000).round() * 2;
  final mic = Uint8List(lead + _metronome.length);
  for (var b = 0; b <= 8; b++) {
    if (missing.contains(b)) continue;
    final at = b * beatBytes;
    final target = lead + at + ((late[b] ?? 0) * _rate / 1000).round() * 2;
    mic.setRange(target, target + beatBytes, _metronome, at);
  }
  final random = math.Random(8064);
  if (gain != 1 || noise > 0) {
    final samples = ByteData.sublistView(mic);
    for (var i = 0; i < mic.length; i += 2) {
      final raw = samples.getInt16(i, Endian.little);
      final value =
          (raw * gain).round() + random.nextInt(2 * noise + 1) - noise;
      samples.setInt16(i, value.clamp(-32768, 32767), Endian.little);
    }
  }

  final probe = LatencyProbe();
  int packet = 0, position = 0;
  for (int offset = 0; offset < mic.length;) {
    final end = math.min(
      mic.length,
      offset + packets[packet++ % packets.length],
    );
    // Timestamp the end of the PCM packet, never the samples at its start.
    final elapsed = end * 1000 / (2 * _rate);
    while (position <= elapsed) {
      probe.observePosition(
        Duration(milliseconds: position),
        _origin + position * clockRate,
      );
      position += 40;
    }
    final drift = random.nextInt(jitter * 2 + 1) - jitter;
    probe.addPcm(
      Uint8List.sublistView(mic, offset, end),
      _origin + elapsed + drift,
    );
    offset = end;
  }
  return probe;
}

LatencyProbe _manual(List<int> offsets, {int anchors = 24, int scatter = 0}) {
  final probe = LatencyProbe();
  for (var i = 0; i < anchors; i++) {
    final position = 200 + i * 240;
    probe.observePosition(
      Duration(milliseconds: position),
      _origin + position + (i.isEven ? scatter : -scatter),
    );
  }
  for (final (i, offset) in offsets.indexed) {
    probe.tap(_origin + (i + 1) * _step + offset);
  }
  return probe;
}

void main() {
  group('44.1 kHz loopback through ScoreWave', () {
    for (final delay in [0, 37, 121, 247, 392]) {
      test('estimates $delay ms plus half a YIN frame from odd packets', () {
        final probe = _capture(delay, gain: .18, noise: 125, jitter: 2);
        final result = probe.estimate(automatic: true)!;
        expect(result.hits, 8);
        expect(result.ms, closeTo(delay + 1024 * 1000 / _rate, 10));
        expect(result.spreadMs, inInclusiveRange(0, 15));
        expect(probe.estimate(automatic: true), result);
        expect(probe.estimate(automatic: false), isNull);
      });
    }

    test('splitting signed PCM across byte boundaries does not shift time', () {
      final regular = _capture(164, packets: [4096]).estimate(automatic: true)!;
      final split = _capture(
        164,
        packets: [1, 873, 1025, 3077, 5],
      ).estimate(automatic: true)!;
      expect(split, regular);
    });

    test(
      'startup click is ignored and at least five inliers are necessary',
      () {
        final sparse = _capture(
          70,
          missing: {0, 1, 3},
          late: {4: 100},
        ).estimate(automatic: true)!;
        expect(sparse.hits, 5);
        expect(sparse.ms, closeTo(93, 10));
        expect(
          _capture(70, missing: {1, 2, 3, 4}).estimate(automatic: true),
          isNull,
        );
        expect(
          _capture(
            70,
            late: {1: 110, 3: 110, 5: 110, 7: 110},
          ).estimate(automatic: true),
          isNull,
        );
      },
    );

    test(
      'silence, noise alone, out-of-range delay and bad clocks have no score',
      () {
        expect(_capture(50, gain: 0).estimate(automatic: true), isNull);
        expect(
          _capture(50, gain: 0, noise: 3200).estimate(automatic: true),
          isNull,
        );
        expect(_capture(500).estimate(automatic: true), isNull);
        expect(_capture(80, clockRate: 1.06).estimate(automatic: true), isNull);
      },
    );
  });

  group('manual tap calibration', () {
    test('median rejects stray taps and does not add the analysis delay', () {
      final probe = _manual([89, 92, 95, 310, 92, 91, 86, 200]);
      expect(probe.tapCount, 8);
      expect(probe.estimate(automatic: false), (ms: 92, hits: 6, spreadMs: 9));
      expect(probe.estimate(automatic: true), isNull);
      expect(_manual(List.filled(8, -34)).estimate(automatic: false)?.ms, 0);
      expect(_manual(List.filled(8, 450)).estimate(automatic: false)?.ms, 450);
      expect(_manual(List.filled(8, 475)).estimate(automatic: false), isNull);
    });

    test(
      'debounce rapid taps, skip ambiguous beats and bound sample count',
      () {
        final p = _manual([]);
        for (int b = 1; b <= 8; b++) {
          final time = _origin + _step * b + 61;
          expect(p.tap(time), isTrue);
          expect(p.tap(time + 55), isFalse);
          if (b == 4) expect(p.tap(time + 300), isTrue);
        }
        expect(p.tapCount, 9);
        expect(p.estimate(automatic: false), (ms: 61, hits: 7, spreadMs: 0));
        for (int i = 0; i < 20; i++) {
          p.tap(_origin + 7000 + i * 300);
        }
        expect(p.tapCount, 16);
      },
    );

    test('unreliable playback positions and too few taps are inconclusive', () {
      final taps = List.filled(8, 145);
      final probe = _manual(taps, anchors: 7);
      probe.observePosition(const Duration(milliseconds: 100), _origin + 100);
      probe.observePosition(const Duration(milliseconds: 6600), _origin + 6600);
      expect(probe.estimate(automatic: false), isNull);
      expect(_manual(taps, scatter: 45).estimate(automatic: false), isNull);
      expect(_manual(taps.take(4).toList()).estimate(automatic: false), isNull);
      expect(
        _manual(taps.take(5).toList()).estimate(automatic: false)?.hits,
        5,
      );
    });
  });

  // The widget binding supplies a deterministic fake clock for Dart timers.
  testWidgets('cursor events preserve elapsed-time spacing across a wrap', (
    tester,
  ) async {
    final clock = AlignedScoreClock()..begin(100);
    final events = <int>[];
    bool? acceptingAtFirst;
    clock.schedule(() {
      acceptingAtFirst = clock.accepting;
      events.add(2998);
    });
    await tester.pump(const Duration(milliseconds: 17));
    clock.schedule(() => events.add(2));
    await tester.pump(const Duration(milliseconds: 82));
    expect(clock.accepting, isFalse);
    expect(events, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(acceptingAtFirst, isTrue);
    expect(events, [2998]);
    await tester.pump(const Duration(milliseconds: 16));
    expect(events, [2998]);
    await tester.pump(const Duration(milliseconds: 1));
    expect(events, [2998, 2]);
    clock.clear();
    expect(clock.accepting, isFalse);
  });

  testWidgets('restart and pause cancel stale events and clamp the delay', (
    tester,
  ) async {
    final events = <String>[];
    final clock = AlignedScoreClock()..begin(55);
    clock.schedule(() => events.add('before seek'));
    await tester.pump(const Duration(milliseconds: 50));
    clock.begin(1000);
    clock.schedule(() => events.add('new take'));
    await tester.pump(const Duration(milliseconds: 449));
    expect(events, isEmpty);
    expect(clock.accepting, isFalse);
    await tester.pump(const Duration(milliseconds: 1));
    expect(clock.accepting, isTrue);
    expect(events, ['new take']);
    clock.schedule(() => events.add('after pause'));
    clock.clear();
    await tester.pump(const Duration(seconds: 1));
    expect(clock.accepting, isFalse);
    expect(events, ['new take']);
    clock.begin(-5);
    clock.schedule(() => events.add('immediate'));
    expect(clock.accepting, isTrue);
    expect(events, ['new take', 'immediate']);
    clock.clear();
  });

  group('route settings', () {
    late Directory directory;
    File prefs() => File('${directory.path}/practice-latency.json');
    Future<LatencySettings> open() async {
      final s = LatencySettings();
      addTearDown(s.dispose);
      await s.initialize(directory: directory);
      return s;
    }

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('latency-test-');
    });
    tearDown(() => directory.delete(recursive: true));

    test('rapid route changes persist independently in apply order', () async {
      final s = await open();
      expect((s.active, s.delayMs), (ListeningRoute.speaker, 0));
      final updates = <int>[];
      s.addListener(() => updates.add(s.delayMs));
      final writes = await Future.wait([
        s.apply(ListeningRoute.speaker, 63),
        s.apply(ListeningRoute.bluetooth, 245),
        s.apply(ListeningRoute.wired, 25),
        s.apply(ListeningRoute.bluetooth, 267),
      ]);
      expect(writes, everyElement(isTrue));
      expect(updates, [63, 245, 25, 267]);
      final restored = await open();
      expect(restored.active, ListeningRoute.bluetooth);
      expect(restored.valueFor(ListeningRoute.wired), 25);
      expect(restored.valueFor(ListeningRoute.speaker), 63);
      expect(restored.delayMs, 267);
      expect(await restored.apply(ListeningRoute.wired, 0), isTrue);
      final reset = await open();
      expect((reset.active, reset.delayMs), (ListeningRoute.wired, 0));
      expect(reset.valueFor(ListeningRoute.bluetooth), 267);
      expect(await File('${prefs().path}.part').exists(), isFalse);
    });

    test(
      'damaged settings default safely and invalid input never mutates state',
      () async {
        await prefs().writeAsString('broken');
        expect((await open()).delayMs, 0);
        await prefs().writeAsString(
          jsonEncode({
            'route': 'unknown',
            'speaker': -1,
            'wired': 450,
            'bluetooth': 451,
          }),
        );
        final s = await open();
        expect((s.active, s.delayMs), (ListeningRoute.speaker, 0));
        expect(s.valueFor(ListeningRoute.wired), 450);
        expect(s.valueFor(ListeningRoute.bluetooth), 0);
        for (final invalid in [-1, 451]) {
          await expectLater(
            s.apply(ListeningRoute.wired, invalid),
            throwsRangeError,
          );
        }
        expect((s.active, s.delayMs), (ListeningRoute.speaker, 0));
        expect(s.valueFor(ListeningRoute.wired), 450);
      },
    );

    test(
      'a failed write keeps session preferences and later writes recover',
      () async {
        final s = await open();
        final blocked = await Directory('${prefs().path}.part').create();
        expect(await s.apply(ListeningRoute.wired, 22), isFalse);
        expect(s.delayMs, 22);
        expect(await prefs().exists(), isFalse);
        await blocked.delete();
        expect(await s.apply(ListeningRoute.speaker, 48), isTrue);
        final restored = await open();
        expect(restored.delayMs, 48);
        expect(restored.valueFor(ListeningRoute.wired), 22);
      },
    );
  });
}
