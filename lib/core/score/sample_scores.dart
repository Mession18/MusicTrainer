import '../cello/cello_constants.dart';
import '../cello/fingerboard_mapper.dart';
import 'score_model.dart';

class SampleScores {
  static List<MusicalScore> get defaultScores => allCurriculumScores;

  static List<MusicalScore> get allCurriculumScores => [
        // Stage 1: 入门启蒙与第 1 把位基石 (Level 1)
        openStringsWarmup,
        twinkleLittleStar,
        odeToJoyCello,
        cMajorTwoOctaveScale,

        // Stage 2: 换弦圆弧、连弓与律动 (Level 2)
        frenchFolkSong,
        dotzauerEtudeNo1,
        sebastianLeeEtude,
        bachMinuet1,

        // Stage 3: 把位拓展与低把位贯通 (Level 3)
        bachMinuet2,
        greensleeves,
        tchaikovskyOldFrenchSong,
        feuillardPositionStudy,

        // Stage 4: 中级中枢与第 4 把位同指换把 (Level 4)
        theSwanTheme,
        brahmsLullaby,
        schumannTraumerei,
        goltermannEtude,

        // Stage 5: 换把穿梭、双音与快速技巧 (Level 5)
        klengelScaleStudy,
        bachDoubleStopChorale,
        bachSuite1Gigue,
        faureSicilienne,

        // Stage 6: 大师巅峰与巴赫无伴奏复调 (Level 6)
        bachSuiteNo1Prelude,
        bachSuite1Sarabande,
        duportEtude7,
        popperEtude1,
      ];

  /// Internal helper to construct a clean, consistent MusicalScore
  static MusicalScore _createScore({
    int numerator = 4,
    int denominator = 4,
    Map<int, CelloPosition> positions = const {},
    required String id,
    required String title,
    required String composer,
    required String keySignature,
    required double tempoBpm,
    required String stageLevel,
    required int difficultyStars,
    required List<String> tags,
    required String teachingFocus,
    required List<List<List<dynamic>>> measuresData,
  }) {
    int idCounter = 1;
    final measures = <ScoreMeasure>[];
    double currentBeat = 0.0;

    for (int m = 0; m < measuresData.length; m++) {
      final mNum = m + 1;
      final mNotes = <ScoreNote>[];
      for (final n in measuresData[m]) {
        final midi = n[0] as int;
        final name = n[1] as String;
        final oct = n[2] as int;
        final dur = (n[3] as num).toDouble();
        mNotes.add(ScoreNote(
          id: idCounter++,
          midi: midi,
          fingering: positions.containsKey(midi) ? FingerboardMapper.getRecommendedFingering(midi, preferredPosition: positions[midi]) : null,
          noteName: name,
          octave: oct,
          durationBeats: dur,
          startBeat: currentBeat,
          measureNumber: mNum,
        ));
        currentBeat += dur;
      }
      final expected = numerator * 4.0 / denominator;
      final length = currentBeat - mNotes.first.startBeat;
      final pickup = m == 0 && length < expected;
      assert(pickup || length == expected, 'Unexpected bar length in $id, bar $mNum');
      measures.add(ScoreMeasure(
        number: mNum, notes: mNotes,
        timeSignatureNumerator: numerator, timeSignatureDenominator: denominator,
        isPickup: pickup,
      ));
    }

    return MusicalScore(
      id: id,
      title: title,
      composer: composer,
      keySignature: keySignature,
      tempoBpm: tempoBpm,
      stageLevel: stageLevel,
      difficultyStars: difficultyStars,
      tags: tags,
      teachingFocus: teachingFocus,
      measures: measures,
    );
  }

  // ==========================================
  // STAGE 1: 入门启蒙与第 1 把位基石 (Level 1)
  // ==========================================

  /// Step 1: Open Strings Resonance Warmup
  static MusicalScore get openStringsWarmup => _createScore(
        id: 'open_strings_warmup',
        title: '四弦空弦长弓共鸣唤醒曲',
        composer: '传统大提琴发音基石',
        keySignature: 'C Major',
        tempoBpm: 60.0,
        stageLevel: '入门启蒙',
        difficultyStars: 1,
        tags: ['四弦空弦', '发音平面', '慢长弓'],
        teachingFocus: '右臂自然悬垂释放重力，体会C-G-D-A四根弦不同的右臂高低平面角度',
        measuresData: [
          [[36, 'C', 2, 4.0]],
          [[43, 'G', 2, 4.0]],
          [[50, 'D', 3, 4.0]],
          [[57, 'A', 3, 4.0]],
          [[57, 'A', 3, 2.0], [50, 'D', 3, 2.0]],
          [[43, 'G', 2, 2.0], [36, 'C', 2, 2.0]],
          [[36, 'C', 2, 4.0]],
        ],
      );

  /// Step 2: Twinkle Twinkle Little Star (D Major) - Suzuki Cello School Vol. 1
  static MusicalScore get twinkleLittleStar => _createScore(
        id: 'twinkle_little_star',
        title: '小星星变奏主题 (大提琴入门)',
        composer: 'W.A. Mozart / 铃木第1册',
        keySignature: 'D Major',
        tempoBpm: 76.0,
        stageLevel: '入门启蒙',
        difficultyStars: 1,
        tags: ['第 1 把位', '空弦过渡', '铃木第1册'],
        teachingFocus: 'D弦与A弦交替运弓，1把位1指(B3)与4指(G3)手型稳定立起',
        measuresData: [
          [[50, 'D', 3, 1.0], [50, 'D', 3, 1.0], [57, 'A', 3, 1.0], [57, 'A', 3, 1.0]],
          [[59, 'B', 3, 1.0], [59, 'B', 3, 1.0], [57, 'A', 3, 2.0]],
          [[55, 'G', 3, 1.0], [55, 'G', 3, 1.0], [54, 'F#', 3, 1.0], [54, 'F#', 3, 1.0]],
          [[52, 'E', 3, 1.0], [52, 'E', 3, 1.0], [50, 'D', 3, 2.0]],
          [[57, 'A', 3, 1.0], [57, 'A', 3, 1.0], [55, 'G', 3, 1.0], [55, 'G', 3, 1.0]],
          [[54, 'F#', 3, 1.0], [54, 'F#', 3, 1.0], [52, 'E', 3, 2.0]],
          [[57, 'A', 3, 1.0], [57, 'A', 3, 1.0], [55, 'G', 3, 1.0], [55, 'G', 3, 1.0]],
          [[54, 'F#', 3, 1.0], [54, 'F#', 3, 1.0], [52, 'E', 3, 2.0]],
          [[50, 'D', 3, 1.0], [50, 'D', 3, 1.0], [57, 'A', 3, 1.0], [57, 'A', 3, 1.0]],
          [[59, 'B', 3, 1.0], [59, 'B', 3, 1.0], [57, 'A', 3, 2.0]],
          [[55, 'G', 3, 1.0], [55, 'G', 3, 1.0], [54, 'F#', 3, 1.0], [54, 'F#', 3, 1.0]],
          [[52, 'E', 3, 1.0], [52, 'E', 3, 1.0], [50, 'D', 3, 2.0]],
        ],
      );

