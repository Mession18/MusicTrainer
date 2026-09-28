import 'sample_scores.dart';
import 'score_model.dart';

/// Represents a discrete, progressive step / milestone in the cello curriculum.
/// Each step provides clear pedagogical school origin, physiological mechanics,
/// common pitfalls, pass criteria, and an exact linked authentic musical score.
class CurriculumStep {
  final int stepNumber;
  final String title;
  final String school; // e.g. '铃木教学学派', '德奥多尔茨霍尔学派', '法比学派', '波佩尔高等技巧'
  final String objective; // 核心教学目标
  final List<String> biomechanicsTips; // 生理力学与名师教学法口诀
  final List<String> commonPitfalls; // 常见通病与避坑处方
  final String passingCriteria; // 考核过关标准
  final MusicalScore score; // 专属对应曲目/练习曲

  const CurriculumStep({
    required this.stepNumber,
    required this.title,
    required this.school,
    required this.objective,
    required this.biomechanicsTips,
    required this.commonPitfalls,
    required this.passingCriteria,
    required this.score,
  });
}

/// Represents a major pedagogical stage in the systematic cello curriculum.
class CelloCourseStage {
  final String id;
  final int levelNumber;
  final String name;
  final String shortName;
  final String subtitle;
  final String targetAudience;
  final String methodologyOverview;
  final String schoolPhilosophy;
  final List<String> bowingTechniques;
  final List<String> leftHandTechniques;
  final List<String> recommendedBooks;
  final List<String> practiceGoals;
  final List<CurriculumStep> steps;

  List<MusicalScore> get scores => steps.map((s) => s.score).toList();

  const CelloCourseStage({
    required this.id,
    required this.levelNumber,
    required this.name,
    required this.shortName,
    required this.subtitle,
    required this.targetAudience,
    required this.methodologyOverview,
    required this.schoolPhilosophy,
    required this.bowingTechniques,
    required this.leftHandTechniques,
    required this.recommendedBooks,
    required this.practiceGoals,
    required this.steps,
  });
}

/// Central manager for the structured 6-Stage, 24-Step Cello Pedagogical Curriculum.
class CelloCurriculumManager {
  static final List<CelloCourseStage> stages = [
    // ====================================================
    // STAGE 1: 入门启蒙与第 1 把位基石 (Level 1)
    // ====================================================
    CelloCourseStage(
      id: 'stage_1',
      levelNumber: 1,
      name: '第一阶段 · 入门启蒙与第 1 把位基石',
      shortName: '入门启蒙',
      subtitle: '规范端正坐姿 · 四弦空弦共鸣 · 1把位全半音手架构筑',
      targetAudience: '零基础大提琴学习者、初学者、少儿启蒙及成人自学琴友',
      methodologyOverview:
          '本阶段重心在于建立科学健康的身体生理机能协调。杜绝耸肩、弓子下压或左手死抠琴颈等顽固不良习惯，建立纯净自然的共鸣音色与标准手架。',
      schoolPhilosophy:
          '【铃木镇一母语教学法 (Suzuki Method)】：听觉先行，先在脑海中建立对大提琴松香金黄共鸣音色的审美期待；通过模仿与小步渐进，将持琴与运弓内化为如同母语呼吸般的自然动作。',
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
        '《费夏尔：大提琴入门基础》 (Feuillard Daily Exercises)',
        '《克伦格尔：初级音阶与琶音训练》 (Klengel Scale Studies)',
      ],
      practiceGoals: [
        '能稳定拉出纯净饱满的4根空弦长音，无杂音与啸叫。',
        '掌握第1把位自然音符（C调/D调），准确辨析全音与半音手感。',
        '能够看着五线谱低音谱表顺畅跟弹入门经典曲目。',
      ],
      steps: [
        CurriculumStep(
          stepNumber: 1,
          title: '四弦空弦长弓共鸣与右手运弓平面',
          school: '传统大提琴生理力学发音体系',
          objective: '掌握C-G-D-A四根弦的右臂高度平面，运弓平直不歪斜，发音深沉饱满。',
          biomechanicsTips: [
            '右肩完全自然下沉，右大臂随运弓自然开启，手腕随运弓方向做极微小呼吸缓冲。',
            '弓毛平贴在指板与琴码的正中黄金分割点，下弓到弓尖大臂向前展开，上弓到弓根肘部顺应折回。',
          ],
          commonPitfalls: [
            '耸肩压弦：用手臂死力下压导致琴弦被扼杀发音，应依靠手臂天然自重重力沉弦。',
            '运弓走斜滑脱：下弓弓尖往身后撇，导致弓毛擦过指板发出吹风哨音。',
          ],
          passingCriteria: '连续拉奏4根空弦全弓，声音纯净无杂音，运弓轨迹始终与琴弦呈90度直角。',
          score: SampleScores.openStringsWarmup,
        ),
        CurriculumStep(
          stepNumber: 2,
          title: '第 1 把位大二度与全音手架',
          school: '铃木母语教学学派 (Suzuki Vol. 1)',
          objective: '建立D弦与A弦第1把位标准手架，掌握1指(E3/B3)与4指(G3/D4)八度音程框架。',
          biomechanicsTips: [
            '左手手指呈圆拱门型站立于指板，左手肘略微抬起与前臂成一直线，为小指按弦提供支撑力。',
            '拇指位于琴颈后方2指正相对位置，指腹轻贴，严禁虎口死死夹死琴颈。',
          ],
          commonPitfalls: [
            '4指(小指)关节塌陷：小指伸直无力拍打指板，导致音偏低，应保持第一二关节圆弧弯曲。',
            '手指倒向琴身：手指躺在弦上造成碰弦杂音，必须指尖垂直落弦。',
          ],
          passingCriteria: '流畅演奏《小星星》，D弦转A弦手架不散，音准容差控制在±15音分以内。',
          score: SampleScores.twinkleLittleStar,
        ),
        CurriculumStep(
          stepNumber: 3,
          title: '半音小二度指贴指密贴手型',
          school: '德奥古典大提琴手架体系',
          objective: '精准掌握1指(E3)与2指(F3)的半音密贴手型，感受大提琴全音与半音的生理指距差。',
          biomechanicsTips: [
            '1指与2指之间没有任何间隙，指甲侧边缘几乎轻轻碰触，2指紧跟1指下落。',
            '保留指原则：在演奏2指或4指时，低音1指仍稳定按在指板上作为音高定位锚点。',
          ],
          commonPitfalls: [
            '半音音距过大：初学者习惯把半音拉成全音，导致F3音偏高，必须在触觉上养成“贴牢”习惯。',
          ],
          passingCriteria: '在欢乐颂主题中，E3与F3的半音过渡准确无误，音高评测稳定处于绿区。',
          score: SampleScores.odeToJoyCello,
        ),
        CurriculumStep(
          stepNumber: 4,
          title: 'C大调两八度基础音阶与琶音',
          school: '克伦格尔音阶体系 (Klengel Studies)',
          objective: '贯穿IV(C)、III(G)、II(D)、I(A)四根琴弦的第1把位自然音阶与主三和弦分解琶音。',
          biomechanicsTips: [
            '换弦前右大臂提前20毫秒做微小垂直高度平滑抬升，使弓毛顺畅过渡至下一根弦。',
            '左手从一根弦转移到另一根弦时，手掌水平面与指板保持平行，手架不倾斜变形。',
          ],
          commonPitfalls: [
            '换弦磕碰杂音：直接用手指扭转弓杆触碰相邻弦，产生杂音，应由大臂和手腕协同圆弧换弦。',
          ],
          passingCriteria: '完整演奏两八度音阶与琶音，上下行平稳无断裂，节拍稳定在68 BPM。',
          score: SampleScores.cMajorTwoOctaveScale,
        ),
      ],
    ),

