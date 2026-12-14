import 'dart:math' as math;
import 'dart:typed_data';

import '../score/phrase_plan.dart';
import '../score/piano_part.dart';
import '../score/score_model.dart';
import 'note_converter.dart';
import 'cello_bank.dart';
import 'piano_bank.dart';

const scoreSampleRate = 22050;

/// MediaPlayer reports the position in the complete file, which may contain
/// multiple passes. Use the rounded sample length to prevent tempo drift.
double scoreBeatAt(
  Duration position,
  double bpm,
  double length, {
  required bool loop,
  TempoMap? timeline,
  double origin = 0,
}) {
  var seconds = position.inMicroseconds / 1000000;
  if (loop) {
    final pass =
        timeline?.secondsBetween(origin, origin + length, bpm) ??
        length * 60 / bpm;
    final samples = (pass * scoreSampleRate).round();
    if (samples <= 0) return origin;
    seconds = ((seconds * scoreSampleRate).round() % samples) * pass / samples;
  }
  return timeline?.beatAfter(origin, seconds, bpm) ??
      origin + seconds * bpm / 60;
}

/// Render PCM in blocks so a long imported score doesn't need a whole-song
/// double buffer in memory. All timing is in absolute sample positions.
class ScoreWave {
  ScoreWave({
    required this.score,
    required this.tempoBpm,
    required this.includeMelody,
    required this.includeMetronome,
    this.cello,
    this.pianoBank,
    this.piano = const [],
    this.pianoVolume = .55,
    this.expressive = false,
    this.startIndex = 0,
    this.endIndex,
    this.loop = false,
    this.sampleRate = scoreSampleRate,
    this.loopBufferSeconds = 0,
    this.volume = 0.92,
  });

  final MusicalScore score;
  final CelloBank? cello;
  final PianoBank? pianoBank;
  final List<PianoNote> piano;
  final double pianoVolume;
  final bool expressive;
  final double tempoBpm;
  final bool includeMelody;
  final bool includeMetronome;
  final int startIndex;
  final int? endIndex;
  final bool loop;
  final int loopBufferSeconds;
  final int sampleRate;
  final double volume;

