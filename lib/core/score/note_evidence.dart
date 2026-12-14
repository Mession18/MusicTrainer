import '../audio/note_converter.dart';
import 'score_model.dart';

/// Frames arrive about 23 ms apart. Require enough sound to represent the
/// note, reject isolated clicks, and use the median to filter bow transients.
class NoteEvidence {
  // PcmPitchProcessor emits a result (including null) per 1,024 input samples.
  static const _frameMs = 1024 * 1000 / 44100;
  final List<double> _cents = [];
  // Discard the ordered observations with each note. Keep only acoustic
  // summaries on the score, never the recording or a history of frames.
  final List<double?> _timeline = [];
  // Resetting the note clears frames, but pauses and seeks also break the
  // continuity of adjacent windows, even when the same note is restarted.
  int _segment = 0;
  int _stable = 0;
  int? _heldMidi;
  int _released = 0;

  // Advancing through a written rest does not establish that a held
  // pitch was released. Listen for the break, without grading the rest.
  void observeRest(int? midi) {
    if (_heldMidi != null) _release(midi != _heldMidi);
  }

  void _release(bool away) {
    if (away) {
      if (++_released >= 2) _heldMidi = null;
    } else {
      _released = 0;
    }
  }

  bool holds(int midi) => _heldMidi == midi;

  bool add(int midi, double? cents, {required bool wait}) {
    if (cents != null && !cents.isFinite) cents = null;
    if (wait && _heldMidi == midi) {
      _release(cents == null || cents.abs() > 60);
      return false;
    }
    _heldMidi = null;
    // One extra frame is a sentinel for a truncated window.
    if (!wait && _timeline.length <= 4096) _timeline.add(cents);
    if (cents == null) {
      _stable = 0;
      return false;
    }
    if (wait && _cents.length == 7) _cents.removeAt(0);
    if (_cents.length < 4096) _cents.add(cents);
    _stable = cents.abs() <= 10 ? _stable + 1 : 0;
    if (wait && _stable >= 7) {
      _heldMidi = midi;
      _released = 0;
      return true;
    }
    return false;
  }

  bool get waitingForRelease => _heldMidi != null;

  void finish(
    ScoreNote note,
    double durationMs, {
    bool wait = false,
    bool complete = true,
    bool keyboard = false,
  }) {
    if (!complete) _segment++;
    if (note.isRest) return;
    note.resetEvaluation();
    // A pause/seek can leave enough frames to report a pitch, without a
    // finished note to mark on the staff or use in a transition drill.
    note.isEvaluated = complete;
    final requiredFrames = (durationMs * .2 / _frameMs).ceil().clamp(2, 4096);
    // A piano key can decay well before the end of a long written note.
    final minimum = keyboard ? requiredFrames.clamp(3, 6) : requiredFrames;
    if (_cents.length < (wait ? 7 : minimum)) return;
    final samples = wait ? _cents.sublist(_cents.length - 7) : _cents;
    final median = _median(samples);
    if (complete && !wait) _measureSound(note, durationMs, median, keyboard);
    final correct = samples.where((x) => x.abs() <= 10).length;
    if ((!wait || _stable >= 7) &&
        median.abs() <= 10 &&
        correct >= samples.length * .5) {
      note.evaluationStatus = PitchStatus.inTune;
      note.detectedCents = median;
    } else {
      // Oscillation spanning both sides isn't evidence of a directional bias.
      if (median.abs() <= 10) return;
      note.evaluationStatus = median > 0 ? PitchStatus.sharp : PitchStatus.flat;
      note.detectedCents = median;
    }
  }

  static double _median(List<double> samples) {
    samples.sort();
    return (samples[(samples.length - 1) ~/ 2] + samples[samples.length ~/ 2]) /
        2;
  }

  void _measureSound(
    ScoreNote note,
    double durationMs,
    double median,
    bool keyboard,
  ) {
    final frames = _timeline.length;
    final observedMs = frames * _frameMs;
    if (frames > 4096 ||
        durationMs < 500 ||
        (observedMs - durationMs).abs() > durationMs * .15 ||
        (!keyboard && _cents.length < frames * .4)) {
      return;
    }

    // A ringing preceding note delays the arrival of the new pitch, but
    // does not mean there was a gap. Compare with this note's own centre,
    // so a consistently sharp or flat pitch can still arrive on time.
    int? first, onset;
    int last = 0, run = 0, near = 0, supported = 0, nearCount = 0;
    for (var i = 0; i < frames; i++) {
      final cents = _timeline[i];
      run = cents == null ? 0 : run + 1;
      near = cents != null && (cents - median).abs() <= 60 ? near + 1 : 0;
      if (near > 0) nearCount++;
      if (run >= 3) {
        first ??= i - 2;
        last = i + 1;
        supported += run == 3 ? 3 : 1;
      }
      if (near == 3) onset ??= i - 2;
    }
    // Scattered detections cannot distinguish weak playing from dropouts.
    if (first == null || onset == null || supported < (last - first) * .8) {
      return;
    }
    final sound = supported / frames;
    if ((keyboard ? supported < 5 : sound < .4) || nearCount < supported * .6) {
      return;
    }
    // A printed staccato asks for space, even on a written half note.
    final long =
        !keyboard && note.durationBeats >= 1.5 && !note.expression.staccato;
    note.soundWindow = (
      segment: _segment,
      leadingMs: (first * _frameMs).round(),
      trailingMs: ((frames - last) * _frameMs).round(),
      centerCents: note.midi * 100 + median,
      stability:
          long &&
              durationMs >= 1000 &&
              sound >= .7 &&
              (last - onset) >= frames * .7
          ? _stability(onset, last)
          : null,
    );
    if (note.tiedFromPrevious) return;
    note.timing = (
      soundFraction: sound,
      late: onset * _frameMs >= 180 && onset >= frames * .22,
      short: long && durationMs >= 800 && sound < .65,
    );
  }

  int? _stability(int first, int last) {
    // Omit attack and release. A steady off-pitch note is still steady.
    final trim = ((last - first) * .15).round();
    final body = _timeline
        .getRange(first + trim, last - trim)
        .whereType<double>()
        .toList();
    if (body.length < 20) return null;
    final center = _median(body);
    // Large jumps can be octave errors or multiple sources.
    if (body.where((x) => (x - center).abs() > 80).length > body.length * .2) {
      return null;
    }
    final close = body.where((x) => (x - center).abs() <= 15).length;
    return (100 * close / body.length).round();
  }

  void reset({bool keepHeld = false}) {
    _cents.clear();
    _timeline.clear();
    _stable = 0;
    if (!keepHeld) {
      _heldMidi = null;
      _released = 0;
    }
  }
}