    // ====================================================
    // STAGE 2: 换弦圆弧、连弓与律动 (Level 2)
    // ====================================================
    CelloCourseStage(
      id: 'stage_2',
      levelNumber: 2,
      name: '第二阶段 · 换弦圆弧、连弓与律动',
      shortName: '初级进阶',
      subtitle: '多弦跨越平滑度 · 连音线均分弓长 · 顿弓咬弦与3/4拍律动',
      targetAudience: '已掌握第1把位基本手型，需要突破运弓僵硬与换弦卡顿的进阶琴童与学员',
      methodologyOverview:
          '本阶段开始进入大提琴经典练习曲体系。核心在于运弓动作的经济性与连贯性，训练左右手的同步呼吸配合，消除换弦换弓时的棱角。',
      schoolPhilosophy:
          '【德奥多尔茨霍尔学派 (Dotzauer) & 塞巴斯蒂安·李 (Sebastian Lee)】：德奥古典主义大提琴学派强调深沉的触弦深度、弹性的弓杆反作用力，以及歌唱性如人声般的连贯线条（Legato Cantabile）。',
      bowingTechniques: [
        '【大臂引导换弦】：从低音弦向高音弦换弦时，由右大臂提前微调角度引导手腕，动作平滑如波浪。',
        '【连弓运弓 (Legato)】：在一弓内均匀分配弓段，保证每一个音符时值与力度完全饱满匀称。',
        '【三拍子律动】：掌握3/4拍强-弱-弱圆舞曲节奏重拍自然下沉的运弓控制。',
      ],
      leftHandTechniques: [
        '【保留指法】：在按高音手指时，下方低音手指保持平贴在弦上，稳定左手手架基准。',
        '【4指(小指)强化】：训练小指独立站立与落弦发力，解决小指无力塌陷的问题。',
        '【下弓与上弓指距稳定性】：在运弓方向改变时，左手手指绝不动摇松弛。',
      ],
      recommendedBooks: [
        '《多尔茨霍尔：大提琴练习曲113首》第 1 册 (J.J.F. Dotzauer Op. 120)',
        '《塞巴斯蒂安·李：40首大提琴初级练习曲》Op. 31/101',
        '《巴赫：安娜·玛格达莱娜笔记本》 (J.S. Bach Notebook)',
      ],
      practiceGoals: [
        '能够流畅完成跨两根弦或三根弦的和弦分解琶音，运弓无断音。',
        '一弓拉4个音符或8个音符时，弓速平稳，声音连绵不断。',
        '掌握顿弓咬弦发音，重拍音质坚实有力。',
      ],
      steps: [
        CurriculumStep(
          stepNumber: 5,
          title: '3/4拍圆滑换弦与大臂波浪引导',
          school: '法比学派歌唱性运弓',
          objective: '训练3/4拍圆舞曲的强弱起伏律动，跨越I弦与II弦时的波浪形连贯换弦。',
          biomechanicsTips: [
            '第1拍下弓自然重力沉降产生温暖饱满的强拍，第2、3拍上弓轻盈收拢。',
            '换弦动作在两音符衔接处提前进行，由右大臂带动肘关节微调高低平面。',
          ],
          commonPitfalls: [
            '三拍子赶拍子或拉成平均拍，缺少圆舞曲优雅摇曳的律动感。',
          ],
          passingCriteria: '在80 BPM速度下完整跟奏《法国古老民谣》，换弦顺滑无碰撞杂音。',
          score: SampleScores.frenchFolkSong,
        ),
        CurriculumStep(
          stepNumber: 6,
          title: '德奥古典顿弓咬弦与发音爆发力',
          school: '多尔茨霍尔德奥学派 (Dotzauer Op. 120)',
          objective: '掌握顿弓 (Martelé) 咬弦触弦技巧，练习全弓与中弓之间的利落切换。',
          biomechanicsTips: [
            '起奏前食指对弓杆施加微小顺时针预压，运弓瞬间伴随手腕松弛释放出清脆爆发音。',
            '每个音符发音后立即保留轻微休止，让大提琴琴腔产生天然木质余鸣共振。',
          ],
          commonPitfalls: [
            '刮擦刺耳音：在弓毛未抓住琴弦时就拉动弓杆，产生“刺啦”摩擦声。',
          ],
          passingCriteria: '顿弓起奏坚实清晰，时值断开均匀，音阶分解和弦音准精准。',
          score: SampleScores.dotzauerEtudeNo1,
        ),
        CurriculumStep(
          stepNumber: 7,
          title: '优雅歌唱性连奏与弓段均分',
          school: '塞巴斯蒂安·李古典旋律学派 (Sebastian Lee)',
          objective: '一弓均匀连拉4个十六分音符，声音如歌唱般连绵起伏，左手保留指稳健。',
          biomechanicsTips: [
            '心理上将弓长划分为4等份，每一份分配一个音符，绝不在弓根处挥霍全部弓长。',
            '左手换指瞬间右手弓速保持完全恒定，避免因按指而产生的弓速顿挫。',
          ],
          commonPitfalls: [
            '弓尾音量发虚：上弓到弓尖处因缺乏杠杆力而声音骤减，需要食指适度补充自然力矩。',
          ],
          passingCriteria: '连音线内音量匀称，十六分音符颗粒饱满清晰，音符之间无突兀断点。',
          score: SampleScores.sebastianLeeEtude,
        ),
        CurriculumStep(
          stepNumber: 8,
          title: '巴赫古典宫廷舞曲律动与清晰分弓',
          school: '巴赫巴洛克复调风格学派',
          objective: '掌握巴洛克早期小步舞曲的分弓 (Detaché) 弹性触弦与强弱对句呼吸。',
          biomechanicsTips: [
            '以中弓为运弓核心区域，充分利用弓杆弹力自然反弹，声音清澈透明。',
            '下弓下沉有威仪感，上弓轻快向上收提，模拟古大提琴（Viola da Gamba）高贵音色。',
          ],
          commonPitfalls: [
            '分弓拖沓粘弦：音与音之间缺少巴洛克清晰的空气感间隔。',
          ],
          passingCriteria: '以112 BPM流畅跟练《巴赫小步舞曲》，节奏严谨且富有宫廷舞蹈弹性质感。',
          score: SampleScores.bachMinuet1,
        ),
      ],
    ),

