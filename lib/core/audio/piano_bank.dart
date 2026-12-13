import 'dart:math' as math;
import 'dart:typed_data';

import '../score/piano_part.dart';

/// VCSL Steinway B, two recorded dynamics per root, CC0 1.0.
/// See tool/build_piano_bank.py for the baked sustain crossfades.
class PianoBank {
  static const asset = 'assets/piano/piano.bank';
  static const _rate = 22050;
  static const _count = 44;
  static const polyphony = 20;
  final List<_Take> _takes;
  PianoBank._(this._takes);

  factory PianoBank.decode(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    const le = Endian.little;
    const invalid = FormatException('钢琴音源格式错误或文件不完整');
    if (bytes.length < 8 ||
        data.getUint32(0) != 0x56535031 ||
        data.getUint16(4, le) != _rate ||
        data.getUint16(6, le) != _count) {
      throw invalid;
    }
    final takes = <_Take>[];
    var offset = 8;
    for (int i = 0; i < _count; i++) {
      if (offset + 16 > bytes.length) throw invalid;
      final key = data.getUint8(offset);
      final layer = data.getUint8(offset + 1);
      final loop = data.getUint32(offset + 4, le);
      final size = data.getUint32(offset + 8, le);
      final decay = data.getFloat32(offset + 12, le);
      offset += 16;
      if (key != (i < 2 ? 22 : 20 + 4 * (i ~/ 2)) ||
          layer != (i.isEven ? 2 : 4) ||
          loop < 1 ||
          loop >= size - 1 ||
          offset + 2 * size > bytes.length ||
          !decay.isFinite ||
          decay <= 0 ||
          decay >= 1) {
        throw invalid;
      }
      final pcm = Endian.host == le && (bytes.offsetInBytes + offset).isEven
          ? Int16List.sublistView(bytes, offset, offset + 2 * size)
          : Int16List.fromList(
              List.generate(size, (n) => data.getInt16(offset + n * 2, le)),
            );
      takes.add(_Take(key, pcm, loop, decay));
      offset += 2 * size;
    }
    if (offset != bytes.length) throw invalid;
    return PianoBank._(takes);
  }

  /// Schedule only the current selection. A voice already sounding at A
  /// starts at its elapsed position, even if it is in the decaying loop.
  PianoTrack sequence({
    required List<PianoNote> notes,
    required int Function(double) sample,
    required int rate,
    required int end,
    required double volume,
  }) {
    final selected =
        notes
            .where(
              (n) =>
                  n.midi >= 21 &&
                  n.midi <= 108 &&
                  n.startBeat.isFinite &&
                  n.durationBeats.isFinite &&
                  n.durationBeats > 0 &&
                  n.velocity.isFinite &&
                  n.velocity > 0 &&
                  sample(n.startBeat) < end &&
                  sample(n.startBeat + n.durationBeats) > 0,
            )
            .toList()
          ..sort((a, b) {
            final byTime = a.startBeat.compareTo(b.startBeat);
            if (byTime != 0) return byTime;
            final byVelocity = b.velocity.compareTo(a.velocity);
            if (byVelocity != 0) return byVelocity;
            final byPitch = a.midi.compareTo(b.midi);
            return byPitch == 0
                ? b.durationBeats.compareTo(a.durationBeats)
                : byPitch;
          });
    final voices = <_Voice>[], playing = <_Voice>[];
    for (final note in selected) {
      final attack = sample(note.startBeat);
      final start = math.max(0, attack);
      final off = sample(note.startBeat + note.durationBeats);
      if (off <= start) continue;
      playing.removeWhere((v) => v.end <= start);
      if (playing.length >= polyphony) {
        // Retire damping notes first, then the oldest held key. Fade the
        // outgoing voice before the replacement starts, never the cello.
        final old = playing.firstWhere(
          (v) => v.off <= start,
          orElse: () => playing.first,
        );
        if (old.attack == attack) continue;
        old.end = start;
        playing.remove(old);
      }
      final velocity = note.velocity.clamp(0.0, 1.0);
      final root = note.midi <= 22
          ? 0
          : ((note.midi - 20) / 4).round().clamp(1, 21);
      final take = _takes[root * 2 + (velocity < .75 ? 0 : 1)];
      final step = math.pow(2, (note.midi - take.key) / 12) * _rate / rate;
      final tail =
          (rate *
                  (note.midi >= 88
                      ? .38
                      : note.midi < 48
                      ? .24
                      : .16))
              .round();
      final voice = _Voice(
        take,
        attack,
        start,
        off,
        math.min(end, off + tail),
        step,
        volume * velocity * (.6 + .4 * velocity) / 32768,
        math.max(1, (rate * (attack < 0 ? .012 : .002)).round()),
        math.max(1, (rate * .020).round()),
      );
      playing.add(voice);
      voices.add(voice);
    }
    return PianoTrack._(voices);
  }
}

/// Walk the schedule once. An early held bass cannot force a rescan of
/// thousands of already-finished notes in later PCM blocks.
class PianoTrack {
  final List<_Voice> _voices;
  final _active = <_Voice>[];
  int _next = 0;
  PianoTrack._(this._voices);

  void mix(Float32List output, int base) {
    _active.removeWhere((v) => v.end <= base);
    while (_next < _voices.length &&
        _voices[_next].start < base + output.length) {
      final v = _voices[_next++];
      if (v.end > base) _active.add(v);
    }
    for (final v in _active) {
      v.mix(output, base);
    }
  }
}

class _Take {
  final int key, loop;
  final Int16List pcm;
  final double decay;
  const _Take(this.key, this.pcm, this.loop, this.decay);
}

class _Voice {
  final _Take take;
  final int attack, start, off, fadeIn, cut;
  int end;
  final double step, gain;
  _Voice(
    this.take,
    this.attack,
    this.start,
    this.off,
    this.end,
    this.step,
    this.gain,
    this.fadeIn,
    this.cut,
  );

  void mix(Float32List output, int base) {
    final first = math.max(start, base);
    final stop = math.min(end, base + output.length);
    if (stop <= first) return;
    final pcm = take.pcm;
    final period = pcm.length - take.loop;
    var cursor = (first - attack) * step;
    var level = gain;
    if (cursor >= pcm.length) {
      final loops = ((cursor - take.loop) / period).floor();
      level *= math.pow(take.decay, loops);
      cursor -= loops * period;
    }
    final release = math.max(cut, end - off);
    for (int pos = first; pos < stop; pos++, cursor += step) {
      while (cursor >= pcm.length) {
        cursor -= period;
        level *= take.decay;
      }
      if (level < 1e-10) break;
      final i = cursor.toInt();
      final next = i + 1 < pcm.length
          ? pcm[i + 1].toDouble()
          : pcm[take.loop] * take.decay;
      final value = pcm[i] + (next - pcm[i]) * (cursor - i);
      double envelope = level;
      final elapsed = pos - start;
      final remaining = end - 1 - pos;
      if (elapsed < fadeIn) {
        envelope *= .5 - .5 * math.cos(math.pi * elapsed / fadeIn);
      }
      if (remaining < release) {
        envelope *= .5 - .5 * math.cos(math.pi * remaining / release);
      }
      output[pos - base] += envelope * value;
    }
  }
}
