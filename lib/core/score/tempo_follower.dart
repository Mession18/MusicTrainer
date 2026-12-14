import 'dart:math' as math;

import '../audio/note_converter.dart';
import 'score_model.dart';

/// Match changes of stable pitch to the current or imminent note. The
/// media position is in score beats; the observation clock is elapsed real
/// time. Comparing the latter with the written intervals avoids feeding
/// our own playback-rate changes back into the next tempo estimate.
class TempoFollower {
  final List<ScoreNote> notes;
  final int start, end;
  final double bpm;

  final TempoMap? timeline;
  TempoFollower(this.notes, this.start, this.end, this.bpm, {this.timeline});

  double _writtenMs(double a, double b) =>
      (timeline?.secondsBetween(a, b, bpm) ?? (b - a) * 60 / bpm) * 1000;

  int? _candidate, _lastPitch;
  int _frames = 0;
  double _onsetMs = 0, _onsetBeat = 0, _lastChange = -1000;
  int _previous = -1;
  double _previousMs = 0;
  final List<double> _ratios = [];
  double _delay = 0;

  // Keep the indicator through one attack window, never through a missed
  // pair or a rest. Exact playing at the current rate counts as tracking.
  bool tracking(int index) =>
      index >= start &&
      index <= end &&
      !notes[index].isRest &&
      index >= _previous - 1 &&
      index <= _previous + 1 &&
      (_ratios.length >= 3 ||
          (_ratios.length == 2 && (_ratios.last - _ratios.first).abs() <= .1));

  void reset() {
    _candidate = _lastPitch = null;
    _frames = 0;
    _previous = -1;
    _lastChange = -1000;
    _ratios.clear();
  }

  double? observe({
    required NoteInfo? pitch,
    required int index,
    required double beat,
    required double elapsedMs,
    required double rate,
  }) {
    if (index < start || index > end) return null;
    if (pitch == null ||
        pitch.confidence < .78 ||
        !pitch.cents.isFinite ||
        pitch.cents.abs() > 39 ||
        notes[index].isRest) {
      _frames = 0;
      _candidate = null;
      return null;
    }
    if (_candidate != pitch.midiNote) {
      _candidate = pitch.midiNote;
      _onsetMs = elapsedMs;
      _onsetBeat = beat;
      _frames = 0;
    }
    if (++_frames != 3 || _lastPitch == _candidate) return null;
    _lastPitch = _candidate;
    var at = index;
    if (notes[at].midi != _candidate && at < end) at++;
    final n = notes[at];
    if (at <= _previous ||
        n.isRest ||
        n.tiedFromPrevious ||
        n.midi != _candidate ||
        _writtenMs(n.startBeat, n.startBeat + n.durationBeats) < 230) {
      return null;
    }
    final delta = _onsetBeat - n.startBeat;
    if (delta.abs() > math.min(.72, n.durationBeats * .66)) return null;
    final prior = _previous;
    final elapsed = _onsetMs - _previousMs;
    _previous = at;
    _previousMs = _onsetMs;
    // Re-anchor after silence, a missed attack, repeated pitches or a
    // large timing discrepancy. None of these is evidence of tempo.
    if (prior < start ||
        at != prior + 1 ||
        elapsed < 180 ||
        elapsed > 4000 ||
        notes[prior].midi == n.midi) {
      _delay = delta.clamp(0, .12);
      _ratios.clear();
      return null;
    }
    final ratio = _writtenMs(notes[prior].startBeat, n.startBeat) / elapsed;
    if (!ratio.isFinite || ratio < .73 || ratio > 1.32) {
      _ratios.clear();
      return null;
    }
    _ratios.add(ratio);
    if (_ratios.length > 3) _ratios.removeAt(0);
    if (_ratios.length < 2 || elapsedMs - _lastChange < 340) return null;
    final sorted = [..._ratios]..sort();
    if (sorted.length == 2 && sorted.last - sorted.first > .1) return null;
    final pace = sorted.length == 2
        ? (sorted.first + sorted.last) / 2
        : sorted[1];
    final drift = delta - _delay;
    // Correct phase gently; avoid pumping on individual transients.
    if ((pace - rate).abs() < .021 && drift.abs() < .095) return null;
    final goal = (pace - .14 * drift).clamp(.85, 1.15);
    final next = (rate + ((goal - rate) * .6).clamp(-.045, .045)).clamp(
      .85,
      1.15,
    );
    if ((next - rate).abs() < .012) return null;
    _lastChange = elapsedMs;
    return (next * 1000).round() / 1000;
  }
}
