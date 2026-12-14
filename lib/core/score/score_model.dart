import '../audio/note_converter.dart';
import '../cello/cello_constants.dart';
import '../cello/fingerboard_mapper.dart';
import '../instruments/instrument.dart';
import 'note_expression.dart';
import 'piano_part.dart';
import 'tempo_map.dart';

export 'note_expression.dart';
export 'tempo_map.dart';

/// Reserve 100% for an exact match, even on a 200+ note score.
int performancePercent(int hits, int total) {
  if (total <= 0) return 0;
  return hits == total ? 100 : (100 * hits / total).round().clamp(0, 99);
}

enum ScoreClef {
  bass, // F clef (standard cello)
  tenor, // C clef (higher positions)
  treble, // G clef (high thumb position)
  alto, // C clef (middle C on the third line)
}

/// Instrument limits for the selected melody, not the accompaniment.
class ScoreRange {
  final int minMidi, maxMidi;
  final ScoreClef defaultClef;

  ScoreRange(this.minMidi, this.maxMidi, this.defaultClef) {
    if (minMidi < 0 || maxMidi > 127 || minMidi > maxMidi) {
      throw const FormatException('练习音域设置无效。');
    }
  }

  String _name(int midi) =>
      '${NoteConverter.noteNames[midi % 12]}${midi ~/ 12 - 1}';
  String get label => '${_name(minMidi)}–${_name(maxMidi)}';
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
  final NoteExpression expression;

  /// Zero-based position within the bracket, including rests. The number
  /// of printed notes may differ from the numerator in mixed-value groups.
  /// Retain the original triplet constructor for MIDI and existing callers.
  final int? tupletIndex;
  final int tupletSize, tupletNormal, tupletCount;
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
  // Optional lesson instructions. The same pitch can use a different
  // string or finger at a different place in the phrase.
  final int? studioString, pianoFinger;
  final int studioPosition;

  bool isStoppedOn(Instrument kind) =>
      !isRest &&
      (kind
                  .placement(
                    midi,
                    preferredString: studioString,
                    position: studioPosition,
                  )
                  ?.offset ??
              0) >
          0;

  bool shiftsTo(ScoreNote next, Instrument kind) =>
      studioPosition != next.studioPosition &&
      isStoppedOn(kind) &&
      next.isStoppedOn(kind);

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
    this.studioString,
    this.studioPosition = 1,
    this.pianoFinger,
    this.tiedFromPrevious = false,
    this.expression = const NoteExpression(),
    bool celloFingering = true,
    int? tripletIndex,
    int? tupletIndex,
    this.tupletSize = 3,
    this.tupletNormal = 2,
    int? tupletCount,
    this.clef = ScoreClef.bass,
    String? accidental,
    CelloFingering? fingering,
  }) : tupletIndex = tupletIndex ?? tripletIndex,
       tupletCount = tupletCount ?? tupletSize,
       accidental =
           accidental ??
           (noteName.endsWith('#')
               ? '#'
               : noteName.endsWith('b')
               ? 'b'
               : null),
       recommendedFingering = isRest || !celloFingering
           ? null
           : fingering ?? FingerboardMapper.getRecommendedFingering(midi);

  /// Retain the original notation, but never copy a live evaluation.
  ScoreNote copyForScore({
    NoteExpression? expression,
    int? id,
    int? measureNumber,
    double? startBeat,
    int? tupletCount,
    bool celloFingering = true,
    ScoreClef? clef,
  }) => ScoreNote(
    id: id ?? this.id,
    midi: midi,
    noteName: noteName,
    octave: octave,
    durationBeats: durationBeats,
    startBeat: startBeat ?? this.startBeat,
    measureNumber: measureNumber ?? this.measureNumber,
    isRest: isRest,
    tiedFromPrevious: tiedFromPrevious,
    expression: expression ?? this.expression,
    tupletIndex: tupletIndex,
    tupletSize: tupletSize,
    tupletNormal: tupletNormal,
    tupletCount: tupletCount ?? this.tupletCount,
    clef: clef ?? this.clef,
    accidental: accidental,
    fingering: recommendedFingering,
    studioString: studioString,
    studioPosition: studioPosition,
    pianoFinger: pianoFinger,
    celloFingering: celloFingering,
  );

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
  final Instrument instrument;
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
  late final bool hasExpression = allNotes.any((n) => n.expression.isNotEmpty);
  late final bool hasWrittenSlurs = allNotes.any(
    (n) => n.expression.slurToNext,
  );

  MusicalScore({
    required this.id,
    required this.title,
    this.instrument = Instrument.cello,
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
