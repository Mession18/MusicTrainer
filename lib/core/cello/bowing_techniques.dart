/// Represents the three physical pillars of cello tone production.
class BowingPillar {
  final String title;
  final String englishName;
  final String icon;
  final String summary;
  final String physicsRule;
  final List<String> practicalTips;

  const BowingPillar({
    required this.title,
    required this.englishName,
    required this.icon,
    required this.summary,
    required this.physicsRule,
    required this.practicalTips,
  });
}

/// The 5 Sound Point zones between the bridge and fingerboard.
class BowingContactZone {
  final int zoneNumber; // 1 to 5
  final String name;
  final String italianTerm;
  final String description;
  final String dynamicLevel;
  final String recommendedSpeed;
  final String timbreQuality;
  final double harmonicBrightness; // 0.0 (fluffy/mellow) to 1.0 (cutting/metallic)

  const BowingContactZone({
    required this.zoneNumber,
    required this.name,
    required this.italianTerm,
    required this.description,
    required this.dynamicLevel,
    required this.recommendedSpeed,
    required this.timbreQuality,
    required this.harmonicBrightness,
  });
}

/// Bow segment zones along the bow stick.
class BowingSegment {
  final String name;
  final String italianName;
  final String symbol;
  final double startPercent;
  final double endPercent;
  final String physicsFeature;
  final String armMechanics;
  final List<String> techniquesUsed;

  const BowingSegment({
    required this.name,
    required this.italianName,
    required this.symbol,
    required this.startPercent,
    required this.endPercent,
    required this.physicsFeature,
    required this.armMechanics,
    required this.techniquesUsed,
  });
}

/// A single note specification inside a bowing phrase demonstration.
class BowingPhraseNote {
  final double frequency;
  final double durationSeconds;
  final String noteName;
  final double volume;
  final double? secondFrequency; // For double stops

  const BowingPhraseNote({
    required this.frequency,
    required this.durationSeconds,
    required this.noteName,
    this.volume = 0.85,
    this.secondFrequency,
  });
}

/// A specific bowing technique with mechanics, audio reference, and practice guidelines.
class BowingTechnique {
  final String id;
  final String name;
  final String italianName;
  final String symbol;
  final String category; // '基础发音', '换弦连弓', '跳音顿弓', '高级色彩'
  final int difficultyStars;
  final String shortDesc;
  final String mechanics;
  final String soundCharacter;
  final List<String> practiceSteps;
  final List<String> commonPitfalls;
  final double demoFrequency;
  final String demoString;

  // Real classical excerpt demonstration properties
  final String excerptTitle;
  final String excerptWork;
  final String excerptDescription;
  final String excerptNotesDisplay;
  final String articulationType; // 'legato', 'martele', 'spiccato', 'sautille', 'crossing', 'tremolo', 'doubleStop', 'detache'
  final List<BowingPhraseNote> phraseNotes;

  const BowingTechnique({
    required this.id,
    required this.name,
    required this.italianName,
    required this.symbol,
    required this.category,
    required this.difficultyStars,
    required this.shortDesc,
    required this.mechanics,
    required this.soundCharacter,
    required this.practiceSteps,
    required this.commonPitfalls,
    required this.demoFrequency,
    required this.demoString,
    required this.excerptTitle,
    required this.excerptWork,
    required this.excerptDescription,
    required this.excerptNotesDisplay,
    required this.articulationType,
    required this.phraseNotes,
  });
}

/// Common bowing faults, root causes, and scientific remedies.
class BowingFault {
  final String title;
  final String symptom;
  final String rootCause;
  final String diagnosticMethod;
  final List<String> solutions;

  const BowingFault({
    required this.title,
    required this.symptom,
    required this.rootCause,
    required this.diagnosticMethod,
    required this.solutions,
  });
}

