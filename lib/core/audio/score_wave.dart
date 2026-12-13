import 'dart:math' as math;
import 'dart:typed_data';

import '../score/score_model.dart';
import 'note_converter.dart';

const scoreSampleRate = 22050;

/// MediaPlayer reports the position in the complete file, which may contain
/// multiple passes. Use the rounded sample length to prevent tempo drift.
double scoreBeatAt(
  Duration position,
  double bpm,
  double length, {
  required bool loop,
}) {
  final seconds = position.inMicroseconds / 1000000;
  if (!loop) return seconds * bpm / 60;
  final samples = (length * 60 * scoreSampleRate / bpm).round();
  if (samples <= 0) return 0;
  return ((seconds * scoreSampleRate).round() % samples) * length / samples;
}

/// Render PCM in blocks so a long imported score doesn't need a whole-song
/// double buffer in memory. All timing is in absolute sample positions.
class ScoreWave {
  ScoreWave({
    required this.score,
    required this.tempoBpm,
    required this.includeMelody,
    required this.includeMetronome,
    this.startIndex = 0,
    this.endIndex,
    this.loop = false,
    this.sampleRate = scoreSampleRate,
    this.loopBufferSeconds = 0,
    this.volume = 0.92,
  });

  final MusicalScore score;
  final double tempoBpm;
  final bool includeMelody;
  final bool includeMetronome;
  final int startIndex;
  final int? endIndex;
  final bool loop;
  final int loopBufferSeconds;
  final int sampleRate;
  final double volume;

  int _sample(double beat) => (beat * 60 * sampleRate / tempoBpm).round();

  Iterable<Uint8List> chunks() sync* {
    if (tempoBpm <= 0 ||
        !tempoBpm.isFinite ||
        sampleRate <= 0 ||
        score.allNotes.isEmpty) {
      throw ArgumentError('无法播放空谱或无效速度');
    }
    final events = <_Sound>[];
    // Limit the rendered PCM itself. UI position callbacks can arrive a
    // frame late, so seeking alone lets the first attack after B leak out.
    final notes = score.allNotes.sublist(
      startIndex,
      (endIndex ?? score.allNotes.length - 1) + 1,
    );
    if (notes.isEmpty) throw ArgumentError('练习范围为空');
    final origin = notes.first.startBeat;
    int end = 0;
    double phase = 0;
    int fadeIn = (sampleRate * 0.015).round();
    for (var i = 0; i < notes.length; i++) {
      final n = notes[i];
      final start = _sample(n.startBeat - origin);
      final stop = _sample(n.startBeat + n.durationBeats - origin);
      if (start < 0 || stop <= start) {
        throw ArgumentError('音符起点或时值无效');
      }
      end = math.max(end, stop);
      if (!includeMelody || n.isRest || n.midi <= 0) continue;
      final next = i + 1 < notes.length ? notes[i + 1] : null;
      final joins =
          next != null &&
          !next.isRest &&
          _sample(next.startBeat - origin) == stop;
      // Limit the overlap at *both* ends. In particular a 4-beat note's
      // release must not cover the following sixteenth or bleed into a rest.
      final overlap = joins
          ? math.min(
              (sampleRate * 0.012).round(),
              math.min((stop - start) ~/ 4, _sample(next.durationBeats) ~/ 4),
            )
          : 0;
      final omega =
          2 * math.pi * NoteConverter.midiToFrequency(n.midi) / sampleRate;
      // Two identical oscillators with complementary fades would sound like
      // a single tied note. Release slightly earlier for a repeated stroke.
      final tail = joins && n.midi == next.midi ? overlap ~/ 2 : overlap;
      events.add(
        _Sound(
          start: start,
          end: stop + tail,
          phase: phase,
          omega: omega,
          gain: volume,
          attack: math.min(fadeIn, (stop - start) ~/ 4),
          release: joins
              ? tail
              : math.min((sampleRate * 0.026).round(), (stop - start) ~/ 4),
        ),
      );
      phase = joins ? (phase + omega * (stop - start)) % (2 * math.pi) : 0;
      fadeIn = joins ? overlap : (sampleRate * 0.015).round();
    }
    if (includeMetronome) {
      for (final measure in score.measures) {
        for (final beat in measure.clickBeats) {
          final start = _sample(beat - origin);
          if (start < 0 || start >= end) continue;
          final strong = measure.beatNumberAt(beat) == 1;
          events.add(
            _Sound(
              start: start,
              end: math.min(end, start + (sampleRate * 0.026).round()),
              phase: 0,
              omega: 2 * math.pi * (strong ? 640 : 480) / sampleRate,
              gain: strong ? 0.48 : 0.34,
              attack: (sampleRate * 0.002).round(),
              release: (sampleRate * 0.006).round(),
              click: true,
            ),
          );
        }
      }
    }
    // Standalone tracks drain into silence. A native loop is exactly the
    // requested number of beats and already fades at both musical endpoints.
    final samples = loop
        ? end
        : end + math.max<int>(128, (sampleRate * 0.125).round());
    // Some Android decoders flush and refill their queue on a native wrap.
    // Pack multiple exact passes of short excerpts into one bounded file.
    // Only the first pass needs synthesis. Long tracks remain streamed.
    final repeats = loop
        ? math.max(1, loopBufferSeconds * sampleRate ~/ samples)
        : 1;
    final pass = repeats > 1 ? <Uint8List>[] : null;
    if (samples * repeats * 2 + 36 > 0xffffffff) {
      throw ArgumentError('乐谱超出 WAV 长度上限');
    }
    yield waveHeader(samples * repeats, sampleRate);

    events.sort((a, b) => a.start.compareTo(b.start));
    const block = 16384;
    int first = 0;
    for (int base = 0; base < samples; base += block) {
      final count = math.min(block, samples - base);
      final pcm = ByteData(count * 2);
      if (events.isNotEmpty) {
        final mix = Float32List(count);
        while (first < events.length && events[first].end <= base) {
          first++;
        }
        for (
          int j = first;
          j < events.length && events[j].start < base + count;
          j++
        ) {
          events[j].addTo(mix, base);
        }
        for (int i = 0; i < count; i++) {
          final value = mix[i];
          // Smooth peak limiting across mixed metronome and melody samples.
          final limited = value / math.sqrt(1 + value * value);
          pcm.setInt16(i * 2, (limited * 32000).round(), Endian.little);
        }
      }
      final chunk = pcm.buffer.asUint8List();
      pass?.add(chunk);
      yield chunk;
    }
    if (pass != null) {
      for (int i = 1; i < repeats; i++) {
        yield* pass;
      }
    }
  }
}

