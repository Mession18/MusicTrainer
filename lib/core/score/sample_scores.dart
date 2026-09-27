import 'score_model.dart';

class SampleScores {
  static List<MusicalScore> get defaultScores => allCurriculumScores;

  static List<MusicalScore> get allCurriculumScores => [
        // Stage 1: Beginner & 1st Position
        twinkleLittleStar,
        odeToJoyCello,
        cMajorTwoOctaveScale,

        // Stage 2: Elementary & String Crossing
        frenchFolkSong,
        dotzauerEtudeNo1,
        sebastianLeeEtude,

        // Stage 3: Intermediate & 4th Position
        theSwanTheme,
        bachMinuet1,
        greensleeves,

        // Stage 4: Advanced & Masterpieces
        bachSuiteNo1Prelude,
        klengelScaleStudy,
      ];

  // ==========================================
  // STAGE 1: 入门启蒙与第 1 把位 (Beginner)
  // ==========================================

  /// Twinkle Twinkle Little Star (D Major) - Suzuki Cello School Vol. 1
  static MusicalScore get twinkleLittleStar {
    int idCounter = 1;
    final measures = <ScoreMeasure>[];
    double beat = 0.0;

    void addMeasure(List<List<dynamic>> notes) {
      final mNum = measures.length + 1;
      final mNotes = <ScoreNote>[];
      for (final n in notes) {
        final midi = n[0] as int;
        final name = n[1] as String;
        final oct = n[2] as int;
        final dur = (n[3] as num).toDouble();
        mNotes.add(ScoreNote(
          id: idCounter++,
          midi: midi,
          noteName: name,
          octave: oct,
          durationBeats: dur,
          startBeat: beat,
          measureNumber: mNum,
        ));
        beat += dur;
      }
      measures.add(ScoreMeasure(number: mNum, notes: mNotes));
    }

    // M1: D3 D3 A3 A3
    addMeasure([[50, 'D', 3, 1.0], [50, 'D', 3, 1.0], [57, 'A', 3, 1.0], [57, 'A', 3, 1.0]]);
    // M2: B3 B3 A3-
    addMeasure([[59, 'B', 3, 1.0], [59, 'B', 3, 1.0], [57, 'A', 3, 2.0]]);
    // M3: G3 G3 F#3 F#3
    addMeasure([[55, 'G', 3, 1.0], [55, 'G', 3, 1.0], [54, 'F#', 3, 1.0], [54, 'F#', 3, 1.0]]);
    // M4: E3 E3 D3-
    addMeasure([[52, 'E', 3, 1.0], [52, 'E', 3, 1.0], [50, 'D', 3, 2.0]]);
    // M5: A3 A3 G3 G3
    addMeasure([[57, 'A', 3, 1.0], [57, 'A', 3, 1.0], [55, 'G', 3, 1.0], [55, 'G', 3, 1.0]]);
    // M6: F#3 F#3 E3-
    addMeasure([[54, 'F#', 3, 1.0], [54, 'F#', 3, 1.0], [52, 'E', 3, 2.0]]);
    // M7: A3 A3 G3 G3
    addMeasure([[57, 'A', 3, 1.0], [57, 'A', 3, 1.0], [55, 'G', 3, 1.0], [55, 'G', 3, 1.0]]);
    // M8: F#3 F#3 E3-
    addMeasure([[54, 'F#', 3, 1.0], [54, 'F#', 3, 1.0], [52, 'E', 3, 2.0]]);
    // M9: D3 D3 A3 A3
    addMeasure([[50, 'D', 3, 1.0], [50, 'D', 3, 1.0], [57, 'A', 3, 1.0], [57, 'A', 3, 1.0]]);
    // M10: B3 B3 A3-
    addMeasure([[59, 'B', 3, 1.0], [59, 'B', 3, 1.0], [57, 'A', 3, 2.0]]);
    // M11: G3 G3 F#3 F#3
    addMeasure([[55, 'G', 3, 1.0], [55, 'G', 3, 1.0], [54, 'F#', 3, 1.0], [54, 'F#', 3, 1.0]]);
    // M12: E3 E3 D3-
    addMeasure([[52, 'E', 3, 1.0], [52, 'E', 3, 1.0], [50, 'D', 3, 2.0]]);

    return MusicalScore(
      id: 'twinkle_little_star',
      title: '小星星变奏主题 (大提琴入门)',
      composer: 'W.A. Mozart / 铃木第1册',
      keySignature: 'D Major',
      tempoBpm: 76.0,
      stageLevel: '入门启蒙',
      difficultyStars: 1,
      tags: ['第 1 把位', '空弦过渡', '铃木第1册'],
      teachingFocus: 'D弦与A弦交替运弓，1把位1指(B3)与4指(G3)手型稳定立起',
      measures: measures,
    );
  }