  Iterable<Uint8List> chunks() sync* {
    if (tempoBpm <= 0 ||
        !tempoBpm.isFinite ||
        sampleRate <= 0 ||
        score.allNotes.isEmpty) {
      throw ArgumentError('无法播放空谱或无效速度');
    }
    final keyboard = includeMelody && score.instrument.isKeyboard;
    final melodyKeys = <PianoNote>[];
    final bowPlan = expressive && includeMelody && !keyboard
        ? PhrasePlan.forScore(score)
        : null;
    final phraseEnds = bowPlan?.phrases.map((p) => p.end).toSet();
    final events = <_Sound>[];
    final contours = <_Contour>[];
    final sounding = <(int, int)>[];
    // Limit the rendered PCM itself. UI position callbacks can arrive a
    // frame late, so seeking alone lets the first attack after B leak out.
    final notes = score.allNotes.sublist(
      startIndex,
      (endIndex ?? score.allNotes.length - 1) + 1,
    );
    if (notes.isEmpty) throw ArgumentError('练习范围为空');
    final origin = notes.first.startBeat;
    final timeline = score.timeline;
    int sample(double beat) =>
        (timeline.secondsBetween(origin, beat, tempoBpm) * sampleRate).round();
    // Reject unrepresentable WAV sizes before allocating instruments.
    if (sample(notes.last.startBeat + notes.last.durationBeats) * 2 + 36 >
        0xffffffff) {
      throw ArgumentError('乐谱超出 WAV 长度上限');
    }
    int end = 0;
    if (includeMelody && !keyboard && cello == null) {
      throw ArgumentError('缺少弦乐音源');
    }
    int fadeIn = 0;
    int? soundStart;
    _Contour? contour;
    bool connected = false;
    final downbeats = {
      for (final m in score.measures)
        if (!m.isPickup) m.number: m.startBeat,
    };
    for (var i = 0; i < notes.length; i++) {
      final n = notes[i];
      final attackIndex = i;
      final start = sample(n.startBeat);
      // A tie crosses a printed bar line but produces only one attack.
      // Operate on the selected slice, so A can also start inside a tie.
      while (!n.isRest &&
          i + 1 < notes.length &&
          notes[i + 1].tiedFromPrevious &&
          notes[i + 1].midi == n.midi &&
          (notes[i].startBeat + notes[i].durationBeats - notes[i + 1].startBeat)
                  .abs() <
              1e-6) {
        i++;
      }
      final writtenEnd = sample(notes[i].startBeat + notes[i].durationBeats);
      if (start < 0 || writtenEnd <= start) {
        throw ArgumentError('音符起点或时值无效');
      }
      end = math.max(end, writtenEnd);
      if (!includeMelody || n.isRest || n.midi <= 0) continue;
      // A dot shortens the sounding part only. Preserve the cursor, piano,
      // metronome and loop boundary, and never cut through an earlier tie.
      final cut = expressive && notes[i].expression.staccato;
      final stop = cut
          ? writtenEnd -
                ((writtenEnd - sample(notes[i].startBeat)) * .42).floor()
          : writtenEnd;
      // Build from the selected slice, so a start inside a tie gets a fresh
      // attack. The melody is independent of the accompaniment volume.
      if (keyboard) {
        final last = notes[i];
        melodyKeys.add(
          PianoNote(
            n.midi,
            n.startBeat,
            last.startBeat - n.startBeat + last.durationBeats * (cut ? .58 : 1),
            velocity: expressive
                ? n.expression.attackVelocity(n.startBeat)
                : .78,
          ),
        );
        continue;
      }
      final next = i + 1 < notes.length ? notes[i + 1] : null;
      final joins =
          next != null &&
          !next.isRest &&
          next.midi > 0 &&
          sample(next.startBeat) == stop;
      final nextFrames = joins
          ? sample(next.startBeat + next.durationBeats) - stop
          : 0;
      final same = joins && next.midi == n.midi;
      if (expressive) {
        // A written phrase can turn into the next without a rest. Shape
        // their dynamics separately while keeping the room ringing.
        soundStart ??= start;
        contour ??= _Contour(start, n.measureNumber);
        contour.add(n.midi, start, stop);
        if (!joins ||
            (phraseEnds?.contains(startIndex + i) ??
                next.measureNumber - contour.firstBar >= 4)) {
          contours.add(contour);
          contour = null;
        }
        if (!joins) {
          sounding.add((soundStart, stop));
          soundStart = null;
        }
      }
      final duration = stop - start;
      final slur =
          expressive &&
          joins &&
          !same &&
          !next.expression.staccato &&
          (score.hasWrittenSlurs
              ? notes[i].expression.slurToNext
              : bowPlan != null
              ? bowPlan.marks[startIndex + i + 1] == BowMark.carry
              : next.measureNumber == n.measureNumber &&
                    duration > sampleRate * .30 &&
                    nextFrames > sampleRate * .30);
      // A stopped string changes pitch promptly under the left hand.
      // Crossing to another string leaves a little more resonance.
      final string = n.recommendedFingering?.string;
      final partString = string == null && slur
          ? score.instrument
                .placement(
                  n.midi,
                  preferredString: n.studioString,
                  position: n.studioPosition,
                )
                ?.string
          : null;
      final sameString =
          slur &&
          (string != null
              ? string == next.recommendedFingering?.string
              : partString != null &&
                    partString ==
                        score.instrument
                            .placement(
                              next.midi,
                              preferredString: next.studioString,
                              position: next.studioPosition,
                            )
                            ?.string);
      final overlapSeconds = switch ((same, slur, expressive)) {
        (true, _, _) => .011,
        (_, true, _) => sameString ? .028 : .044,
        (_, _, true) => .022,
        _ => .033,
      };
      // Limit both sides so a quick group still articulates on the beat.
      final tail = joins
          ? math.min(
              (sampleRate * overlapSeconds).round(),
              math.min(duration ~/ 4, nextFrames ~/ 4),
            )
          : 0;
      final short = cut || duration < .24 * sampleRate;
      final attack = fadeIn > 0
          ? fadeIn
          : math.min(
              duration ~/ 5,
              (sampleRate * (short ? .004 : .016)).round(),
            );
      final release = joins
          ? tail
          : math.min(
              duration ~/ 3,
              (sampleRate * (short ? .025 : .125)).round(),
            );
      final accented = n.startBeat == downbeats[n.measureNumber];
      final natural =
          expressive &&
          n.expression.levels.isEmpty &&
          n.expression.velocity == null;
      final dynamics = natural && accented && !connected ? 1.05 : 1.0;
      final finger = n.recommendedFingering?.finger.number;
      final open = finger == null
          ? score.instrument.openStrings.contains(n.midi) &&
                !n.isStoppedOn(score.instrument)
          : finger == 0;
      final voice = cello!.stroke(
        frequency: NoteConverter.midiToFrequency(n.midi),
        rate: sampleRate,
        frames: duration + tail,
        variant: startIndex + attackIndex,
        attack: attack,
        release: release,
        gain: volume * dynamics,
        // A quick first note in a slur still needs a sustained bow. Some
        // staccato takes naturally die away before the next finger lands.
        short: short && !connected && !slur,
        legato: connected,
        reattack:
            attackIndex > 0 &&
            fadeIn > 0 &&
            notes[attackIndex - 1].midi == n.midi,
        vibrato: expressive && !open,
        swell: natural && !short && !connected && !slur,
      );
      events.add(
        _Sound(
          start: start,
          end: stop + tail,
          voice: voice,
          carryIn: connected,
          carryOut: slur,
        ),
      );
      connected = slur;
      fadeIn = same ? (tail * .78).round() : tail;
    }
    PianoTrack? melody, accompaniment;
    if (melodyKeys.isNotEmpty) {
      if (pianoBank == null) throw ArgumentError('缺少钢琴音源');
      melody = pianoBank!.sequence(
        notes: melodyKeys,
        sample: sample,
        rate: sampleRate,
        end: end,
        volume: 1,
      );
    }
    if (piano.isNotEmpty && pianoVolume.isFinite && pianoVolume > 0) {
      if (pianoBank == null) throw ArgumentError('缺少钢琴音源');
      accompaniment = pianoBank!.sequence(
        notes: piano,
        sample: sample,
        rate: sampleRate,
        end: end,
        volume: pianoVolume.clamp(0.0, 1.0),
      );
    }
    if (includeMetronome) {
      for (final measure in score.measures) {
        for (final beat in measure.clickBeats) {
          final start = sample(beat);
          if (start < 0 || start >= end) continue;
          final strong = measure.beatNumberAt(beat) == 1;
          events.add(
            _Sound(
              start: start,
              end: math.min(end, start + (sampleRate * 0.026).round()),
              omega: 2 * math.pi * (strong ? 640 : 480) / sampleRate,
              gain: strong ? 0.48 : 0.34,
              attack: (sampleRate * 0.002).round(),
              release: (sampleRate * 0.006).round(),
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
    final room = contours.isEmpty
        ? null
        : _Room(
            sampleRate,
            contours,
            notes.any(
                  (n) =>
                      n.expression.levels.isNotEmpty ||
                      n.expression.velocity != null,
                )
                ? _WrittenGain(notes, sample, sampleRate)
                : null,
          );
    int phrase = 0;
    const block = 16384;
    int first = 0;
    for (int base = 0; base < samples; base += block) {
      final count = math.min(block, samples - base);
      final pcm = ByteData(count * 2);
      if (events.isNotEmpty || melody != null || accompaniment != null) {
        final mix = Float32List(count);
        while (first < events.length && events[first].end <= base) {
          first++;
        }
        for (
          int j = first;
          j < events.length && events[j].start < base + count;
          j++
        ) {
          if (events[j].voice != null) events[j].addTo(mix, base);
        }
        if (room != null) {
          // Leave written silences and the metronome completely dry.
          while (phrase < sounding.length &&
              sounding[phrase].$1 < base + count) {
            final (start, stop) = sounding[phrase];
            room.apply(mix, base, math.max(0, start - base), stop - base);
            if (stop > base + count) break;
            room.reset();
            phrase++;
          }
        }
        // The recorded grand already has room ambience. Keep it out of the
        // cello's reverb and of the cello's phrase/rest envelope.
        melody?.mix(mix, base);
        accompaniment?.mix(mix, base);
        if (includeMetronome) {
          for (
            int j = first;
            j < events.length && events[j].start < base + count;
            j++
          ) {
            if (events[j].voice == null) events[j].addTo(mix, base);
          }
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

/// One continuous rise and fall in score time, independent of note density.
/// Lean towards the high point of the melody, weighting repeated summits
/// by their sounding duration. Leave room for the opening and the cadence.
class _Contour {
  final int start, firstBar;
  int end = 0, _highest = 0, _weight = 0;
  double _moment = 0;
  _Contour(this.start, this.firstBar);

  void add(int midi, int at, int stop) {
    end = stop;
    if (midi < _highest) return;
    if (midi > _highest) {
      _highest = midi;
      _weight = 0;
      _moment = 0;
    }
    _weight += stop - at;
    _moment += .5 * (at + stop) * (stop - at);
  }

  late final double _peak = (_moment / _weight).clamp(
    start + .36 * (end - start),
    start + .70 * (end - start),
  );

  double gain(int frame) {
    final x = frame <= _peak
        ? (frame - start) / (_peak - start)
        : (end - frame) / (end - _peak);
    return .76 + .42 * x * x * (3 - 2 * x);
  }
}

/// Translate imported quarter-beat levels into the same clock that drives
/// the attacks. Clip to the chosen excerpt: a loop can begin on a dynamic
/// already in force, or in the middle of a tied crescendo.
class _WrittenGain {
  final _knots = <({int at, double? gain, bool ramp})>[];
  int _next = 0;
  double? _last;
  final double _alpha;

  _WrittenGain(List<ScoreNote> notes, int Function(double) sample, int rate)
    : _alpha = 1 - math.exp(-1 / (rate * .003)) {
    for (final n in notes) {
      final e = n.expression;
      if (e.velocity case final v?) {
        _knots.add((
          at: sample(n.startBeat),
          gain: NoteExpression.velocityGain(v),
          ramp: false,
        ));
      } else if (e.levels.isNotEmpty) {
        for (final point in e.levels) {
          _knots.add((
            at: sample(point.beat),
            gain: point.gain,
            ramp: point.ramp,
          ));
        }
      } else if (_knots.isNotEmpty && _knots.last.gain != null) {
        _knots.add((at: sample(n.startBeat), gain: null, ramp: false));
      }
    }
  }

  void reset() => _last = null;

  double at(int frame, double fallback) {
    while (_next < _knots.length && _knots[_next].at <= frame) {
      _next++;
    }
    final prev = _next > 0 ? _knots[_next - 1] : null;
    var target = prev?.gain ?? fallback;
    if (prev != null && _next < _knots.length && _knots[_next].ramp) {
      final next = _knots[_next];
      target += (next.gain! - target) * (frame - prev.at) / (next.at - prev.at);
    }
    // Smooth sudden forte/piano changes during a held bow without creating
    // another attack. Rest boundaries start with the new value immediately.
    final last = _last ?? target;
    return _last = last + (target - last) * _alpha;
  }
}

/// A small, damped four-delay feedback network for close-miked samples.
/// State continues across PCM blocks, but never crosses a rest or A–B cut.
class _Room {
  final List<_Contour> _contours;
  final _WrittenGain? _written;
  int _current = 0;
  final List<Float64List> _lines;
  final _offset = Int32List(4);
  final _reflected = Float64List(4);
  final int _fade;
  double _warm = 0;

  _Room(int rate, this._contours, this._written)
    : _lines = [
        for (final ms in [23.3, 31.7, 43.1, 57.4])
          Float64List(math.max(1, (rate * ms / 1000).round())),
      ],
      _fade = math.max(1, (rate * .10).round());

  void reset() {
    _written?.reset();
    _warm = 0;
    for (final line in _lines) {
      line.fillRange(0, line.length, 0);
    }
    _reflected.fillRange(0, 4, 0);
  }

  void apply(Float32List mix, int base, int first, int end) {
    final last = math.min(mix.length, end);
    for (int i = first; i < last; i++) {
      final frame = base + i;
      while (frame >= _contours[_current].end) {
        _current++;
      }
      final contour = _contours[_current].gain(frame);
      final gain = _written?.at(frame, contour) ?? contour;
      final dry = mix[i] * gain;
      _warm += .39 * (dry - _warm);
      double sum = 0;
      for (int j = 0; j < 4; j++) {
        _reflected[j] += .57 * (_lines[j][_offset[j]] - _reflected[j]);
        sum += _reflected[j];
      }
      for (int j = 0; j < 4; j++) {
        final lane = _lines[j];
        final p = _offset[j];
        lane[p] = dry + .61 * (_reflected[j] - .5 * sum);
        _offset[j] = p + 1 == lane.length ? 0 : p + 1;
      }
      final tail = math.min(1.0, (end - 1 - i) / _fade);
      // Subtly brighten the upper partials as the phrase grows, then
      // soften them again. This affects only the cello, before piano/click.
      final color = .36 * (gain - 1) * (dry - _warm);
      mix[i] = .68 * dry + (.29 * _warm + .12 * sum + color) * tail;
    }
  }
}

class _Sound {
  const _Sound({
    required this.start,
    required this.end,
    this.voice,
    this.carryIn = false,
    this.carryOut = false,
    this.omega = 0,
    this.gain = 0,
    this.attack = 0,
    this.release = 0,
  });

  final int start, end, attack, release;
  final bool carryIn, carryOut;
  final double omega, gain;
  final CelloVoice? voice;

  void addTo(Float32List mix, int base) {
    if (voice != null) {
      voice!.mix(
        mix,
        math.max(start - base, 0),
        carryIn: carryIn,
        carryOut: carryOut,
      );
      return;
    }
    // Metronome stays independent of the sampled instrument.
    final last = math.min(end, base + mix.length);
    for (var pos = math.max(base, start); pos < last; pos++) {
      final i = pos - start;
      final remaining = end - 1 - pos;
      if (i == 0 || remaining == 0) continue;
      var envelope = gain * math.exp(-4 * i / (end - start));
      if (i < attack) envelope *= 0.5 - 0.5 * math.cos(math.pi * i / attack);
      if (remaining < release) {
        envelope *= 0.5 - 0.5 * math.cos(math.pi * remaining / release);
      }
      final angle = i * omega;
      mix[pos - base] +=
          envelope * (0.75 * math.sin(angle) + 0.25 * math.sin(2.15 * angle));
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
