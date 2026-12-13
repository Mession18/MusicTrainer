import '../audio/note_converter.dart';
import 'score_model.dart';

/// Frames arrive about 23 ms apart. Require enough sound to represent the
/// note, reject isolated clicks, and use the median to filter bow transients.
class NoteEvidence {
  final List<double> _cents = [];
  int _stable = 0;
  int? _heldMidi;
  int _released = 0;

  bool add(int midi, double? cents, {required bool wait}) {
    if (wait && _heldMidi == midi) {
      if (cents == null || cents.abs() > 60) {
        if (++_released >= 2) _heldMidi = null;
      } else {
        _released = 0;
      }
      return false;
    }
    _heldMidi = null;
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

  void finish(ScoreNote note, double durationMs, {bool wait = false}) {
    if (note.isRest) return;
    note.resetEvaluation();
    note.isEvaluated = true;
    final requiredFrames = (durationMs * .2 / 23.22).ceil().clamp(2, 4096);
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
  }

  void reset({bool keepHeld = false}) {
    _cents.clear();
    _stable = 0;
    if (!keepHeld) {
      _heldMidi = null;
      _released = 0;
    }
  }
}