class _Sound {
  const _Sound({
    required this.start,
    required this.end,
    required this.phase,
    required this.omega,
    required this.gain,
    required this.attack,
    required this.release,
    this.click = false,
  });

  final int start, end, attack, release;
  final double phase, omega, gain;
  final bool click;

  void addTo(Float32List mix, int base) {
    final last = math.min(end, base + mix.length);
    for (var pos = math.max(base, start); pos < last; pos++) {
      final i = pos - start;
      final remaining = end - 1 - pos;
      if (i == 0 || remaining == 0) continue;
      var envelope = gain;
      if (i < attack) envelope *= 0.5 - 0.5 * math.cos(math.pi * i / attack);
      if (remaining < release) {
        envelope *= 0.5 - 0.5 * math.cos(math.pi * remaining / release);
      }

      final angle = phase + i * omega;
      final s = math.sin(angle);
      if (click) {
        envelope *= math.exp(-4 * i / (end - start));
        mix[pos - base] +=
            envelope * (0.75 * s + 0.25 * math.sin(2.15 * angle));
      } else {
        // sin(2x)..sin(4x) via recurrence, with continuity across blocks.
        final c = 2 * math.cos(angle);
        final h2 = c * s;
        final h3 = c * h2 - s;
        final h4 = c * h3 - h2;
        mix[pos - base] +=
            envelope * (s + 0.48 * h2 + 0.24 * h3 + 0.10 * h4) / 1.82;
      }
    }
  }
}

Uint8List waveHeader(int samples, int rate) {
  final header = ByteData(44)
    ..setUint32(0, 0x52494646) // RIFF
    ..setUint32(4, 36 + 2 * samples, Endian.little)
    ..setUint32(8, 0x57415645) // WAVE
    ..setUint32(12, 0x666d7420) // fmt
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, 2 * rate, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little)
    ..setUint32(36, 0x64617461) // data
    ..setUint32(40, 2 * samples, Endian.little);
  return header.buffer.asUint8List();
}