/// Repository and masterclass repository for Cello Bowing Pedagogy.
class CelloBowingPedagogy {
  /// The 3 physical pillars governing tone production.
  static const List<BowingPillar> pillars = [
    BowingPillar(
      title: '弓速 (Speed)',
      englishName: 'Bow Speed',
      icon: '⚡',
      summary: '运弓单位时间内的位移速度。决定琴弦振动的激发能量与光彩度。',
      physicsRule: '弓速越大，琴弦振动幅度越舒展，泛音列越明亮饱满；弓速慢时需相应降低发音点或增加重力。',
      practicalTips: [
        '歌唱性旋律需保持稳定均速，避免前快后慢造成音量忽大忽小。',
        '强奏 (Crescendo) 时可加大弓速，使声音像大提琴在胸腔共鸣歌唱。',
        '换弓瞬间必须保持弓速连贯，切忌在弓根或弓尖骤然悬停。',
      ],
    ),
    BowingPillar(
      title: '手臂重力 (Weight)',
      englishName: 'Arm Gravity & Leverage',
      icon: '⚖️',
      summary: '依靠肩、背与大臂的自然重力下沉，而非手腕或手指死按僵硬施压。',
      physicsRule: '弓根杠杆极短自然最重，弓尖杠杆极长自然最轻。下弓走向弓尖需右手臂内旋 (Pronation) 转移重力。',
      practicalTips: [
        '大拇指要像微弹的弹簧圈，切勿死死掐捏弓杆，否则音色必然尖锐粗暴。',
        '下弓到弓尖时，通过食指第一二指节将小臂下沉的重力传递给弓杆。',
        '上弓回到弓根时，逐步卸下重力，利用右手小指与手腕缓冲吸收回冲。',
      ],
    ),
    BowingPillar(
      title: '发音接触点 (Point)',
      englishName: 'Sound Point / Contact Point',
      icon: '🎯',
      summary: '琴马与指板末端之间的 5 个发音区域，决定了音色的冷暖纯度与泛音厚度。',
      physicsRule: '越靠近琴马，琴弦张力越硬，可承受重力越大、泛音越尖锐；靠近指板琴弦柔软，音色朦胧如长笛。',
      practicalTips: [
        'Ordinario (中段黄金发音点) 是 80% 经典练习曲的标准点。',
        '强奏 (ff) 需走靠近琴马的 1~2 区，弱奏 (pp) 宜走靠指板的 4~5 区。',
        '换高把位时，琴弦有效振动长度变短，运弓发音点必须主动向琴马靠近！',
      ],
    ),
  ];

  /// 5 Contact Zones between Bridge and Fingerboard.
  static const List<BowingContactZone> contactZones = [
    BowingContactZone(
      zoneNumber: 1,
      name: '第 1 区 · 靠琴马 (Sul Ponticello)',
      italianTerm: 'Sul Ponticello',
      description: '紧贴琴马 3~5mm 处。琴弦阻抗最大，音色呈现强烈的金属质感与高阶泛音。',
      dynamicLevel: 'ff ~ fff 或特殊现代音效',
      recommendedSpeed: '慢速沉稳弓，强重力',
      timbreQuality: '明亮尖锐、极具穿透力、略带沙沙金属嘶鸣',
      harmonicBrightness: 1.0,
    ),
    BowingContactZone(
      zoneNumber: 2,
      name: '第 2 区 · 紧实饱满区',
      italianTerm: 'Vicino al Ponticello',
      description: '介于琴马与中点之间。强奏与大抒情旋律的黄金发音带。',
      dynamicLevel: 'f ~ ff',
      recommendedSpeed: '中等偏慢弓速，深沉重力',
      timbreQuality: '坚实雄浑、核心音极强、穿透力与厚重感并存',
      harmonicBrightness: 0.8,
    ),
    BowingContactZone(
      zoneNumber: 3,
      name: '第 3 区 · 黄金中点 (Ordinario)',
      italianTerm: 'Ordinario (Normal)',
      description: '琴马与指板之间的正中发音区。大提琴最自然、丰满、基频共鸣最佳的标准位置。',
      dynamicLevel: 'mf ~ f',
      recommendedSpeed: '标准适中弓速，平衡自重',
      timbreQuality: '圆润温暖、如同大提琴纯净人声歌唱、泛音平衡',
      harmonicBrightness: 0.6,
    ),
    BowingContactZone(
      zoneNumber: 4,
      name: '第 4 区 · 柔和抒情区',
      italianTerm: 'Dolce Cantabile',
      description: '靠近指板末端。琴弦柔软，音色开始呈现朦胧轻盈质感。',
      dynamicLevel: 'p ~ mp',
      recommendedSpeed: '轻快流畅弓速，减小重力',
      timbreQuality: '柔和甜美、空气感增加、适合冥想抒情慢板',
      harmonicBrightness: 0.35,
    ),
    BowingContactZone(
      zoneNumber: 5,
      name: '第 5 区 · 靠近指板 (Sul Tasto)',
      italianTerm: 'Sul Tasto / Flautando',
      description: '位于指板末端或直接跨在指板木上方。音色清澈如长笛 (Flautando)，几乎滤除高频杂音。',
      dynamicLevel: 'pp ~ ppp',
      recommendedSpeed: '快速轻盈飘动弓，极轻自重',
      timbreQuality: '空灵缥缈、宛如远处传来的长笛或晨雾呢喃',
      harmonicBrightness: 0.15,
    ),
  ];