  /// Step 3: Ode to Joy (Beethoven)
  static MusicalScore get odeToJoyCello => _createScore(
        id: 'ode_to_joy_cello',
        title: '贝多芬：欢乐颂 (入门第1把位)',
        composer: 'L.v. Beethoven',
        keySignature: 'C Major',
        tempoBpm: 84.0,
        stageLevel: '入门启蒙',
        difficultyStars: 1,
        tags: ['C大调', '四指均衡', '全半音识别'],
        teachingFocus: 'E3(1指)与F3(2指)小二度紧贴半音手型，4指G3坚挺不塌陷',
        measuresData: [
          [[52, 'E', 3, 1.0], [52, 'E', 3, 1.0], [53, 'F', 3, 1.0], [55, 'G', 3, 1.0]],
          [[55, 'G', 3, 1.0], [53, 'F', 3, 1.0], [52, 'E', 3, 1.0], [50, 'D', 3, 1.0]],
          [[48, 'C', 3, 1.0], [48, 'C', 3, 1.0], [50, 'D', 3, 1.0], [52, 'E', 3, 1.0]],
          [[52, 'E', 3, 1.5], [50, 'D', 3, 0.5], [50, 'D', 3, 2.0]],
          [[52, 'E', 3, 1.0], [52, 'E', 3, 1.0], [53, 'F', 3, 1.0], [55, 'G', 3, 1.0]],
          [[55, 'G', 3, 1.0], [53, 'F', 3, 1.0], [52, 'E', 3, 1.0], [50, 'D', 3, 1.0]],
          [[48, 'C', 3, 1.0], [48, 'C', 3, 1.0], [50, 'D', 3, 1.0], [52, 'E', 3, 1.0]],
          [[50, 'D', 3, 1.5], [48, 'C', 3, 0.5], [48, 'C', 3, 2.0]],
        ],
      );

  /// Step 4: C Major Scale and Arpeggios (2 Octaves)
  static MusicalScore get cMajorTwoOctaveScale => _createScore(
        id: 'c_major_scale_2oct',
        title: 'C大调初级两八度音阶与琶音',
        composer: '克伦格尔基础音阶体系',
        keySignature: 'C Major',
        tempoBpm: 68.0,
        stageLevel: '入门启蒙',
        difficultyStars: 2,
        tags: ['两八度音阶', '琶音', '第 1 把位'],
        teachingFocus: '从IV弦C2平稳过渡至I弦C4，四弦连续换弦音阶与分解和弦基石',
        measuresData: [
          [[36, 'C', 2, 1.0], [38, 'D', 2, 1.0], [40, 'E', 2, 1.0], [41, 'F', 2, 1.0]],
          [[43, 'G', 2, 1.0], [45, 'A', 2, 1.0], [47, 'B', 2, 1.0], [48, 'C', 3, 1.0]],
          [[50, 'D', 3, 1.0], [52, 'E', 3, 1.0], [53, 'F', 3, 1.0], [55, 'G', 3, 1.0]],
          [[57, 'A', 3, 1.0], [59, 'B', 3, 1.0], [60, 'C', 4, 2.0]],
          [[59, 'B', 3, 1.0], [57, 'A', 3, 1.0], [55, 'G', 3, 1.0], [53, 'F', 3, 1.0]],
          [[52, 'E', 3, 1.0], [50, 'D', 3, 1.0], [48, 'C', 3, 1.0], [47, 'B', 2, 1.0]],
          [[45, 'A', 2, 1.0], [43, 'G', 2, 1.0], [41, 'F', 2, 1.0], [40, 'E', 2, 1.0]],
          [[38, 'D', 2, 1.0], [36, 'C', 2, 3.0]],
          [[36, 'C', 2, 1.0], [40, 'E', 2, 1.0], [43, 'G', 2, 1.0], [48, 'C', 3, 1.0]],
          [[52, 'E', 3, 1.0], [55, 'G', 3, 1.0], [60, 'C', 4, 2.0]],
          [[55, 'G', 3, 1.0], [52, 'E', 3, 1.0], [48, 'C', 3, 1.0], [43, 'G', 2, 1.0]],
          [[40, 'E', 2, 1.0], [36, 'C', 2, 3.0]],
        ],
      );

  // ==========================================
  // STAGE 2: 换弦圆弧、连弓与律动 (Level 2)
  // ==========================================

