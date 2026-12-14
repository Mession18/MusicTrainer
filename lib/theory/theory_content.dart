import 'theory_rhythm.dart';
import 'theory_advanced.dart';

/// Use spoken names in labels. The staff itself uses vector symbols, so
/// the exercise remains readable on devices lacking music glyphs.
String spoken(String source) => source.replaceAllMapped(
  RegExp(r'([A-G])([♭♯])'),
  (m) => (m[2] == '♯' ? '升' : '降') + m[1]!,
);

enum TheoryKind {
  staff,
  choose,
  rhythm,
  interval,
  scale,
  chord,
  harmony,
  dictation,
}

enum ReadingClef {
  treble('高音谱号', 34), // B4
  alto('中音谱号', 28), // C4
  bass('低音谱号', 22); // D3

  final String label;
  final int middle;
  const ReadingClef(this.label, this.middle);
}

String pitchLabel(int midi, {bool flat = false}) {
  const up = ['C', 'C♯', 'D', 'D♯', 'E', 'F', 'F♯', 'G', 'G♯', 'A', 'A♯', 'B'];
  const down = [
    'C',
    'D♭',
    'D',
    'E♭',
    'E',
    'F',
    'G♭',
    'G',
    'A♭',
    'A',
    'B♭',
    'B',
  ];
  return '${(flat ? down : up)[midi % 12]}${midi ~/ 12 - 1}';
}

int staffStep(int midi, {bool flat = false}) =>
    7 * (midi ~/ 12 - 1) + 'CDEFGAB'.indexOf(pitchLabel(midi, flat: flat)[0]);

class TheoryQuestion {
  final String id, prompt, why;
  final TheoryKind kind;
  // First option is the answer. The quiz shuffles a private copy.
  final List<String> choices;
  final List<int> pitches;
  final ReadingClef clef;
  final bool flat;
  final int? gap;
  final RhythmPattern? rhythm;
  const TheoryQuestion(
    this.id,
    this.kind,
    this.prompt,
    this.why, {
    this.choices = const [],
    this.pitches = const [],
    this.clef = ReadingClef.treble,
    this.flat = false,
    this.gap,
    this.rhythm,
  });

  bool get listening => switch (kind) {
    TheoryKind.interval ||
    TheoryKind.chord ||
    TheoryKind.harmony ||
    TheoryKind.dictation => true,
    _ => false,
  };
  String label(int midi) => pitchLabel(midi, flat: flat);
}

class TheoryLesson {
  final String id, title, guide;
  final List<TheoryQuestion> questions;
  const TheoryLesson(this.id, this.title, this.guide, this.questions);
}

class TheoryStage {
  final int number;
  final String title;
  final List<TheoryLesson> lessons;
  const TheoryStage(this.number, this.title, this.lessons);
  Iterable<TheoryQuestion> get questions => lessons.expand((l) => l.questions);
}

TheoryQuestion _read(
  String id,
  ReadingClef clef,
  int note,
  String why,
  List<int> alt, {
  bool flat = false,
}) => TheoryQuestion(
  id,
  TheoryKind.staff,
  '读出这个音的音名和八度',
  why,
  clef: clef,
  flat: flat,
  pitches: [note],
  choices: [
    for (final n in [note, ...alt]) pitchLabel(n, flat: flat),
  ],
);

TheoryQuestion _pick(
  String id,
  String prompt,
  String why,
  List<String> choices,
) => TheoryQuestion(id, TheoryKind.choose, prompt, why, choices: choices);

TheoryQuestion _hear(
  String id,
  int a,
  int b,
  List<String> choices,
  String why, {
  bool direction = false,
}) => TheoryQuestion(
  id,
  TheoryKind.interval,
  direction ? '后一个音比前一个音怎样？' : '这两个音相隔什么音程？',
  why,
  choices: choices,
  pitches: [a, b],
);

TheoryQuestion _scale(
  String id,
  String key,
  List<int> notes,
  int gap,
  List<String> alternatives,
  String why, {
  bool flat = false,
}) => TheoryQuestion(
  id,
  TheoryKind.scale,
  '补全 $key 音阶',
  why,
  pitches: notes,
  gap: gap,
  flat: flat,
  choices: [
    pitchLabel(notes[gap], flat: flat),
    ...alternatives,
  ],
);