  /// Ode to Joy (Beethoven) in Bass Clef for Cello
  static MusicalScore get odeToJoyCello {
    int idCounter = 100;
    final measures = <ScoreMeasure>[];
    double beat = 0.0;

    // M1: E3 E3 F3 G3
    measures.add(ScoreMeasure(number: 1, notes: [
      ScoreNote(id: idCounter++, midi: 52, noteName: 'E', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 52, noteName: 'E', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 53, noteName: 'F', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 55, noteName: 'G', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 1),
    ]));

    // M2: G3 F3 E3 D3
    measures.add(ScoreMeasure(number: 2, notes: [
      ScoreNote(id: idCounter++, midi: 55, noteName: 'G', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 53, noteName: 'F', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 52, noteName: 'E', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 50, noteName: 'D', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 2),
    ]));

    // M3: C3 C3 D3 E3
    measures.add(ScoreMeasure(number: 3, notes: [
      ScoreNote(id: idCounter++, midi: 48, noteName: 'C', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 48, noteName: 'C', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 50, noteName: 'D', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 52, noteName: 'E', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 3),
    ]));

    // M4: E3. (1.5) D3 (0.5) D3 (2.0)
    measures.add(ScoreMeasure(number: 4, notes: [
      ScoreNote(id: idCounter++, midi: 52, noteName: 'E', octave: 3, durationBeats: 1.5, startBeat: beat, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 50, noteName: 'D', octave: 3, durationBeats: 0.5, startBeat: beat + 1.5, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 50, noteName: 'D', octave: 3, durationBeats: 2.0, startBeat: beat + 2.0, measureNumber: 4),
    ]));

    return MusicalScore(
      id: 'ode_to_joy_cello',
      title: '欢乐颂 (大提琴入门)',
      composer: 'L.v. Beethoven',
      keySignature: 'C Major',
      tempoBpm: 80.0,
      stageLevel: '入门启蒙',
      difficultyStars: 1,
      tags: ['第 1 把位', '4/4拍', '基础视奏'],
      teachingFocus: 'C弦与D弦连贯衔接，体会半音(E3-F3紧贴)与全音(F3-G3张开)触觉手感',
      measures: measures,
    );
  }

  /// C Major 2-Octave Scale
  static MusicalScore get cMajorTwoOctaveScale {
    int idCounter = 200;
    final measures = <ScoreMeasure>[];
    double beat = 0.0;

    final upPitches = [
      [36, 'C', 2], [38, 'D', 2], [40, 'E', 2], [41, 'F', 2],
      [43, 'G', 2], [45, 'A', 2], [47, 'B', 2], [48, 'C', 3],
      [50, 'D', 3], [52, 'E', 3], [53, 'F', 3], [55, 'G', 3],
      [57, 'A', 3], [59, 'B', 3], [60, 'C', 4],
    ];

    final downPitches = [
      [59, 'B', 3], [57, 'A', 3], [55, 'G', 3], [53, 'F', 3],
      [52, 'E', 3], [50, 'D', 3], [48, 'C', 3], [47, 'B', 2],
      [45, 'A', 2], [43, 'G', 2], [41, 'F', 2], [40, 'E', 2],
      [38, 'D', 2], [36, 'C', 2],
    ];

    final all = [...upPitches, ...downPitches];

    for (int i = 0; i < all.length; i += 4) {
      final mNotes = <ScoreNote>[];
      final mNum = (i ~/ 4) + 1;
      final slice = all.sublist(i, (i + 4 <= all.length) ? i + 4 : all.length);

      for (final p in slice) {
        mNotes.add(ScoreNote(
          id: idCounter++,
          midi: p[0] as int,
          noteName: p[1] as String,
          octave: p[2] as int,
          durationBeats: 1.0,
          startBeat: beat,
          measureNumber: mNum,
        ));
        beat += 1.0;
      }
      measures.add(ScoreMeasure(number: mNum, notes: mNotes));
    }

    return MusicalScore(
      id: 'c_major_scale_2oct',
      title: 'C 大调两八度基础音阶',
      composer: '传统大提琴音阶体系',
      keySignature: 'C Major',
      tempoBpm: 60.0,
      stageLevel: '入门启蒙',
      difficultyStars: 2,
      tags: ['两八度', '标准手型', '音准基石'],
      teachingFocus: '跨越IV、III、II、I四根琴弦的基石音阶，每日练琴必备热身曲目',
      measures: measures,
    );
  }

