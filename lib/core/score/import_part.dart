import 'score_model.dart';

/// An entry on the file preview. Keep invalid staves visible so users
/// understand why e.g. a piano accompaniment isn't available for grading.
class ImportPart {
  final String key;
  final String label;
  final MusicalScore? score;
  final String? error;
  final String? notice;
  const ImportPart(this.key, this.label, MusicalScore this.score, {this.notice})
    : error = null;
  const ImportPart.unsupported(this.label, String this.error)
    : key = '',
      score = null,
      notice = null;
}

String? signatureName(int fifths, bool minor) {
  if (fifths < -7 || fifths > 7) return null;
  const major = [
    'Cb',
    'Gb',
    'Db',
    'Ab',
    'Eb',
    'Bb',
    'F',
    'C',
    'G',
    'D',
    'A',
    'E',
    'B',
    'F#',
    'C#',
  ];
  const minors = [
    'Ab',
    'Eb',
    'Bb',
    'F',
    'C',
    'G',
    'D',
    'A',
    'E',
    'B',
    'F#',
    'C#',
    'G#',
    'D#',
    'A#',
  ];
  return minor ? '${minors[fifths + 7]} minor' : '${major[fifths + 7]} Major';
}
