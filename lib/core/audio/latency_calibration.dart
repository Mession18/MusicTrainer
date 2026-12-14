import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../score/score_model.dart';

enum ListeningRoute {
  speaker('外放'),
  wired('有线耳机'),
  bluetooth('蓝牙耳机');

  final String label;
  const ListeningRoute(this.label);
}

/// Routes are chosen explicitly: one phone can have several Bluetooth
/// endpoints with very different delays. Never infer a route from a score.
class LatencySettings extends ChangeNotifier {
  static final instance = LatencySettings();
  static const maxMs = 450;
  ListeningRoute active = ListeningRoute.speaker;
  final _saved = <ListeningRoute, int>{};
  int get delayMs => valueFor(active);
  int valueFor(ListeningRoute route) => _saved[route] ?? 0;
  File? _file;
  bool _ready = false;
  Future<void> _write = Future.value();

  Future<void> initialize({Directory? directory}) async {
    if (_ready || kIsWeb) return;
    _ready = true;
    try {
      final dir = directory ?? await getApplicationSupportDirectory();
      await dir.create(recursive: true);
      final file = _file = File('${dir.path}/practice-latency.json');
      if (!await file.exists()) return;
      final raw = jsonDecode(await file.readAsString()) as Map;
      for (final r in ListeningRoute.values) {
        final v = raw[r.name];
        if (v is int && v >= 0 && v <= maxMs) _saved[r] = v;
      }
      active =
          ListeningRoute.values
              .where((r) => r.name == raw['route'])
              .firstOrNull ??
          ListeningRoute.speaker;
    } catch (_) {
      // A missing or corrupt preference must never prevent practice.
    }
  }

  Future<bool> apply(ListeningRoute route, int ms) async {
    if (ms < 0 || ms > maxMs) throw RangeError.range(ms, 0, maxMs);
    active = route;
    _saved[route] = ms;
    notifyListeners();
    final file = _file;
    if (file == null) return false;
    final data = jsonEncode({
      'route': route.name,
      for (final r in ListeningRoute.values) r.name: valueFor(r),
    });
    var saved = false;
    await (_write = _write.then((_) async {
      try {
        final temp = File('${file.path}.part');
        await temp.writeAsString(data, flush: true);
        await temp.rename(file.path);
        saved = true;
      } on FileSystemException {
        /* keep the session preference */
      }
    }));
    return saved;
  }
}

/// Align the score cursor and assessment windows to the sound reaching
/// the microphone. Delay *events* in real time, not positions in beats:
/// this works across native A–B wraps and playback-rate changes.
class AlignedScoreClock {
  final _pending = <Timer>{};
  int _ms = 0;
  bool accepting = false;

  void begin(int ms) {
    clear();
    _ms = ms.clamp(0, LatencySettings.maxMs);
    schedule(() => accepting = true);
  }

  void schedule(void Function() callback) {
    if (_ms == 0) {
      callback();
      return;
    }
    late final Timer t;
    t = Timer(Duration(milliseconds: _ms), () {
      _pending.remove(t);
      callback();
    });
    _pending.add(t);
  }

  void clear() {
    accepting = false;
    for (final t in _pending) {
      t.cancel();
    }
    _pending.clear();
  }
}

typedef LatencyResult = ({int ms, int hits, int spreadMs});

/// The score engine emits a stronger 640 Hz downbeat and 480 Hz on
/// other beats. Throw away beat 0 (player startup), then use eight
/// expected pulses at 750 ms intervals. Do not write any microphone data.
class LatencyProbe {
  static const stepMs = 750;
  static const beats = 8;
  static final score = MusicalScore(
    id: 'latency-clicks',
    title: '延迟校准',
    composer: '',
    tempoBpm: 80,
    measures: [
      for (int i = 0; i < 3; i++)
        ScoreMeasure(
          number: i + 1,
          notes: [
            ScoreNote(
              id: i + 1,
              midi: 0,
              noteName: 'R',
              octave: 0,
              isRest: true,
              durationBeats: i == 2 ? 1 : 4,
              startBeat: i * 4.0,
              measureNumber: i + 1,
            ),
          ],
        ),
    ],
  );
  final _anchors = <double>[];
  final _taps = <double>[];
  final _windows = <({double ms, double low, double high})>[];
  static const _frame = 441;
  static final _waves = [
    for (final f in [480, 640])
      for (final phase in [0.0, math.pi / 2])
        Float64List.fromList([
          for (int i = 0; i < _frame; i++)
            math.sin(2 * math.pi * f * i / 44100 + phase),
        ]),
  ];
  final _sum = Float64List(4);
  int _n = 0;
  int? _lo;
  int get tapCount => _taps.length;

