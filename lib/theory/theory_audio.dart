import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

import '../core/audio/audio_playback.dart';
import '../core/audio/piano_bank.dart';
import '../core/audio/score_wave.dart' show waveHeader, scoreSampleRate;
import '../core/audio/tone_audio_service.dart';
import '../core/score/piano_part.dart';
import 'theory_content.dart';
import 'theory_rhythm.dart';

/// Render a question, count-in and its clicks on one PCM timeline. Offsets in
/// this short teaching sequence are milliseconds, independent of study BPM.
class TheoryClip {
  final List<PianoNote> keys;
  final List<({int at, bool strong})> clicks;
  final int ms;
  const TheoryClip(this.ms, this.keys, [this.clicks = const []]);

  factory TheoryClip.pitches(
    List<int> pitches, {
    int stepMs = 550,
    bool simultaneous = false,
    bool melody = false,
  }) {
    final stride = simultaneous ? 3 : 1;
    final length = (pitches.length / stride).ceil() * stepMs;
    return TheoryClip(
      length + 180,
      [
        for (int i = 0; i < pitches.length; i++)
          PianoNote(
            pitches[i],
            (i ~/ stride) * stepMs.toDouble(),
            stepMs * .87,
          ),
      ],
      [
        if (melody)
          for (int i = 0; i < pitches.length; i += 4)
            (at: i * stepMs, strong: true),
      ],
    );
  }

  factory TheoryClip.example(TheoryQuestion q, {bool separated = false}) {
    if (q.rhythm case final pattern?) {
      return TheoryClip.taps(pattern, pattern.attacks);
    }
    final chord = q.kind == TheoryKind.chord || q.kind == TheoryKind.harmony;
    final scale = q.kind == TheoryKind.scale;
    final melody = q.kind == TheoryKind.dictation;
    return TheoryClip.pitches(
      q.pitches,
      stepMs: chord && !separated
          ? 1400
          : scale
          ? 450
          : melody
          ? 625
          : 700,
      simultaneous: chord && !separated,
      melody: melody,
    );
  }

  /// Taps are relative to the first beat after the count-in, so a slightly
  /// early first attack is preserved on replay rather than clipped to zero.
  factory TheoryClip.taps(RhythmPattern pattern, List<int> taps) {
    final start = pattern.countInMs, end = start + pattern.durationMs;
    return TheoryClip(
      end + 800,
      [
        for (final t in taps)
          if (t >= -RhythmPattern.unitMs && start + t < end)
            PianoNote(72, (start + t).toDouble(), 120),
      ],
      [
        for (int t = 0; t < end; t += RhythmPattern.beatMs)
          (at: t, strong: t % start == 0),
      ],
    );
  }

  Uint8List render(PianoBank bank) {
    const rate = scoreSampleRate;
    int sample(double millis) => (millis * rate / 1000).round();
    final size = sample(ms.toDouble());
    final pcm = Float32List(size);
    if (keys.isNotEmpty) {
      bank
          .sequence(
            notes: keys,
            sample: sample,
            rate: rate,
            end: size,
            volume: .79,
          )
          .mix(pcm, 0);
    }
    if (clicks.isNotEmpty) {
      final blips = {
        for (final strong in [true, false])
          strong: ByteData.sublistView(
            ToneAudioService.generateClickWav(isDownbeat: strong),
            44,
          ),
      };
      for (final click in clicks) {
        final pos = sample(click.at.toDouble());
        final blip = blips[click.strong]!;
        for (int i = 0; i < blip.lengthInBytes ~/ 2 && pos + i < size; i++) {
          pcm[pos + i] +=
              blip.getInt16(i * 2, Endian.little) /
              32768 *
              (click.strong ? .8 : .54);
        }
      }
    }
    final bytes = Uint8List(44 + size * 2)..setAll(0, waveHeader(size, rate));
    final data = ByteData.sublistView(bytes, 44);
    for (int i = 0; i < size; i++) {
      final x = pcm[i];
      data.setInt16(
        i * 2,
        (x / math.sqrt(1 + x * x) * 30500).round(),
        Endian.little,
      );
    }
    return bytes;
  }
}

/// Owned by one quiz. A cancelled load cannot start a stale question after
/// navigation. The player is separate from the caller's instrument score.
class TheoryAudio {
  static Future<PianoBank>? _loading;
  static Future<PianoBank> _load() async {
    try {
      final asset = await rootBundle.load(PianoBank.asset);
      return PianoBank.decode(Uint8List.sublistView(asset));
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }

  int _request = 0;
  void Function(int)? _position;
  void Function(bool)? _finish;
  late final _channel = PlaybackChannel(
    createPlayer: () async => AudioPlayer(),
    onError: (_, _) => _complete(false),
    onComplete: () => _complete(true),
    onPosition: (d) => _position?.call(d.inMilliseconds),
  );

  void _complete(bool ok) {
    final done = _finish;
    _finish = null;
    _position = null;
    done?.call(ok);
  }

  Future<void> play(
    TheoryClip clip,
    void Function(int) position,
    void Function(bool) finish,
  ) async {
    final ticket = ++_request;
    _position = null;
    _finish = null;
    try {
      await _channel.stop();
      if (ticket != _request) return;
      final bank = await (_loading ??= _load());
      if (ticket != _request) return;
      _position = position;
      _finish = finish;
      final ok = await _channel.playBytes(() => clip.render(bank));
      if (ticket == _request && !ok) _complete(false);
    } catch (_) {
      if (ticket != _request) return;
      _position = null;
      _finish = null;
      finish(false);
    }
  }

  void stop() {
    _request++;
    _position = null;
    _finish = null;
    unawaited(_channel.stop());
  }

  void dispose() {
    _request++;
    _position = null;
    _finish = null;
    unawaited(_channel.dispose().catchError((Object _) {}));
  }
}