  /// Step 5: French Folk Song (Suzuki Cello School Vol. 1)
  static MusicalScore get frenchFolkSong => _createScore(
        numerator: 3,
        id: 'french_folk_song',
        title: '法国古老民谣 (换弦与歌唱)',
        composer: '法国传统民谣 / 铃木第1册',
        keySignature: 'D Major',
        tempoBpm: 80.0,
        stageLevel: '初级进阶',
        difficultyStars: 2,
        tags: ['3/4 拍', '换弦圆舞曲', '铃木第1册'],
        teachingFocus: '3/4拍圆舞曲强弱律动，右大臂引导圆滑换弦，避免手腕僵硬',
        measuresData: [
          [[57, 'A', 3, 1.0], [57, 'A', 3, 1.0], [57, 'A', 3, 1.0]],
          [[59, 'B', 3, 2.0], [57, 'A', 3, 1.0]],
          [[55, 'G', 3, 1.0], [54, 'F#', 3, 1.0], [52, 'E', 3, 1.0]],
          [[50, 'D', 3, 3.0]],
          [[54, 'F#', 3, 1.0], [54, 'F#', 3, 1.0], [54, 'F#', 3, 1.0]],
          [[55, 'G', 3, 2.0], [54, 'F#', 3, 1.0]],
          [[52, 'E', 3, 1.0], [50, 'D', 3, 1.0], [49, 'C#', 3, 1.0]],
          [[47, 'B', 2, 3.0]],
          [[50, 'D', 3, 1.0], [52, 'E', 3, 1.0], [54, 'F#', 3, 1.0]],
          [[55, 'G', 3, 2.0], [54, 'F#', 3, 1.0]],
          [[52, 'E', 3, 1.0], [54, 'F#', 3, 1.0], [52, 'E', 3, 1.0]],
          [[50, 'D', 3, 3.0]],
        ],
      );

  /// Step 6: Dotzauer Etude No. 1 (Op. 120)
  static MusicalScore get dotzauerEtudeNo1 => _createScore(
        id: 'dotzauer_etude_1',
        title: '多尔茨霍尔练习曲 No.1 (顿弓与全弓分配)',
        composer: 'J.J.F. Dotzauer Op. 120',
        keySignature: 'C Major',
        tempoBpm: 88.0,
        stageLevel: '初级进阶',
        difficultyStars: 2,
        tags: ['德奥经典', '顿弓咬弦', '弓段分配'],
        teachingFocus: '每个音符起奏前的“咬弦准备”，全弓与中弓之间的利落切换',
        measuresData: [
          [[48, 'C', 3, 1.0], [52, 'E', 3, 1.0], [55, 'G', 3, 1.0], [52, 'E', 3, 1.0]],
          [[48, 'C', 3, 1.0], [52, 'E', 3, 1.0], [55, 'G', 3, 2.0]],
          [[50, 'D', 3, 1.0], [53, 'F', 3, 1.0], [57, 'A', 3, 1.0], [53, 'F', 3, 1.0]],
          [[50, 'D', 3, 1.0], [53, 'F', 3, 1.0], [57, 'A', 3, 2.0]],
          [[55, 'G', 3, 1.0], [53, 'F', 3, 1.0], [52, 'E', 3, 1.0], [50, 'D', 3, 1.0]],
          [[48, 'C', 3, 1.0], [50, 'D', 3, 1.0], [52, 'E', 3, 1.0], [50, 'D', 3, 1.0]],
          [[48, 'C', 3, 2.0], [36, 'C', 2, 2.0]],
        ],
      );

  /// Step 7: Sebastian Lee Melodic Etude Op. 31
  static MusicalScore get sebastianLeeEtude => _createScore(
        numerator: 2,
        id: 'sebastian_lee_etude',
        title: '塞巴斯蒂安·李旋律练习曲 (歌唱性分弓)',
        composer: 'Sebastian Lee Op. 31',
        keySignature: 'G Major',
        tempoBpm: 92.0,
        stageLevel: '初级进阶',
        difficultyStars: 2,
        tags: ['连音歌唱', '音色圆润', '左手保留指'],
        teachingFocus: '一弓两音或四音的匀速运弓，左手保留低音手指保障手架稳定',
        measuresData: [
          [[43, 'G', 2, 0.5], [47, 'B', 2, 0.5], [50, 'D', 3, 0.5], [55, 'G', 3, 0.5]],
          [[54, 'F#', 3, 0.5], [52, 'E', 3, 0.5], [50, 'D', 3, 1.0]],
          [[45, 'A', 2, 0.5], [48, 'C', 3, 0.5], [52, 'E', 3, 0.5], [57, 'A', 3, 0.5]],
          [[55, 'G', 3, 0.5], [54, 'F#', 3, 0.5], [52, 'E', 3, 1.0]],
          [[50, 'D', 3, 0.5], [54, 'F#', 3, 0.5], [57, 'A', 3, 0.5], [62, 'D', 4, 0.5]],
          [[59, 'B', 3, 0.5], [57, 'A', 3, 0.5], [55, 'G', 3, 1.0]],
          [[43, 'G', 2, 2.0]],
        ],
      );

  /// Step 8: Bach Minuet in G (BWV Anh. 114)
  static MusicalScore get bachMinuet1 => _createScore(
        numerator: 3,
        id: 'bach_minuet_1',
        title: '巴赫：G大调第一小步舞曲 (BWV Anh. 114)',
        composer: 'J.S. Bach',
        keySignature: 'G Major',
        tempoBpm: 112.0,
        stageLevel: '初级进阶',
        difficultyStars: 2,
        tags: ['巴洛克舞曲', '3/4 拍', '古典名篇'],
        teachingFocus: '巴洛克分弓清晰利落，重拍沉稳优雅，弱拍轻盈提起',
        measuresData: [
          [[50, 'D', 3, 1.0], [43, 'G', 2, 0.5], [45, 'A', 2, 0.5], [47, 'B', 2, 0.5], [48, 'C', 3, 0.5]],
          [[50, 'D', 3, 1.0], [43, 'G', 2, 1.0], [43, 'G', 2, 1.0]],
          [[52, 'E', 3, 1.0], [48, 'C', 3, 0.5], [50, 'D', 3, 0.5], [52, 'E', 3, 0.5], [54, 'F#', 3, 0.5]],
          [[55, 'G', 3, 1.0], [43, 'G', 2, 1.0], [43, 'G', 2, 1.0]],
          [[48, 'C', 3, 1.0], [50, 'D', 3, 0.5], [48, 'C', 3, 0.5], [47, 'B', 2, 0.5], [45, 'A', 2, 0.5]],
          [[47, 'B', 2, 1.0], [48, 'C', 3, 0.5], [47, 'B', 2, 0.5], [45, 'A', 2, 0.5], [43, 'G', 2, 0.5]],
          [[45, 'A', 2, 1.0], [47, 'B', 2, 0.5], [45, 'A', 2, 0.5], [43, 'G', 2, 0.5], [42, 'F#', 2, 0.5]],
          [[43, 'G', 2, 3.0]],
        ],
      );

