import '../audio/note_converter.dart';
import '../score/score_model.dart';
import '../score/piano_part.dart';
import 'instrument.dart';

part 'piano_course.dart';
part 'string_course.dart';
part 'string_advanced.dart';

class StudioLesson {
  final MusicalScore score;
  final String listen, action, check;
  final int theory;
  final bool leftHand;
  final (int, int) focus;
  final String? partnerId;
  (int, int) get focusRange => (
    score.allNotes.indexWhere((n) => n.measureNumber == focus.$1),
    score.allNotes.lastIndexWhere((n) => n.measureNumber == focus.$2),
  );

  StudioLesson withPartner(StudioLesson other) {
    final s = score;
    final backing = PianoPart(
      other.score.id,
      other.leftHand ? '左手声部' : '右手声部',
      handTrack(other.score),
      keyboard: true,
    );
    return StudioLesson(
      MusicalScore(
        id: s.id,
        instrument: s.instrument,
        title: s.title,
        composer: s.composer,
        stageLevel: s.stageLevel,
        tempoBpm: s.tempoBpm,
        measures: s.measures,
        keySignature: s.keySignature,
        teachingFocus: s.teachingFocus,
        pianoSources: PianoSources([backing]),
      ),
      listen,
      action,
      check,
      theory,
      leftHand,
      focus: focus,
      partnerId: other.score.id,
    );
  }

  const StudioLesson(
    this.score,
    this.listen,
    this.action,
    this.check,
    this.theory,
    this.leftHand, {
    this.focus = const (1, 2),
    this.partnerId,
  });

  String? fingering(ScoreNote note) => note.pianoFinger == null
      ? null
      : '${leftHand ? "左" : "右"}手 ${note.pianoFinger} 指';
}