  /// Segments along the bow stick.
  static const List<BowingSegment> bowSegments = [
    BowingSegment(
      name: '弓根 (Frog)',
      italianName: 'Al Tallone',
      symbol: '⊓',
      startPercent: 0.0,
      endPercent: 0.20,
      physicsFeature: '离右手支点最近，重力最大，杠杆最短。极易压死音色或发出刮擦声。',
      armMechanics: '右手手腕微微隆起呈拱桥状，拇指保持微屈弹性，小臂处于低位，肩部完全下沉。',
      techniquesUsed: ['顿弓咬弦起音', '重音爆发', '深沉和弦琶音', '双音发音起点'],
    ),
    BowingSegment(
      name: '平衡点 (Balance Point)',
      italianName: 'Punto di Equilibrio',
      symbol: '⚖️',
      startPercent: 0.20,
      endPercent: 0.38,
      physicsFeature: '整支弓的物理重力中心与弹性谐振点。弓杆在此位置最容易产生轻盈自然的弹性。',
      armMechanics: '手腕平稳，手指握弓柔韧，利用弓杆自发的物理回弹，小臂做微小的水平钟摆动作。',
      techniquesUsed: ['弹跳弓 (Spiccato)', '轻巧断音', '快速分解跳跃音'],
    ),
    BowingSegment(
      name: '中弓 (Middle)',
      italianName: 'Metà Arco',
      symbol: '↔️',
      startPercent: 0.38,
      endPercent: 0.70,
      physicsFeature: '重量与弹性分配最均衡的区域。控弓容错率最高，适合绝大多数基础练习。',
      armMechanics: '右小臂与手肘做如同折扇收放的运动，大臂保持自然稳定，手腕顺畅随动。',
      techniquesUsed: ['全弓分弓基础', '自然跳弓 (Sautillé)', '练习曲连续分弓', '音阶主干'],
    ),
    BowingSegment(
      name: '弓尖 (Tip)',
      italianName: 'Alla Punta',
      symbol: '∨',
      startPercent: 0.70,
      endPercent: 1.0,
      physicsFeature: '离右手杠杆最远端，自身重力最轻。声音最易发飘发虚。',
      armMechanics: '右大臂与前臂完全舒展，食指轻微向内旋压 (Pronation)，将手臂下沉重量补偿转移至弓尖。',
      techniquesUsed: ['超轻弱奏 (pp)', '快速碎弓 (Tremolo)', '高雅连弓收尾', '长音弱音结束'],
    ),
  ];