  // ==========================================
  // STAGE 2: 初级进阶与换弦练习曲 (Elementary)
  // ==========================================

  /// French Folk Song (3/4 time) - Suzuki Book 1
  static MusicalScore get frenchFolkSong {
    int idCounter = 300;
    final measures = <ScoreMeasure>[];
    double beat = 0.0;

    void addM(List<List<dynamic>> notes) {
      final mNum = measures.length + 1;
      final mNotes = <ScoreNote>[];
      for (final n in notes) {
        final midi = n[0] as int;
        final name = n[1] as String;
        final oct = n[2] as int;
        final dur = (n[3] as num).toDouble();
        mNotes.add(ScoreNote(
          id: idCounter++,
          midi: midi,
          noteName: name,
          octave: oct,
          durationBeats: dur,
          startBeat: beat,
          measureNumber: mNum,
        ));
        beat += dur;
      }
      measures.add(ScoreMeasure(number: mNum, timeSignatureNumerator: 3, timeSignatureDenominator: 4, notes: mNotes));
    }

    addM([[50, 'D', 3, 1.0], [52, 'E', 3, 1.0], [54, 'F#', 3, 1.0]]);
    addM([[55, 'G', 3, 1.0], [54, 'F#', 3, 1.0], [52, 'E', 3, 1.0]]);
    addM([[50, 'D', 3, 3.0]]);

    addM([[54, 'F#', 3, 1.0], [55, 'G', 3, 1.0], [57, 'A', 3, 1.0]]);
    addM([[59, 'B', 3, 1.0], [57, 'A', 3, 1.0], [55, 'G', 3, 1.0]]);
    addM([[54, 'F#', 3, 3.0]]);

    addM([[57, 'A', 3, 1.0], [55, 'G', 3, 1.0], [54, 'F#', 3, 1.0]]);
    addM([[52, 'E', 3, 1.0], [50, 'D', 3, 1.0], [49, 'C#', 3, 1.0]]);
    addM([[50, 'D', 3, 3.0]]);

    return MusicalScore(
      id: 'french_folk_song',
      title: '法国古歌 (French Folk Song)',
      composer: '传统民谣 / 铃木第1册',
      keySignature: 'D Major',
      tempoBpm: 84.0,
      stageLevel: '初级进阶',
      difficultyStars: 2,
      tags: ['3/4拍', '圆舞曲律动', '下行音阶'],
      teachingFocus: '3/4拍优雅连音运弓，训练第4指(小指)在下行过程中的独立稳定性',
      measures: measures,
    );
  }

  /// Dotzauer - Cello Etude No. 1
  static MusicalScore get dotzauerEtudeNo1 {
    int idCounter = 400;
    final measures = <ScoreMeasure>[];
    double beat = 0.0;

    measures.add(ScoreMeasure(number: 1, notes: [
      ScoreNote(id: idCounter++, midi: 48, noteName: 'C', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 43, noteName: 'G', octave: 2, durationBeats: 1.0, startBeat: beat++, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 40, noteName: 'E', octave: 2, durationBeats: 1.0, startBeat: beat++, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 36, noteName: 'C', octave: 2, durationBeats: 1.0, startBeat: beat++, measureNumber: 1),
    ]));

    measures.add(ScoreMeasure(number: 2, notes: [
      ScoreNote(id: idCounter++, midi: 38, noteName: 'D', octave: 2, durationBeats: 1.0, startBeat: beat++, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 41, noteName: 'F', octave: 2, durationBeats: 1.0, startBeat: beat++, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 45, noteName: 'A', octave: 2, durationBeats: 1.0, startBeat: beat++, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 50, noteName: 'D', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 2),
    ]));

    measures.add(ScoreMeasure(number: 3, notes: [
      ScoreNote(id: idCounter++, midi: 43, noteName: 'G', octave: 2, durationBeats: 1.0, startBeat: beat++, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 47, noteName: 'B', octave: 2, durationBeats: 1.0, startBeat: beat++, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 50, noteName: 'D', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 55, noteName: 'G', octave: 3, durationBeats: 1.0, startBeat: beat++, measureNumber: 3),
    ]));

    measures.add(ScoreMeasure(number: 4, notes: [
      ScoreNote(id: idCounter++, midi: 48, noteName: 'C', octave: 3, durationBeats: 4.0, startBeat: beat, measureNumber: 4),
    ]));

    return MusicalScore(
      id: 'dotzauer_etude_1',
      title: '多曹尔：练习曲 No. 1 (Op. 120)',
      composer: 'J.J.F. Dotzauer',
      keySignature: 'C Major',
      tempoBpm: 66.0,
      stageLevel: '初级进阶',
      difficultyStars: 2,
      tags: ['跨弦练习', '和弦分解', '饱满发音'],
      teachingFocus: '大提琴圣经多曹尔首曲！右手大臂带动运弓平稳跨越四弦，保持声音松弛圆润',
      measures: measures,
    );
  }