List<StudioLesson> studioLessons(Instrument kind) {
  if (kind == Instrument.cello) return const [];
  final lessons = <StudioLesson>[];
  final keys = kind.isKeyboard;
  final root = kind == Instrument.violin ? 62 : 55;
  final low = kind == Instrument.violin ? 'D' : 'G',
      high = kind == Instrument.violin ? 'A' : 'D';
  void add(
    String name,
    String line,
    String listen,
    String action,
    String check,
    int theory, {
    int bpm = 66,
    bool left = false,
    int beats = 4,
  }) {
    final number = lessons.length + 1;
    final clef = keys
        ? (left ? ScoreClef.bass : ScoreClef.treble)
        : kind == Instrument.violin
        ? ScoreClef.treble
        : ScoreClef.alto;
    final bars = <ScoreMeasure>[];
    int id = 0;
    double beat = 0;
    for (final group in line.split('|')) {
      final notes = <ScoreNote>[];
      final start = beat;
      for (final token in group.trim().split(RegExp(r'\s+'))) {
        final p = token.split(':');
        final rest = p.first == 'r';
        final duration = p.length == 1 ? 1.0 : double.parse(p.last);
        final midi = rest
            ? 0
            : (keys ? (left ? 48 : 60) : root) + int.parse(p.first);
        notes.add(
          ScoreNote(
            id: id++,
            midi: midi,
            // Low second finger on the viola G string is B-flat.
            noteName: rest
                ? 'R'
                : kind == Instrument.viola && midi == 58
                ? 'Bb'
                : NoteConverter.noteNames[midi % 12],
            octave: rest ? 0 : midi ~/ 12 - 1,
            measureNumber: bars.length + 1,
            isRest: rest,
            startBeat: beat,
            durationBeats: duration,
            clef: clef,
            celloFingering: false,
            pianoFinger: !keys || rest
                ? null
                : (left ? 5 : 1) +
                      (left ? -1 : 1) *
                          [0, 2, 4, 5, 7].indexOf(int.parse(p.first)),
          ),
        );
        beat += duration;
      }
      if (beat - start != beats) throw FormatException('$name 小节时值不符');
      bars.add(
        ScoreMeasure(
          number: bars.length + 1,
          timeSignatureNumerator: beats,
          notes: notes,
          clef: clef,
        ),
      );
    }
    final score = MusicalScore(
      id: '${kind.name}_lesson_$number',
      instrument: kind,
      title: name,
      composer: 'MusicTrainer',
      stageLevel: '第 $number 课',
      tempoBpm: bpm.toDouble(),
      measures: bars,
      keySignature: keys ? 'C 大调' : '$low 大调',
      teachingFocus: action,
    );
    final focus = keys
        ? const [(1, 2), (3, 4), (1, 2), (5, 8)][(number - 1) % 4]
        : const [
            (1, 4),
            (3, 4),
            (1, 2),
            (2, 3),
            (1, 2),
            (3, 4),
            (1, 4),
            (5, 8),
          ][number - 1];
    lessons.add(
      StudioLesson(score, listen, action, check, theory, left, focus: focus),
    );
  }

  if (!keys) {
    final clef = kind == Instrument.violin
        ? '高音谱号第二线是 G4，D4 在下加一间'
        : '中音谱号第三线是中央 C，G3 在第一间';
    add(
      '四根弦的声音',
      '-7:4|0:4|7:4|14:4|14:2 7:2|0:2 -7:2',
      '$clef。先听相邻的两根空弦，唱出从低到高的五度。',
      '从最低弦开始。先把弓放好，每弓四拍，到第二拍末走过一半，换弦前松开右肩。',
      '每根弦有没有从头到尾都响？回听时辨认是否擦到了旁边的弦。',
      1,
      bpm: 60,
    );
    add(
      '$low 弦上的三个手指',
      '0:2 2:2|4:2 5:2|5 4 2 0|2 4 5:2',
      '空弦、一指、高二指、三指。先唱一指到二指的全音，二指到三指的半音。',
      '在 $low 弦上一指离空弦一个全音，二指靠近三指。下行先抬三指，保留一、二指。',
      '慢拉第三小节，二指是否和上行时一样高？',
      3,
    );
    add(
      '轻轻换到 $high 弦',
      '4 5 7:2|7 5 4:2|2 5 7 5|4 2 0:2',
      '听三指到高一根空弦的全音，分清换弦和换指的感觉。',
      '在 $low 弦三指还响时，肘部先向 $high 弦调整。回到三指前保留手型。',
      '对比第 1、2 小节的换弦，中间有没有无意的停顿？',
      2,
      bpm: 64,
    );
    add(
      '两根弦上的音阶',
      '0 2 4 5|7 9 11 12|12 11 9 7|5 4 2 0',
      '先唱从主音到高八度，再听三到四、七到八之间较近的距离。',
      '两根弦都按空、一、二、三指。每弓一拍，上行与下行的手指距离保持一致。',
      '回到最后一个空弦时，和第一个音是否在同一个调上？',
      3,
      bpm: 72,
    );
    add(
      '低二指和高二指',
      '2 3 2 0|2 4 2 0|3 4 5 4|3 2 0:2',
      '第一小节第二音低半音，第二小节第二音高半音。先听两次，再跟唱。',
      '一指不移动，低二指贴近一指，高二指靠近三指。先慢练前两小节。',
      '看音准轨迹，比较两种二指落下时是否都能立即站稳。',
      1,
      bpm: 58,
    );
    add(
      '短弓和休止',
      '0:.5 2:.5 4 5 r|7:.5 9:.5 7 5 r|4 2:.5 4:.5 5 2|0:3 r',
      '先拍出两短、一长、一长、停一拍的节奏，休止时心里继续数拍。',
      '两个八分音符用短分弓，四分音符用两倍弓长。休止前轻轻收弓。',
      '听第三小节，短音移到第二拍后，下一拍有没有提前？',
      2,
      bpm: 68,
    );
    add(
      '三拍小舞曲',
      '0:1.5 2:.5 4|5 7:2|9:1.5 7:.5 5|4 2:2|0 4 7|12 11 9|7:1.5 5:.5 2|0:3',
      '每小节第一拍轻轻落地，附点的长短比例是三比一。',
      '每小节数六个半拍。第 1、3、7 小节在第四个半拍换短弓。',
      '先循环前四小节，能否在附点后回到第三拍且不抢拍？',
      2,
      beats: 3,
      bpm: 76,
    );
    add(
      '弦上的问答',
      '0 4 7:2|9 7 5:2|4 2 0 2|4:3 r|7 9 11 12|9 5 4 2|0:2 7:2|0:4',
      '先听第一句停在三音，第二句落回主音。再把两个四小节乐句唱出来。',
      '前四小节逐渐展开声音，第 4 小节休止时换气。后半段高音不要挤弓，最后一弓拉足。',
      '整段跟拍一次，从小节复盘挑出换弦最不稳定的一处，慢练后复测。',
      4,
      bpm: 80,
    );
  } else {
    for (final left in [false, true]) {
      final hand = left ? '左手' : '右手';
      add(
        '$hand · 找到 C',
        '0:2 2:2|4:2 2:2|0 2 4 2|0:4',
        left ? '中央 C 向左一个八度是 C3。听它和中央 C 的高低关系。' : '两黑键左边的白键是 C，找最靠近键盘中间的一组。',
        left
            ? '小指放 C3，无名指弹 D3，中指弹 E3。腕部保持平稳，每个音只按一键。'
            : '拇指放中央 C，食指弹 D4，中指弹 E4。用指尖落键，弹下新音时放开前一键。',
        '把手放回腿上，再找一次起音。能否连续找对三次？',
        1,
        left: left,
        bpm: 60,
      );
      add(
        '$hand · 五指进退',
        '0 2 4 5|7:2 5:2|4 2 0 2|4:2 0:2',
        '唱出 C、D、E、F、G，注意 E 到 F 中间没有黑键。',
        left
            ? '从小指到拇指依次弹五个白键。四指和三指之间放松，G 用拇指。'
            : '拇指到小指依次弹五个白键。无名指抬起时，小指保持靠近琴键。',
        '手是否仍在 C 到 G 的五指位置？逐音练后关掉示范试一次。',
        3,
        left: left,
      );
      add(
        '$hand · 三和弦分解',
        '0 4 7 4|0 4 7:2|5 4 2 5|4 2 0:2',
        '先听主和弦的根音、三音和五音。再听第三小节如何带向结束。',
        left
            ? '用五、三、一、三指弹 C、E、G、E。一次只弹一个音，换指时放开前一键。'
            : '用一、三、五、三指弹分解和弦。保持掌心空间，避免把几个音重叠。',
        '听低音到高音的间隔，是否能分辨漏掉了哪个音？',
        4,
        left: left,
        bpm: 72,
      );
      add(
        '$hand · 休止与附点',
        '0:1.5 2:.5 4|7:2 r|5 4 2|0:2 r|4:1.5 5:.5 7|5 4 2|4 2 0|0:3',
        '三拍子里附点四分音符占一拍半。第二和第四小节的第三拍停下。',
        '先用手指敲节奏，再按谱弹。最后两个 C 之间把键完全放开，整段不用踏板。',
        '录下后回听第 2、4 小节，休止有没有空出来？再用原速弹完八小节。',
        2,
        left: left,
        bpm: 78,
        beats: 3,
      );
    }
  }
  if (keys) return _paired([...lessons, ..._pianoCourse()]);
  return [...lessons, ..._stringCourse(kind)];
}