TheoryQuestion _chord(
  String id,
  List<int> notes,
  String name,
  String why, {
  bool flat = false,
}) => TheoryQuestion(
  id,
  TheoryKind.chord,
  '听三个音同时响起，判断和弦类型',
  why,
  pitches: notes,
  flat: flat,
  choices: [
    name,
    ...['大三和弦', '小三和弦', '减三和弦', '增三和弦'].where((v) => v != name),
  ],
);

TheoryQuestion _dictate(String id, List<int> notes, String why) =>
    TheoryQuestion(
      id,
      TheoryKind.dictation,
      '听两小节，用琴键写下 8 个音',
      why,
      pitches: notes,
    );

TheoryQuestion _tap(String id, String name, String why, RhythmPattern rhythm) =>
    TheoryQuestion(id, TheoryKind.rhythm, name, why, rhythm: rhythm);

const _g = ReadingClef.treble, _c = ReadingClef.alto, _f = ReadingClef.bass;
final theoryStages = <TheoryStage>[
  TheoryStage(1, '音名与五线谱', [
    TheoryLesson(
      'anchors',
      '从三个谱号找到基准音',
      '五条线从下往上数。高音谱号圈住第二线 G4，低音谱号两点夹住第四线 F3，中音谱号的凹口对准第三线 C4。C4 是中央 C，每到下一个 C，八度数字加一。',
      [
        _read('g4', _g, 67, '高音谱号圈住的第二线是 G4。', [65, 69, 55]),
        _read('f3', _f, 53, '低音谱号的两点分列第四线上下，这条线上是 F3。', [52, 55, 65]),
        _read('c4', _c, 60, '中音谱号的凹口正对第三线，这里是中央 C。', [48, 59, 62]),
        _read('low-c', _g, 60, '高音谱表下加一线是中央 C。', [62, 59, 72]),
        _read('high-c', _f, 60, '低音谱表上加一线也是中央 C。', [48, 57, 59]),
      ],
    ),
    TheoryLesson(
      'steps',
      '沿着线与间读音名',
      'C、D、E、F、G、A、B 循环排列。从一条线到紧邻的间，音名走一步。相邻两条线之间隔着一个音名。超出五线时，短短的加线延续相同规则。',
      [
        _read('e4', _g, 64, '从第二线 G4 向下走两步，经过 F4 到第一线 E4。', [62, 65, 67]),
        _read('b4', _g, 71, '从第二线 G4 向上到第二间 A4，再到第三线 B4。', [69, 72, 59]),
        _read('d3', _f, 50, '低音谱表第四线是 F3，向下一条线至 D3。', [48, 52, 53]),
        _read('a2', _f, 45, '第一线是 G2，第一间是紧邻的 A2。', [43, 47, 57]),
        _read('d4', _c, 62, '从中音谱表的 C4 向上一步，第三间是 D4。', [60, 64, 50]),
        _read('a3', _c, 57, '中音谱表第三线下方依次是 B3 和 A3。', [55, 59, 69]),
      ],
    ),
    TheoryLesson(
      'alter',
      '听清升号与降号',
      '升号像井字，升高一个半音。降号像小写 b，降低一个半音。先按线和间读音名，再看它左边的记号。变音不挪动符头。还原号撤销相应的升降。',
      [
        _read('sharp-f4', _g, 66, '第一间是 F4，左边的升号把它变成 F♯4。', [65, 67, 68]),
        _read('flat-b4', _g, 70, '第三线 B4 降低半音成为 B♭4。', [
          71,
          69,
          72,
        ], flat: true),
        _read('sharp-c3', _f, 49, '低音谱表第二间的 C3 升高半音。', [48, 50, 61]),
        _read('flat-e3', _f, 51, '低音谱表第三间是 E3，降低半音得到 E♭3。', [
          52,
          50,
          53,
        ], flat: true),
        _read('flat-b3', _c, 58, '中音谱表第二间是 B3，降号令它降半音。', [
          59,
          57,
          60,
        ], flat: true),
        _pick(
          'natural',
          '同一小节中刚奏过 F♯4，下一个 F4 前有还原号。应奏哪个音？',
          '还原号取消升号，回到自然音 F4。',
          ['F4', 'F♯4', 'F♭4', 'G4'],
        ),
      ],
    ),
  ]),
  TheoryStage(2, '时值与节拍', [
    TheoryLesson(
      'meter',
      '数清一小节有几拍',
      '拍号的下方数字指定记谱单位，上方数字给出每小节的单位数。以四分音符为一拍，二分音符占两拍，八分音符占半拍。6/8 常把每三个八分音符组成一个大拍。',
      [
        _pick('four', '4/4 拍中一个全音符占几拍？', '四个四分音符合为一个全音符。', [
          '4 拍',
          '2 拍',
          '1 拍',
          '8 拍',
        ]),
        _pick('three', '3/4 拍里写了一个二分音符，余下的时值可放几个八分音符？', '还剩一拍，可平分为两个八分音符。', [
          '2 个',
          '1 个',
          '3 个',
          '4 个',
        ]),
        _pick('six', '6/8 拍一小节由几个八分音符的时值组成？', '下方的 8 指八分音符，上方的 6 表示有六个。', [
          '6 个',
          '8 个',
          '3 个',
          '2 个',
        ]),
        _pick('cut', '2/2 拍的一拍相当于几个四分音符？', '下方的 2 代表二分音符，等于两个四分音符。', [
          '2 个',
          '4 个',
          '1 个',
          '半个',
        ]),
      ],
    ),
    TheoryLesson(
      'rests',
      '留出休止，拉足附点',
      '休止占时间，心里继续数拍。附点使原时值增加一半。把一拍分成两格，附点四分音符就占三格，接一个八分音符正好两拍。',
      [
        _pick('dot', '四分音符为一拍时，附点四分音符要保持多久？', '一拍加半拍，合计一拍半。', [
          '1.5 拍',
          '2 拍',
          '0.5 拍',
          '3 拍',
        ]),
        _pick('dot-half', '3/4 拍里，哪个音符可以占满一小节？', '二分音符的两拍再加一拍。', [
          '附点二分音符',
          '二分音符',
          '四分音符',
          '全音符',
        ]),
        _pick('wait', '4/4 拍中，第一拍奏四分音符，然后四分休止。下一个音从哪里起？', '第二拍休止，第三拍才重新发音。', [
          '第三拍',
          '第二拍',
          '第四拍',
          '第一拍后半拍',
        ]),
        _pick('dot-eight', '附点八分音符等于几个十六分音符？', '八分音符等于两个十六分音符，附点再增加一个。', [
          '3 个',
          '1 个',
          '2 个',
          '4 个',
        ]),
      ],
    ),
    TheoryLesson(
      'tap',
      '跟节拍敲出两小节',
      '每格是一个八分音符，深色格点一下，延音和休止都不点。示范中的木鱼是拍点，钢琴提示落指。练习时只听木鱼，先等一小节预备，再用手指点拍。',
      [
        _tap(
          'pulse',
          '四拍子 · 每拍点一次',
          '一个音占两格，点下去后等一格。',
          const RhythmPattern(4, 'x-x-x-x-x-x-x-x-'),
        ),
        _tap(
          'rest',
          '三拍子 · 第二拍休止',
          '每小节的第二拍先停住，下一声木鱼响时再敲。',
          const RhythmPattern(3, 'x-..x-x-..x-'),
        ),
        _tap(
          'dotted',
          '四拍子 · 附点接短音',
          '每小节第一音占三格，第二音落在第二拍后半拍。',
          const RhythmPattern(4, 'x--xx-x-x--xx-..'),
        ),
        _tap(
          'offbeat',
          '四拍子 · 弱拍进入',
          '每小节第一声木鱼后等半拍，注意保持均匀。',
          const RhythmPattern(4, '.xx-x-xx.xx-xx..'),
        ),
      ],
    ),
  ]),
  TheoryStage(3, '音程、音阶与调号', [
    TheoryLesson(
      'height',
      '高低、全音与半音',
      '先听旋律上行还是下行。钢琴上相邻两个琴键之间是半音，包括黑键。两个半音组成全音。E 到 F、B 到 C 的相邻白键之间都是半音。',
      [
        _hear('up', 60, 67, ['更高', '更低', '一样高'], 'C4 上行到 G4。', direction: true),
        _hear(
          'down',
          69,
          62,
          ['更低', '更高', '一样高'],
          'A4 下行到 D4。',
          direction: true,
        ),
        _hear('same', 65, 65, ['一样高', '更低', '更高'], '两次都是 F4。', direction: true),
        _hear('half', 64, 65, ['半音', '全音', '同音'], 'E4 与 F4 相邻，中间没有黑键。'),
        _hear('whole', 60, 62, ['全音', '半音', '同音'], 'C4 和 D4 中间隔着一个黑键。'),
      ],
    ),
    TheoryLesson(
      'interval',
      '听辨音程的距离',
      '数音名时两端都算。C 到 E 包含 C、D、E，是三度。小三度相隔三个半音，大三度相隔四个。纯四度、纯五度、纯八度分别相隔 5、7、12 个半音。',
      [
        _hear('minor3', 62, 65, ['小三度', '大三度', '纯四度', '纯五度'], 'D4 到 F4 是三个半音。'),
        _hear('major3', 60, 64, ['大三度', '小三度', '纯四度', '纯五度'], 'C4 到 E4 是四个半音。'),
        _hear('fourth', 67, 72, ['纯四度', '纯五度', '大三度', '纯八度'], 'G4 到 C5 是五个半音。'),
        _hear('fifth', 62, 69, [
          '纯五度',
          '纯四度',
          '大三度',
          '纯八度',
        ], 'D4 到 A4 是七个半音，像相邻的两根大提琴弦。'),
        _hear('octave', 60, 72, ['纯八度', '纯四度', '纯五度', '大三度'], '两个 C 相隔十二个半音。'),
        _hear('down3', 69, 65, [
          '大三度',
          '小三度',
          '纯四度',
          '纯五度',
        ], 'A4 下行到 F4，相隔四个半音。'),
      ],
    ),
    TheoryLesson(
      'scales',
      '从调号补全音阶',
      '大调音阶从主音起依次走全、全、半、全、全、全、半。调号统一标明需要改变的音。G 大调升 F，D 大调升 F 和 C，F 大调降 B。这里将升降号写在各音前。',
      [
        _scale(
          'c-major',
          'C 大调',
          [60, 62, 64, 65, 67, 69, 71, 72],
          3,
          ['F♯4', 'E4', 'G4'],
          'E4 上方半音是 F4。',
        ),
        _scale(
          'g-major',
          'G 大调',
          [67, 69, 71, 72, 74, 76, 78, 79],
          6,
          ['F5', 'G5', 'E5'],
          '第七级距离主音 G5 只有半音，需要 F♯5。',
        ),
        _scale(
          'd-major',
          'D 大调',
          [62, 64, 66, 67, 69, 71, 73, 74],
          2,
          ['F4', 'G4', 'E4'],
          '从 E4 上行全音到 F♯4，上行半音才到 G4。',
        ),
        _scale(
          'f-major',
          'F 大调',
          [65, 67, 69, 70, 72, 74, 76, 77],
          3,
          ['B4', 'A4', 'C5'],
          '从 A4 上行半音是 B♭4。',
          flat: true,
        ),
        _pick('key-one', '大调的调号只有一个升号，主音是什么？', '升号在 F 上，F♯ 上行半音到主音 G。', [
          'G',
          'D',
          'F',
          'C',
        ]),
        _pick('key-two', 'D 大调调号有哪两个升音？', '第三和第七级分别是 F♯、C♯。', [
          'F♯ 和 C♯',
          'F♯ 和 G♯',
          'C♯ 和 G♯',
          'B♭ 和 E♭',
        ]),
      ],
    ),
  ]),
  TheoryStage(4, '和声与短句听写', [
    TheoryLesson(
      'triads',
      '听三和弦的色彩',
      '原位三和弦由两个三度叠成。从低到高，大三和弦先大三度再小三度，小三和弦先小再大。减三和弦叠两个小三度，增三和弦叠两个大三度。先听齐奏，再拆开听。',
      [
        _chord('c-chord', [60, 64, 67], '大三和弦', 'C、E、G 从下往上相隔 4、3 个半音。'),
        _chord('a-chord', [57, 60, 64], '小三和弦', 'A、C、E 从下往上相隔 3、4 个半音。'),
        _chord('b-chord', [59, 62, 65], '减三和弦', 'B、D、F 叠了两个小三度。'),
        _chord('aug', [60, 64, 68], '增三和弦', 'C、E、G♯ 叠了两个大三度。'),
        _chord('g-chord', [55, 59, 62], '大三和弦', 'G、B、D 先大三度再小三度。'),
        _chord(
          'c-minor',
          [60, 63, 67],
          '小三和弦',
          '从 C 大三和弦把 E 降半音，得到 C、E♭、G。',
          flat: true,
        ),
      ],
    ),
    TheoryLesson(
      'cadence',
      '辨认主、下属与属和弦',
      '在 C 大调里，主和弦 I 是 C、E、G，下属和弦 IV 是 F、A、C，属和弦 V 是 G、B、D。先听低音的去向，特别留意属和弦回主和弦时 B 到 C 的半音。',
      [
        const TheoryQuestion(
          'cadence1',
          TheoryKind.harmony,
          'C 大调中，最后落在哪个和弦？',
          '低音从 G 到 C，属和弦回到主和弦。',
          pitches: [55, 59, 62, 60, 64, 67],
          choices: ['主和弦 I', '下属和弦 IV', '属和弦 V'],
        ),
        const TheoryQuestion(
          'cadence2',
          TheoryKind.harmony,
          'C 大调中，第二个和弦是什么？',
          '根音从 C 走到 F，第二个和弦是 F、A、C。',
          pitches: [60, 64, 67, 53, 57, 60],
          choices: ['下属和弦 IV', '主和弦 I', '属和弦 V'],
        ),
        const TheoryQuestion(
          'cadence3',
          TheoryKind.harmony,
          'C 大调中，最后一个和弦是什么？',
          '最后的 G、B、D 属于属和弦，听起来还可以回到 C。',
          pitches: [60, 64, 67, 53, 57, 60, 55, 59, 62],
          choices: ['属和弦 V', '下属和弦 IV', '主和弦 I'],
        ),
        const TheoryQuestion(
          'cadence4',
          TheoryKind.harmony,
          'C 大调中，中间的和弦是什么？',
          '低音按 F、G、C 进行，中间是 G、B、D。',
          pitches: [53, 57, 60, 55, 59, 62, 60, 64, 67],
          choices: ['属和弦 V', '主和弦 I', '下属和弦 IV'],
        ),
      ],
    ),
    TheoryLesson(
      'write',
      '听写两小节的旋律',
      '每小节四拍，一拍一个音。先听 C4 定位，再听整句。先哼出前四个音，记下起点和方向，再听后四个音。点琴键记音，交卷后可回放自己的答案。',
      [
        _dictate('phrase1', [
          60,
          62,
          64,
          67,
          65,
          64,
          62,
          60,
        ], '第一小节从 C 走到 E，再跳到 G。第二小节逐级下行回到 C。'),
        _dictate('phrase2', [
          64,
          64,
          65,
          67,
          69,
          67,
          65,
          64,
        ], '开头两个 E 相同，第二小节从 A 向下走。'),
        _dictate('phrase3', [
          60,
          64,
          67,
          72,
          71,
          69,
          67,
          64,
        ], '先把 C 大三和弦分开弹，上到高音 C，再下行。'),
        _dictate('phrase4', [
          67,
          65,
          64,
          62,
          65,
          62,
          64,
          60,
        ], '前四拍连续下行，后四拍从 F 跳到 D，再经 E 回到 C。'),
      ],
    ),
  ]),
  ...buildAdvancedStages(),
];

final theoryLessons = [for (final stage in theoryStages) ...stage.lessons];
final theoryQuestions = {
  for (final lesson in theoryLessons)
    for (final q in lesson.questions) q.id: q,
};
final lessonByQuestion = {
  for (final lesson in theoryLessons)
    for (final q in lesson.questions) q.id: lesson,
};