  /// Sebastian Lee - Op. 101 No. 1
  static MusicalScore get sebastianLeeEtude {
    int idCounter = 500;
    final measures = <ScoreMeasure>[];
    double beat = 0.0;

    void addM(List<List<dynamic>> notes) {
      final mNum = measures.length + 1;
      final mNotes = <ScoreNote>[];
      for (final n in notes) {
        final midi = n[0] as int;
        final name = n[1] as String;
        final oct = n[2] as int;
        final dur = (n[3] as num).toDouble();
        mNotes.add(ScoreNote(
          id: idCounter++,
          midi: midi,
          noteName: name,
          octave: oct,
          durationBeats: dur,
          startBeat: beat,
          measureNumber: mNum,
        ));
        beat += dur;
      }
      measures.add(ScoreMeasure(number: mNum, notes: mNotes));
    }

    addM([[48, 'C', 3, 1.0], [52, 'E', 3, 1.0], [55, 'G', 3, 1.0], [60, 'C', 4, 1.0]]);
    addM([[59, 'B', 3, 1.0], [55, 'G', 3, 1.0], [53, 'F', 3, 1.0], [50, 'D', 3, 1.0]]);
    addM([[48, 'C', 3, 1.0], [52, 'E', 3, 1.0], [50, 'D', 3, 1.0], [53, 'F', 3, 1.0]]);
    addM([[52, 'E', 3, 1.0], [48, 'C', 3, 1.0], [43, 'G', 2, 2.0]]);
    addM([[48, 'C', 3, 1.0], [52, 'E', 3, 1.0], [55, 'G', 3, 1.0], [60, 'C', 4, 1.0]]);
    addM([[62, 'D', 4, 1.0], [59, 'B', 3, 1.0], [55, 'G', 3, 1.0], [53, 'F', 3, 1.0]]);
    addM([[52, 'E', 3, 1.0], [55, 'G', 3, 1.0], [50, 'D', 3, 1.0], [53, 'F', 3, 1.0]]);
    addM([[48, 'C', 3, 4.0]]);

    return MusicalScore(
      id: 'sebastian_lee_etude_1',
      title: '塞巴斯蒂安·李：歌唱性练习曲 Op. 101',
      composer: 'Sebastian Lee (李)',
      keySignature: 'C Major',
      tempoBpm: 72.0,
      stageLevel: '初级进阶',
      difficultyStars: 2,
      tags: ['连音弓法', '保留指训练', '旋律流畅'],
      teachingFocus: '左手保留指技巧（按高音时低音手指保持贴弦），强化手指力量与音准稳定',
      measures: measures,
    );
  }

  // ==========================================
  // STAGE 3: 中级跨越与第 4 把位 (Intermediate)
  // ==========================================