  // ==========================================
  // STAGE 3: 把位拓展与低把位贯通 (Level 3)
  // ==========================================

  /// Step 9: Bach Minuet in G minor (BWV Anh. 115) - Half Position
  static MusicalScore get bachMinuet2 => _createScore(
        numerator: 3,
        id: 'bach_minuet_2',
        title: '巴赫：G小调第二小步舞曲 (BWV Anh. 115 半把位)',
        composer: 'J.S. Bach',
        keySignature: 'G minor',
        tempoBpm: 104.0,
        stageLevel: '把位拓展',
        difficultyStars: 3,
        tags: ['半把位', '降号调式', '巴洛克慢板'],
        teachingFocus: '降B音与降E音半把位（1指后退半音靠近弦枕），左手手架整体微缩',
        measuresData: [
          [[58, 'Bb', 3, 2.0], [57, 'A', 3, 1.0]],
          [[55, 'G', 3, 2.0], [54, 'F#', 3, 1.0]],
          [[55, 'G', 3, 1.0], [57, 'A', 3, 1.0], [50, 'D', 3, 1.0]],
          [[58, 'Bb', 3, 3.0]],
          [[62, 'D', 4, 1.0], [60, 'C', 4, 1.0], [58, 'Bb', 3, 1.0]],
          [[60, 'C', 4, 1.0], [58, 'Bb', 3, 1.0], [57, 'A', 3, 1.0]],
          [[58, 'Bb', 3, 1.0], [55, 'G', 3, 1.0], [54, 'F#', 3, 1.0]],
          [[55, 'G', 3, 3.0]],
        ],
      );

  /// Step 10: Greensleeves (English Traditional) - 2nd & 3rd Position
  static MusicalScore get greensleeves => _createScore(
        numerator: 3,
        id: 'greensleeves_theme',
        positions: {47: CelloPosition.second, 48: CelloPosition.second, 50: CelloPosition.third},
        title: '英国传统名曲：绿袖子 (第2/3把位)',
        composer: '英国传统民谣',
        keySignature: 'A minor',
        tempoBpm: 76.0,
        stageLevel: '把位拓展',
        difficultyStars: 3,
        tags: ['第2把位', '第3把位', '抒情歌唱'],
        teachingFocus: '左手平滑滑动进入第2与第3把位，大臂带动，虎口保持松弛',
        measuresData: [
          [[45, 'A', 2, 1.0]],
          [[48, 'C', 3, 2.0], [50, 'D', 3, 1.0]],
          [[52, 'E', 3, 1.5], [53, 'F', 3, 0.5], [52, 'E', 3, 1.0]],
          [[50, 'D', 3, 2.0], [45, 'A', 2, 1.0]],
          [[47, 'B', 2, 1.5], [48, 'C', 3, 0.5], [47, 'B', 2, 1.0]],
          [[45, 'A', 2, 2.0], [45, 'A', 2, 1.0]],
          [[44, 'G#', 2, 1.5], [45, 'A', 2, 0.5], [47, 'B', 2, 1.0]],
          [[44, 'G#', 2, 2.0], [40, 'E', 2, 1.0]],
          [[45, 'A', 2, 3.0]],
        ],
      );

  /// Step 11: Tchaikovsky Old French Song (Op. 39 No. 16)
  static MusicalScore get tchaikovskyOldFrenchSong => _createScore(
        numerator: 3,
        id: 'tchaikovsky_old_french_song',
        positions: {55: CelloPosition.third, 57: CelloPosition.third},
        title: '柴可夫斯基：古老法国歌曲 (Op. 39 No. 16)',
        composer: 'P.I. Tchaikovsky',
        keySignature: 'G minor',
        tempoBpm: 86.0,
        stageLevel: '把位拓展',
        difficultyStars: 3,
        tags: ['俄罗斯抒情', '低把位贯通', '忧郁如歌'],
        teachingFocus: '3/4拍柔美如歌线条，第1至第3把位换把平稳，避免粗糙滑音',
        measuresData: [
          [[55, 'G', 3, 1.0], [57, 'A', 3, 1.0], [58, 'Bb', 3, 1.0]],
          [[60, 'C', 4, 2.0], [58, 'Bb', 3, 1.0]],
          [[57, 'A', 3, 1.0], [55, 'G', 3, 1.0], [54, 'F#', 3, 1.0]],
          [[55, 'G', 3, 2.0], [50, 'D', 3, 1.0]],
          [[55, 'G', 3, 1.0], [57, 'A', 3, 1.0], [58, 'Bb', 3, 1.0]],
          [[60, 'C', 4, 2.0], [62, 'D', 4, 1.0]],
          [[58, 'Bb', 3, 1.0], [57, 'A', 3, 2.0]],
          [[55, 'G', 3, 3.0]],
        ],
      );

