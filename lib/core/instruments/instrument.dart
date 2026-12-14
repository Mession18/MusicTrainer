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

  // First-position suggestions; no implied finger beyond the hand frame.
  // An open string also sounds at the lower string's fourth finger.
  // Keep that choice when the learner taps a specific string on the map.
  ({int string, int offset, String finger})? placement(
    int midi, {
    int? preferredString,
  }) {
    final index =
        preferredString != null &&
            preferredString >= 0 &&
            preferredString < openStrings.length &&
            midi >= openStrings[preferredString] &&
            midi <= openStrings[preferredString] + 7
        ? preferredString
        : openStrings.lastIndexWhere((root) => root <= midi);
    if (index < 0 || this == cello) return null;
    final gap = midi - openStrings[index];
    if (gap > 7) return null;
    return (
      string: index,
      offset: gap,
      finger: const ['空弦', '低一指', '一指', '低二指', '高二指', '三指', '高三指', '四指'][gap],
    );
  }

  String guide(int midi, {int? preferredString}) {
    if (isKeyboard) {
      return switch (midi % 12) {
        1 || 3 || 6 || 8 || 10 => '黑键',
        0 when midi == 60 => '中央 C · 白键',
        0 => '白键 · 两黑键左侧',
        5 => '白键 · 三黑键左侧',
        _ => '白键',
      };
    }
    final p = placement(midi, preferredString: preferredString);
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
    return '$root 弦 · ${p.finger}';
  }
}
