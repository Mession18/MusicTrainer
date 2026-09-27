import '../audio/note_converter.dart';
import '../cello/cello_constants.dart';
import '../cello/fingerboard_mapper.dart';

enum ScoreClef {
  bass,   // F clef (standard cello)
  tenor,  // C clef (higher positions)
  treble, // G clef (high thumb position)
}

/// Represents an individual note or rest in a score.
class ScoreNote {
  final int id;
  final int midi;
  final String noteName;
  final int octave;
  final double durationBeats; // 1.0 = Quarter note, 0.5 = Eighth note, etc.
  final double startBeat;     // Offset from start of score in beats
  final int measureNumber;
  final bool isRest;
  final String? accidental;   // '#', 'b', null
  final CelloFingering? recommendedFingering;

  // Runtime evaluation fields during practice
  PitchStatus? evaluationStatus;
  double? detectedCents;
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
    this.accidental,
    CelloFingering? fingering,
  }) : recommendedFingering = fingering ?? (isRest ? null : FingerboardMapper.getRecommendedFingering(midi));

  String get displayName => isRest ? '休止' : '$noteName$octave';

  void resetEvaluation() {
    evaluationStatus = null;
    detectedCents = null;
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

  const ScoreMeasure({
    required this.number,
    this.timeSignatureNumerator = 4,
    this.timeSignatureDenominator = 4,
    this.clef = ScoreClef.bass,
    required this.notes,
  });

  double get durationBeats =>
      (timeSignatureNumerator * 4.0) / timeSignatureDenominator;
}

/// Complete score representation.
class MusicalScore {
  final String id;
  final String title;
  final String composer;
  final String keySignature;
  final double tempoBpm;
  final String stageLevel;
  final int difficultyStars;
  final List<String> tags;
  final String teachingFocus;
  final List<ScoreMeasure> measures;
  final List<ScoreNote> allNotes;

  MusicalScore({
    required this.id,
    required this.title,
    required this.composer,
    this.keySignature = 'C',
    this.tempoBpm = 80.0,
    this.stageLevel = '初级进阶',
    this.difficultyStars = 2,
    this.tags = const [],
    this.teachingFocus = '饱满运弓，音准与节奏自检',
    required this.measures,
  }) : allNotes = measures.expand((m) => m.notes).toList();

  int get totalNotesCount => allNotes.where((n) => !n.isRest).length;

  void resetAllEvaluations() {
    for (final note in allNotes) {
      note.resetEvaluation();
    }
  }
}