  /// Step 12: Feuillard Position Studies (Daily Cello Exercises)
  static MusicalScore get feuillardPositionStudy => _createScore(
        id: 'feuillard_position_study',
        positions: {62: CelloPosition.third, 64: CelloPosition.third},
        title: '费埃尔：各把位手指平衡练习曲',
        composer: 'L. Feuillard Daily Exercises',
        keySignature: 'D Major',
        tempoBpm: 72.0,
        stageLevel: '把位拓展',
        difficultyStars: 3,
        tags: ['费埃尔体系', '手指独立性', '音准校对'],
        teachingFocus: '四指在1把位与3把位精准立起，按高音时低音手指平贴指板保留',
        measuresData: [
          [[50, 'D', 3, 1.0], [52, 'E', 3, 1.0], [54, 'F#', 3, 1.0], [55, 'G', 3, 1.0]],
          [[57, 'A', 3, 1.0], [59, 'B', 3, 1.0], [61, 'C#', 4, 1.0], [62, 'D', 4, 1.0]],
          [[64, 'E', 4, 1.0], [62, 'D', 4, 1.0], [61, 'C#', 4, 1.0], [59, 'B', 3, 1.0]],
          [[57, 'A', 3, 1.0], [55, 'G', 3, 1.0], [54, 'F#', 3, 1.0], [52, 'E', 3, 1.0]],
          [[50, 'D', 3, 4.0]],
        ],
      );

  // ==========================================
  // STAGE 4: 中级中枢与第 4 把位同指换把 (Level 4)
  // ==========================================

  /// Step 13: The Swan (Saint-Saëns) - 4th Position Landmark
  static MusicalScore get theSwanTheme => _createScore(
        numerator: 3,
        id: 'the_swan_theme',
        title: '圣桑：天鹅 (大提琴传世名作，第4把位)',
        composer: 'C. Saint-Saëns / 动物狂欢节',
        keySignature: 'G Major',
        tempoBpm: 66.0,
        stageLevel: '中级跨越',
        difficultyStars: 3,
        tags: ['第 4 把位', '连弓天花板', '浪漫抒情'],
        teachingFocus: '左大拇指平稳卡在琴颈结合处拐角凹槽，一弓一小节饱满如歌',
        measuresData: [
          [[55, 'G', 3, 3.0]],
          [[59, 'B', 3, 2.0], [62, 'D', 4, 1.0]],
          [[67, 'G', 4, 3.0]],
          [[66, 'F#', 4, 2.0], [64, 'E', 4, 1.0]],
          [[62, 'D', 4, 3.0]],
          [[60, 'C', 4, 2.0], [59, 'B', 3, 1.0]],
          [[57, 'A', 3, 3.0]],
          [[55, 'G', 3, 3.0]],
        ],
      );

  /// Step 14: Brahms Lullaby (Wiegenlied) - Same-Finger Shift
  static MusicalScore get brahmsLullaby => _createScore(
        numerator: 3,
        id: 'brahms_lullaby',
        positions: {57: CelloPosition.fourth, 59: CelloPosition.fourth, 60: CelloPosition.fourth},
        title: '勃拉姆斯：摇篮曲 (第 1 至第 4 把位换把)',
        composer: 'J. Brahms Wiegenlied',
        keySignature: 'G Major',
        tempoBpm: 76.0,
        stageLevel: '中级跨越',
        difficultyStars: 3,
        tags: ['换把练习', '1→4把位', '温柔连奏'],
        teachingFocus: '由第1把位向第4把位滑移时，右弓稍微放轻压力，手指轻贴弦面滑至目标音',
        measuresData: [
          [[55, 'G', 3, 0.5], [55, 'G', 3, 0.5], [59, 'B', 3, 2.0]],
          [[55, 'G', 3, 0.5], [55, 'G', 3, 0.5], [59, 'B', 3, 2.0]],
          [[55, 'G', 3, 0.5], [59, 'B', 3, 0.5], [62, 'D', 4, 1.5], [60, 'C', 4, 0.5]],
          [[59, 'B', 3, 1.0], [57, 'A', 3, 2.0]],
          [[57, 'A', 3, 0.5], [59, 'B', 3, 0.5], [60, 'C', 4, 2.0]],
          [[54, 'F#', 3, 0.5], [55, 'G', 3, 0.5], [57, 'A', 3, 2.0]],
          [[50, 'D', 3, 0.5], [54, 'F#', 3, 0.5], [57, 'A', 3, 1.0], [60, 'C', 4, 1.0]],
          [[59, 'B', 3, 1.0], [55, 'G', 3, 2.0]],
        ],
      );

  /// Step 15: Schumann Träumerei (Op. 15 No. 7)
  static MusicalScore get schumannTraumerei => _createScore(
        id: 'schumann_traumerei',
        title: '舒曼：梦幻曲 (Op. 15 No. 7 高品位揉弦)',
        composer: 'R. Schumann Träumerei',
        keySignature: 'F Major',
        tempoBpm: 64.0,
        stageLevel: '中级跨越',
        difficultyStars: 4,
        tags: ['高品位揉弦', '4把位高音', '浪漫诗意'],
        teachingFocus: '4把位A弦高音F4(65)饱满揉弦，由大臂带动小臂摇曳，运弓极度平稳',
        measuresData: [
          [[48, 'C', 3, 1.0], [53, 'F', 3, 2.0], [52, 'E', 3, 0.5], [50, 'D', 3, 0.5]],
          [[48, 'C', 3, 2.0], [57, 'A', 3, 2.0]],
          [[55, 'G', 3, 1.5], [53, 'F', 3, 0.5], [52, 'E', 3, 1.0], [50, 'D', 3, 1.0]],
          [[48, 'C', 3, 4.0]],
          [[48, 'C', 3, 1.0], [53, 'F', 3, 1.5], [55, 'G', 3, 0.5], [57, 'A', 3, 0.5], [58, 'Bb', 3, 0.5]],
          [[60, 'C', 4, 2.0], [65, 'F', 4, 2.0]],
          [[64, 'E', 4, 1.5], [62, 'D', 4, 0.5], [60, 'C', 4, 1.0], [58, 'Bb', 3, 1.0]],
          [[57, 'A', 3, 2.0], [53, 'F', 3, 2.0]],
        ],
      );

