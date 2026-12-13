import 'cello_constants.dart';

/// Maps any MIDI note to its playable fingerings across all 4 cello strings
/// and all standard cello positions.
class FingerboardMapper {
  /// Returns all possible fingerings for a given MIDI note on the cello.
  static List<CelloFingering> getFingeringsForMidi(int midi) {
    final List<CelloFingering> results = [];

    for (final string in CelloString.values) {
      final semitones = midi - string.openMidi;
      if (semitones < 0 || semitones > 24) {
        continue; // Out of playable range on this string
      }

      if (semitones == 0) {
        results.add(
          CelloFingering(
            string: string,
            position: CelloPosition.open,
            finger: CelloFinger.open,
            semitonesFromNut: 0,
            description: '空弦 (${string.name})',
          ),
        );
        continue;
      }

      for (final pos in CelloPosition.values) {
        if (pos == CelloPosition.open || pos == CelloPosition.thumb) continue;
        final offset = semitones - pos.shiftFromOpen;
        final extended = pos == CelloPosition.first && offset == 4;
        if (offset < 0 || (offset > 3 && !extended)) continue;
        final finger = CelloFinger.values[extended ? 4 : offset + 1];
        results.add(
          CelloFingering(
            string: string,
            position: pos,
            finger: finger,
            semitonesFromNut: semitones,
            description:
                '${pos.shortName} ${extended ? "伸张" : ""}${finger.label}',
          ),
        );
      }
      // Only recommend thumb fingerings reachable in the octave frame.
      if (semitones >= 12 && semitones <= 17) {
        final finger = switch (semitones) {
          12 => CelloFinger.thumb,
          13 || 14 => CelloFinger.first,
          15 || 16 => CelloFinger.second,
          _ => CelloFinger.third,
        };
        results.add(
          CelloFingering(
            string: string,
            position: CelloPosition.thumb,
            finger: finger,
            semitonesFromNut: semitones,
            description: '拇指把位 ${finger.label}',
          ),
        );
      }
    }
    return results;
  }

  static CelloFingering? getRecommendedFingering(
    int midi, {
    CelloPosition? preferredPosition,
    CelloString? preferredString,
  }) {
    final all = getFingeringsForMidi(midi);
    if (preferredPosition != null || preferredString != null) {
      final matching = all.where(
        (f) =>
            (preferredPosition == null || f.position == preferredPosition) &&
            (preferredString == null || f.string == preferredString),
      );
      if (matching.isNotEmpty) return matching.last;
    }
    for (final pos in const [
      CelloPosition.open,
      CelloPosition.first,
      CelloPosition.half,
      CelloPosition.fourth,
      CelloPosition.thumb,
    ]) {
      final candidates = all.where((f) => f.position == pos);
      if (candidates.isNotEmpty) return candidates.last;
    }
    return all.lastOrNull;
  }
}
