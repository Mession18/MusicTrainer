import 'dart:math' as math;
import 'dart:typed_data';

import 'note_converter.dart';

/// Four recordings at each minor third from C2 through C6. The offline
/// builder tunes the root and bakes a smooth loop into sustained takes.
/// No file I/O, Flutter channel or player is retained by a renderer.
class CelloBank {
  static const asset = 'assets/audio/cello.bank';
  static const _rate = 22050;
  final int _first;
  final List<_Take> _takes;
  CelloBank._(this._takes, this._first);

  factory CelloBank.decode(Uint8List bytes, {int first = 36, int last = 84}) {
    final count = ((last - first) ~/ 3 + 1) * 4;
    final data = ByteData.sublistView(bytes);
    const le = Endian.little;
    const invalid = FormatException('大提琴音源格式错误或文件不完整');
    if (bytes.length < 8 ||
        data.getUint32(0) != 0x4b424331 ||
        data.getUint16(4, le) != _rate ||
        data.getUint16(6, le) != count) {
      throw invalid;
    }
    var offset = 8;
    final takes = <_Take>[];
    for (int i = 0; i < count; i++) {
      if (offset + 12 > data.lengthInBytes) throw invalid;
      final key = data.getUint8(offset);
      final slot = data.getUint8(offset + 1);
      final loop = data.getUint32(offset + 4, le);
      final size = data.getUint32(offset + 8, le);
      offset += 12;
      if (key != first + (i ~/ 4) * 3 ||
          slot != i % 4 ||
          size < 256 ||
          offset + 2 * size > bytes.length ||
          (slot < 2 ? loop == 0 || loop >= size - 1 : loop != 0)) {
        throw invalid;
      }
      // All app targets are little endian. Keep views on the shared asset.
      final pcm = Endian.host == le && (bytes.offsetInBytes + offset).isEven
          ? Int16List.sublistView(bytes, offset, offset + 2 * size)
          : Int16List.fromList(
              List.generate(size, (n) => data.getInt16(offset + n * 2, le)),
            );
      takes.add(_Take(pcm, loop, NoteConverter.midiToFrequency(key)));
      offset += size * 2;
    }
    if (offset != bytes.length) throw invalid;
    return CelloBank._(takes, first);
  }

  CelloVoice stroke({
    required double frequency,
    required int rate,
    required int frames,
    required int variant,
    required int attack,
    required int release,
    required double gain,
    bool short = false,
    bool legato = false,
    bool reattack = false,
    bool vibrato = false,
    bool swell = false,
    double brightness = .6,
  }) {
    if (frequency <= 0 || !frequency.isFinite || frames <= 0 || rate <= 0) {
      throw ArgumentError('音高、采样率和时长必须为正数');
    }
    final midi = 69 + 12 * math.log(frequency / 440) / math.ln2;
    final root = ((midi - _first) / 3).round().clamp(0, _takes.length ~/ 4 - 1);
    // The first D#5 violin take beats against a second pitch and its
    // fundamental sits about 30 cents flat. Use the clean alternate of the
    // same articulation for D5–E5. The cello and viola banks are unchanged.
    final alternate = _first == 54 && _first + root * 3 == 75 ? 1 : variant & 1;
    final slot = root * 4 + alternate;
    final take = _takes[slot + (short && frames / rate < .36 ? 2 : 0)];
    return CelloVoice._(
      take,
      frames,
      rate,
      frequency / take.frequency * _rate / rate,
      legato && take.loop > 0 ? .16 * _rate : 0.0,
      attack,
      release,
      gain,
      brightness,
      vibrato && frames > rate * .62,
      swell,
      reattack,
      4.95 + (variant % 4) * .17,
    );
  }
}

class _Take {
  final Int16List pcm;
  final int loop;
  final double frequency;
  const _Take(this.pcm, this.loop, this.frequency);
}

/// A voice belongs to one stroke and keeps its read position through
/// consecutive PCM blocks. Only the steady portion of long bows repeats.
class CelloVoice {
  final _Take _take;
  final int _frames, _rate, _attack, _release;
  final double _step, _gain, _brightness, _vibratoHz;
  final bool _vibrato, _swell, _reattack;
  double _cursor;
  double _low = 0;
  int _frame = 0;
  CelloVoice._(
    this._take,
    this._frames,
    this._rate,
    this._step,
    this._cursor,
    this._attack,
    this._release,
    this._gain,
    this._brightness,
    this._vibrato,
    this._swell,
    this._reattack,
    this._vibratoHz,
  );

  // Complementary halves of a constant-power crossfade. The two sampled
  // pitches are uncorrelated. A pair of ordinary Hann fades would lose
  // half the power at the middle, sounding like a fresh bow on every note.
  static double _carry(int position, int length) {
    final x = position / math.max(1, length - 1);
    return math.sin(.5 * math.pi * x * x * (3 - 2 * x));
  }

  void mix(
    Float32List output,
    int offset, {
    bool carryIn = false,
    bool carryOut = false,
  }) {
    final pcm = _take.pcm;
    final loop = _take.loop;
    final color = (_brightness - .6).clamp(-.5, .5);
    final cutoff = 1 - math.exp(-2 * math.pi * 950 / _rate);
    final count = math.min(output.length - offset, _frames - _frame);
    for (int n = 0; n < count; n++, _frame++) {
      if (_cursor >= pcm.length) {
        if (loop == 0) break;
        _cursor = loop + (_cursor - loop) % (pcm.length - loop);
      }
      final j = _cursor.toInt();
      final next = j + 1 < pcm.length ? j + 1 : loop;
      var sample = (pcm[j] + (pcm[next] - pcm[j]) * (_cursor - j)) / 32768;
      if (color != 0) {
        // A shelf for the contact-point comparison. These are timbre
        // variations of a single recording, not measured bow positions.
        _low += cutoff * (sample - _low);
        sample += (sample - _low) * color * 1.85;
      }
      final remaining = _frames - 1 - _frame;
      double level = _gain;
      if (_frame < _attack) {
        level *= carryIn
            ? _carry(_frame, _attack)
            : .5 - .5 * math.cos(math.pi * _frame / _attack);
      }
      if (remaining < _release) {
        level *= carryOut
            ? _carry(remaining, _release)
            : .5 - .5 * math.cos(math.pi * remaining / _release);
      }
      if (_swell) {
        level *= .91 + .14 * math.sin(math.pi * _frame / _frames);
      }
      // Let a new bow speak after the brief dip between repeated notes.
      if (_reattack && _frame < .14 * _rate) {
        level *= 1 + .07 * (1 - math.cos(2 * math.pi * _frame / (.14 * _rate)));
      }
      // A delayed, shallow pitch oscillation on selected stopped notes.
      // No vibrato is applied to tuning references or timed accompaniment.
      var speed = _step;
      if (_vibrato && _frame > .25 * _rate) {
        final t = _frame / _rate - .25;
        final depth = math.min(
          1.0,
          math.min(t / .28, remaining / (_rate * .13)),
        );
        final angle = 2 * math.pi * _vibratoHz * t + .16 * math.sin(5.7 * t);
        speed *= 1 + .007 * depth * math.sin(angle);
      }
      _cursor += speed;
      output[offset + n] += sample * level;
    }
  }
}