  /// Step 16: Goltermann Etude in G Major (Op. 54)
  static MusicalScore get goltermannEtude => _createScore(
        id: 'goltermann_etude',
        title: '戈特曼：第4把位换把流动练习曲 (Op. 54)',
        composer: 'G. Goltermann',
        keySignature: 'G Major',
        tempoBpm: 92.0,
        stageLevel: '中级跨越',
        difficultyStars: 4,
        tags: ['流动音阶', '跨弦换把', '右手敏捷度'],
        teachingFocus: '第1把位向第4把位高速流动琶音，换把动作经济微小，左手四指独立敲击',
        measuresData: [
          [[55, 'G', 3, 0.5], [59, 'B', 3, 0.5], [62, 'D', 4, 0.5], [67, 'G', 4, 0.5], [62, 'D', 4, 0.5], [59, 'B', 3, 0.5], [55, 'G', 3, 1.0]],
          [[57, 'A', 3, 0.5], [60, 'C', 4, 0.5], [64, 'E', 4, 0.5], [69, 'A', 4, 0.5], [64, 'E', 4, 0.5], [60, 'C', 4, 0.5], [57, 'A', 3, 1.0]],
          [[54, 'F#', 3, 0.5], [57, 'A', 3, 0.5], [62, 'D', 4, 0.5], [66, 'F#', 4, 0.5], [62, 'D', 4, 0.5], [57, 'A', 3, 0.5], [54, 'F#', 3, 1.0]],
          [[55, 'G', 3, 1.0], [50, 'D', 3, 1.0], [43, 'G', 2, 2.0]],
        ],
      );

  // ==========================================
  // STAGE 5: 换把穿梭、双音与快速技巧 (Level 5)
  // ==========================================

  /// Step 17: Julius Klengel Scale Studies (3 Octaves)
  static MusicalScore get klengelScaleStudy => _createScore(
        numerator: 2,
        id: 'klengel_scale_study',
        title: '克伦格尔：C大调三八度大师音阶体系',
        composer: 'J. Klengel Cello Studies',
        keySignature: 'C Major',
        tempoBpm: 80.0,
        stageLevel: '换把穿梭',
        difficultyStars: 4,
        tags: ['三八度音阶', '全把位贯通', '高级换把'],
        teachingFocus: '1把位、4把位及颈部高把位连续无缝衔接，音准严丝合缝',
        measuresData: [
          [[36, 'C', 2, 0.5], [38, 'D', 2, 0.5], [40, 'E', 2, 0.5], [41, 'F', 2, 0.5]],
          [[43, 'G', 2, 0.5], [45, 'A', 2, 0.5], [47, 'B', 2, 0.5], [48, 'C', 3, 0.5]],
          [[50, 'D', 3, 0.5], [52, 'E', 3, 0.5], [53, 'F', 3, 0.5], [55, 'G', 3, 0.5]],
          [[57, 'A', 3, 0.5], [59, 'B', 3, 0.5], [60, 'C', 4, 0.5], [62, 'D', 4, 0.5]],
          [[64, 'E', 4, 0.5], [65, 'F', 4, 0.5], [67, 'G', 4, 0.5], [69, 'A', 4, 0.5]],
          [[71, 'B', 4, 0.5], [72, 'C', 5, 1.5]],
          [[71, 'B', 4, 0.5], [69, 'A', 4, 0.5], [67, 'G', 4, 0.5], [65, 'F', 4, 0.5]],
          [[64, 'E', 4, 0.5], [62, 'D', 4, 0.5], [60, 'C', 4, 0.5], [59, 'B', 3, 0.5]],
          [[57, 'A', 3, 0.5], [55, 'G', 3, 0.5], [53, 'F', 3, 0.5], [52, 'E', 3, 0.5]],
          [[50, 'D', 3, 0.5], [48, 'C', 3, 0.5], [47, 'B', 2, 0.5], [45, 'A', 2, 0.5]],
          [[43, 'G', 2, 0.5], [41, 'F', 2, 0.5], [40, 'E', 2, 0.5], [38, 'D', 2, 0.5]],
          [[36, 'C', 2, 2.0]],
        ],
      );

  /// Step 18: Bach Double Stop Chorale
  static MusicalScore get bachDoubleStopChorale => _createScore(
        numerator: 3,
        id: 'bach_double_stop_chorale',
        title: '圣咏旋律 · 双音预备 (单声部)',
        composer: 'J.S. Bach Chorale in D',
        keySignature: 'D Major',
        tempoBpm: 66.0,
        stageLevel: '换把穿梭',
        difficultyStars: 4,
        tags: ['双音预备', '换弦', '单声部'],
        teachingFocus: '先分开拉清 D、A 弦的音，听换弦前后的音量。此处只评单音，双音请另行练习',
        measuresData: [
          [[50, 'D', 3, 1.0], [54, 'F#', 3, 1.0], [57, 'A', 3, 1.0]],
          [[59, 'B', 3, 2.0], [57, 'A', 3, 1.0]],
          [[55, 'G', 3, 1.0], [54, 'F#', 3, 1.0], [52, 'E', 3, 1.0]],
          [[50, 'D', 3, 3.0]],
          [[57, 'A', 3, 1.0], [59, 'B', 3, 1.0], [61, 'C#', 4, 1.0]],
          [[62, 'D', 4, 2.0], [61, 'C#', 4, 1.0]],
          [[59, 'B', 3, 1.0], [57, 'A', 3, 1.0], [55, 'G', 3, 1.0]],
          [[54, 'F#', 3, 3.0]],
        ],
      );

