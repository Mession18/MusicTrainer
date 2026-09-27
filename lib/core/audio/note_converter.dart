import 'dart:math' as math;

/// Represents pitch accuracy evaluation against a target note.
enum PitchStatus {
  inTune, // Within tolerance (e.g. ±10 cents)
  sharp,  // Pitch is higher than target (+cents)
  flat,   // Pitch is lower than target (-cents)
}

/// Evaluated note information derived from detected frequency.
class NoteInfo {
  final int midiNote;
  final String noteName;
  final String noteNameWithOctave;
  final int octave;
  final double frequency;
  final double targetFrequency;
  final double cents; // Deviation in cents (-50 to +50 typically)
  final PitchStatus status;
  final double confidence; // 0.0 - 1.0

  const NoteInfo({
    required this.midiNote,
    required this.noteName,
    required this.noteNameWithOctave,
    required this.octave,
    required this.frequency,
    required this.targetFrequency,
    required this.cents,
    required this.status,
    required this.confidence,
  });

  bool get isInTune => status == PitchStatus.inTune;

  @override
  String toString() =>
      '$noteNameWithOctave (${frequency.toStringAsFixed(1)}Hz, cents: ${cents > 0 ? "+" : ""}${cents.toStringAsFixed(1)})';
}

/// Utility for converting frequencies to musical notes, calculating cents deviation,
/// and evaluating pitch intonation.
class NoteConverter {
  static const double standardA4 = 440.0;
  static const double inTuneCentsThreshold = 10.0;

  static const List<String> noteNames = [
    'C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'
  ];

  /// Converts a MIDI note number (e.g. 69 for A4, 36 for C2) to its theoretical frequency.
  static double midiToFrequency(int midiNote, {double a4 = standardA4}) {
    return a4 * math.pow(2.0, (midiNote - 69) / 12.0);
  }

  /// Calculates cents difference between detected frequency and target frequency.
  /// Positive value means sharp (too high), negative means flat (too low).
  static double calculateCents(double detectedFrequency, double targetFrequency) {
    if (detectedFrequency <= 0 || targetFrequency <= 0) return 0.0;
    return 1200.0 * (math.log(detectedFrequency / targetFrequency) / math.ln2);
  }

  /// Evaluates detected frequency into a complete [NoteInfo].
  static NoteInfo frequencyToNote(
    double frequency, {
    double a4 = standardA4,
    double toleranceCents = inTuneCentsThreshold,
    double confidence = 1.0,
  }) {
    if (frequency <= 0) {
      return NoteInfo(
        midiNote: 0,
        noteName: '?',
        noteNameWithOctave: '?',
        octave: 0,
        frequency: frequency,
        targetFrequency: 0,
        cents: 0,
        status: PitchStatus.inTune,
        confidence: confidence,
      );
    }

    // MIDI = 69 + 12 * log2(f / 440)
    final double rawMidi = 69.0 + 12.0 * (math.log(frequency / a4) / math.ln2);
    final int nearestMidi = rawMidi.round();

    final int noteIndex = (nearestMidi % 12 + 12) % 12;
    final int octave = (nearestMidi ~/ 12) - 1;
    final String noteName = noteNames[noteIndex];
    final String noteNameWithOctave = '$noteName$octave';

    final double targetFreq = midiToFrequency(nearestMidi, a4: a4);
    final double cents = calculateCents(frequency, targetFreq);

    PitchStatus status;
    if (cents.abs() <= toleranceCents) {
      status = PitchStatus.inTune;
    } else if (cents > toleranceCents) {
      status = PitchStatus.sharp;
    } else {
      status = PitchStatus.flat;
    }

    return NoteInfo(
      midiNote: nearestMidi,
      noteName: noteName,
      noteNameWithOctave: noteNameWithOctave,
      octave: octave,
      frequency: frequency,
      targetFrequency: targetFreq,
      cents: cents,
      status: status,
      confidence: confidence,
    );
  }

  /// Evaluates detected frequency specifically against an EXPECTED target note.
  static NoteInfo evaluateAgainstTarget(
    double detectedFrequency,
    int targetMidiNote, {
    double a4 = standardA4,
    double toleranceCents = inTuneCentsThreshold,
    double confidence = 1.0,
  }) {
    final int noteIndex = (targetMidiNote % 12 + 12) % 12;
    final int octave = (targetMidiNote ~/ 12) - 1;
    final String noteName = noteNames[noteIndex];
    final String noteNameWithOctave = '$noteName$octave';

    final double targetFreq = midiToFrequency(targetMidiNote, a4: a4);
    final double cents = calculateCents(detectedFrequency, targetFreq);

    PitchStatus status;
    if (cents.abs() <= toleranceCents) {
      status = PitchStatus.inTune;
    } else if (cents > toleranceCents) {
      status = PitchStatus.sharp;
    } else {
      status = PitchStatus.flat;
    }

    return NoteInfo(
      midiNote: targetMidiNote,
      noteName: noteName,
      noteNameWithOctave: noteNameWithOctave,
      octave: octave,
      frequency: detectedFrequency,
      targetFrequency: targetFreq,
      cents: cents,
      status: status,
      confidence: confidence,
    );
  }
}
