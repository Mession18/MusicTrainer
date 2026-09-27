/// Cello strings definition and standard frequencies.
enum CelloString {
  stringIV(name: 'IV (C弦)', openNoteName: 'C2', openMidi: 36, standardFrequency: 65.41),
  stringIII(name: 'III (G弦)', openNoteName: 'G2', openMidi: 43, standardFrequency: 98.00),
  stringII(name: 'II (D弦)', openNoteName: 'D3', openMidi: 50, standardFrequency: 146.83),
  stringI(name: 'I (A弦)', openNoteName: 'A3', openMidi: 57, standardFrequency: 220.00);

  final String name;
  final String openNoteName;
  final int openMidi;
  final double standardFrequency;

  const CelloString({
    required this.name,
    required this.openNoteName,
    required this.openMidi,
    required this.standardFrequency,
  });
}

/// Cello standard positions.
enum CelloPosition {
  open(name: '空弦 (Open)', shortName: '0把位', shiftFromOpen: 0),
  half(name: '半把位 (Half Position)', shortName: '半把位', shiftFromOpen: 1),
  first(name: '第 1 把位 (1st Position)', shortName: '1把位', shiftFromOpen: 2),
  second(name: '第 2 把位 (2nd Position)', shortName: '2把位', shiftFromOpen: 4),
  third(name: '第 3 把位 (3rd Position)', shortName: '3把位', shiftFromOpen: 5),
  fourth(name: '第 4 把位 (4th Position)', shortName: '4把位', shiftFromOpen: 7),
  fifth(name: '第 5 把位 (5th Position)', shortName: '5把位', shiftFromOpen: 9),
  sixth(name: '第 6 把位 (6th Position)', shortName: '6把位', shiftFromOpen: 11),
  seventh(name: '第 7 把位 (7th Position)', shortName: '7把位', shiftFromOpen: 12),
  thumb(name: '拇指把位 (Thumb Position)', shortName: '拇指把位', shiftFromOpen: 12);

  final String name;
  final String shortName;
  final int shiftFromOpen; // Semitones above open string for 1st finger

  const CelloPosition({
    required this.name,
    required this.shortName,
    required this.shiftFromOpen,
  });
}

/// Represents finger used on the cello fingerboard.
enum CelloFinger {
  open(number: 0, label: '0 (空弦)'),
  first(number: 1, label: '1指 (食指)'),
  second(number: 2, label: '2指 (中指)'),
  third(number: 3, label: '3指 (无名指)'),
  fourth(number: 4, label: '4指 (小指)'),
  thumb(number: -1, label: '♮ (拇指)');

  final int number;
  final String label;

  const CelloFinger({
    required this.number,
    required this.label,
  });
}

/// Detailed fingering position recommendation for a specific note on the cello.
class CelloFingering {
  final CelloString string;
  final CelloPosition position;
  final CelloFinger finger;
  final int semitonesFromNut;
  final String description;

  const CelloFingering({
    required this.string,
    required this.position,
    required this.finger,
    required this.semitonesFromNut,
    required this.description,
  });

  @override
  String toString() => '${string.name} - ${position.shortName} - ${finger.label}';
}