    // ====================================================
    // STAGE 3: 把位拓展与低把位贯通 (Level 3)
    // ====================================================
    CelloCourseStage(
      id: 'stage_3',
      levelNumber: 3,
      name: '第三阶段 · 把位拓展与低把位贯通',
      shortName: '把位拓展',
      subtitle: '半把位探索 · 降号调式 · 第2把位与第3把位贯通',
      targetAudience: '已熟练掌握第1把位，准备向各调性把位全面拓展的进阶学员',
      methodologyOverview:
          '突破固定1把位的舒适区。大提琴由于指板宽长，低把位涵盖了半把位、第1把位、第2把位、第3把位。本阶段通过音阶与俄罗斯浪漫抒情乐曲，建立不同把位的几何间距手感。',
      schoolPhilosophy:
          '【费埃尔大提琴每日练习体系 (Louis Feuillard)】：强调左手手架各手指在各把位间的“间距等比收缩规律”；通过各把位音准自检法，让学生学会利用空弦泛音与共振自查音准。',
      bowingTechniques: [
        '【细致发音点控制】：根据乐曲调性情绪，在Sul Ordinario与Sul Tasto之间微调触弦点。',
        '【长乐句运弓分配】：克服长慢板中弓速不足的问题，训练超慢长弓的稳定平直。',
        '【重音与切分律动】：掌握巴洛克与浪漫派不同时代特征的重音表达。',
      ],
      leftHandTechniques: [
        '【半把位手型】：1指整体向琴枕退后半音（降B/降E），虎口与大拇指同步微后移。',
        '【第2/3把位手感】：手掌沿着琴颈平滑滑移，指间距随把位升高自然微缩。',
        '【保留指与预备指】：在跳进音程前，目标手指在空中提前就位，精准垂直敲击。',
      ],
      recommendedBooks: [
        '《费埃尔：大提琴每日练习》 (L. Feuillard Daily Exercises)',
        '《萨默尔：大提琴各把位练习曲》 (C. Schroeder Cello Method)',
        '《柴可夫斯基：少年钢琴曲集（大提琴改编版）》',
      ],
      practiceGoals: [
        '能准确分辨并演奏降号调式（F大调/G小调/D小调）中的半把位音符。',
        '在第1把位与第3把位之间平滑换把，音准偏移小于12音分。',
        '掌握慢长弓抒情揉弦的初期准备动作。',
      ],
      steps: [
        CurriculumStep(
          stepNumber: 9,
          title: '半把位 (Half Position) 探索与降号调式',
          school: '巴赫小步舞曲调性体系',
          objective: '掌握半把位（1指后退半音靠近弦枕）按弦手感，处理降B3、降E3等降号调式音符。',
          biomechanicsTips: [
            '整个左手手架连同大拇指整体向琴枕方向后退1.5厘米，绝不可单独掰歪1指。',
            '手指触弦点更贴近弦枕，手腕保持松弛平直，不耸肩不紧缩。',
          ],
          commonPitfalls: [
            '降B音按不够低：导致音准偏高，应利用耳朵主动对比D空弦与G空弦的三度共振。',
          ],
          passingCriteria: '流畅演奏巴赫G小调第二小步舞曲，降B与降E音准纯净，半把位转换自如。',
          score: SampleScores.bachMinuet2,
        ),
        CurriculumStep(
          stepNumber: 10,
          title: '第 2 把位与第 3 把位手架衔接',
          school: '英国古典民谣室内乐学派',
          objective: '突破低把位壁垒，手掌平滑滑移至第2把位与第3把位，体验大提琴中低音区韵味。',
          biomechanicsTips: [
            '换把时由左大臂轻轻带动手腕向上滑动，拇指在琴颈后背同步平滑滑移。',
            '到达目标把位后，手指自然沉落琴弦，不依靠手掌挤压琴颈。',
          ],
          commonPitfalls: [
            '换把停顿卡顿：滑移时右手运弓突然停滞，换把必须在右手运弓连绵中自然完成。',
          ],
          passingCriteria: '在《绿袖子》古曲中，2把位与3把位旋律连贯歌唱，无突兀换把音痕。',
          score: SampleScores.greensleeves,
        ),
        CurriculumStep(
          stepNumber: 11,
          title: '俄罗斯忧郁深情旋律与低把位贯通',
          school: '柴可夫斯基俄罗斯浪漫乐派',
          objective: '以深沉幽微的大提琴音色，贯通1至3把位抒情旋律，掌握如歌慢长弓控制。',
          biomechanicsTips: [
            '弓毛贴近琴码2区发音，运弓速度保持深沉均匀，赋予G小调旋律深邃的木质忧郁感。',
            '左手换把滑音控制在微不可察的优雅范围内，如同大提琴在轻声诉说。',
          ],
          commonPitfalls: [
            '慢长弓发抖：右臂缺乏重力支撑导致弓尖颤抖，应放松手腕将力量通过食指平稳压入弦中。',
          ],
          passingCriteria: '完整演绎柴可夫斯基《古老法国歌曲》，3/4拍慢板呼吸深沉，乐句完整。',
          score: SampleScores.tchaikovskyOldFrenchSong,
        ),
        CurriculumStep(
          stepNumber: 12,
          title: '费埃尔四指平衡与保留指独立性',
          school: '费埃尔每日音准机能学派',
          objective: '训练四根手指在各把位下的独立起落速度，强化手架结构，建立手指肌肉记忆。',
          biomechanicsTips: [
            '高音按弦时低音手指平贴指板保留，形成指板上的“手掌拱形立桥”。',
            '每个手指抬起时依靠掌指关节自然回弹，落指时果断弹性敲击指板。',
          ],
          commonPitfalls: [
            '抬指过高：手指抬起过高导致落指速度慢且音准不稳定，指尖距弦应保持约1厘米。',
          ],
          passingCriteria: '在72 BPM稳定节拍下均匀完成音阶模进练习，四指平衡度评测达到90%以上。',
          score: SampleScores.feuillardPositionStudy,
        ),
      ],
    ),