  /// Saint-Saëns - The Swan (Le Cygne) Theme for Cello
  static MusicalScore get theSwanTheme {
    int idCounter = 600;
    final measures = <ScoreMeasure>[];
    double beat = 0.0;

    void addM(List<List<dynamic>> notes) {
      final mNum = measures.length + 1;
      final mNotes = <ScoreNote>[];
      for (final n in notes) {
        final midi = n[0] as int;
        final name = n[1] as String;
        final oct = n[2] as int;
        final dur = (n[3] as num).toDouble();
        mNotes.add(ScoreNote(
          id: idCounter++,
          midi: midi,
          noteName: name,
          octave: oct,
          durationBeats: dur,
          startBeat: beat,
          measureNumber: mNum,
        ));
        beat += dur;
      }
      measures.add(ScoreMeasure(number: mNum, timeSignatureNumerator: 3, timeSignatureDenominator: 4, notes: mNotes));
    }

    // Measure 1: D4 (dotted half) - 4th position landmark!
    addM([[62, 'D', 4, 3.0]]);
    // Measure 2: E4 D4 B3
    addM([[64, 'E', 4, 1.0], [62, 'D', 4, 1.0], [59, 'B', 3, 1.0]]);
    // Measure 3: G3 (dotted half)
    addM([[55, 'G', 3, 3.0]]);
    // Measure 4: A3 B3 C4
    addM([[57, 'A', 3, 1.0], [59, 'B', 3, 1.0], [60, 'C', 4, 1.0]]);
    // Measure 5: D4 (dotted half)
    addM([[62, 'D', 4, 3.0]]);
    // Measure 6: E4 F#4 G4
    addM([[64, 'E', 4, 1.0], [66, 'F#', 4, 1.0], [67, 'G', 4, 1.0]]);
    // Measure 7: D4 (dotted half)
    addM([[62, 'D', 4, 3.0]]);
    // Measure 8: B3 A3 G3
    addM([[59, 'B', 3, 1.0], [57, 'A', 3, 1.0], [55, 'G', 3, 1.0]]);
    // Measure 9: G3 (dotted half)
    addM([[55, 'G', 3, 3.0]]);

    return MusicalScore(
      id: 'the_swan_theme',
      title: '天鹅 (The Swan · 经典抒情主题)',
      composer: 'C. Saint-Saëns (圣桑)',
      keySignature: 'G Major',
      tempoBpm: 60.0,
      stageLevel: '中级跨越',
      difficultyStars: 3,
      tags: ['第 4 把位', '高歌唱性', '大提琴灵魂名作'],
      teachingFocus: '大提琴最著名的传世旋律！拇指卡在琴颈结合处，1指在A弦奏出温润悠长的高音D4',
      measures: measures,
    );
  }

  /// J.S. Bach - Suite No. 1 in G: Menuet I (BWV 1007)
  static MusicalScore get bachMinuet1 {
    int idCounter = 700;
    final measures = <ScoreMeasure>[];
    double beat = 0.0;

    void addM(List<List<dynamic>> notes) {
      final mNum = measures.length + 1;
      final mNotes = <ScoreNote>[];
      for (final n in notes) {
        final midi = n[0] as int;
        final name = n[1] as String;
        final oct = n[2] as int;
        final dur = (n[3] as num).toDouble();
        mNotes.add(ScoreNote(
          id: idCounter++,
          midi: midi,
          noteName: name,
          octave: oct,
          durationBeats: dur,
          startBeat: beat,
          measureNumber: mNum,
        ));
        beat += dur;
      }
      measures.add(ScoreMeasure(number: mNum, timeSignatureNumerator: 3, timeSignatureDenominator: 4, notes: mNotes));
    }

    addM([[43, 'G', 2, 1.0], [47, 'B', 2, 1.0], [50, 'D', 3, 1.0]]);
    addM([[55, 'G', 3, 1.0], [54, 'F#', 3, 0.5], [55, 'G', 3, 0.5], [57, 'A', 3, 1.0]]);
    addM([[59, 'B', 3, 1.0], [55, 'G', 3, 1.0], [47, 'B', 2, 1.0]]);
    addM([[45, 'A', 2, 2.0], [50, 'D', 3, 1.0]]);
    addM([[43, 'G', 2, 1.0], [47, 'B', 2, 1.0], [50, 'D', 3, 1.0]]);
    addM([[55, 'G', 3, 1.0], [54, 'F#', 3, 0.5], [55, 'G', 3, 0.5], [57, 'A', 3, 1.0]]);
    addM([[59, 'B', 3, 1.0], [55, 'G', 3, 1.0], [57, 'A', 3, 1.0]]);
    addM([[55, 'G', 3, 3.0]]);

    return MusicalScore(
      id: 'bach_bwv1007_minuet_1',
      title: '巴赫第1大提琴组曲：小步舞曲 I',
      composer: 'J.S. Bach (BWV 1007)',
      keySignature: 'G Major',
      tempoBpm: 92.0,
      stageLevel: '中级跨越',
      difficultyStars: 3,
      tags: ['3/4拍', '巴赫复调', '宫廷舞曲'],
      teachingFocus: '巴赫典雅庄重的舞曲风格，第一拍起音饱满，跨弦轻快利落，连分弓分明',
      measures: measures,
    );
  }