  /// Step 19: Bach Cello Suite No. 1 Gigue (BWV 1007)
  static MusicalScore get bachSuite1Gigue => _createScore(
        numerator: 6, denominator: 8,
        id: 'bach_suite1_gigue',
        title: '巴赫：第一组曲·吉格舞曲 (BWV 1007 欢快弹跳弓)',
        composer: 'J.S. Bach Suite No. 1',
        keySignature: 'G Major',
        tempoBpm: 84.0,
        stageLevel: '换把穿梭',
        difficultyStars: 4,
        tags: ['6/8 拍', '吉格舞曲', '弹跳弓'],
        teachingFocus: '6/8拍欢快反弹颗粒，弓毛自然抛掷弹跳，换弦大臂角度平缓微调',
        measuresData: [
          [[43, 'G', 2, 0.5], [47, 'B', 2, 0.5], [50, 'D', 3, 0.5], [55, 'G', 3, 0.5], [50, 'D', 3, 0.5], [47, 'B', 2, 0.5]],
          [[55, 'G', 3, 1.0], [50, 'D', 3, 0.5], [47, 'B', 2, 1.0], [43, 'G', 2, 0.5]],
          [[45, 'A', 2, 0.5], [48, 'C', 3, 0.5], [52, 'E', 3, 0.5], [57, 'A', 3, 0.5], [52, 'E', 3, 0.5], [48, 'C', 3, 0.5]],
          [[57, 'A', 3, 1.0], [52, 'E', 3, 0.5], [48, 'C', 3, 1.0], [45, 'A', 2, 0.5]],
          [[54, 'F#', 3, 0.5], [50, 'D', 3, 0.5], [54, 'F#', 3, 0.5], [55, 'G', 3, 0.5], [50, 'D', 3, 0.5], [55, 'G', 3, 0.5]],
          [[57, 'A', 3, 0.5], [50, 'D', 3, 0.5], [57, 'A', 3, 0.5], [59, 'B', 3, 1.0], [55, 'G', 3, 0.5]],
          [[60, 'C', 4, 0.5], [59, 'B', 3, 0.5], [57, 'A', 3, 0.5], [55, 'G', 3, 0.5], [54, 'F#', 3, 0.5], [52, 'E', 3, 0.5]],
          [[50, 'D', 3, 1.5], [43, 'G', 2, 1.5]],
        ],
      );

  /// Step 20: Fauré Sicilienne (Op. 78)
  static MusicalScore get faureSicilienne => _createScore(
        numerator: 6, denominator: 8,
        id: 'faure_sicilienne',
        title: '福雷：西西里舞曲 (Op. 78 法式典雅)',
        composer: 'G. Fauré Sicilienne',
        keySignature: 'G minor',
        tempoBpm: 54.0,
        stageLevel: '换把穿梭',
        difficultyStars: 4,
        tags: ['法兰西学派', '附点节奏', '高贵典雅'],
        teachingFocus: '6/8拍典型西西里舞曲长短律动，高把位音色通透如长笛与竖琴共鸣',
        measuresData: [
          [[55, 'G', 3, 1.0], [57, 'A', 3, 0.5], [58, 'Bb', 3, 1.0], [60, 'C', 4, 0.5]],
          [[62, 'D', 4, 1.5], [58, 'Bb', 3, 1.0], [55, 'G', 3, 0.5]],
          [[63, 'Eb', 4, 1.0], [62, 'D', 4, 0.5], [60, 'C', 4, 1.0], [58, 'Bb', 3, 0.5]],
          [[57, 'A', 3, 1.5], [50, 'D', 3, 1.5]],
          [[55, 'G', 3, 1.0], [57, 'A', 3, 0.5], [58, 'Bb', 3, 1.0], [60, 'C', 4, 0.5]],
          [[62, 'D', 4, 1.5], [67, 'G', 4, 1.0], [66, 'F#', 4, 0.5]],
          [[67, 'G', 4, 1.0], [62, 'D', 4, 0.5], [58, 'Bb', 3, 1.0], [57, 'A', 3, 0.5]],
          [[55, 'G', 3, 3.0]],
        ],
      );

  // ==========================================
  // STAGE 6: 大师巅峰与巴赫无伴奏复调 (Level 6)
  // ==========================================

  /// Step 21: Bach Suite No. 1 Prelude (BWV 1007) - Cello Holy Grail
  static MusicalScore get bachSuiteNo1Prelude => _createScore(
        id: 'bach_suite1_prelude',
        title: '巴赫：G大调第一无伴奏组曲·前奏曲 (BWV 1007)',
        composer: 'J.S. Bach',
        keySignature: 'G Major',
        tempoBpm: 72.0,
        stageLevel: '大师名作',
        difficultyStars: 5,
        tags: ['大提琴圣经', '无伴奏复调', '十六分音符'],
        teachingFocus: '隐藏在单线条十六分音符中的低音与内声部复调层次，右手跨弦连音极度平滑',
        measuresData: [
          // M1
          [
            [43, 'G', 2, 0.25], [50, 'D', 3, 0.25], [59, 'B', 3, 0.25], [57, 'A', 3, 0.25],
            [59, 'B', 3, 0.25], [50, 'D', 3, 0.25], [59, 'B', 3, 0.25], [50, 'D', 3, 0.25],
            [43, 'G', 2, 0.25], [50, 'D', 3, 0.25], [59, 'B', 3, 0.25], [57, 'A', 3, 0.25],
            [59, 'B', 3, 0.25], [50, 'D', 3, 0.25], [59, 'B', 3, 0.25], [50, 'D', 3, 0.25],
          ],
          // M2
          [
            [43, 'G', 2, 0.25], [52, 'E', 3, 0.25], [60, 'C', 4, 0.25], [59, 'B', 3, 0.25],
            [60, 'C', 4, 0.25], [52, 'E', 3, 0.25], [60, 'C', 4, 0.25], [52, 'E', 3, 0.25],
            [43, 'G', 2, 0.25], [52, 'E', 3, 0.25], [60, 'C', 4, 0.25], [59, 'B', 3, 0.25],
            [60, 'C', 4, 0.25], [52, 'E', 3, 0.25], [60, 'C', 4, 0.25], [52, 'E', 3, 0.25],
          ],
          // M3
          [
            [43, 'G', 2, 0.25], [54, 'F#', 3, 0.25], [60, 'C', 4, 0.25], [59, 'B', 3, 0.25],
            [60, 'C', 4, 0.25], [54, 'F#', 3, 0.25], [60, 'C', 4, 0.25], [54, 'F#', 3, 0.25],
            [43, 'G', 2, 0.25], [54, 'F#', 3, 0.25], [60, 'C', 4, 0.25], [59, 'B', 3, 0.25],
            [60, 'C', 4, 0.25], [54, 'F#', 3, 0.25], [60, 'C', 4, 0.25], [54, 'F#', 3, 0.25],
          ],
          // M4
          [
            [43, 'G', 2, 0.25], [50, 'D', 3, 0.25], [59, 'B', 3, 0.25], [57, 'A', 3, 0.25],
            [59, 'B', 3, 0.25], [50, 'D', 3, 0.25], [59, 'B', 3, 0.25], [50, 'D', 3, 0.25],
            [43, 'G', 2, 0.25], [50, 'D', 3, 0.25], [59, 'B', 3, 0.25], [57, 'A', 3, 0.25],
            [59, 'B', 3, 0.25], [50, 'D', 3, 0.25], [59, 'B', 3, 0.25], [50, 'D', 3, 0.25],
          ],
        ],
      );