    // ====================================================
    // STAGE 4: 中级中枢与第 4 把位同指换把 (Level 4)
    // ====================================================
    CelloCourseStage(
      id: 'stage_4',
      levelNumber: 4,
      name: '第四阶段 · 中级中枢与第 4 把位同指换把',
      shortName: '中级跨越',
      subtitle: '琴颈结合部黄金锚定 · 同指滑移换把 · 浪漫抒情大作',
      targetAudience: '开始由低把位向中把位跨越的大提琴中级学员，准备考级4-6级',
      methodologyOverview:
          '第4把位是大提琴演奏的“中流砥柱”。大提琴由于琴身体积大，琴颈接缝处的拐角为拇指提供了天然的几何锚点。本阶段以此为依托突破低把位束缚，唤醒大提琴醉人的歌唱性。',
      schoolPhilosophy:
          '【法比学派传世抒情法典 (French-Belgian School)】：强调大提琴独一无二的高贵咏叹音色；以圣桑《天鹅》与舒曼《梦幻曲》为教材，掌握同指换把与大臂驱动揉弦（Vibrato）的黄金配合。',
      bowingTechniques: [
        '【歌唱性揉弦配合】：运弓发音点靠近琴码，弓毛稍倾斜贴弦，提供充足的声音阻尼与穿透力。',
        '【换把轻弓配合】：换把滑动瞬间，右弓微松压力避免拉出粗糙刺耳滑音，到位后重新饱满发音。',
        '【长线条呼吸】：弓法的换弓完全融入乐句呼吸，连绵无迹。',
      ],
      leftHandTechniques: [
        '【第4把位黄金锚定】：大拇指自然落在大提琴琴颈根部拐角凹槽处，手掌微微环抱琴身。',
        '【手臂引导换把】：严禁用手指主动去够高音，必须由左大臂带动手腕向前平滑推送滑移。',
        '【共鸣音核对】：第4把位A弦4指(G4)与G空弦共振，D弦1指(A3)与A空弦共鸣，形成自我校音习惯。',
      ],
      recommendedBooks: [
        '《塞夫契克：大提琴换把与双音练习》Op. 8 (O. Ševčík)',
        '《圣桑：动物狂欢节·天鹅原版大提琴谱》',
        '《舒曼：梦幻曲 Op. 15 No. 7》',
      ],
      practiceGoals: [
        '在1把位与4把位之间盲按无缝滑移，音准容差保持在±10音分以内。',
        '能完整演奏《天鹅》等经典抒情大提琴传世旋律。',
        '掌握舒曼《梦幻曲》高音抒情乐句，揉弦自然均匀。',
      ],
      steps: [
        CurriculumStep(
          stepNumber: 13,
          title: '第 4 把位琴颈黄金凹槽几何锚定',
          school: '圣桑大提琴传世歌唱体系',
          objective: '以左手拇指卡在琴颈结合处拐角凹槽为锚点，掌握第4把位高音G4、F#4的纯净音准。',
          biomechanicsTips: [
            '大拇指自然贴在琴颈根部的弧形凹槽中，形成天然空间坐标，手腕微躬环抱琴肩。',
            '4指G4按响时与G空弦产生泛音同振共鸣，琴腔轰鸣即证明音准绝对准确。',
          ],
          commonPitfalls: [
            '拇指移位脱扣：拇指滑出凹槽导致失去定位基准，整个第4把位音准偏低。',
          ],
          passingCriteria: '完整演绎圣桑《天鹅》主题，第4把位高音歌唱如歌，音高准确度稳定在95%以上。',
          score: SampleScores.theSwanTheme,
        ),
        CurriculumStep(
          stepNumber: 14,
          title: '同指滑移换把 (Same-Finger Glissando Shift)',
          school: '勃拉姆斯维也纳浪漫乐派',
          objective: '学习大提琴最常用的“同指换把”技巧，从第1把位向第4把位平滑滑移，音色温柔如摇篮。',
          biomechanicsTips: [
            '换把滑行瞬间右手运弓压力减轻30%，左手原手指轻轻在弦面上轻贴滑行至目标音。',
            '到达目标音后，右手运弓重新恢复丰满共鸣，产生极具感染力的声乐滑移感。',
          ],
          commonPitfalls: [
            '滑音粗暴如刹车：换把过程中死死按住琴弦导致发出刺耳尖叫声，滑弦时必须如羽毛轻掠。',
          ],
          passingCriteria: '在《勃拉姆斯摇篮曲》中，1把位至4把位同指换把温婉如丝，无粗糙滑音。',
          score: SampleScores.brahmsLullaby,
        ),
        CurriculumStep(
          stepNumber: 15,
          title: '浪漫派高品位发音与大臂驱动揉弦',
          school: '舒曼浪漫主义钢琴-提琴诗篇',
          objective: '掌握舒曼《梦幻曲》第4把位高音A弦F4(65)的浪漫诗意发音，大臂驱动连绵揉弦。',
          biomechanicsTips: [
            '揉弦动作源于左大臂和小臂的协同扇形摆动，带动指尖在弦上做前后滚动。',
            '运弓极为柔和深邃，贴近琴码2区，长连音在一弓内保持气息平稳延伸。',
          ],
          commonPitfalls: [
            '手指局部抽搐式揉弦：仅靠手指关节晃动产生紧张刺耳的羊叫声，揉弦必须宽广深沉。',
          ],
          passingCriteria: '舒曼《梦幻曲》乐句长线条呼吸从容不迫，高音揉弦松弛深情，音色通透。',
          score: SampleScores.schumannTraumerei,
        ),
        CurriculumStep(
          stepNumber: 16,
          title: '戈特曼流动琶音换把机能训练',
          school: '戈特曼大提琴技术练习曲体系',
          objective: '训练由低把位向第4把位连续跨弦八分音符高速流动，动作极简，手架不散。',
          biomechanicsTips: [
            '换把过程中左肘提前微调引导，手腕顺应滑动，动作幅度绝不超过琴颈几何极限。',
            '右手跨弦运弓与左手按指做微秒级咬合，十六分音符节奏严丝合缝。',
          ],
          commonPitfalls: [
            '速度加快时音准塌陷：换把过头导致音偏高，必须在大脑中提前听辨目标音高。',
          ],
          passingCriteria: '在92 BPM速度下流畅完成戈特曼流动琶音，音阶上下行均匀清晰无脱节。',
          score: SampleScores.goltermannEtude,
        ),
      ],
    ),