  /// Greensleeves in D Minor
  static MusicalScore get greensleeves {
    int idCounter = 800;
    final measures = <ScoreMeasure>[];
    double beat = 0.0;

    void addM(List<List<dynamic>> notes) {
      final mNum = measures.length + 1;
      final mNotes = <ScoreNote>[];
      for (final n in notes) {
        final midi = n[0] as int;
        final name = n[1] as String;
        final oct = n[2] as int;
        final dur = (n[3] as num).toDouble();
        mNotes.add(ScoreNote(
          id: idCounter++,
          midi: midi,
          noteName: name,
          octave: oct,
          durationBeats: dur,
          startBeat: beat,
          measureNumber: mNum,
        ));
        beat += dur;
      }
      measures.add(ScoreMeasure(number: mNum, timeSignatureNumerator: 3, timeSignatureDenominator: 4, notes: mNotes));
    }

    addM([[50, 'D', 3, 1.0], [53, 'F', 3, 1.0], [55, 'G', 3, 1.0]]);
    addM([[57, 'A', 3, 1.5], [58, 'A#', 3, 0.5], [57, 'A', 3, 1.0]]);
    addM([[55, 'G', 3, 1.0], [52, 'E', 3, 1.0], [48, 'C', 3, 1.0]]);
    addM([[50, 'D', 3, 1.5], [52, 'E', 3, 0.5], [53, 'F', 3, 1.0]]);
    addM([[50, 'D', 3, 2.0], [50, 'D', 3, 1.0]]);
    addM([[49, 'C#', 3, 2.0], [50, 'D', 3, 1.0]]);
    addM([[52, 'E', 3, 3.0]]);
    addM([[50, 'D', 3, 1.0], [53, 'F', 3, 1.0], [55, 'G', 3, 1.0]]);
    addM([[57, 'A', 3, 1.5], [58, 'A#', 3, 0.5], [57, 'A', 3, 1.0]]);
    addM([[55, 'G', 3, 1.0], [52, 'E', 3, 1.0], [48, 'C', 3, 1.0]]);
    addM([[50, 'D', 3, 1.5], [52, 'E', 3, 0.5], [49, 'C#', 3, 1.0]]);
    addM([[50, 'D', 3, 3.0]]);

    return MusicalScore(
      id: 'greensleeves_cello',
      title: '绿袖子 (Greensleeves 经典抒情曲)',
      composer: '英国传统古曲',
      keySignature: 'D Minor',
      tempoBpm: 68.0,
      stageLevel: '中级跨越',
      difficultyStars: 3,
      tags: ['半把位', '抒情歌唱', '半音转换'],
      teachingFocus: 'D小调深情民谣，注意降B(B♭3)半把位与还原C#的指位微调转换',
      measures: measures,
    );
  }

  // ==========================================
  // STAGE 4: 高级飞跃与大师杰作 (Advanced)
  // ==========================================