  void observePosition(Duration position, double wallMs) {
    if (position.inMilliseconds >= 170 &&
        position.inMilliseconds <= 6500 &&
        _anchors.length < 900) {
      _anchors.add(wallMs - position.inMicroseconds / 1000);
    }
  }

  bool tap(double wallMs) {
    if (_taps.length >= 16 || (_taps.isNotEmpty && wallMs - _taps.last < 250)) {
      return false;
    }
    _taps.add(wallMs);
    return true;
  }

  // Ten-ms quadrature projections retain only energy at the two click
  // frequencies. Clock each block relative to the end of the PCM packet.
  void addPcm(Uint8List bytes, double wallMs) {
    if (_windows.length >= 1100) return;
    for (var i = 0; i < bytes.length; i++) {
      if (_lo == null) {
        _lo = bytes[i];
        continue;
      }
      final x = (_lo! | (bytes[i] << 8)).toSigned(16) / 32768;
      _lo = null;
      for (int j = 0; j < 4; j++) {
        _sum[j] += x * _waves[j][_n];
      }
      if (++_n < _frame) continue;
      final mid = wallMs - (bytes.length - i - 1) / 88.2 - 5;
      double level(int k) =>
          2 * math.sqrt(_sum[k] * _sum[k] + _sum[k + 1] * _sum[k + 1]) / _frame;
      _windows.add((ms: mid, low: level(0), high: level(2)));
      _sum.fillRange(0, 4, 0);
      _n = 0;
    }
  }

  static double _median(List<double> a) {
    a.sort();
    return (a[a.length ~/ 2] + a[(a.length - 1) ~/ 2]) / 2;
  }

  LatencyResult? estimate({required bool automatic}) {
    if (_anchors.length < 8) return null;
    final origin = _median([..._anchors]);
    if (_median([for (final a in _anchors) (a - origin).abs()]) > 30) {
      return null;
    }
    final samples = <double>[];
    for (int b = 1; b <= beats; b++) {
      final expected = origin + b * stepMs;
      if (!automatic) {
        final offsets = _taps
            .map((t) => t - expected)
            .where((d) => d >= -120 && d <= LatencySettings.maxMs);
        if (offsets.length == 1) samples.add(offsets.single);
        continue;
      }
      final band = _windows.where(
        (s) => s.ms >= expected - 70 && s.ms < expected + 550,
      );
      if (band.length < 35) continue;
      final high = b % 4 == 0;
      final energy = [for (final s in band) high ? s.high : s.low];
      final floor = _median(energy);
      double best = math.max(.00085, floor * 6);
      double? peak;
      for (final s in band) {
        final level = high ? s.high : s.low;
        if (level <= best || level < 1.8 * (high ? s.low : s.high)) continue;
        best = level;
        peak = s.ms;
      }
      if (peak != null) {
        // The pulse peaks a few ms after its start. Account for half
        // the 2048-sample YIN analysis window in the assessment pipeline.
        final delay = peak - expected - 6 + 1024 * 1000 / 44100;
        if (delay >= -30 && delay <= LatencySettings.maxMs) samples.add(delay);
      }
    }
    if (samples.length < 5) return null;
    final center = _median(samples);
    final valid = samples
        .where((s) => (s - center).abs() <= (automatic ? 32 : 78))
        .toList();
    if (valid.length < 5) return null;
    final spread = (valid.last - valid.first).round();
    return (
      ms: _median(valid).round().clamp(0, LatencySettings.maxMs),
      hits: valid.length,
      spreadMs: spread,
    );
  }
}