    // ====================================================
    // STAGE 5: 换把穿梭、双音与快速技巧 (Level 5)
    // ====================================================
    CelloCourseStage(
      id: 'stage_5',
      levelNumber: 5,
      name: '第五阶段 · 换把穿梭、双音与快速技巧',
      shortName: '换把穿梭',
      subtitle: '三八度音阶体系 · 双弦和声运弓 · 6/8拍欢快弹跳弓',
      targetAudience: '具备扎实中级水平的大提琴演奏者，准备考级7-8级或乐团骨干',
      methodologyOverview:
          '全琴颈的彻底贯通与左右手技术极限突破。涵盖三八度音阶体系、双音和弦和声平衡、弹跳弓（Spiccato）以及复杂的西西里复合节拍，技术表现力大幅跃升。',
      schoolPhilosophy:
          '【克伦格尔音阶全息体系 (Julius Klengel)】：莱比锡大提琴学派奠基人克伦格尔确立的调性地图；要求演奏者在三八度大音阶与和弦分解中游刃有余，指板如履平地。',
      bowingTechniques: [
        '【双弦平面平衡】：弓毛同时均匀贴附在相邻两根弦中央，发音饱满平衡无偏向。',
        '【弹跳弓 (Spiccato)】：利用弓子自然平衡点处的弹性，以轻盈手腕手指出力，反弹颗粒如同珍珠。',
        '【复杂附点与切分】：处理6/8拍快速复合舞曲的重音层次，轻盈而不失从容。',
      ],
      leftHandTechniques: [
        '【三八度音阶指法规律】：掌握1-2-4与1-2-3在高把位的自然过渡，同指换把动作极度微小。',
        '【双音和弦手架】：左手两指同时准确按在两根弦上，手指独立立起不碰触相邻弦。',
        '【高速换把预备动作】：眼睛与耳朵先于手指到达目标把位，肌肉记忆达到本能化。',
      ],
      recommendedBooks: [
        '《克伦格尔：大提琴音阶体系》(J. Klengel Cello Scale Studies)',
        '《巴赫：六首无伴奏大提琴组曲·第一组曲》(BWV 1007 Gigue)',
        '《福雷：西西里舞曲 Op. 78》',
      ],
      practiceGoals: [
        '三八度C大调音阶上下行速度达到80 BPM，音准完美无暇。',
        '双音圣咏和弦两弦音量平衡，和声共鸣深沉。',
        '巴赫吉格舞曲弹跳弓颗粒分明，节奏充满欢欣动力。',
      ],
      steps: [
        CurriculumStep(
          stepNumber: 17,
          title: '克伦格尔 C 大调三八度大师音阶体系',
          school: '莱比锡克伦格尔音阶全息体系',
          objective: '从IV弦最低音C2一路贯穿直达I弦最高音C5，跨越全琴颈高低把位。',
          biomechanicsTips: [
            '由低把位向颈把位、高把位攀升时，左手肘自然抬升，手腕顺应向琴身靠拢。',
            '换弦与换把交错进行，指间距随着把位升高自然缩短，保持等音律纯净音准。',
          ],
          commonPitfalls: [
            '高把位音距未收拢：高音区按弦指距若仍按低把位张开，音准会严重跑偏偏高。',
          ],
          passingCriteria: '完整演奏三八度音阶与琶音，高低把位衔接如丝般顺滑，节奏稳定。',
          score: SampleScores.klengelScaleStudy,
        ),
        CurriculumStep(
          stepNumber: 18,
          title: '双音平衡运弓与圣咏和声共鸣',
          school: '巴赫复调双弦和声体系',
          objective: '掌握双音和弦运弓（双弦接触平面），左手双指同时立弦发音，感受和声共振。',
          biomechanicsTips: [
            '右手运弓平面精准停留在相邻两弦正夹角处，让弓毛以相同重力同时接触两弦。',
            '左手两指各自独立站立，第一关节绝不塌陷倒伏，避免压瘪邻弦产生哑音。',
          ],
          commonPitfalls: [
            '偏弦问题：弓毛只碰到一根弦而漏掉另一根，必须微调大臂高度找到双弦平衡点。',
          ],
          passingCriteria: '在巴赫圣咏练习中，双弦持续共鸣饱满，双音音程协和纯净无杂音。',
          score: SampleScores.bachDoubleStopChorale,
        ),
        CurriculumStep(
          stepNumber: 19,
          title: '6/8 拍吉格舞曲欢快弹跳弓 (Spiccato)',
          school: '巴赫巴洛克欢快舞曲体系',
          objective: '掌握中弓弹性平衡点上的弹跳弓法，6/8拍欢快跳跃，十六分音符颗粒剔透。',
          biomechanicsTips: [
            '右手指关节放松富有弹性，依靠弓子自身弹力从弦上自然弹起，不可用手臂猛力敲打。',
            '换弦动作以右前臂小幅度圆弧转动完成，弓毛自然划出抛物线弹跳轨迹。',
          ],
          commonPitfalls: [
            '用死力敲弦：把弹跳弓做成砸琴动作，发出粗硬的噪音，弹跳弓核心在于“顺应反弹”。',
          ],
          passingCriteria: '在84 BPM速度下完整演绎巴赫第一组曲《吉格舞曲》，弹跳轻灵充满跃动感。',
          score: SampleScores.bachSuite1Gigue,
        ),
        CurriculumStep(
          stepNumber: 20,
          title: '法式典雅附点节奏与西西里舞曲',
          school: '福雷法兰西印象典雅乐派',
          objective: '掌握福雷《西西里舞曲》典型的6/8拍附点长短律动，高把位音色高贵典雅。',
          biomechanicsTips: [
            '附点八分音符饱满延伸，十六分音符轻巧回提，运弓呈现法式沙龙细腻委婉质感。',
            '高音区触弦点微向琴码靠近，弓速适中，音色带有长笛般的纯净透明感。',
          ],
          commonPitfalls: [
            '附点节奏拉成三连音：附点音符时值必须精准饱满，弱拍轻盈不抢拍。',
          ],
          passingCriteria: '以54 BPM深情跟奏福雷《西西里舞曲》，乐句高贵典雅，节奏律动无瑕疵。',
          score: SampleScores.faureSicilienne,
        ),
      ],
    ),