  /// J.S. Bach - Cello Suite No. 1 in G Major: Prélude (BWV 1007)
  static MusicalScore get bachSuiteNo1Prelude {
    int idCounter = 900;
    final measures = <ScoreMeasure>[];

    // Measure 1
    final m1Notes = [
      ScoreNote(id: idCounter++, midi: 43, noteName: 'G', octave: 2, durationBeats: 0.25, startBeat: 0.00, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 50, noteName: 'D', octave: 3, durationBeats: 0.25, startBeat: 0.25, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 0.50, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 57, noteName: 'A', octave: 3, durationBeats: 0.25, startBeat: 0.75, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 1.00, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 50, noteName: 'D', octave: 3, durationBeats: 0.25, startBeat: 1.25, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 1.50, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 50, noteName: 'D', octave: 3, durationBeats: 0.25, startBeat: 1.75, measureNumber: 1),

      ScoreNote(id: idCounter++, midi: 43, noteName: 'G', octave: 2, durationBeats: 0.25, startBeat: 2.00, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 50, noteName: 'D', octave: 3, durationBeats: 0.25, startBeat: 2.25, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 2.50, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 57, noteName: 'A', octave: 3, durationBeats: 0.25, startBeat: 2.75, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 3.00, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 50, noteName: 'D', octave: 3, durationBeats: 0.25, startBeat: 3.25, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 3.50, measureNumber: 1),
      ScoreNote(id: idCounter++, midi: 50, noteName: 'D', octave: 3, durationBeats: 0.25, startBeat: 3.75, measureNumber: 1),
    ];
    measures.add(ScoreMeasure(number: 1, notes: m1Notes));

    // Measure 2
    final m2Notes = [
      ScoreNote(id: idCounter++, midi: 43, noteName: 'G', octave: 2, durationBeats: 0.25, startBeat: 4.00, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 52, noteName: 'E', octave: 3, durationBeats: 0.25, startBeat: 4.25, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 60, noteName: 'C', octave: 4, durationBeats: 0.25, startBeat: 4.50, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 4.75, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 60, noteName: 'C', octave: 4, durationBeats: 0.25, startBeat: 5.00, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 52, noteName: 'E', octave: 3, durationBeats: 0.25, startBeat: 5.25, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 60, noteName: 'C', octave: 4, durationBeats: 0.25, startBeat: 5.50, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 52, noteName: 'E', octave: 3, durationBeats: 0.25, startBeat: 5.75, measureNumber: 2),

      ScoreNote(id: idCounter++, midi: 43, noteName: 'G', octave: 2, durationBeats: 0.25, startBeat: 6.00, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 52, noteName: 'E', octave: 3, durationBeats: 0.25, startBeat: 6.25, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 60, noteName: 'C', octave: 4, durationBeats: 0.25, startBeat: 6.50, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 6.75, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 60, noteName: 'C', octave: 4, durationBeats: 0.25, startBeat: 7.00, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 52, noteName: 'E', octave: 3, durationBeats: 0.25, startBeat: 7.25, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 60, noteName: 'C', octave: 4, durationBeats: 0.25, startBeat: 7.50, measureNumber: 2),
      ScoreNote(id: idCounter++, midi: 52, noteName: 'E', octave: 3, durationBeats: 0.25, startBeat: 7.75, measureNumber: 2),
    ];
    measures.add(ScoreMeasure(number: 2, notes: m2Notes));

    // Measure 3
    final m3Notes = [
      ScoreNote(id: idCounter++, midi: 43, noteName: 'G', octave: 2, durationBeats: 0.25, startBeat: 8.00, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 54, noteName: 'F#', octave: 3, durationBeats: 0.25, startBeat: 8.25, measureNumber: 3, accidental: '#'),
      ScoreNote(id: idCounter++, midi: 60, noteName: 'C', octave: 4, durationBeats: 0.25, startBeat: 8.50, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 8.75, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 60, noteName: 'C', octave: 4, durationBeats: 0.25, startBeat: 9.00, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 54, noteName: 'F#', octave: 3, durationBeats: 0.25, startBeat: 9.25, measureNumber: 3, accidental: '#'),
      ScoreNote(id: idCounter++, midi: 60, noteName: 'C', octave: 4, durationBeats: 0.25, startBeat: 9.50, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 54, noteName: 'F#', octave: 3, durationBeats: 0.25, startBeat: 9.75, measureNumber: 3, accidental: '#'),

      ScoreNote(id: idCounter++, midi: 43, noteName: 'G', octave: 2, durationBeats: 0.25, startBeat: 10.00, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 54, noteName: 'F#', octave: 3, durationBeats: 0.25, startBeat: 10.25, measureNumber: 3, accidental: '#'),
      ScoreNote(id: idCounter++, midi: 60, noteName: 'C', octave: 4, durationBeats: 0.25, startBeat: 10.50, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 10.75, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 60, noteName: 'C', octave: 4, durationBeats: 0.25, startBeat: 11.00, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 54, noteName: 'F#', octave: 3, durationBeats: 0.25, startBeat: 11.25, measureNumber: 3, accidental: '#'),
      ScoreNote(id: idCounter++, midi: 60, noteName: 'C', octave: 4, durationBeats: 0.25, startBeat: 11.50, measureNumber: 3),
      ScoreNote(id: idCounter++, midi: 54, noteName: 'F#', octave: 3, durationBeats: 0.25, startBeat: 11.75, measureNumber: 3, accidental: '#'),
    ];
    measures.add(ScoreMeasure(number: 3, notes: m3Notes));

    // Measure 4
    final m4Notes = [
      ScoreNote(id: idCounter++, midi: 43, noteName: 'G', octave: 2, durationBeats: 0.25, startBeat: 12.00, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 55, noteName: 'G', octave: 3, durationBeats: 0.25, startBeat: 12.25, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 12.50, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 57, noteName: 'A', octave: 3, durationBeats: 0.25, startBeat: 12.75, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 13.00, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 55, noteName: 'G', octave: 3, durationBeats: 0.25, startBeat: 13.25, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 13.50, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 55, noteName: 'G', octave: 3, durationBeats: 0.25, startBeat: 13.75, measureNumber: 4),

      ScoreNote(id: idCounter++, midi: 43, noteName: 'G', octave: 2, durationBeats: 0.25, startBeat: 14.00, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 55, noteName: 'G', octave: 3, durationBeats: 0.25, startBeat: 14.25, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 14.50, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 57, noteName: 'A', octave: 3, durationBeats: 0.25, startBeat: 14.75, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 15.00, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 55, noteName: 'G', octave: 3, durationBeats: 0.25, startBeat: 15.25, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 59, noteName: 'B', octave: 3, durationBeats: 0.25, startBeat: 15.50, measureNumber: 4),
      ScoreNote(id: idCounter++, midi: 55, noteName: 'G', octave: 3, durationBeats: 0.25, startBeat: 15.75, measureNumber: 4),
    ];
    measures.add(ScoreMeasure(number: 4, notes: m4Notes));

    return MusicalScore(
      id: 'bach_bwv1007_prelude',
      title: '巴赫第1无伴奏组曲 · 前奏曲',
      composer: 'J.S. Bach (BWV 1007)',
      keySignature: 'G Major',
      tempoBpm: 72.0,
      stageLevel: '大师名作',
      difficultyStars: 5,
      tags: ['巴赫无伴奏', '16分音符', '全琴跨度', '殿堂名作'],
      teachingFocus: '大提琴的旧约圣经！连贯的十六分音符分解和弦，低音根音深沉稳定，高音旋律线清晰凸显',
      measures: measures,
    );
  }

