import 'dart:math' as math;

/// [bpm] is the speed from [beat] onward. A ramp reaches [rampEndBpm]
/// immediately before that instant, allowing a tempo reset on the same beat.
class TempoChange {
  final double beat, bpm;
  final double? rampStartBeat, rampEndBpm;
  const TempoChange(this.beat, this.bpm, {this.rampStartBeat, this.rampEndBpm});
}

/// Integrate the tempo once in score time. A selected BPM scales the entire
/// performance relative to the reference tempo, even when starting mid-bar.
/// The two monotone indexes support both rendering and cursor lookup.
class TempoMap {
  final double base;
  final _beats = <double>[0];
  final _seconds = <double>[0];
  final _slopes = <double>[0];
  final List<double> _tempos;
  TempoMap(this.base, List<TempoChange> marks) : _tempos = [base] {
    if (!base.isFinite || base <= 0) throw ArgumentError('乐谱基准速度无效');
    double previous = 0;
    for (final mark in marks) {
      final beat = mark.beat, bpm = mark.bpm;
      if (!beat.isFinite || beat < previous || !bpm.isFinite || bpm <= 0) {
        throw ArgumentError('乐谱变速标记无效');
      }
      if (mark.rampStartBeat case final from?) {
        final target = mark.rampEndBpm ?? bpm;
        if (!target.isFinite ||
            target <= 0 ||
            !from.isFinite ||
            from < previous ||
            from >= beat) {
          throw ArgumentError('乐谱渐变速度区间无效');
        }
        if (from > _beats.last) _append(from, _tempos.last);
        _slopes.last = (target - _tempos.last) / (beat - from);
      }
      if (beat == _beats.last) {
        _tempos.last = bpm;
      } else if (bpm != _tempos.last || _slopes.last != 0) {
        _append(beat, bpm);
      }
      previous = beat;
    }
  }

  void _append(double beat, double bpm) {
    _seconds.add(
      _seconds.last + _elapsed(_beats.length - 1, beat - _beats.last),
    );
    _beats.add(beat);
    _tempos.add(bpm);
    _slopes.add(0);
  }

  // For a linear BPM b + kx the elapsed time is 60/k * log(1 + kx/b).
  // Use its limit at k=0 and avoid extending a ramp into the count-in.
  double _elapsed(int i, double offset) {
    final slope = _slopes[i];
    final beats = offset / _tempos[i];
    if (offset <= 0 || (beats * slope).abs() < 1e-9) return beats * 60;
    return 60 * math.log(1 + slope * beats) / slope;
  }

  static int _index(List<double> points, double at) {
    int lo = 0, hi = points.length;
    while (lo + 1 < hi) {
      final mid = (lo + hi) >> 1;
      if (points[mid] <= at) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  double bpmAt(double beat, double reference) {
    final i = _index(_beats, beat + 1e-9);
    final speed = _tempos[i] + math.max(0.0, beat - _beats[i]) * _slopes[i];
    return speed * (reference / base);
  }

  double _at(double beat) {
    final i = _index(_beats, beat);
    return _seconds[i] + _elapsed(i, beat - _beats[i]);
  }

  double secondsBetween(double from, double to, double reference) {
    if (_beats.length == 1 && _tempos.first == base) {
      return (to - from) * 60 / reference;
    }
    return (_at(to) - _at(from)) * (base / reference);
  }

  double beatAfter(double from, double seconds, double reference) {
    if (_beats.length == 1 && _tempos.first == base) {
      return from + seconds * reference / 60;
    }
    final at = _at(from) + seconds * (reference / base);
    final i = _index(_seconds, at);
    final k = _slopes[i];
    final minutes = (at - _seconds[i]) / 60;
    final offset = minutes <= 0 || (k * minutes).abs() < 1e-9
        ? minutes * _tempos[i]
        : _tempos[i] * (math.exp(k * minutes) - 1) / k;
    return _beats[i] + offset;
  }
}