    // ====================================================
    // STAGE 6: 大师巅峰与巴赫无伴奏复调 (Level 6)
    // ====================================================
    CelloCourseStage(
      id: 'stage_6',
      levelNumber: 6,
      name: '第六阶段 · 大师巅峰与巴赫无伴奏复调',
      shortName: '大师名作',
      subtitle: '巴赫大提琴圣经 · 隐伏声部复调 · 拇指把位与音乐会技巧',
      targetAudience: '大提琴高级演奏者、音乐学院专业生、艺考生及资深大提琴家',
      methodologyOverview:
          '大提琴艺术殿堂的终极巅峰。巴赫《六首无伴奏大提琴组曲》（BWV 1007-1012）是大提琴家一生的圣经；杜波特与波佩尔高级练习曲则代表了浪漫派器乐演艺的技巧极致。',
      schoolPhilosophy:
          '【巴赫无伴奏复调圣经 & 波佩尔大提琴高等学堂 (David Popper)】：单旋律乐器展现交响多声部架构；通过极速分解和弦、跨弦扫弦、拇指把位（Thumb Position）八度与高八度飞跃，实现大提琴交响化。',
      bowingTechniques: [
        '【多声部复调层次】：在单线条十六分音符中通过触弦点与微力矩切换，清晰呈现低音与内声部。',
        '【长线条宏大呼吸】：弓法的换弓完全融入乐曲架构，气势磅礴如大教堂管风琴。',
        '【音乐会飞跃跳弓】：大幅度跨越3-4根琴弦的飞跃式运弓，精准击弦无迟滞。',
      ],
      leftHandTechniques: [
        '【拇指把位 (Thumb Position)】：大拇指侧面横按弦长中点（八度泛音处），1/2/3指呈小提琴式精密站立。',
        '【十度与高八度双音】：极高技巧要求下的指距精准控制与无缝连贯滑行。',
        '【全把位自由穿梭】：从最低音C2到指板极高音区无任何盲区与迟滞。',
      ],
      recommendedBooks: [
        '《巴赫：六首无伴奏大提琴组曲》BWV 1007-1012 (J.S. Bach)',
        '《杜波特：21首大提琴练习曲》 (J.L. Duport 21 Etudes)',
        '《波佩尔：40首大提琴高级练习曲》Op. 73 (D. Popper High School of Cello Playing)',
      ],
      practiceGoals: [
        '能从容流畅跟练《巴赫第1无伴奏前奏曲》，十六分音符节奏稳定在70-80 BPM，声部层次清晰。',
        '巴赫《萨拉班德》慢板复调深邃庄严，低音根音稳固。',
        '能攻克杜波特与波佩尔高级技巧练习曲，达到音乐会独奏水准。',
      ],
      steps: [
        CurriculumStep(
          stepNumber: 21,
          title: '巴赫第一组曲·前奏曲 (BWV 1007 Prelude)',
          school: '巴赫大提琴圣经复调体系',
          objective: '攻克大提琴终极试金石，十六分音符连续跨弦波浪，清晰勾勒低音声部与主旋律。',
          biomechanicsTips: [
            '以低音弦G2为柱石，右手大臂提供深沉的重力基准，小臂与手腕做轻巧的连环波浪摆动。',
            '第一拍低音音符给予足够的共鸣延音，让低音在听觉空间中持续萦绕支撑上方分解和弦。',
          ],
          commonPitfalls: [
            '十六分音符机械赶拍：拉成冰冷的缝纫机声音，失去巴洛克波浪式的潮起潮落呼吸感。',
          ],
          passingCriteria: '在72 BPM稳定曲速下完整演奏全曲，连续跨弦丝滑无磕碰，声部层次清晰分明。',
          score: SampleScores.bachSuiteNo1Prelude,
        ),
        CurriculumStep(
          stepNumber: 22,
          title: '巴赫第一组曲·萨拉班德舞曲 (BWV 1007 Sarabande)',
          school: '巴赫深邃复调慢板体系',
          objective: '掌握巴洛克庄重萨拉班德舞曲第二拍重音特征，以极度深沉的音色表达哲思。',
          biomechanicsTips: [
            '每一小节第二拍给予充足的弓长与沉重发音，运弓贴近琴码2区，琴弦振动充分深入。',
            '双音和弦发音果断扎实，低音基音深沉，高音旋律线纯净如晚钟。',
          ],
          commonPitfalls: [
            '把第一拍拉成重音：萨拉班德核心舞蹈律动在第二拍，第一拍应沉静引入，第二拍凝聚力量。',
          ],
          passingCriteria: '以52 BPM深沉从容演奏巴赫萨拉班德，重音律动精准，复调层次深邃庄重。',
          score: SampleScores.bachSuite1Sarabande,
        ),
        CurriculumStep(
          stepNumber: 23,
          title: '杜波特第 7 首练习曲 (Duport 21 Etudes)',
          school: '杜波特现代大提琴技术宪法',
          objective: '攻克杜波特高级换把连音绝技，高把位高速音阶跑动，左手落指颗粒饱满如碎金。',
          biomechanicsTips: [
            '高把位拇指轻轻随手掌向上滑动，手指紧凑拱起，指尖像精密微型锤子敲击琴弦。',
            '右手全弓连线内弓速恒定如钟表齿轮，左右手换指与弓向切换达到绝对同步。',
          ],
          commonPitfalls: [
            '高速时手指发粘：手指抬起迟钝导致两个音符相互粘连含糊，必须保持掌指关节弹性回弹。',
          ],
          passingCriteria: '在88 BPM速度下流畅完成杜波特高级换把音阶跑动，音高评测稳定处于绿区。',
          score: SampleScores.duportEtude7,
        ),
        CurriculumStep(
          stepNumber: 24,
          title: '波佩尔 40 首高级练习曲 No. 1 (Op. 73)',
          school: '波佩尔高等大提琴学堂 (David Popper)',
          objective: '大提琴辉煌技巧大成：大幅度跨弦琶音冲刺，拇指把位八度与飞跃跳弓，独奏家风范。',
          biomechanicsTips: [
            '右臂如同大鸟展翅，在四根琴弦间做大幅度纵向大臂圆弧划动，击弦瞬间爆发力十足。',
            '左手大拇指横按弦上充当活动琴枕，各手指在高音区呈小提琴式微型手架精密敲击。',
          ],
          commonPitfalls: [
            '大幅跨弦时碰触杂弦：大臂角度调整幅度过大或滞后，大臂必须在击弦前微秒级就位。',
          ],
          passingCriteria: '以100 BPM激情演绎波佩尔第一练习曲，跨弦琶音流畅澎湃，展现音乐会独奏锋芒。',
          score: SampleScores.popperEtude1,
        ),
      ],
    ),
  ];

  /// Flat list of all 24 progressive steps across the entire curriculum.
  static List<CurriculumStep> get allSteps =>
      stages.expand((s) => s.steps).toList();

  /// Finds the corresponding curriculum step for a given score ID.
  static CurriculumStep? getStepForScore(String scoreId) {
    for (final step in allSteps) {
      if (step.score.id == scoreId) return step;
    }
    return null;
  }

  /// Category filter chips for score selection and curriculum overview.
  static List<String> get stageFilters => [
        '全部曲目',
        '入门启蒙',
        '初级进阶',
        '把位拓展',
        '中级跨越',
        '换把穿梭',
        '大师名作',
      ];
}
