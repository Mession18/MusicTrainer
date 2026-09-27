import 'cello_constants.dart';

class PositionExerciseItem {
  final String title;
  final String noteName;
  final int midi;
  final CelloString string;
  final CelloPosition position;
  final CelloFinger finger;
  final String tip;

  const PositionExerciseItem({
    required this.title,
    required this.noteName,
    required this.midi,
    required this.string,
    required this.position,
    required this.finger,
    required this.tip,
  });
}

class PositionExerciseGroup {
  final String id;
  final String name;
  final String description;
  final CelloPosition targetPosition;
  final String? shortLabel;
  final List<PositionExerciseItem> items;

  const PositionExerciseGroup({
    required this.id,
    required this.name,
    required this.description,
    required this.targetPosition,
    this.shortLabel,
    required this.items,
  });

  String get chipLabel => shortLabel ?? targetPosition.shortName;
}

class CelloPositionExercises {
  static final List<PositionExerciseGroup> allGroups = [
    // 1. Half Position
    PositionExerciseGroup(
      id: 'half_position_drill',
      name: '半把位 · 低音过渡训练',
      shortLabel: '半把位',
      description: '食指紧靠琴枕下方半音位置，在视奏含降记号（♭）调式时不可或缺。',
      targetPosition: CelloPosition.half,
      items: [
        PositionExerciseItem(
          title: 'A弦 1指 降B (B♭3)',
          noteName: 'A#3',
          midi: 58,
          string: CelloString.stringI,
          position: CelloPosition.half,
          finger: CelloFinger.first,
          tip: '食指贴近琴枕上沿，按准确小二度',
        ),
        PositionExerciseItem(
          title: 'D弦 1指 降E (E♭3)',
          noteName: 'D#3',
          midi: 51,
          string: CelloString.stringII,
          position: CelloPosition.half,
          finger: CelloFinger.first,
          tip: '半音位置，手腕平直不凹陷',
        ),
        PositionExerciseItem(
          title: 'G弦 1指 降A (A♭2)',
          noteName: 'G#2',
          midi: 44,
          string: CelloString.stringIII,
          position: CelloPosition.half,
          finger: CelloFinger.first,
          tip: '深沉低音，注意指尖按弦肉垫饱满',
        ),
        PositionExerciseItem(
          title: 'C弦 1指 降D (D♭2)',
          noteName: 'C#2',
          midi: 37,
          string: CelloString.stringIV,
          position: CelloPosition.half,
          finger: CelloFinger.first,
          tip: '最低音弦半把位，左肘微抬保持重量自然下沉',
        ),
      ],
    ),

    // 2. First Position
    PositionExerciseGroup(
      id: 'first_pos_d_string',
      name: '第 1 把位 · 基石把位音准',
      shortLabel: '第 1 把位',
      description: '大提琴最核心的基石把位，训练1指、2指、3指、4指的标准手型与自然扩张。',
      targetPosition: CelloPosition.first,
      items: [
        PositionExerciseItem(
          title: 'D弦 空弦 D3',
          noteName: 'D3',
          midi: 50,
          string: CelloString.stringII,
          position: CelloPosition.open,
          finger: CelloFinger.open,
          tip: '大提琴基准空弦，饱满发音',
        ),
        PositionExerciseItem(
          title: 'D弦 1指 E3',
          noteName: 'E3',
          midi: 52,
          string: CelloString.stringII,
          position: CelloPosition.first,
          finger: CelloFinger.first,
          tip: '距琴枕大二度，虎口自然放松',
        ),
        PositionExerciseItem(
          title: 'D弦 2指 F3',
          noteName: 'F3',
          midi: 53,
          string: CelloString.stringII,
          position: CelloPosition.first,
          finger: CelloFinger.second,
          tip: '小二度，紧贴1指',
        ),
        PositionExerciseItem(
          title: 'D弦 3指 F#3',
          noteName: 'F#3',
          midi: 54,
          string: CelloString.stringII,
          position: CelloPosition.first,
          finger: CelloFinger.third,
          tip: '大二度扩张手型，手指站立',
        ),
        PositionExerciseItem(
          title: 'D弦 4指 G3',
          noteName: 'G3',
          midi: 55,
          string: CelloString.stringII,
          position: CelloPosition.first,
          finger: CelloFinger.fourth,
          tip: '小指指尖垂直触弦，可与G空弦泛音核对',
        ),
        PositionExerciseItem(
          title: 'A弦 1指 B3',
          noteName: 'B3',
          midi: 59,
          string: CelloString.stringI,
          position: CelloPosition.first,
          finger: CelloFinger.first,
          tip: 'A弦1指标准位，大二度开音',
        ),
        PositionExerciseItem(
          title: 'A弦 2指 C4',
          noteName: 'C4',
          midi: 60,
          string: CelloString.stringI,
          position: CelloPosition.first,
          finger: CelloFinger.second,
          tip: '中央C，紧靠1指小二度',
        ),
        PositionExerciseItem(
          title: 'A弦 4指 D4',
          noteName: 'D4',
          midi: 62,
          string: CelloString.stringI,
          position: CelloPosition.first,
          finger: CelloFinger.fourth,
          tip: '高音D，与D空弦纯八度共鸣',
        ),
      ],
    ),

    // 3. Second Position
    PositionExerciseGroup(
      id: 'second_pos_drill',
      name: '第 2 把位 · 弦间流畅过渡',
      shortLabel: '第 2 把位',
      description: '1指距琴枕4个半音（大三度）。能有效减少换弦动作，是旋律歌唱的常用中把位。',
      targetPosition: CelloPosition.second,
      items: [
        PositionExerciseItem(
          title: 'D弦 2把位 1指 F#3',
          noteName: 'F#3',
          midi: 54,
          string: CelloString.stringII,
          position: CelloPosition.second,
          finger: CelloFinger.first,
          tip: '1指移至F#位置，虎口脱离琴枕阻挡',
        ),
        PositionExerciseItem(
          title: 'D弦 2把位 2指 G3',
          noteName: 'G3',
          midi: 55,
          string: CelloString.stringII,
          position: CelloPosition.second,
          finger: CelloFinger.second,
          tip: '与1指半音，音准可核对G弦八度共振',
        ),
        PositionExerciseItem(
          title: 'D弦 2把位 4指 A3',
          noteName: 'A3',
          midi: 57,
          string: CelloString.stringII,
          position: CelloPosition.second,
          finger: CelloFinger.fourth,
          tip: '关键核对音：拉动4指同时可碰响A空弦同度对比',
        ),
        PositionExerciseItem(
          title: 'A弦 2把位 1指 C#4',
          noteName: 'C#4',
          midi: 61,
          string: CelloString.stringI,
          position: CelloPosition.second,
          finger: CelloFinger.first,
          tip: 'A弦2把位起步音，手型集中',
        ),
        PositionExerciseItem(
          title: 'A弦 2把位 2指 D4',
          noteName: 'D4',
          midi: 62,
          string: CelloString.stringI,
          position: CelloPosition.second,
          finger: CelloFinger.second,
          tip: '高音D，与D空弦纯八度共鸣检验',
        ),
        PositionExerciseItem(
          title: 'A弦 2把位 4指 E4',
          noteName: 'E4',
          midi: 64,
          string: CelloString.stringI,
          position: CelloPosition.second,
          finger: CelloFinger.fourth,
          tip: '与4把位1指同音，体会把位间的重叠连接',
        ),
      ],
    ),

    // 4. Third Position
    PositionExerciseGroup(
      id: 'third_pos_drill',
      name: '第 3 把位 · 琴颈中段中枢',
      shortLabel: '第 3 把位',
      description: '1指距琴枕5个半音（纯四度）。连接低把位与第4把位的重要枢纽。',
      targetPosition: CelloPosition.third,
      items: [
        PositionExerciseItem(
          title: 'D弦 3把位 1指 G3',
          noteName: 'G3',
          midi: 55,
          string: CelloString.stringII,
          position: CelloPosition.third,
          finger: CelloFinger.first,
          tip: '1指按G3，与G弦空弦纯八度共鸣对音',
        ),
        PositionExerciseItem(
          title: 'D弦 3把位 2指 A♭3',
          noteName: 'G#3',
          midi: 56,
          string: CelloString.stringII,
          position: CelloPosition.third,
          finger: CelloFinger.second,
          tip: '半音关系，手掌微向琴身倾斜',
        ),
        PositionExerciseItem(
          title: 'D弦 3把位 4指 B3',
          noteName: 'B3',
          midi: 59,
          string: CelloString.stringII,
          position: CelloPosition.third,
          finger: CelloFinger.fourth,
          tip: '手指弧度保持，指尖垂直按弦',
        ),
        PositionExerciseItem(
          title: 'A弦 3把位 1指 D4',
          noteName: 'D4',
          midi: 62,
          string: CelloString.stringI,
          position: CelloPosition.third,
          finger: CelloFinger.first,
          tip: '与D空弦纯八度，大提琴极富歌唱性的明亮音区',
        ),
        PositionExerciseItem(
          title: 'A弦 3把位 2指 E♭4',
          noteName: 'D#4',
          midi: 63,
          string: CelloString.stringI,
          position: CelloPosition.third,
          finger: CelloFinger.second,
          tip: '小二度半音紧凑手型',
        ),
        PositionExerciseItem(
          title: 'A弦 3把位 4指 F4',
          noteName: 'F4',
          midi: 65,
          string: CelloString.stringI,
          position: CelloPosition.third,
          finger: CelloFinger.fourth,
          tip: '靠近琴颈末端，手肘适当抬起支撑',
        ),
      ],
    ),

    // 5. Fourth Position
    PositionExerciseGroup(
      id: 'fourth_pos_landmark',
      name: '第 4 把位 · 琴颈黄金标杆',
      shortLabel: '第 4 把位',
      description: '大提琴换把的关键中枢。大拇指自然落在大提琴琴颈与琴身接缝弯角处。',
      targetPosition: CelloPosition.fourth,
      items: [
        PositionExerciseItem(
          title: 'A弦 4把位 1指 E4',
          noteName: 'E4',
          midi: 64,
          string: CelloString.stringI,
          position: CelloPosition.fourth,
          finger: CelloFinger.first,
          tip: '拇指抵在琴颈拐弯处，手掌微抱琴身',
        ),
        PositionExerciseItem(
          title: 'A弦 4把位 2指 F4',
          noteName: 'F4',
          midi: 65,
          string: CelloString.stringI,
          position: CelloPosition.fourth,
          finger: CelloFinger.second,
          tip: '与1指半音，手型集中',
        ),
        PositionExerciseItem(
          title: 'A弦 4把位 3指 F#4',
          noteName: 'F#4',
          midi: 66,
          string: CelloString.stringI,
          position: CelloPosition.fourth,
          finger: CelloFinger.third,
          tip: '手指弧度保持，注意不要塌陷',
        ),
        PositionExerciseItem(
          title: 'A弦 4把位 4指 G4',
          noteName: 'G4',
          midi: 67,
          string: CelloString.stringI,
          position: CelloPosition.fourth,
          finger: CelloFinger.fourth,
          tip: '与G弦八度共振，感受琴身振动',
        ),
        PositionExerciseItem(
          title: 'D弦 4把位 1指 A3',
          noteName: 'A3',
          midi: 57,
          string: CelloString.stringII,
          position: CelloPosition.fourth,
          finger: CelloFinger.first,
          tip: '与A空弦同音检验，拇指保持在弯角基准',
        ),
        PositionExerciseItem(
          title: 'D弦 4把位 4指 C4',
          noteName: 'C4',
          midi: 60,
          string: CelloString.stringII,
          position: CelloPosition.fourth,
          finger: CelloFinger.fourth,
          tip: '中央C音准，4把位饱满发音',
        ),
      ],
    ),

    // 6. Shifting Drill (1st to 4th)
    PositionExerciseGroup(
      id: 'shift_1_to_4',
      name: '1把位 ↔ 4把位 · 换把平滑训练',
      shortLabel: '1→4 换把',
      description: '大提琴核心技巧：手臂引导带动手腕、手指轻贴琴弦平滑滑移，避免突兀跳跃。',
      targetPosition: CelloPosition.fourth,
      items: [
        PositionExerciseItem(
          title: 'A弦 1把位 1指 B3',
          noteName: 'B3',
          midi: 59,
          string: CelloString.stringI,
          position: CelloPosition.first,
          finger: CelloFinger.first,
          tip: '起点音：1把位标准手型',
        ),
        PositionExerciseItem(
          title: 'A弦 4把位 1指 E4',
          noteName: 'E4',
          midi: 64,
          string: CelloString.stringI,
          position: CelloPosition.fourth,
          finger: CelloFinger.first,
          tip: '同指换把：手臂带动平滑滑移向4把位E4',
        ),
        PositionExerciseItem(
          title: 'D弦 1把位 1指 E3',
          noteName: 'E3',
          midi: 52,
          string: CelloString.stringII,
          position: CelloPosition.first,
          finger: CelloFinger.first,
          tip: 'D弦换把起点',
        ),
        PositionExerciseItem(
          title: 'D弦 4把位 1指 A3',
          noteName: 'A3',
          midi: 57,
          string: CelloString.stringII,
          position: CelloPosition.fourth,
          finger: CelloFinger.first,
          tip: '目标音A3可与A空弦对比音准',
        ),
      ],
    ),

    // 7. Thumb Position
    PositionExerciseGroup(
      id: 'thumb_position_drill',
      name: '拇指把位 · 八度高音初探',
      shortLabel: '拇指把位',
      description: '大提琴高把位分水岭！大拇指横侧贴按两弦作为活动琴枕，1/2/3指成小提琴手型歌唱。',
      targetPosition: CelloPosition.thumb,
      items: [
        PositionExerciseItem(
          title: 'A弦 拇指♮ A4',
          noteName: 'A4',
          midi: 69,
          string: CelloString.stringI,
          position: CelloPosition.thumb,
          finger: CelloFinger.thumb,
          tip: '拇指侧边横按八度泛音点，与A空弦纯八度共鸣',
        ),
        PositionExerciseItem(
          title: 'D弦 拇指♮ D4',
          noteName: 'D4',
          midi: 62,
          string: CelloString.stringII,
          position: CelloPosition.thumb,
          finger: CelloFinger.thumb,
          tip: '拇指同时横压D弦八度，手掌稳稳悬于面板之上',
        ),
        PositionExerciseItem(
          title: 'A弦 拇指位 1指 B4',
          noteName: 'B4',
          midi: 71,
          string: CelloString.stringI,
          position: CelloPosition.thumb,
          finger: CelloFinger.first,
          tip: '1指站立于拇指上方大二度，手型紧凑',
        ),
        PositionExerciseItem(
          title: 'A弦 拇指位 2指 C5',
          noteName: 'C5',
          midi: 72,
          string: CelloString.stringI,
          position: CelloPosition.thumb,
          finger: CelloFinger.second,
          tip: '高音C，紧贴1指小二度',
        ),
        PositionExerciseItem(
          title: 'A弦 拇指位 3指 D5',
          noteName: 'D5',
          midi: 74,
          string: CelloString.stringI,
          position: CelloPosition.thumb,
          finger: CelloFinger.third,
          tip: '高音D，与D空弦形成双八度辉煌共振',
        ),
      ],
    ),
  ];
}