  /// Step 22: Bach Suite No. 1 Sarabande (BWV 1007)
  static MusicalScore get bachSuite1Sarabande => _createScore(
        numerator: 3,
        id: 'bach_suite1_sarabande',
        title: '巴赫：第一组曲·萨拉班德舞曲 (BWV 1007 庄严复调)',
        composer: 'J.S. Bach Suite No. 1',
        keySignature: 'G Major',
        tempoBpm: 52.0,
        stageLevel: '大师名作',
        difficultyStars: 5,
        tags: ['萨拉班德', '第二拍重音', '深邃哲思'],
        teachingFocus: '巴洛克萨拉班德第二拍重音沉稳下沉，复调声部呼吸深邃连绵',
        measuresData: [
          [[47, 'B', 2, 1.0], [55, 'G', 3, 1.5], [54, 'F#', 3, 0.5]],
          [[52, 'E', 3, 1.0], [55, 'G', 3, 2.0]],
          [[48, 'C', 3, 1.0], [52, 'E', 3, 1.5], [50, 'D', 3, 0.5]],
          [[48, 'C', 3, 1.0], [47, 'B', 2, 2.0]],
          [[43, 'G', 2, 1.0], [50, 'D', 3, 1.0], [59, 'B', 3, 1.0]],
          [[60, 'C', 4, 2.0], [59, 'B', 3, 1.0]],
          [[57, 'A', 3, 1.0], [55, 'G', 3, 1.0], [54, 'F#', 3, 1.0]],
          [[55, 'G', 3, 3.0]],
        ],
      );

  /// Step 23: Jean-Louis Duport Etude No. 7 (21 Etudes)
  static MusicalScore get duportEtude7 => _createScore(
        id: 'duport_etude_7',
        title: '杜波特：第7首大提琴技巧练习曲 (高把位极速连音)',
        composer: 'J.L. Duport 21 Etudes',
        keySignature: 'G Major',
        tempoBpm: 88.0,
        stageLevel: '大师名作',
        difficultyStars: 5,
        tags: ['杜波特21首', '高难度连音', '现代大提琴宪法'],
        teachingFocus: '杜波特现代大提琴把位法则，高把位快速音群手指落弦颗粒饱满清晰',
        measuresData: [
          [[55, 'G', 3, 0.5], [57, 'A', 3, 0.5], [59, 'B', 3, 0.5], [60, 'C', 4, 0.5], [62, 'D', 4, 0.5], [64, 'E', 4, 0.5], [66, 'F#', 4, 0.5], [67, 'G', 4, 0.5]],
          [[69, 'A', 4, 0.5], [67, 'G', 4, 0.5], [66, 'F#', 4, 0.5], [64, 'E', 4, 0.5], [62, 'D', 4, 0.5], [60, 'C', 4, 0.5], [59, 'B', 3, 0.5], [57, 'A', 3, 0.5]],
          [[59, 'B', 3, 0.5], [62, 'D', 4, 0.5], [67, 'G', 4, 0.5], [71, 'B', 4, 0.5], [69, 'A', 4, 0.5], [66, 'F#', 4, 0.5], [62, 'D', 4, 0.5], [60, 'C', 4, 0.5]],
          [[59, 'B', 3, 1.0], [57, 'A', 3, 1.0], [55, 'G', 3, 2.0]],
        ],
      );

  /// Step 24: David Popper High School of Cello Playing (Op. 73 No. 1)
  static MusicalScore get popperEtude1 => _createScore(
        id: 'popper_etude_1',
        title: '波佩尔：40首高级练习曲 No. 1 (Op. 73 音乐会飞跃跳弓)',
        composer: 'David Popper Op. 73',
        keySignature: 'C Major',
        tempoBpm: 100.0,
        stageLevel: '大师名作',
        difficultyStars: 5,
        tags: ['波佩尔40首', '音乐会技巧', '飞跃换弦'],
        teachingFocus: '浪漫派大提琴技巧大成，大幅度跨弦琶音冲刺，拇指把位八度与飞跃跳弓',
        measuresData: [
          [[48, 'C', 3, 0.5], [52, 'E', 3, 0.5], [55, 'G', 3, 0.5], [60, 'C', 4, 0.5], [64, 'E', 4, 0.5], [67, 'G', 4, 0.5], [72, 'C', 5, 0.5], [67, 'G', 4, 0.5]],
          [[64, 'E', 4, 0.5], [60, 'C', 4, 0.5], [55, 'G', 3, 0.5], [52, 'E', 3, 0.5], [48, 'C', 3, 1.0], [43, 'G', 2, 1.0]],
          [[41, 'F', 2, 0.5], [45, 'A', 2, 0.5], [48, 'C', 3, 0.5], [53, 'F', 3, 0.5], [57, 'A', 3, 0.5], [60, 'C', 4, 0.5], [65, 'F', 4, 0.5], [60, 'C', 4, 0.5]],
          [[57, 'A', 3, 0.5], [53, 'F', 3, 0.5], [48, 'C', 3, 0.5], [45, 'A', 2, 0.5], [43, 'G', 2, 1.0], [48, 'C', 3, 1.0]],
        ],
      );
}
