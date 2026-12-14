import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../score/piano_part.dart';
import 'piano_bank.dart';
import 'score_wave.dart' show scoreSampleRate, waveHeader;

/// Short independent piano sounds for live key feedback. No replay queue:
/// a key pressed before the pool is ready must never sound late.
class KeyMonitor {
  static const _channel = MethodChannel('musictrainer/keys');
  static int _next = 0;
  static KeyMonitor? _owner;
  bool _disposed = false;
  bool _ready = false;
  int _session = 0;

  static int _root(int midi) =>
      midi <= 22 ? 22 : 20 + 4 * ((midi - 20) / 4).round().clamp(1, 21);

  Future<void> prepare(Iterable<int> midiKeys) async {
    if (_disposed ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _owner?._release();
    _owner = this;
    final session = _session = ++_next;
    final roots = {
      for (final key in midiKeys)
        if (key >= 21 && key <= 108) _root(key),
    };
    if (roots.isEmpty) return;
    final path =
        '${Directory.systemTemp.path}/musictrainer-keys-${DateTime.now().microsecondsSinceEpoch}-$session.wav';
    try {
      final bytes = await rootBundle.load(PianoBank.asset);
      if (_session != session) return;
      final indices = [
        for (final root in roots) ...[root * 2, root * 2 + 1],
      ];
      final size = await compute(_writeSamples, (bytes, path, indices));
      if (_session != session) return;
      final loaded = await _channel
          .invokeMethod<bool>('prepare', {
            'session': session,
            'path': path,
            'size': size,
            'indices': indices,
          })
          .timeout(const Duration(seconds: 8));
      if (_session == session) _ready = loaded == true;
    } on Object catch (e) {
      if (_session == session) _release();
      debugPrint('Piano feedback unavailable: $e');
    } finally {
      try {
        final file = File(path);
        if (await file.exists()) await file.delete();
      } on FileSystemException catch (e) {
        debugPrint('Piano feedback temporary file: $e');
      }
    }
  }

  void play(int pitch, int velocity) {
    if (!_ready || pitch < 21 || pitch > 108 || velocity <= 0) return;
    final root = _root(pitch);
    unawaited(
      _send('play', {
        'index': root * 2 + (velocity >= 96 ? 1 : 0),
        'gain': .15 + .7 * velocity.clamp(1, 127) / 127,
        'rate': math.pow(2, (pitch - root) / 12).toDouble(),
      }),
    );
  }

  void stop() {
    if (_ready) unawaited(_send('stop'));
  }

  Future<void> _send(
    String method, [
    Map<String, Object> params = const {},
  ]) async {
    final session = _session;
    try {
      await _channel.invokeMethod<void>(method, {
        'session': session,
        ...params,
      });
    } on Object catch (e) {
      if (_session == session) _ready = false;
      debugPrint('Piano feedback $method: $e');
    }
  }

  void _release() {
    if (_session != 0) unawaited(_send('release'));
    _session = 0;
    _ready = false;
    if (this == _owner) _owner = null;
  }

  void dispose() {
    _disposed = true;
    _release();
  }
}

/// One temporary file contains equal-length WAVs, two original dynamics per
/// root. SoundPool loads byte ranges by file descriptor. No disk access on tap.
int _writeSamples((ByteData, String, List<int>) job) {
  final (bytes, path, indices) = job;
  final bank = PianoBank.decode(Uint8List.sublistView(bytes));
  const rate = scoreSampleRate;
  const frames = rate * 4 ~/ 5;
  final header = waveHeader(frames, rate);
  final pcm = ByteData(frames * 2);
  final file = File(path).openSync(mode: FileMode.write);
  try {
    for (final index in indices) {
      final mix = Float32List(frames);
      bank
          .sequence(
            notes: [
              PianoNote(index ~/ 2, 0, .55, velocity: index.isOdd ? 1 : .7),
            ],
            sample: (beat) => (beat * rate).round(),
            rate: rate,
            end: frames,
            volume: 1,
          )
          .mix(mix, 0);
      double peak = .001;
      for (final x in mix) {
        peak = math.max(peak, x.abs());
      }
      // Even eight identical simultaneous attacks remain below full scale.
      final gain = 3650 / peak;
      for (int i = 0; i < frames; i++) {
        pcm.setInt16(i * 2, (mix[i] * gain).round(), Endian.little);
      }
      file.writeFromSync(header);
      file.writeFromSync(pcm.buffer.asUint8List());
    }
  } finally {
    file.closeSync();
  }
  return header.length + pcm.lengthInBytes;
}
