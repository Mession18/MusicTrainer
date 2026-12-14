import '../audio/note_converter.dart';
import '../cello/cello_constants.dart';
import '../cello/fingerboard_mapper.dart';
import 'piano_part.dart';
import 'tempo_map.dart';

export 'tempo_map.dart';

enum ScoreClef {
  bass, // F clef (standard cello)
  tenor, // C clef (higher positions)
  treble, // G clef (high thumb position)
}

/// Represents an individual note or rest in a score.
class ScoreNote {
  final int id;
  final int midi;
  final String noteName;
  final int octave;
  final double durationBeats; // 1.0 = Quarter note, 0.5 = Eighth note, etc.
  final double startBeat; // Offset from start of score in beats
  final int measureNumber;
  final bool isRest;

  /// Continues the preceding note at the same pitch, without a new attack.
  final bool tiedFromPrevious;

  /// Zero-based position within an equal-valued group, including rests.
  /// Retain the original triplet constructor for MIDI and existing callers.
  final int? tupletIndex;
  final int tupletSize, tupletNormal;
  int? get tripletIndex => tupletSize == 3 ? tupletIndex : null;
  double get writtenBeats => tupletIndex == null
      ? durationBeats
      : durationBeats * tupletSize / tupletNormal;
  String get tupletLabel => switch (tupletSize) {
    5 => '五连音',
    6 => '六连音',
    7 => '七连音',
    _ => '三连音',
  };
  final ScoreClef clef;
  final String? accidental; // '#', 'b', null
  final CelloFingering? recommendedFingering;

  // Runtime evaluation fields during practice
  PitchStatus? evaluationStatus;
  double? detectedCents;
  // A complete, sufficiently sampled window in timed practice only.
  // Gaps may be weak signals, not actual silence.
  ({double soundFraction, bool late, bool short})? timing;
  // Relative to the note's time window. The centre is an absolute pitch
  // in cents above MIDI 0 so two different target notes can be compared.
  ({
    int segment,
    int leadingMs,
    int trailingMs,
    double centerCents,
    int? stability,
  })?
  soundWindow;
  bool isEvaluated = false;

  ScoreNote({
    required this.id,
    required this.midi,
    required this.noteName,
    required this.octave,
    required this.durationBeats,
    required this.startBeat,
    required this.measureNumber,
    this.isRest = false,
    this.tiedFromPrevious = false,
    int? tripletIndex,
    int? tupletIndex,
    this.tupletSize = 3,
    this.tupletNormal = 2,
    this.clef = ScoreClef.bass,
    String? accidental,
    CelloFingering? fingering,
  }) : tupletIndex = tupletIndex ?? tripletIndex,
       accidental =
           accidental ??
           (noteName.endsWith('#')
               ? '#'
               : noteName.endsWith('b')
               ? 'b'
               : null),
       recommendedFingering =
           fingering ??
           (isRest ? null : FingerboardMapper.getRecommendedFingering(midi));

  String get displayName => isRest ? '休止' : '$noteName$octave';

  void resetEvaluation() {
    evaluationStatus = null;
    detectedCents = null;
    timing = null;
    soundWindow = null;
    isEvaluated = false;
  }
}

/// Represents a musical measure containing notes.
class ScoreMeasure {
  final int number;
  final int timeSignatureNumerator;
  final int timeSignatureDenominator;
  final ScoreClef clef;
  final List<ScoreNote> notes;
  final bool isPickup;

  const ScoreMeasure({
    required this.number,
    this.timeSignatureNumerator = 4,
    this.timeSignatureDenominator = 4,
    this.clef = ScoreClef.bass,
    this.isPickup = false,
    required this.notes,
  });

  double get durationBeats =>
      (timeSignatureNumerator * 4.0) / timeSignatureDenominator;

  // The shared score timeline is measured in quarter notes, even for 6/8.
  double get beatStep => 4.0 / timeSignatureDenominator;
  double get startBeat => notes.isEmpty ? 0 : notes.first.startBeat;
  double get actualDurationBeats => notes.isEmpty
      ? 0
      : notes.last.startBeat + notes.last.durationBeats - startBeat;
  double get pickupOffset => isPickup
      ? (durationBeats - actualDurationBeats).clamp(0.0, durationBeats)
      : 0;

  int beatNumberAt(double absoluteBeat) {
    final local = absoluteBeat - startBeat + pickupOffset;
    return ((local / beatStep + 1e-8).floor() + 1).clamp(
      1,
      timeSignatureNumerator,
    );
  }

  /// Count backwards from the chosen start so that the final gap can
  /// be a fraction of a beat, e.g. an eighth-note pickup in 4/4.
  ({int number, double duration}) countInBefore(double at, int remaining) {
    final local = (at - startBeat + pickupOffset) / beatStep;
    final next = (local - 1e-8).ceil();
    final pulse = next - remaining;
    return (
      number: 1 + pulse % timeSignatureNumerator,
      duration: remaining == 1
          ? (local - pulse).clamp(0.0, 1.0) * beatStep
          : beatStep,
    );
  }

  Iterable<double> get clickBeats sync* {
    final offset = pickupOffset;
    final length = actualDurationBeats;
    for (int i = 0; i < timeSignatureNumerator; i++) {
      final local = i * beatStep - offset;
      if (local >= -1e-8 && local < length - 1e-8) {
        yield startBeat + local.clamp(0.0, length);
      }
    }
  }
}

/// Complete score representation.
class MusicalScore {
  final String id;
  final String title;
  final String composer;
  final String keySignature;
  final double tempoBpm;
  final List<TempoChange> tempoChanges;
  late final TempoMap timeline = TempoMap(tempoBpm, tempoChanges);
  final String stageLevel;
  final int difficultyStars;
  final List<String> tags;
  final String teachingFocus;
  final List<ScoreMeasure> measures;
  final PianoSources pianoSources;
  final List<ScoreNote> allNotes;

  MusicalScore({
    required this.id,
    required this.title,
    required this.composer,
    this.keySignature = 'C',
    this.tempoBpm = 80.0,
    List<TempoChange> tempoChanges = const [],
    this.stageLevel = '初级进阶',
    this.difficultyStars = 2,
    this.tags = const [],
    this.teachingFocus = '饱满运弓，音准与节奏自检',
    required this.measures,
    this.pianoSources = const PianoSources(),
  }) : tempoChanges = List.unmodifiable(tempoChanges),
       allNotes = measures.expand((m) => m.notes).toList();

  /// Start at the first bar with music, retaining its initial rests.
  /// Player settings can still restore the full introduction.
  int? get importStart {
    if (!id.startsWith('import_')) return null;
    final first = allNotes.where((n) => !n.isRest).firstOrNull;
    if (first == null || first.measureNumber == 1) return null;
    return allNotes.indexWhere((n) => n.measureNumber == first.measureNumber);
  }

  int get totalNotesCount => allNotes.where((n) => !n.isRest).length;

  void resetAllEvaluations() {
    for (final note in allNotes) {
      note.resetEvaluation();
    }
  }
}
