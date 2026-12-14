/// A gain change at an absolute quarter-note position. With [ramp] the
/// preceding change and this one are joined by a continuous hairpin.
typedef GainPoint = ({double beat, double gain, bool ramp});

/// Immutable written marks and playback data for a single note. Dynamics
/// carry across bars, but only the printed attack has a [dynamicMark].
class NoteExpression {
  final String? dynamicMark;
  final int? velocity;
  final bool slurFromPrevious, slurToNext, staccato;

  /// 1 crescendo, -1 diminuendo, 0 no wedge.
  final int hairpin;

  /// Resolved envelope clipped to this note, so an excerpt can start
  /// mid-hairpin, or even in the middle of a tied group.
  final List<GainPoint> levels;

  const NoteExpression({
    this.dynamicMark,
    this.velocity,
    this.slurFromPrevious = false,
    this.slurToNext = false,
    this.staccato = false,
    this.hairpin = 0,
    this.levels = const [],
  });

  bool get isNotEmpty =>
      dynamicMark != null ||
      velocity != null ||
      slurFromPrevious ||
      slurToNext ||
      staccato ||
      hairpin != 0 ||
      levels.isNotEmpty;

  NoteExpression shifted(double beats) => beats == 0 || levels.isEmpty
      ? this
      : NoteExpression(
          dynamicMark: dynamicMark,
          velocity: velocity,
          slurFromPrevious: slurFromPrevious,
          slurToNext: slurToNext,
          staccato: staccato,
          hairpin: hairpin,
          levels: List.unmodifiable([
            for (final p in levels)
              (beat: p.beat + beats, gain: p.gain, ramp: p.ramp),
          ]),
        );

  /// Key velocity at onset, e.g. when the same melody is played on piano.
  double attackVelocity(double beat) {
    if (velocity case final v?) return (v / 127).clamp(0.0, 1.0);
    final first = levels.firstOrNull;
    if (first == null || first.beat > beat + 1e-7) return .78;
    return ((first.gain - .25) / 1.16).clamp(.10, 1.0);
  }

  /// Expressive demo only. Limit the dynamic range on phone speakers.
  static double velocityGain(int value) =>
      .25 + 1.16 * value.clamp(0, 127) / 127;
}
