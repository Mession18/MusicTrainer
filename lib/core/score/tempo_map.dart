/// An explicit tempo mark at an absolute quarter-note beat.
class TempoChange {
  final double beat, bpm;
  const TempoChange(this.beat, this.bpm);
}

/// Integrate the tempo once in score time. A selected BPM scales the entire
/// performance relative to the reference tempo, even when starting mid-bar.
/// The two monotone indexes support both rendering and cursor lookup.
class TempoMap {
  final double base;
  final _beats = <double>[0];
  final _seconds = <double>[0];
  final List<double> _tempos;
  TempoMap(this.base, List<TempoChange> marks) : _tempos = [base] {
    if (!base.isFinite || base <= 0) throw ArgumentError('乐谱基准速度无效');
    double previous = 0;
    for (final mark in marks) {
      final beat = mark.beat, bpm = mark.bpm;
      if (!beat.isFinite || beat < previous || !bpm.isFinite || bpm <= 0) {
        throw ArgumentError('乐谱变速标记无效');
      }
      previous = beat;
      if (beat == _beats.last) {
        _tempos.last = bpm;
      } else if (bpm != _tempos.last) {
        _seconds.add(_seconds.last + (beat - _beats.last) * 60 / _tempos.last);
        _beats.add(beat);
        _tempos.add(bpm);
      }
    }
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

  double bpmAt(double beat, double reference) =>
      _tempos[_index(_beats, beat + 1e-9)] * (reference / base);

  double _at(double beat) {
    final i = _index(_beats, beat);
    return _seconds[i] + (beat - _beats[i]) * 60 / _tempos[i];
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
    return _beats[i] + (at - _seconds[i]) * _tempos[i] / 60;
  }
}