  /// Comprehensive classical bowing techniques with real musical excerpts.
  static const List<BowingTechnique> techniques = [
    BowingTechnique(
      id: 'grand_detache',
      name: '全弓分弓',
      italianName: 'Grand Détaché',
      symbol: '⊓ / ∨',
      category: '基础发音',
      difficultyStars: 1,
      shortDesc: '大提琴发音的基石。从弓根到弓尖匀速拉满，声音厚实饱满、无断裂感。',
      mechanics: '下弓 (⊓) 从弓根平稳推至弓尖，前臂舒展开角；上弓 (∨) 由前臂折叠带回，到弓根前手腕柔顺吸收冲力。全程保持运弓路线垂直于琴弦。',
      soundCharacter: '饱满连贯、纯净宏亮、具有充盈的胸腔共振。',
      practiceSteps: [
        '以 D 弦空弦慢速四拍一弓练习，节拍器 60 BPM。',
        '下弓数 1-2-3-4 刚好拉满到弓尖，上弓数 1-2-3-4 刚好回到弓根。',
        '对着镜子检查弓毛与琴弦是否始终呈 90 度十字交叉直角。',
      ],
      commonPitfalls: [
        '下弓至弓尖时大臂没有向前展开，导致弓尖向后溜走斜。',
        '上弓回到弓根时食指死死按压，导致弓根出现刮擦噪音。',
      ],
      demoFrequency: 146.83, // D3
      demoString: 'II 弦 (D3)',
      excerptTitle: '铃木大提琴第 1 册《快板主题分弓》',
      excerptWork: '经典基础分弓教材',
      excerptDescription: '下弓(⊓)由弓根饱满拉至弓尖，上弓(∨)柔顺推回弓根，展示实音饱满、换弓柔顺的分弓！',
      excerptNotesDisplay: '[⊓] D3 → [∨] A3 → [⊓] F#3 → [∨] D3',
      articulationType: 'detache',
      phraseNotes: [
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.75, noteName: 'D3'),
        BowingPhraseNote(frequency: 220.00, durationSeconds: 0.75, noteName: 'A3'),
        BowingPhraseNote(frequency: 185.00, durationSeconds: 0.75, noteName: 'F#3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.90, noteName: 'D3'),
      ],
    ),
    BowingTechnique(
      id: 'legato',
      name: '连弓与歌唱线条',
      italianName: 'Legato Cantabile',
      symbol: '⌒',
      category: '换弦连弓',
      difficultyStars: 2,
      shortDesc: '一弓内连贯奏出多个音符，左手落指与右手运弓如呼吸般无缝融合。',
      mechanics: '右臂保持匀速流动，左手抬指与落指干脆利落但不可撞断右手的运弓声线。换弓瞬间如同毛笔写回锋，毫无痕迹。',
      soundCharacter: '如丝绸般光滑绵长，无缝歌唱，充满抒情性。',
      practiceSteps: [
        '从一弓两音（2分音符+2分音符）开始练习音阶。',
        '逐步过渡到一弓 4 音、8 音、16 音。',
        '在换音时右手弓速不得停顿，注意力放在声音的圆润过渡上。',
      ],
      commonPitfalls: [
        '左手按弦的瞬间右手弓速发生抽搐，导致线条颠簸。',
        '连弓换弓时停顿过大，产生呼吸断层。',
      ],
      demoFrequency: 220.00, // A3
      demoString: 'I 弦 (A3)',
      excerptTitle: '圣桑《天鹅》主题经典连音小节',
      excerptWork: '大提琴传世名作 · 连音歌唱圣经',
      excerptDescription: '一弓到底包含 4 个连音符 (G3 ⌒ B3 ⌒ D4 ⌒ B3)，体会指间换音连贯如丝、无重新起奏接缝的歌唱美感！',
      excerptNotesDisplay: 'G3 ⌒ B3 ⌒ D4 ⌒ B3 (一弓无缝歌唱)',
      articulationType: 'legato',
      phraseNotes: [
        BowingPhraseNote(frequency: 196.00, durationSeconds: 0.70, noteName: 'G3'),
        BowingPhraseNote(frequency: 246.94, durationSeconds: 0.70, noteName: 'B3'),
        BowingPhraseNote(frequency: 293.66, durationSeconds: 1.05, noteName: 'D4'),
        BowingPhraseNote(frequency: 246.94, durationSeconds: 0.80, noteName: 'B3'),
      ],
    ),
    BowingTechnique(
      id: 'martele',
      name: '顿弓 / 咬弦重音',
      italianName: 'Martelé',
      symbol: '▲ / ·',
      category: '跳音顿弓',
      difficultyStars: 3,
      shortDesc: '弓毛在弦上预先抓咬咬实 ("Bite")，随后瞬间爆发释放，音与音之间留有清晰休止。',
      mechanics: '起弓前食指给予琴弦瞬间下压，弓毛咬住琴弦的一刹那突然以高弓速释放拉出，随后立即卸压，形成带有清脆头音与自然余震的颗粒感。',
      soundCharacter: '铿锵有力、清脆果敢、犹如敲击玉石的颗粒感。',
      practiceSteps: [
        '在中弓偏上或弓根位置，练习 "准备(咬弦) -> 爆发释放 -> 停止放松" 三步循环。',
        '确保音符之间有清晰的静音缝隙，不可连带拖泥带水。',
        '体会大臂与手腕的瞬间弹性爆发。',
      ],
      commonPitfalls: [
        '没有预先咬弦就直接砸下去，产生粗糙的砸弦噪音。',
        '释放后未及时卸压，导致余震被闷死。',
      ],
      demoFrequency: 98.00, // G2
      demoString: 'III 弦 (G2)',
      excerptTitle: '多尔茨霍尔练习曲 No.1 顿弓起奏',
      excerptWork: '经典大提琴顿弓教程',
      excerptDescription: '每个音符起奏瞬间弓毛紧咬琴弦 ("Bite")，随后瞬间释放并留出静音休止，断金碎玉！',
      excerptNotesDisplay: 'D3 ▲ — F#3 ▲ — A3 ▲ — D3 ▲ (咬弦起奏·颗粒切分)',
      articulationType: 'martele',
      phraseNotes: [
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.35, noteName: 'D3'),
        BowingPhraseNote(frequency: 185.00, durationSeconds: 0.35, noteName: 'F#3'),
        BowingPhraseNote(frequency: 220.00, durationSeconds: 0.35, noteName: 'A3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.45, noteName: 'D3'),
      ],
    ),
    BowingTechnique(
      id: 'spiccato',
      name: '弹跳弓 / 离地跳音',
      italianName: 'Spiccato',
      symbol: '·',
      category: '跳音顿弓',
      difficultyStars: 3,
      shortDesc: '利用弓杆在重力平衡点的天然物理弹性，让弓由空中落下触弦后自行反弹跳跃。',
      mechanics: '将弓放在平衡点（距弓根约 1/3 处）。右手手腕与手指保持放松柔软，做小幅度的 "U" 字形或钟摆抛物线运动，让弓自由落体反弹，不可用手生拉硬拽。',
      soundCharacter: '晶莹剔透、活泼灵动、如同雨滴轻叩青石板。',
      practiceSteps: [
        '先在中弓平衡点做小幅度的快速分弓，逐步放松手腕。',
        '让手腕做上下轻微点动，寻找弓杆自发的反弹回声。',
        '控制跳弓高度在琴弦上方 1~2 厘米内，切忌跳得过高失控。',
      ],
      commonPitfalls: [
        '右手手指太僵硬，死死握住弓杆抑制了弓杆的天然弹性。',
        '选错跳弓位置（若在弓尖则太轻无法起跳，在弓根则太沉直接砸弦）。',
      ],
      demoFrequency: 146.83, // D3
      demoString: 'II 弦 (D3)',
      excerptTitle: '塞巴斯蒂安·李 Op.31 轻快弹跳弓',
      excerptWork: '大提琴中级旋律练习曲',
      excerptDescription: '在弓杆平衡点自然起落，8 颗十六分音符短促灵动，颗粒分明如雨滴雀跃！',
      excerptNotesDisplay: 'D3·D3·A3·A3·F#3·F#3·D3·D3 (平衡点自然反弹)',
      articulationType: 'spiccato',
      phraseNotes: [
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.12, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.12, noteName: 'D3'),
        BowingPhraseNote(frequency: 220.00, durationSeconds: 0.12, noteName: 'A3'),
        BowingPhraseNote(frequency: 220.00, durationSeconds: 0.12, noteName: 'A3'),
        BowingPhraseNote(frequency: 185.00, durationSeconds: 0.12, noteName: 'F#3'),
        BowingPhraseNote(frequency: 185.00, durationSeconds: 0.12, noteName: 'F#3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.12, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.18, noteName: 'D3'),
      ],
    ),
    BowingTechnique(
      id: 'string_crossing',
      name: '换弦圆弧平稳运弓',
      italianName: 'Passaggio di Corda',
      symbol: '∿',
      category: '换弦连弓',
      difficultyStars: 2,
      shortDesc: '从一根弦跨入另一根弦时，右手手臂以肩关节为轴心做平滑的圆弧高度升降。',
      mechanics: '每根弦对应大臂的一个高度水平面（C弦最高，A弦最低）。换弦不是突兀折角，而是右手与手肘提前以圆弧轨迹向目标弦靠近，保持弓毛平滑过渡。',
      soundCharacter: '流畅绵密、毫无磕碰撞击声、多声部旋律层次分明。',
      practiceSteps: [
        '空弦双弦练习：先拉 D 弦，大臂逐渐倾斜至同时擦响 D+A 两弦，再平稳过渡至单拉 A 弦。',
        '保持换弦时弓速匀速，不可因换弦动作导致音量突降。',
      ],
      commonPitfalls: [
        '只动手腕换弦而大手臂僵死在原高度，导致运弓角度严重扭曲。',
        '换弦动作太急，弓毛猛烈撞击邻近琴弦产生双弦杂音。',
      ],
      demoFrequency: 65.41, // C2
      demoString: 'IV 弦 (C2)',
      excerptTitle: '巴赫第 1 无伴奏大提琴组曲前奏曲开篇小节',
      excerptWork: 'J.S. Bach (BWV 1007)',
      excerptDescription: '跨越三根琴弦 (III弦G2 → II弦D3 → I弦B3/A3) 的圆弧运弓，大臂引导无痕弦面切换！',
      excerptNotesDisplay: 'G2 (III) → D3 (II) → B3 (I) → A3 (I) → B3 (I) → D3 (II)',
      articulationType: 'crossing',
      phraseNotes: [
        BowingPhraseNote(frequency: 98.00, durationSeconds: 0.32, noteName: 'G2'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.32, noteName: 'D3'),
        BowingPhraseNote(frequency: 246.94, durationSeconds: 0.32, noteName: 'B3'),
        BowingPhraseNote(frequency: 220.00, durationSeconds: 0.32, noteName: 'A3'),
        BowingPhraseNote(frequency: 246.94, durationSeconds: 0.32, noteName: 'B3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.38, noteName: 'D3'),
      ],
    ),
    BowingTechnique(
      id: 'sautille',
      name: '自然跳弓 (飞跳)',
      italianName: 'Sautillé',
      symbol: '·····',
      category: '高级色彩',
      difficultyStars: 4,
      shortDesc: '在极快速度下（BPM 120+ 16分音符），仅靠小臂与手腕的微小水平抖动激发的被动跳弓。',
      mechanics: '在中弓正中位置，握弓极为松弛。演奏极快速的微幅分弓，当速度达到临界阈值时，弓杆由于剧烈水平往复惯性在弦上自行腾跃离弦。',
      soundCharacter: '飞珠溅玉、密集清脆、极具华彩炫技感。',
      practiceSteps: [
        '在中弓练习极短促的快速小分弓。',
        '逐步提升节拍器速度，保持手腕完全松脱无阻力。',
        '静候弓杆在高速下自发跳起，此时右手千万不可施加下压力。',
      ],
      commonPitfalls: [
        '速度尚未达到要求就强行主动提起弓杆，导致手部极度酸痛痉挛。',
      ],
      demoFrequency: 220.00, // A3
      demoString: 'I 弦 (A3)',
      excerptTitle: '快速华彩飞跳小节 (Presto Sautillé)',
      excerptWork: '高级炫技跳弓训练',
      excerptDescription: '超高速度 (130+ BPM) 下手腕微幅抖动，弓杆由于惯性被动弹跳，密集飞驰！',
      excerptNotesDisplay: 'A3 ·· B3 ·· C#4 ·· D4 ·· C#4 ·· B3 ·· A3 ·· G3',
      articulationType: 'sautille',
      phraseNotes: [
        BowingPhraseNote(frequency: 220.00, durationSeconds: 0.09, noteName: 'A3'),
        BowingPhraseNote(frequency: 246.94, durationSeconds: 0.09, noteName: 'B3'),
        BowingPhraseNote(frequency: 277.18, durationSeconds: 0.09, noteName: 'C#4'),
        BowingPhraseNote(frequency: 293.66, durationSeconds: 0.09, noteName: 'D4'),
        BowingPhraseNote(frequency: 277.18, durationSeconds: 0.09, noteName: 'C#4'),
        BowingPhraseNote(frequency: 246.94, durationSeconds: 0.09, noteName: 'B3'),
        BowingPhraseNote(frequency: 220.00, durationSeconds: 0.09, noteName: 'A3'),
        BowingPhraseNote(frequency: 196.00, durationSeconds: 0.12, noteName: 'G3'),
      ],
    ),
    BowingTechnique(
      id: 'tremolo',
      name: '碎弓 / 颤弓',
      italianName: 'Tremolo',
      symbol: '///',
      category: '高级色彩',
      difficultyStars: 3,
      shortDesc: '在弓尖以极小的弓幅进行超高速、密集无节拍往复运弓，营造惊心动魄的戏剧张力。',
      mechanics: '使用弓尖约 2~3 厘米的极小有效段。手腕与前臂如同微风拂柳般高速摆动，肩膀完全放松，不可用大臂去死磕震动。',
      soundCharacter: '暗潮涌动、紧迫神秘、交响乐中常用于命运与风暴的氛围烘托。',
      practiceSteps: [
        '将弓尖置于琴弦上，右手小指与无名指卸力。',
        '以极轻的手腕抖动拉出微小往复分弓，逐渐加快到极致。',
      ],
      commonPitfalls: [
        '大臂和肩膀紧绷耸起，拉了 5 秒钟即小臂僵硬酸胀。',
        '运弓幅度太大导致音色粗暴凌乱。',
      ],
      demoFrequency: 146.83, // D3
      demoString: 'II 弦 (D3)',
      excerptTitle: '戏剧性管弦乐碎弓华彩 (Dramatic Tremolo)',
      excerptWork: '交响乐与歌剧高潮段落',
      excerptDescription: '在弓尖 2cm 极小有效段超高速密集往复运弓，暗潮涌动，极具戏剧张力！',
      excerptNotesDisplay: 'D3 ////////////////// (超高速往复密振)',
      articulationType: 'tremolo',
      phraseNotes: [
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.06, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.06, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.06, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.06, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.06, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.06, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.06, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.06, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.06, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.06, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.06, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.06, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.06, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.06, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.06, noteName: 'D3'),
        BowingPhraseNote(frequency: 146.83, durationSeconds: 0.10, noteName: 'D3'),
      ],
    ),
    BowingTechnique(
      id: 'double_stops_bowing',
      name: '双音平衡运弓',
      italianName: 'Corde Doppie',
      symbol: '⊞',
      category: '换弦连弓',
      difficultyStars: 4,
      shortDesc: '弓毛同时搭在相邻两根弦的公切面上，精准平衡两根弦的重量分配。',
      mechanics: '找到两根琴弦的中间高度角度。运弓时重力均匀分配在两根弦上，下弓与上弓均需维持同一平面，不可上下晃荡倾斜。',
      soundCharacter: '宽广宏厚、和声立体、具有管风琴般的复调共鸣。',
      practiceSteps: [
        '以 G+D 空弦为起点，寻找双弦同时发音的最佳手臂高度。',
        '慢速全弓拉动，倾听两根弦的音量是否达到完美 1:1 对等。',
      ],
      commonPitfalls: [
        '弓毛偏向其中一根弦，导致另一根弦发音虚浮或破损。',
      ],
      demoFrequency: 98.00, // G2
      demoString: 'III+II 弦 (G2+D3)',
      excerptTitle: '巴赫无伴奏复调双音和弦 (Bach Double Stops)',
      excerptWork: '复调多声部和弦发音',
      excerptDescription: '弓毛同时搭在两根弦的公切面上，纯五度空弦共鸣与大三度和声交织，宽广宏厚！',
      excerptNotesDisplay: '[G2 + D3 纯五度] → [D3 + F#3 大三度]',
      articulationType: 'doubleStop',
      phraseNotes: [
        BowingPhraseNote(frequency: 98.00, secondFrequency: 146.83, durationSeconds: 1.6, noteName: 'G2+D3'),
        BowingPhraseNote(frequency: 146.83, secondFrequency: 185.00, durationSeconds: 1.8, noteName: 'D3+F#3'),
      ],
    ),
  ];

