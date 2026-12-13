import '../audio/note_converter.dart';
import 'score_model.dart';

/// Frames arrive about 23 ms apart. Require enough sound to represent the
/// note, reject isolated clicks, and use the median to filter bow transients.
class NoteEvidence {
  // PcmPitchProcessor emits a result (including null) per 1,024 input samples.
  static const _frameMs = 1024 * 1000 / 44100;
  final List<double> _cents = [];
  int _stable = 0;
  int _frames = 0, _voicedRun = 0;
  int? _firstSound;
  int? _heldMidi;
  int _released = 0;

  bool add(int midi, double? cents, {required bool wait}) {
    if (cents != null && !cents.isFinite) cents = null;
    if (wait && _heldMidi == midi) {
      if (cents == null || cents.abs() > 60) {
        if (++_released >= 2) _heldMidi = null;
      } else {
        _released = 0;
      }
      return false;
    }
    _heldMidi = null;
    if (!wait) {
      _frames++;
      _voicedRun = cents == null ? 0 : _voicedRun + 1;
      if (_voicedRun == 3) _firstSound ??= _frames - 3;
    }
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
  }) {
    if (note.isRest) return;
    note.resetEvaluation();
    // A pause/seek can leave enough frames to report a pitch, without a
    // finished note to mark on the staff or use in a transition drill.
    note.isEvaluated = complete;
    final requiredFrames = (durationMs * .2 / _frameMs).ceil().clamp(2, 4096);
    if (_cents.length < (wait ? 7 : requiredFrames)) return;
    final samples = wait ? _cents.sublist(_cents.length - 7) : _cents;
    samples.sort();
    final median =
        (samples[(samples.length - 1) ~/ 2] + samples[samples.length ~/ 2]) / 2;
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
    // Do not infer timing from a paused/seeked note, a short articulation,
    // a truncated frame buffer, or an unusually sparse/bursty input stream.
    final observedMs = _frames * _frameMs;
    final first = _firstSound;
    if (wait ||
        !complete ||
        first == null ||
        _frames > 4096 ||
        durationMs < 500 ||
        (observedMs - durationMs).abs() > durationMs * .15) {
      return;
    }
    final sound = _cents.length / _frames;
    note.timing = (
      soundFraction: sound,
      late: first * _frameMs >= 180 && first >= _frames * .22,
      short: note.durationBeats >= 1.5 && durationMs >= 800 && sound < .65,
    );
  }

  void reset({bool keepHeld = false}) {
    _cents.clear();
    _stable = 0;
    _frames = _voicedRun = 0;
    _firstSound = null;
    if (!keepHeld) {
      _heldMidi = null;
      _released = 0;
    }
  }
}
