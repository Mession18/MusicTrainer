import 'cello_constants.dart';

/// Maps any MIDI note to its playable fingerings across all 4 cello strings
/// and all standard cello positions.
class FingerboardMapper {
  /// Returns all possible fingerings for a given MIDI note on the cello.
  static List<CelloFingering> getFingeringsForMidi(int midi) {
    final List<CelloFingering> results = [];

    for (final string in CelloString.values) {
      final semitones = midi - string.openMidi;
      if (semitones < 0 || semitones > 24) continue; // Out of playable range on this string

      if (semitones == 0) {
        results.add(CelloFingering(
          string: string,
          position: CelloPosition.open,
          finger: CelloFinger.open,
          semitonesFromNut: 0,
          description: '空弦 (${string.name})',
        ));
        continue;
      }

      // Check standard positions
      // In 1st position (shift = 2):
      // 1st finger: +2, 2nd finger: +3/4, 3rd finger: +5, 4th finger: +5/6
      // Half position (shift = 1):
      // 1st finger: +1, 2nd finger: +2, 3rd finger: +3, 4th finger: +4
      if (semitones >= 1 && semitones <= 4) {
        final fingerNum = semitones; // In half position
        results.add(CelloFingering(
          string: string,
          position: CelloPosition.half,
          finger: _fingerFromNumber(fingerNum),
          semitonesFromNut: semitones,
          description: '半把位 ${_fingerLabel(fingerNum)}',
        ));
      }

      if (semitones >= 2 && semitones <= 6) {
        // 1st position normal/extended
        final fingerNum = semitones - 1; // 2->1, 3/4->2, 5->3, 6->4
        final clamped = fingerNum.clamp(1, 4);
        results.add(CelloFingering(
          string: string,
          position: CelloPosition.first,
          finger: _fingerFromNumber(clamped),
          semitonesFromNut: semitones,
          description: '第1把位 ${_fingerLabel(clamped)}',
        ));
      }

      if (semitones >= 4 && semitones <= 8) {
        final fingerNum = (semitones - 3).clamp(1, 4);
        results.add(CelloFingering(
          string: string,
          position: CelloPosition.second,
          finger: _fingerFromNumber(fingerNum),
          semitonesFromNut: semitones,
          description: '第2把位 ${_fingerLabel(fingerNum)}',
        ));
      }

      if (semitones >= 5 && semitones <= 9) {
        final fingerNum = (semitones - 4).clamp(1, 4);
        results.add(CelloFingering(
          string: string,
          position: CelloPosition.third,
          finger: _fingerFromNumber(fingerNum),
          semitonesFromNut: semitones,
          description: '第3把位 ${_fingerLabel(fingerNum)}',
        ));
      }

      if (semitones >= 7 && semitones <= 11) {
        // 4th position - very important landmark position
        final fingerNum = (semitones - 6).clamp(1, 4);
        results.add(CelloFingering(
          string: string,
          position: CelloPosition.fourth,
          finger: _fingerFromNumber(fingerNum),
          semitonesFromNut: semitones,
          description: '第4把位 ${_fingerLabel(fingerNum)} (大把位标杆)',
        ));
      }

      if (semitones >= 12) {
        // Thumb position range
        final fingerNum = semitones - 12;
        CelloFinger finger;
        if (fingerNum == 0) {
          finger = CelloFinger.thumb;
        } else if (fingerNum <= 3) {
          finger = _fingerFromNumber(fingerNum);
        } else {
          finger = CelloFinger.third;
        }

        results.add(CelloFingering(
          string: string,
          position: CelloPosition.thumb,
          finger: finger,
          semitonesFromNut: semitones,
          description: '拇指把位 ${finger.label}',
        ));
      }
    }

    return results;
  }

  /// Primary recommended fingering for typical student cello practice
  static CelloFingering? getRecommendedFingering(int midi) {
    final all = getFingeringsForMidi(midi);
    if (all.isEmpty) return null;

    // Prefer open string if available
    for (final f in all) {
      if (f.position == CelloPosition.open) return f;
    }
    // Then prefer 1st position
    for (final f in all) {
      if (f.position == CelloPosition.first) return f;
    }
    // Then 4th position
    for (final f in all) {
      if (f.position == CelloPosition.fourth) return f;
    }
    return all.first;
  }

  static CelloFinger _fingerFromNumber(int num) {
    switch (num) {
      case 0: return CelloFinger.open;
      case 1: return CelloFinger.first;
      case 2: return CelloFinger.second;
      case 3: return CelloFinger.third;
      case 4: return CelloFinger.fourth;
      default: return CelloFinger.first;
    }
  }

  static String _fingerLabel(int num) {
    switch (num) {
      case 0: return '0指(空弦)';
      case 1: return '1指';
      case 2: return '2指';
      case 3: return '3指';
      case 4: return '4指';
      default: return '$num指';
    }
  }
}