  /// Common faults diagnosis and scientific remedies.
  static const List<BowingFault> commonFaults = [
    BowingFault(
      title: '运弓走斜（不与琴弦垂直）',
      symptom: '弓在琴马上滑来滑去，下弓向右下飘，上弓向上提，音色忽实忽虚。',
      rootCause: '下弓时手肘没有向前推开，前臂未主动伸展；上弓时大臂向后拉扯而非折叠小臂。',
      diagnosticMethod: '侧对全身镜练习，观察弓杆与指板边缘、琴马线条是否时刻维持平行直角。',
      solutions: [
        '推手肘法则：下弓快到弓尖时，右手肘与手腕主动向正前方推展，抵消后缩趋势。',
        '贴墙练习：背靠平整墙壁运弓，防止右手臂向后摆动过界。',
        '空弦定焦：眼睛盯住琴马与弓毛接触点，强迫弓毛始终保持在一条直线轨道上运行。',
      ],
    ),
    BowingFault(
      title: '声音发虚如吹风（空气音与杂音过大）',
      symptom: '弓毛在弦上飞快划过，但只有嗤嗤的摩擦风声，听不到大提琴厚重饱满的基频共振。',
      rootCause: '右手悬空抓弓，手臂重力未落到琴弦上；运弓位置离指板太近（溜入5区）且弓速过快。',
      diagnosticMethod: '弹拨琴弦听琴弦本身的洪亮延音，再用弓拉响，对比两者厚实度。',
      solutions: [
        '重力沉入：先停弓在弦上，感受肩背大臂自然完全下沉，像把手臂重量“挂”在弦上。',
        '向琴马靠拢 5mm：将发音点移回第 2 或第 3 黄金发音区。',
        '慢弓咬弦：用极慢的弓速（10秒一全弓）体会弓毛倒刺深入咬住琴弦振动的触感。',
      ],
    ),
    BowingFault(
      title: '弓根粗暴刮擦（刺耳破音与压死）',
      symptom: '上弓刚回到弓根附近，声音突然变得嘶哑撕裂，发出嘎吱刺耳的挤压噪音。',
      rootCause: '弓根自身杠杆最短、重量最大，右手大拇指与食指仍死死用力下掐，造成琴弦振动被彻底卡死压破。',
      diagnosticMethod: '检查弓根发音时大拇指关节是否向外凸起变形（僵直紧绷状态）。',
      solutions: [
        '弹簧大拇指：确保右手大拇指始终向内保持微弯的弧形，如同软弹簧。',
        '手腕卸力缓冲：上弓接近弓根时，手腕自然微微抬起，像减震器一样吸收多余重力。',
        '小指配重杠杆：利用右手小指轻微支撑弓杆尾部，帮助平衡弓根天然的多余重量。',
      ],
    ),
    BowingFault(
      title: '换弦磕碰与颠簸生硬',
      symptom: '从粗弦换到细弦（如 G 弦到 D 弦）时，发出明显的木头磕碰声，线条断裂。',
      rootCause: '用手腕突然折断式换弦，大臂没有提前调整至目标平面的角度高度。',
      diagnosticMethod: '闭上眼睛听换弦过程，若能明显听出两音之间的“咔哒”断层，即为换弦磕碰。',
      solutions: [
        '大臂预备位：在旧音符结束前最后半拍，右大臂即提前带动整个手臂向新弦倾角微靠。',
        '圆弧连贯：想象运弓轨迹是平滑的椭圆弧线，而不是生硬的直角折线。',
        '双弦过渡练习法：练习由单弦经由双弦瞬间再进入新弦，感受两弦之间的倾角中转站。',
      ],
    ),
  ];
}