StudioLesson _courseLesson(
  Instrument kind,
  int number,
  String title,
  String line,
  String listen,
  String action,
  String check,
  int theory, {
  required String key,
  required (int, int) focus,
  int bpm = 72,
  int beats = 4,
  int unit = 4,
  bool left = false,
  List<(int, int)> slurs = const [],
  List<int> staccato = const [],
  Map<int, String> dynamics = const {},
}) {
  final clef = switch (kind) {
    Instrument.viola => ScoreClef.alto,
    Instrument.piano when left => ScoreClef.bass,
    _ => ScoreClef.treble,
  };
  final bars = <ScoreMeasure>[];
  const levels = {'pp': 40, 'p': 54, 'mp': 66, 'mf': 82, 'f': 98, 'ff': 112};
  final tokenPattern = RegExp(r'^([A-G])([#b]?)([2-6])(?:@(\d)(?:\^(3))?)?$');
  double beat = 0;
  int? level;
  int id = 0;
  for (final group in line.trim().split('|')) {
    final notes = <ScoreNote>[];
    final start = beat;
    for (final value in group.trim().split(RegExp(r'\s+'))) {
      final fields = value.split(':');
      final rest = fields.first == 'r';
      final duration = fields.length == 1 ? 1.0 : double.parse(fields.last);
      final match = tokenPattern.firstMatch(fields.first);
      if ((!rest && match == null) ||
          fields.length > 2 ||
          duration <= 0 ||
          !duration.isFinite) {
        throw FormatException('$title 第 ${bars.length + 1} 小节的 $value 无法识别');
      }
      final octave = rest ? 0 : int.parse(match![3]!);
      final noteName = rest ? 'R' : '${match![1]}${match[2]}';
      final pitch = rest
          ? 0
          : 'C D EF G A B'.indexOf(match![1]!) +
                (octave + 1) * 12 +
                (match[2] == '#'
                    ? 1
                    : match[2] == 'b'
                    ? -1
                    : 0);
      final guide = int.tryParse(match?[4] ?? '');
      final position = int.tryParse(match?[5] ?? '') ?? 1;
      final place = kind.placement(
        pitch,
        preferredString: guide,
        position: position,
      );
      if (!rest &&
          (pitch < kind.minMidi ||
              pitch > kind.maxMidi ||
              (kind.isKeyboard
                  ? position != 1 || guide == null || guide < 1 || guide > 5
                  : place == null ||
                        (guide != null && place.string != guide)))) {
        throw FormatException('$title 的 $value 超出本课音域或指法不正确');
      }
      final j = id + 1;
      final mark = dynamics[j];
      if (mark != null) {
        level = levels[mark] ?? (throw FormatException('$title 的力度 $mark 未定义'));
      }
      notes.add(
        ScoreNote(
          id: id++,
          midi: pitch,
          noteName: noteName,
          octave: octave,
          startBeat: beat,
          durationBeats: duration,
          measureNumber: bars.length + 1,
          clef: clef,
          isRest: rest,
          celloFingering: false,
          pianoFinger: kind.isKeyboard ? guide : null,
          studioString: kind.isKeyboard ? null : guide,
          studioPosition: position,
          expression: NoteExpression(
            dynamicMark: mark,
            levels: level == null
                ? const []
                : [
                    (
                      beat: beat,
                      gain: NoteExpression.velocityGain(level),
                      ramp: false,
                    ),
                  ],
            slurFromPrevious: slurs.any((s) => s.$1 < j && j <= s.$2),
            slurToNext: slurs.any((s) => s.$1 <= j && j < s.$2),
            staccato: staccato.contains(j),
          ),
        ),
      );
      beat += duration;
    }
    if ((beat - start - beats * 4 / unit).abs() > 1e-7) {
      throw FormatException('$title 第 ${bars.length + 1} 小节时值不符');
    }
    bars.add(
      ScoreMeasure(
        number: bars.length + 1,
        notes: notes,
        clef: clef,
        timeSignatureNumerator: beats,
        timeSignatureDenominator: unit,
      ),
    );
  }
  if (focus.$1 < 1 ||
      focus.$2 < focus.$1 ||
      focus.$2 > bars.length ||
      slurs.any((s) => s.$1 < 1 || s.$2 <= s.$1 || s.$2 > id) ||
      [...staccato, ...dynamics.keys].any((n) => n < 1 || n > id)) {
    throw FormatException('$title 的小节或标记越界');
  }
  final score = MusicalScore(
    id: '${kind.name}_lesson_$number',
    instrument: kind,
    title: title,
    composer: 'MusicTrainer',
    stageLevel: '第 $number 课',
    tempoBpm: bpm.toDouble(),
    measures: bars,
    keySignature: key,
    teachingFocus: action,
  );
  return StudioLesson(score, listen, action, check, theory, left, focus: focus);
}

List<PianoNote> handTrack(MusicalScore score) => [
  for (final n in score.allNotes)
    if (!n.isRest)
      PianoNote(
        n.midi,
        n.startBeat,
        n.durationBeats * (n.expression.staccato ? .58 : 1.0),
        velocity: n.expression.attackVelocity(n.startBeat),
      ),
];

/// The original eight lessons keep their IDs and independent practice data.
/// The other hand is an optional reference track, never a second graded voice.
List<StudioLesson> _paired(List<StudioLesson> all) {
  return [
    for (final (i, lesson) in all.indexed)
      lesson.withPartner(all[i < 8 ? (i + 4) % 8 : i ^ 1]),
  ];
}
