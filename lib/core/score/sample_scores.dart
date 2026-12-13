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

  /// 第 1 课 · 四弦空弦长弓共鸣唤醒曲
  static MusicalScore get openStringsWarmup => _createScore(
        id: 'open_strings_warmup',
        title: '四弦空弦长弓共鸣唤醒曲',
        composer: '空弦练习',
        keySignature: 'C Major',
        tempoBpm: 60.0,
        stageLevel: '入门启蒙',
        difficultyStars: 1,
        tags: ['四弦空弦', '慢长弓', '换弦'],
        teachingFocus: '每根弦先拉足四拍。第四拍保留一点弓长，下一拍再换弦。',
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

  /// 第 2 课 · 小星星 · D 大调主题
  static MusicalScore get twinkleLittleStar => _createScore(
        id: 'twinkle_little_star',
        title: '小星星 · D 大调主题',
        composer: '法国传统旋律',
        keySignature: 'D Major',
        tempoBpm: 76.0,
        stageLevel: '入门启蒙',
        difficultyStars: 1,
        tags: ['第一把位', '空弦过渡', '同音换弓'],
        teachingFocus: 'A 弦 1 指拉 B3，换到 D 弦用 4 指拉 G3。相邻同音要重新起弓。',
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

  /// 第 3 课 · 欢乐颂 · 主题旋律练习
  static MusicalScore get odeToJoyCello => _createScore(
        id: 'ode_to_joy_cello',
        title: '欢乐颂 · 主题旋律练习',
        composer: '贝多芬 · 主题改编',
        keySignature: 'C Major',
        tempoBpm: 84.0,
        stageLevel: '入门启蒙',
        difficultyStars: 1,
        tags: ['C 大调', '第一把位', '半音'],
        teachingFocus: '在 D 弦上听清 E3 到 F3 的半音，比较 F3 到 G3 的全音。',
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

  /// 第 4 课 · C 大调两八度音阶与琶音
  static MusicalScore get cMajorTwoOctaveScale => _createScore(
        id: 'c_major_scale_2oct',
        title: 'C 大调两八度音阶与琶音',
        composer: '音阶练习',
        keySignature: 'C Major',
        tempoBpm: 68.0,
        stageLevel: '入门启蒙',
        difficultyStars: 2,
        tags: ['两八度', '琶音', '第一把位'],
        teachingFocus: '先唱出每次换弦后的第一个音。第 9 小节起改拉分解和弦。',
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

  /// 第 5 课 · 法国民歌 · 三拍子练习
  static MusicalScore get frenchFolkSong => _createScore(
        numerator: 3,
        id: 'french_folk_song',
        title: '法国民歌 · 三拍子练习',
        composer: '传统旋律 · 教学改编',
        keySignature: 'D Major',
        tempoBpm: 80.0,
        stageLevel: '初级进阶',
        difficultyStars: 2,
        tags: ['3/4 拍', '换弦', '法国古老民谣'],
        teachingFocus: '拉完第 2 小节最后一拍的空弦 A3，在下一小节第一拍换到 D 弦的 G3。',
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

  /// 第 6 课 · C 大调分解和弦练习
  static MusicalScore get dotzauerEtudeNo1 => _createScore(
        id: 'dotzauer_etude_1',
        title: 'C 大调分解和弦练习',
        composer: '分弓练习',
        keySignature: 'C Major',
        tempoBpm: 88.0,
        stageLevel: '初级进阶',
        difficultyStars: 2,
        tags: ['分解和弦', '顿弓', '弓段分配'],
        teachingFocus: '每音单独起弓，听起音是否清楚。遇到二分音符时把声音拉足两拍。',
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

  /// 第 7 课 · G 大调上行与回落
  static MusicalScore get sebastianLeeEtude => _createScore(
        numerator: 2,
        id: 'sebastian_lee_etude',
        title: 'G 大调上行与回落',
        composer: '连弓练习',
        keySignature: 'G Major',
        tempoBpm: 92.0,
        stageLevel: '初级进阶',
        difficultyStars: 2,
        tags: ['连弓', '八分音符', '弓段分配'],
        teachingFocus: '先用两音一弓，再尝试把第 1 小节四个八分音符连成一弓。',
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

  /// 第 8 课 · G 大调小步舞曲 · 主题片段
  static MusicalScore get bachMinuet1 => _createScore(
        numerator: 3,
        id: 'bach_minuet_1',
        title: 'G 大调小步舞曲 · 主题片段',
        composer: 'C. Petzold · BWV Anh. 114 改编',
        keySignature: 'G Major',
        tempoBpm: 112.0,
        stageLevel: '初级进阶',
        difficultyStars: 2,
        tags: ['小步舞曲', '3/4 拍', '分弓'],
        teachingFocus: '第 1 拍起音清楚，后两拍平分为四个短音。再接下一小节的三个整拍。',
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

  /// 第 9 课 · G 小调小步舞曲 · 半把位练习
  static MusicalScore get bachMinuet2 => _createScore(
        numerator: 3,
        id: 'bach_minuet_2',
        title: 'G 小调小步舞曲 · 半把位练习',
        composer: '单声部舞曲练习',
        keySignature: 'G minor',
        tempoBpm: 104.0,
        stageLevel: '把位拓展',
        difficultyStars: 3,
        tags: ['半把位', '降 B', '三拍子'],
        teachingFocus: '先听 A 空弦，再用半把位 1 指按 B♭3，回到 A 时听清半音距离。',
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

  /// 第 10 课 · 绿袖子 · 弱起与换把
  static MusicalScore get greensleeves => _createScore(
        numerator: 3,
        id: 'greensleeves_theme',
        positions: {47: CelloPosition.second, 48: CelloPosition.second, 50: CelloPosition.third},
        title: '绿袖子 · 弱起与换把',
        composer: '英国传统民谣 · 节选改编',
        keySignature: 'A minor',
        tempoBpm: 76.0,
        stageLevel: '把位拓展',
        difficultyStars: 3,
        tags: ['第二把位', '第三把位', '弱起'],
        teachingFocus: '开头从第三拍进入。在 G 弦上先找到 C3，换到第三把位再拉 D3。',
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

  /// 第 11 课 · 古老法国歌曲 · 低把位练习
  static MusicalScore get tchaikovskyOldFrenchSong => _createScore(
        numerator: 3,
        id: 'tchaikovsky_old_french_song',
        positions: {55: CelloPosition.third, 57: CelloPosition.third},
        title: '古老法国歌曲 · 低把位练习',
        composer: '柴可夫斯基作品风格练习',
        keySignature: 'G minor',
        tempoBpm: 86.0,
        stageLevel: '把位拓展',
        difficultyStars: 3,
        tags: ['换把', '第三把位', '降 B'],
        teachingFocus: '先在 D 弦上连起 G3 和 A3，再换到 A 弦的 B♭3。',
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

  /// 第 12 课 · D 大调换把练习
  static MusicalScore get feuillardPositionStudy => _createScore(
        id: 'feuillard_position_study',
        positions: {62: CelloPosition.third, 64: CelloPosition.third},
        title: 'D 大调换把练习',
        composer: '音阶练习',
        keySignature: 'D Major',
        tempoBpm: 72.0,
        stageLevel: '把位拓展',
        difficultyStars: 3,
        tags: ['第三把位', '换把', '音阶'],
        teachingFocus: '先把 A 弦上的 C♯4、D4 和 E4 拉稳，再沿原路返回。',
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

  /// 第 13 课 · 天鹅 · G 大调长弓练习
  static MusicalScore get theSwanTheme => _createScore(
        numerator: 3,
        id: 'the_swan_theme',
        title: '天鹅 · G 大调长弓练习',
        composer: '圣桑《天鹅》风格练习',
        keySignature: 'G Major',
        tempoBpm: 66.0,
        stageLevel: '中级跨越',
        difficultyStars: 3,
        tags: ['第四把位', '长弓', '三拍子'],
        teachingFocus: '到达 G4 前先在心里唱出它的音高，再平稳地拉足三拍。',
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

  /// 第 14 课 · 摇篮曲 · 换把练习
  static MusicalScore get brahmsLullaby => _createScore(
        numerator: 3,
        id: 'brahms_lullaby',
        positions: {57: CelloPosition.fourth, 59: CelloPosition.fourth, 60: CelloPosition.fourth},
        title: '摇篮曲 · 换把练习',
        composer: '勃拉姆斯 · 主题改编',
        keySignature: 'G Major',
        tempoBpm: 76.0,
        stageLevel: '中级跨越',
        difficultyStars: 3,
        tags: ['第四把位', '换把', '重复音'],
        teachingFocus: '先在 D 弦上拉两个短 G3，再换到第四把位，把 B3 留满两拍。',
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

  /// 第 15 课 · 梦幻曲 · 长音练习
  static MusicalScore get schumannTraumerei => _createScore(
        id: 'schumann_traumerei',
        title: '梦幻曲 · 长音练习',
        composer: '舒曼《梦幻曲》风格练习',
        keySignature: 'F Major',
        tempoBpm: 64.0,
        stageLevel: '中级跨越',
        difficultyStars: 4,
        tags: ['揉弦准备', '第四把位', '长音'],
        teachingFocus: '先直音拉准第 6 小节的 F4。复听时再比较加入轻微揉弦后的音色。',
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

  /// 第 16 课 · G 大调流动琶音
  static MusicalScore get goltermannEtude => _createScore(
        id: 'goltermann_etude',
        title: 'G 大调流动琶音',
        composer: '琶音练习',
        keySignature: 'G Major',
        tempoBpm: 92.0,
        stageLevel: '中级跨越',
        difficultyStars: 4,
        tags: ['琶音', '换把', '节奏'],
        teachingFocus: '每组先找到最高音，再接回下行的三个音。最后一个音占整拍。',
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

  /// 第 17 课 · C 大调三八度音阶
  static MusicalScore get klengelScaleStudy => _createScore(
        numerator: 2,
        id: 'klengel_scale_study',
        title: 'C 大调三八度音阶',
        composer: '音阶练习',
        keySignature: 'C Major',
        tempoBpm: 80.0,
        stageLevel: '换把穿梭',
        difficultyStars: 4,
        tags: ['三八度音阶', '换把', '拇指把位'],
        teachingFocus: '高音区先找到 A4 和 C5。C5 保持三个八分音符的长度再下行。',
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

  /// 第 18 课 · 圣咏旋律 · 双音预备
  static MusicalScore get bachDoubleStopChorale => _createScore(
        numerator: 3,
        id: 'bach_double_stop_chorale',
        title: '圣咏旋律 · 双音预备',
        composer: '单声部练习',
        keySignature: 'D Major',
        tempoBpm: 66.0,
        stageLevel: '换把穿梭',
        difficultyStars: 4,
        tags: ['双音预备', '换弦', '单声部'],
        teachingFocus: '分开拉清 D、A 弦的音，比较两根弦音量。此处只练单音。',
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

  /// 第 19 课 · 吉格舞曲 · 复拍子练习
  static MusicalScore get bachSuite1Gigue => _createScore(
        numerator: 6, denominator: 8,
        id: 'bach_suite1_gigue',
        title: '吉格舞曲 · 复拍子练习',
        composer: '巴洛克舞曲风格练习',
        keySignature: 'G Major',
        tempoBpm: 84.0,
        stageLevel: '换把穿梭',
        difficultyStars: 4,
        tags: ['6/8 拍', '吉格舞曲', '分组'],
        teachingFocus: '每小节听成两组，每组三个八分音符。第 2 小节每组改为一长一短。',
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

  /// 第 20 课 · 西西里舞曲 · 长短节奏练习
  static MusicalScore get faureSicilienne => _createScore(
        numerator: 6, denominator: 8,
        id: 'faure_sicilienne',
        title: '西西里舞曲 · 长短节奏练习',
        composer: '福雷《西西里舞曲》风格练习',
        keySignature: 'G minor',
        tempoBpm: 54.0,
        stageLevel: '换把穿梭',
        difficultyStars: 4,
        tags: ['6/8 拍', '长短节奏', '附点'],
        teachingFocus: '先拍出长、短两种时值。每组三个八分音符，长音占两个，短音占一个。',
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

  /// 第 21 课 · 巴赫第一组曲 · 前奏曲练习
  static MusicalScore get bachSuiteNo1Prelude => _createScore(
        id: 'bach_suite1_prelude',
        title: '巴赫第一组曲 · 前奏曲练习',
        composer: 'J. S. Bach · BWV 1007 节选改编',
        keySignature: 'G Major',
        tempoBpm: 72.0,
        stageLevel: '大师名作',
        difficultyStars: 5,
        tags: ['前奏曲', '分解和弦', '十六分音符'],
        teachingFocus: '每拍四音。听 G 空弦回来的位置，保持四组十六分音符均匀。',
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

  /// 第 22 课 · 萨拉班德 · 三拍子练习
  static MusicalScore get bachSuite1Sarabande => _createScore(
        numerator: 3,
        id: 'bach_suite1_sarabande',
        title: '萨拉班德 · 三拍子练习',
        composer: '巴洛克舞曲风格练习',
        keySignature: 'G Major',
        tempoBpm: 52.0,
        stageLevel: '大师名作',
        difficultyStars: 5,
        tags: ['萨拉班德', '第二拍', '附点'],
        teachingFocus: '让第 2 拍的附点音延伸到第 3 拍前半，最后半拍再换音。',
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

  /// 第 23 课 · G 大调快速音群
  static MusicalScore get duportEtude7 => _createScore(
        id: 'duport_etude_7',
        title: 'G 大调快速音群',
        composer: '音阶与琶音练习',
        keySignature: 'G Major',
        tempoBpm: 88.0,
        stageLevel: '大师名作',
        difficultyStars: 5,
        tags: ['八分音符', '音阶', '换把'],
        teachingFocus: '先把上行与下行各唱一遍。经过 A4 时维持每拍两个音。',
        measuresData: [
          [[55, 'G', 3, 0.5], [57, 'A', 3, 0.5], [59, 'B', 3, 0.5], [60, 'C', 4, 0.5], [62, 'D', 4, 0.5], [64, 'E', 4, 0.5], [66, 'F#', 4, 0.5], [67, 'G', 4, 0.5]],
          [[69, 'A', 4, 0.5], [67, 'G', 4, 0.5], [66, 'F#', 4, 0.5], [64, 'E', 4, 0.5], [62, 'D', 4, 0.5], [60, 'C', 4, 0.5], [59, 'B', 3, 0.5], [57, 'A', 3, 0.5]],
          [[59, 'B', 3, 0.5], [62, 'D', 4, 0.5], [67, 'G', 4, 0.5], [71, 'B', 4, 0.5], [69, 'A', 4, 0.5], [66, 'F#', 4, 0.5], [62, 'D', 4, 0.5], [60, 'C', 4, 0.5]],
          [[59, 'B', 3, 1.0], [57, 'A', 3, 1.0], [55, 'G', 3, 2.0]],
        ],
      );

  /// 第 24 课 · C 大调跨弦琶音
  static MusicalScore get popperEtude1 => _createScore(
        id: 'popper_etude_1',
        title: 'C 大调跨弦琶音',
        composer: '高音区练习',
        keySignature: 'C Major',
        tempoBpm: 100.0,
        stageLevel: '大师名作',
        difficultyStars: 5,
        tags: ['拇指把位', '琶音', '跨弦'],
        teachingFocus: '分开练到高音 C5 的上行和返回 C3 的下行，再连起来。',
        measuresData: [
          [[48, 'C', 3, 0.5], [52, 'E', 3, 0.5], [55, 'G', 3, 0.5], [60, 'C', 4, 0.5], [64, 'E', 4, 0.5], [67, 'G', 4, 0.5], [72, 'C', 5, 0.5], [67, 'G', 4, 0.5]],
          [[64, 'E', 4, 0.5], [60, 'C', 4, 0.5], [55, 'G', 3, 0.5], [52, 'E', 3, 0.5], [48, 'C', 3, 1.0], [43, 'G', 2, 1.0]],
          [[41, 'F', 2, 0.5], [45, 'A', 2, 0.5], [48, 'C', 3, 0.5], [53, 'F', 3, 0.5], [57, 'A', 3, 0.5], [60, 'C', 4, 0.5], [65, 'F', 4, 0.5], [60, 'C', 4, 0.5]],
          [[57, 'A', 3, 0.5], [53, 'F', 3, 0.5], [48, 'C', 3, 0.5], [45, 'A', 2, 0.5], [43, 'G', 2, 1.0], [48, 'C', 3, 1.0]],
        ],
      );
}