  /// Julius Klengel - Technical Scale & Shifting Study
  static MusicalScore get klengelScaleStudy {
    int idCounter = 1000;
    final measures = <ScoreMeasure>[];
    double beat = 0.0;

    void addM(List<List<dynamic>> notes) {
      final mNum = measures.length + 1;
      final mNotes = <ScoreNote>[];
      for (final n in notes) {
        final midi = n[0] as int;
        final name = n[1] as String;
        final oct = n[2] as int;
        final dur = (n[3] as num).toDouble();
        mNotes.add(ScoreNote(
          id: idCounter++,
          midi: midi,
          noteName: name,
          octave: oct,
          durationBeats: dur,
          startBeat: beat,
          measureNumber: mNum,
        ));
        beat += dur;
      }
      measures.add(ScoreMeasure(number: mNum, notes: mNotes));
    }

    addM([[43, 'G', 2, 1.0], [45, 'A', 2, 1.0], [47, 'B', 2, 1.0], [48, 'C', 3, 1.0]]);
    addM([[50, 'D', 3, 1.0], [52, 'E', 3, 1.0], [54, 'F#', 3, 1.0], [55, 'G', 3, 1.0]]);
    addM([[57, 'A', 3, 1.0], [59, 'B', 3, 1.0], [60, 'C', 4, 1.0], [62, 'D', 4, 1.0]]);
    addM([[64, 'E', 4, 1.0], [66, 'F#', 4, 1.0], [67, 'G', 4, 1.0], [69, 'A', 4, 1.0]]);
    addM([[67, 'G', 4, 1.0], [66, 'F#', 4, 1.0], [64, 'E', 4, 1.0], [62, 'D', 4, 1.0]]);
    addM([[60, 'C', 4, 1.0], [59, 'B', 3, 1.0], [57, 'A', 3, 1.0], [55, 'G', 3, 1.0]]);
    addM([[54, 'F#', 3, 1.0], [52, 'E', 3, 1.0], [50, 'D', 3, 1.0], [48, 'C', 3, 1.0]]);
    addM([[47, 'B', 2, 1.0], [45, 'A', 2, 1.0], [43, 'G', 2, 2.0]]);

    return MusicalScore(
      id: 'klengel_scale_study',
      title: '克伦格尔：高把位换把音阶训练',
      composer: 'Julius Klengel (克伦格尔)',
      keySignature: 'G Major',
      tempoBpm: 60.0,
      stageLevel: '大师名作',
      difficultyStars: 4,
      tags: ['高把位', '同指滑移', '八度泛音', '大师基本功'],
      teachingFocus: '大提琴泰斗克伦格尔音阶：从第1把位连续平滑滑移至第4把位及八度泛音点，体会手臂引导换把',
      measures: measures,
    );
  }
}
