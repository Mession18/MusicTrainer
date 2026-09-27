import 'sample_scores.dart';
import 'score_model.dart';

/// Represents a pedagogical stage in the systematic cello learning curriculum.
class CelloCourseStage {
  final String id;
  final int levelNumber;
  final String name;
  final String shortName;
  final String subtitle;
  final String targetAudience;
  final String methodologyOverview;
  final List<String> bowingTechniques;
  final List<String> leftHandTechniques;
  final List<String> recommendedBooks;
  final List<String> practiceGoals;
  final List<MusicalScore> scores;

  const CelloCourseStage({
    required this.id,
    required this.levelNumber,
    required this.name,
    required this.shortName,
    required this.subtitle,
    required this.targetAudience,
    required this.methodologyOverview,
    required this.bowingTechniques,
    required this.leftHandTechniques,
    required this.recommendedBooks,
    required this.practiceGoals,
    required this.scores,
  });
}

/// Central manager for the structured Cello Teaching & Repertoire Curriculum.
class CelloCurriculumManager {
  static final List<CelloCourseStage> stages = [
    // ----------------------------------------------------
    // STAGE 1
    // ----------------------------------------------------
    CelloCourseStage(
      id: 'stage_1',
      levelNumber: 1,
      name: '第一阶段 · 入门启蒙与第 1 把位',
      shortName: '入门启蒙',
      subtitle: '规范端正坐姿 · 四弦空弦发音 · 1把位基石手型',
      targetAudience: '零基础大提琴学习者、初学者、少儿及成人启蒙学员',
      methodologyOverview:
          '本阶段重心在于建立科学健康的身体生理机能协调。杜绝耸肩、弓子下压或左手死抠琴颈等顽固不良习惯，建立纯净自然的共鸣音色与标准手架。',
      bowingTechniques: [
        '【平面划分】：精准感知IV(C)、III(G)、II(D)、I(A)四根弦的右臂悬垂平面角度。',
        '【自然发音】：右手臂以自身重力沉落琴弦，以大臂带动手腕中弓拉奏，避免压弓挤压破音。',
        '【发音点定位】：弓毛始终保持垂直于琴弦，稳定在指板末端与琴码中央的“黄金发音带”。',
      ],
      leftHandTechniques: [
        '【手架站立】：四指关节成圆弧拱形自然垂直站立于琴弦，以指尖肉垫触弦。',
        '【拇指放松】：左手大拇指自然平贴于琴颈背部（与中指或1、2指之间相对），保持虎口中空通透。',
        '【全半音手型】：分清1把位半音（1指与2指小二度紧贴）与全音（大二度自然张开）的肌肉记忆。',
      ],
      recommendedBooks: [
        '《铃木大提琴教程》第 1 册 (Suzuki Cello School Vol. 1)',
        '《费夏尔：大提琴入门基础》',
        '《大提琴初级音阶与琶音训练》',
      ],
      practiceGoals: [
        '能稳定拉出纯净饱满的4根空弦长音，无杂音与啸叫。',
        '掌握第1把位自然音符（C调/D调），准确辨析全音与半音手感。',
        '能够看着五线谱低音谱表顺畅跟弹入门曲目。',
      ],
      scores: [
        SampleScores.twinkleLittleStar,
        SampleScores.odeToJoyCello,
        SampleScores.cMajorTwoOctaveScale,
      ],
    ),

    // ----------------------------------------------------
    // STAGE 2
    // ----------------------------------------------------
    CelloCourseStage(
      id: 'stage_2',
      levelNumber: 2,
      name: '第二阶段 · 换弦运弓与连音进阶',
      shortName: '初级进阶',
      subtitle: '多弦跨越平滑度 · 连音线均分弓长 · 保留指技巧',
      targetAudience: '已掌握第1把位基本手型，需要突破运弓僵硬与换弦卡顿的进阶琴童与学员',
      methodologyOverview:
          '本阶段开始进入大提琴经典练习曲体系。核心在于运弓动作的经济性与连贯性，训练左右手的同步呼吸配合，消除换弦换弓时的棱角。',
      bowingTechniques: [
        '【大臂引导换弦】：从低音弦向高音弦换弦时，由右大臂提前微调角度引导手腕，动作平滑如波浪。',
        '【连弓运弓 (Legato)】：在一弓内均匀分配弓段，保证每一个音符时值与力度完全饱满匀称。',
        '【三拍子律动】：掌握3/4拍强-弱-弱圆舞曲节奏重拍自然下沉的运弓控制。',
      ],
      leftHandTechniques: [
        '【保留指法】：在按高音手指时，下方低音手指保持平贴在弦上，稳定左手手架基准。',
        '【4指(小指)强化】：训练小指独立站立与落弦发力，解决小指无力塌陷的问题。',
        '【扩张手型初探】：体验1指后退半音或2/3/4指扩张大二度的手型延展。',
      ],
      recommendedBooks: [
        '《多曹尔：大提琴练习曲113首》第 1 册 (J.J.F. Dotzauer Op. 120)',
        '《塞巴斯蒂安·李：40首大提琴初级练习曲》Op. 101',
        '《铃木大提琴教程》第 2 册',
      ],
      practiceGoals: [
        '能够流畅完成跨两根弦或三根弦的和弦分解琶音，运弓无断音。',
        '一弓拉4个音符或8个音符时，弓速平稳，声音连绵不断。',
        '第4指在强拍与弱拍均能精准敲击在准确音高上。',
      ],
      scores: [
        SampleScores.frenchFolkSong,
        SampleScores.dotzauerEtudeNo1,
        SampleScores.sebastianLeeEtude,
      ],
    ),

    // ----------------------------------------------------
    // STAGE 3
    // ----------------------------------------------------
    CelloCourseStage(
      id: 'stage_3',
      levelNumber: 3,
      name: '第三阶段 · 第 4 把位与换把中枢',
      shortName: '中级跨越',
      subtitle: '掌握琴颈黄金结合部 · 同指滑移换把 · 抒情歌唱性',
      targetAudience: '开始由低把位向中把位跨越的大提琴中级学员，准备考级4-6级',
      methodologyOverview:
          '第4把位是大提琴演奏的“中流砥柱”。大提琴由于琴身体积大，琴颈接缝处的拐角为拇指提供了天然的几何锚点。本阶段以此为依托突破低把位束缚，唤醒大提琴醉人的歌唱性。',
      bowingTechniques: [
        '【歌唱性揉弦配合】：运弓发音点靠近琴码，弓毛稍倾斜贴弦，提供充足的声音阻尼与穿透力。',
        '【换把轻弓配合】：换把滑动瞬间，右弓微松压力避免拉出突兀杂音，到位后重新饱满发音。',
        '【分弓跳跃与巴赫风格】：学习巴赫早期舞曲清晰利落的非连音（Detaché）运弓。',
      ],
      leftHandTechniques: [
        '【第4把位黄金锚定】：大拇指自然落在大提琴琴颈根部拐角凹槽处，手掌微微环抱琴身。',
        '【手臂引导换把】：严禁用手指主动去够高音，必须由左大臂带动手腕向前平滑推送滑移。',
        '【共鸣音核对】：第4把位A弦4指(G4)与G空弦共振，D弦1指(A3)与A空弦共鸣，形成自我校音习惯。',
      ],
      recommendedBooks: [
        '《塞夫契克：大提琴换把与双音练习》Op. 8 (O. Ševčík)',
        '《萨默尔：大提琴各把位练习曲》',
        '《铃木大提琴教程》第 3-4 册',
      ],
      practiceGoals: [
        '在1把位与4把位之间盲按无缝滑移，音准容差保持在±10音分以内。',
        '能完整演奏《天鹅》等经典抒情大提琴传世旋律。',
        '掌握半把位及降号调式，左右手换把动作从容平滑。',
      ],
      scores: [
        SampleScores.theSwanTheme,
        SampleScores.bachMinuet1,
        SampleScores.greensleeves,
      ],
    ),

    // ----------------------------------------------------
    // STAGE 4
    // ----------------------------------------------------
    CelloCourseStage(
      id: 'stage_4',
      levelNumber: 4,
      name: '第四阶段 · 高级飞跃与大师杰作',
      shortName: '大师名作',
      subtitle: '全把位贯通穿梭 · 巴赫无伴奏复调 · 高八度拇指把位',
      targetAudience: '大提琴高级演奏者、艺考生、高校提琴专业生及资深爱好者',
      methodologyOverview:
          '全琴颈与高把位彻底融会贯通。巴赫《六首无伴奏大提琴组曲》是大提琴家的圣经，要求在一根单弦上通过分解和弦清晰勾勒出隐藏的低音声部、内声部与高音旋律线。',
      bowingTechniques: [
        '【十六分音符高速运弓】：小臂与手腕协同发力，短促清晰，颗粒感如同珍珠滚玉盘。',
        '【多层次复调色彩】：在同一小节中通过触弦点与下沉重力的细微切换，营造交响乐般的空间层次。',
        '【长线条呼吸】：弓法的换弓完全融入乐句呼吸，连绵无迹。',
      ],
      leftHandTechniques: [
        '【全把位自由游走】：半把位、1把位、2把位、3把位、4把位及颈把位连续无缝串联。',
        '【八度拇指把位 (Thumb Position)】：大拇指横按弦长中点（八度泛音处），1/2/3指呈小提琴式紧凑站立。',
        '【同指滑移与换指交替】：掌握克伦格尔高级音阶换把体系，左手动作极尽简约与高效。',
      ],
      recommendedBooks: [
        '《巴赫：六首无伴奏大提琴组曲》BWV 1007-1012 (J.S. Bach)',
        '《克伦格尔：大提琴音阶体系》(J. Klengel Cello Scale Studies)',
        '《波佩尔：40首大提琴高级练习曲》Op. 73 (D. Popper High School of Cello Playing)',
      ],
      practiceGoals: [
        '能从容流畅跟练《巴赫第1无伴奏前奏曲》，十六分音符节奏稳定在70-80 BPM。',
        '熟练掌握大提琴全把位换把音阶，听觉敏感度达到专业水准。',
        '具备独立分析乐谱结构、调性色彩与自主制定练习策略的能力。',
      ],
      scores: [
        SampleScores.bachSuiteNo1Prelude,
        SampleScores.klengelScaleStudy,
      ],
    ),
  ];

  static List<String> get stageFilters => [
        '全部曲目',
        '入门启蒙',
        '初级进阶',
        '中级跨越',
        '大师名作',
      ];
}
