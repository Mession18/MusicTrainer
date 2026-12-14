/// Storage names are stable. The original cello profile stays in place.
enum Instrument {
  cello('大提琴', 36, 84, [36, 43, 50, 57]),
  violin('小提琴', 55, 90, [55, 62, 69, 76]),
  viola('中提琴', 48, 86, [48, 55, 62, 69]),
  piano('钢琴', 36, 84, []);

  final String label;
  final int minMidi, maxMidi;
  final List<int> openStrings;
  const Instrument(this.label, this.minMidi, this.maxMidi, this.openStrings);

  bool get isKeyboard => this == piano;
  String get profile => this == cello ? 'practice-v1' : 'studio-$name';
  String get clefLabel => switch (this) {
    violin => '高音谱号',
    viola => '中音谱号',
    piano => '左右手分练',
    cello => '低音谱号',
  };
  String get voice => switch (this) {
    violin => '小提琴独奏',
    viola => '中提琴声部',
    piano => '钢琴',
    cello => '大提琴独奏',
  };

  // Semitones above the open string. These are the course fingerings.
  // Adjacent hand frames can produce the same pitch on different strings.
  static const _first = ['空弦', '低一指', '一指', '低二指', '高二指', '三指', '高三指', '四指'];
  static const _third = ['一指', '高一指', '二指', '低三指', '三指', '低四指', '四指'];
  ({int string, int offset, String finger})? placement(
    int midi, {
    int? preferredString,
    int position = 1,
  }) {
    if (this == cello || isKeyboard || (position != 1 && position != 3)) {
      return null;
    }
    final names = position == 3 ? _third : _first;
    final first = position == 3 ? 5 : 0;
    bool inFrame(int base) =>
        midi - base >= first && midi - base < first + names.length;
    final preferredFits =
        preferredString != null &&
        preferredString >= 0 &&
        preferredString < openStrings.length &&
        inFrame(openStrings[preferredString]);
    if (position == 3 && preferredString != null && !preferredFits) return null;
    final index = preferredFits
        ? preferredString
        : openStrings.lastIndexWhere(inFrame);
    if (index < 0) return null;
    final gap = midi - openStrings[index];
    return (string: index, offset: gap, finger: names[gap - first]);
  }

  String guide(int midi, {int? preferredString, int position = 1}) {
    if (isKeyboard) {
      return switch (midi % 12) {
        1 || 3 || 6 || 8 || 10 => '黑键',
        0 when midi == 60 => '中央 C · 白键',
        0 => '白键 · 两黑键左侧',
        5 => '白键 · 三黑键左侧',
        _ => '白键',
      };
    }
    final p = placement(
      midi,
      preferredString: preferredString,
      position: position,
    );
    if (p == null) return '高把位 · 核对音高';
    final root = const [
      'C',
      'C♯',
      'D',
      'E♭',
      'E',
      'F',
      'F♯',
      'G',
      'A♭',
      'A',
      'B♭',
      'B',
    ][openStrings[p.string] % 12];
    if (position == 3) return '$root 弦 · 三把位 · ${p.finger}';
    return '$root 弦 · ${p.finger}';
  }
}
