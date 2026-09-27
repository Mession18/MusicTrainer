import '../audio/note_converter.dart';
import '../cello/cello_constants.dart';
import 'score_model.dart';

/// Performance statistics for an individual finger on the cello.
class FingerStat {
  final CelloFinger finger;
  int totalNotes = 0;
  int inTuneNotes = 0;
  int sharpNotes = 0;
  int flatNotes = 0;
  int missedNotes = 0;
  double sumCents = 0.0;

  FingerStat(this.finger);

  int get accuracy => totalNotes > 0 ? ((inTuneNotes / totalNotes) * 100).round() : 100;
  double get avgCents => (totalNotes - missedNotes) > 0 ? sumCents / (totalNotes - missedNotes) : 0.0;
}

/// Performance statistics for a specific cello string (IV, III, II, I).
class StringStat {
  final CelloString string;
  int totalNotes = 0;
  int inTuneNotes = 0;
  int sharpNotes = 0;
  int flatNotes = 0;

  StringStat(this.string);

  int get accuracy => totalNotes > 0 ? ((inTuneNotes / totalNotes) * 100).round() : 100;
}

/// Represents a diagnosed technical skill issue or strength with pedagogical prescription.
class SkillDiagnosticItem {
  final String skillTitle;
  final String statusLevel; // '需重点提升', '良好', '优秀', '需留意'
  final String symptom;
  final String causeAndTip;
  final String recommendedAction;
  final int? recommendedPositionIndex; // Jump to CelloPositionExercises group index
  final String? recommendedScoreId;   // Jump to specific score
  final bool isWeakness;

  const SkillDiagnosticItem({
    required this.skillTitle,
    required this.statusLevel,
    required this.symptom,
    required this.causeAndTip,
    required this.recommendedAction,
    this.recommendedPositionIndex,
    this.recommendedScoreId,
    required this.isWeakness,
  });
}

/// Comprehensive analysis report generated after a practice session.
class PracticeDiagnosticReport {
  final MusicalScore score;
  final int totalNotes;
  final int inTuneCount;
  final int sharpCount;
  final int flatCount;
  final int missedCount;
  final int overallScore; // 0 - 100
  final String performanceGrade; // '卓越', '良好', '发展中', '需多练'

  // Sub-scores (0-100)
  final int intonationScore;
  final int fingerBalanceScore;
  final int stringControlScore;
  final int completionScore;

  final Map<CelloFinger, FingerStat> fingerStats;
  final Map<CelloString, StringStat> stringStats;
  final List<SkillDiagnosticItem> diagnostics;
  final List<String> priorityRecommendations;

  const PracticeDiagnosticReport({
    required this.score,
    required this.totalNotes,
    required this.inTuneCount,
    required this.sharpCount,
    required this.flatCount,
    required this.missedCount,
    required this.overallScore,
    required this.performanceGrade,
    required this.intonationScore,
    required this.fingerBalanceScore,
    required this.stringControlScore,
    required this.completionScore,
    required this.fingerStats,
    required this.stringStats,
    required this.diagnostics,
    required this.priorityRecommendations,
  });
}

/// Intelligent diagnostic engine that analyzes note intonation deviations,
/// finger balance, and string crossing stability to prescribe personalized cello practice.
class PracticeDiagnosticEngine {
  static PracticeDiagnosticReport analyze(
    MusicalScore score, {
    required int inTuneCount,
    required int sharpCount,
    required int flatCount,
    required int missedCount,
  }) {
    final total = score.totalNotesCount;
    final int overallScore = total > 0 ? ((inTuneCount / total) * 100).round() : 0;

    String performanceGrade;
    if (overallScore >= 90) {
      performanceGrade = '卓越演奏 (Mastery)';
    } else if (overallScore >= 80) {
      performanceGrade = '熟练掌握 (Proficient)';
    } else if (overallScore >= 65) {
      performanceGrade = '具备雏形 (Developing)';
    } else {
      performanceGrade = '需多慢练 (Needs Practice)';
    }

    // Initialize stats
    final Map<CelloFinger, FingerStat> fingerStats = {
      for (final f in CelloFinger.values) f: FingerStat(f),
    };
    final Map<CelloString, StringStat> stringStats = {
      for (final s in CelloString.values) s: StringStat(s),
    };

    int highPositionNotes = 0;
    int highPositionInTune = 0;

    // Traverse all played notes and aggregate metrics
    for (final note in score.allNotes) {
      if (note.isRest) continue;
      final fingering = note.recommendedFingering;
      if (fingering == null) continue;

      final fStat = fingerStats[fingering.finger]!;
      final sStat = stringStats[fingering.string]!;

      fStat.totalNotes++;
      sStat.totalNotes++;

      if (fingering.position == CelloPosition.fourth || fingering.position == CelloPosition.thumb) {
        highPositionNotes++;
      }

      if (note.evaluationStatus == PitchStatus.inTune) {
        fStat.inTuneNotes++;
        sStat.inTuneNotes++;
        if (fingering.position == CelloPosition.fourth || fingering.position == CelloPosition.thumb) {
          highPositionInTune++;
        }
      } else if (note.evaluationStatus == PitchStatus.sharp) {
        fStat.sharpNotes++;
        sStat.sharpNotes++;
        fStat.sumCents += (note.detectedCents ?? 20.0);
      } else if (note.evaluationStatus == PitchStatus.flat) {
        fStat.flatNotes++;
        sStat.flatNotes++;
        fStat.sumCents += (note.detectedCents ?? -20.0);
      } else {
        fStat.missedNotes++;
      }
    }

    // Calculate sub-scores
    final int intonationScore = overallScore;
    final int completionScore = total > 0 ? (((total - missedCount) / total) * 100).round() : 100;

    // Finger balance score: min accuracy among used fingers
    final activeFingers = fingerStats.values.where((f) => f.totalNotes > 0).toList();
    final double avgFingerAcc = activeFingers.isNotEmpty
        ? activeFingers.map((f) => f.accuracy).reduce((a, b) => a + b) / activeFingers.length
        : 100.0;
    final int fingerBalanceScore = avgFingerAcc.round().clamp(0, 100);

    // String balance score
    final activeStrings = stringStats.values.where((s) => s.totalNotes > 0).toList();
    final double avgStringAcc = activeStrings.isNotEmpty
        ? activeStrings.map((s) => s.accuracy).reduce((a, b) => a + b) / activeStrings.length
        : 100.0;
    final int stringControlScore = avgStringAcc.round().clamp(0, 100);

    // Diagnostics generation
    final List<SkillDiagnosticItem> diagnostics = [];
    final List<String> priorityRecommendations = [];

    // Rule 1: 4th finger (小指) analysis
    final f4 = fingerStats[CelloFinger.fourth]!;
    if (f4.totalNotes >= 2) {
      if (f4.accuracy < 75) {
        final bool mostlyFlat = f4.flatNotes >= f4.sharpNotes;
        diagnostics.add(SkillDiagnosticItem(
          skillTitle: '小指 (4指) 按弦支撑与发力',
          statusLevel: '需重点突破',
          symptom: '4指音准达标率仅 ${f4.accuracy}%，大多呈现${mostlyFlat ? "音高偏低" : "偏高不稳定"}。',
          causeAndTip: mostlyFlat
              ? '大提琴小指力量天然较弱，容易出现第二指关节塌陷，手指未垂直站立导致有效弦长偏长、音高偏低。练习时左手腕可微向高音侧倾斜，利用手臂自然重量辅助小指垂直站立。'
              : '4指按弦手型过于紧绷扩张过度。注意保持手掌弧形手架，以2指/3指为中心自然延展。',
          recommendedAction: '前往【把位专项：第 1 把位基石训练】重点慢练 4指 G3 音准，并与 G空弦泛音核对。',
          recommendedPositionIndex: 1, // 1st position drill
          isWeakness: true,
        ));
        priorityRecommendations.add('每日练习小指(4指)垂直落弦手架，防止小指关节塌陷偏低。');
      } else {
        diagnostics.add(SkillDiagnosticItem(
          skillTitle: '小指 (4指) 支撑独立性',
          statusLevel: '优秀',
          symptom: '4指准确率达 ${f4.accuracy}%，音准表现优异稳定！',
          causeAndTip: '左手手架基准稳定，小指垂直触弦扎实，继续保持良好的手腕平衡。',
          recommendedAction: '可进一步挑战高把位或扩张手型。',
          isWeakness: false,
        ));
      }
    }

    // Rule 2: 1st finger (食指) and thumb relaxation analysis
    final f1 = fingerStats[CelloFinger.first]!;
    if (f1.totalNotes >= 3) {
      if (f1.accuracy < 75) {
        final bool mostlySharp = f1.sharpNotes >= f1.flatNotes;
        diagnostics.add(SkillDiagnosticItem(
          skillTitle: '1指 (食指) 定位与虎口放松',
          statusLevel: '需针对强化',
          symptom: '1指音准达标率为 ${f1.accuracy}%，常有${mostlySharp ? "偏高紧张" : "位置不准"}。',
          causeAndTip: mostlySharp
              ? '左手虎口死抠琴颈或大拇指掐琴过紧，导致1指未能从容回退到大二度标准位。练习时务必检查大拇指是否中空放松，自然平贴在琴颈背面。'
              : '1指距琴枕距离不固定，建议以空弦为基准反复摸索大二度琴距。',
          recommendedAction: '前往【把位专项：半把位与第1把位】重塑虎口通透感与1指手感。',
          recommendedPositionIndex: 0,
          isWeakness: true,
        ));
        priorityRecommendations.add('放松左手虎口，杜绝大拇指死抠琴颈，确保1指退位到位。');
      }
    }

    // Rule 3: High position / 4th position stability
    if (highPositionNotes >= 4) {
      final int highAcc = ((highPositionInTune / highPositionNotes) * 100).round();
      if (highAcc < 75) {
        diagnostics.add(SkillDiagnosticItem(
          skillTitle: '第 4 把位 / 高把位锚定',
          statusLevel: '需中枢突破',
          symptom: '高把位音准准确率为 $highAcc%，换把到位率有待提高。',
          causeAndTip: '大拇指未顺势卡入琴颈与琴身弧形结合凹槽，手掌未能微抱琴身形成天然物理锚点。切忌用手指主动去够高音，必须由左大臂带动手腕向前平滑推送。',
          recommendedAction: '前往【把位专项：第 4 把位黄金标杆】与【1→4 换把专项】训练同指平滑滑移。',
          recommendedPositionIndex: 4, // 4th position
          isWeakness: true,
        ));
        priorityRecommendations.add('攻克第4把位：大拇指紧扣琴颈接缝拐角，大臂引导同指滑移。');
      }
    }

    // Rule 4: String crossings (A string vs C/G string)
    final aString = stringStats[CelloString.stringI]!;
    final cString = stringStats[CelloString.stringIV]!;
    if (aString.totalNotes >= 4 && aString.accuracy < 70) {
      diagnostics.add(SkillDiagnosticItem(
        skillTitle: 'A弦高音区音色与音准控制',
        statusLevel: '需留意',
        symptom: 'I弦 (A弦) 准确率为 ${aString.accuracy}%，容易偏高发尖。',
        causeAndTip: '拉奏A弦时右肘不要过分抬高，保持下沉自然重力；左手按弦不可因音高升高而过度用力死按。',
        recommendedAction: '练习《天鹅》慢速抒情旋律，培养松弛悠长的高音歌唱感。',
        recommendedScoreId: 'the_swan_theme',
        isWeakness: true,
      ));
      priorityRecommendations.add('A弦歌唱时右肘自然下沉，避免压琴，体会声音共振。');
    }

    if (cString.totalNotes >= 4 && cString.accuracy < 70) {
      diagnostics.add(SkillDiagnosticItem(
        skillTitle: 'C弦低音区触弦发音深度',
        statusLevel: '需强化',
        symptom: 'IV弦 (C弦) 准确率为 ${cString.accuracy}%，发音迟滞或音高偏低。',
        causeAndTip: 'C弦弦径最粗，左手指尖肉垫必须深沉按透指板，右弓发音点靠近指板，运弓行程要给足琴弦振动起振时间。',
        recommendedAction: '练习《多曹尔练习曲 No. 1》跨越四弦分解和弦。',
        recommendedScoreId: 'dotzauer_etude_1',
        isWeakness: true,
      ));
      priorityRecommendations.add('低音C弦练习：以饱满肉垫按透指板，给足粗弦起振时间。');
    }

    // If performance is already great and no weaknesses triggered
    if (diagnostics.where((d) => d.isWeakness).isEmpty) {
      diagnostics.add(const SkillDiagnosticItem(
        skillTitle: '全维度基本功扎实稳定',
        statusLevel: '卓越',
        symptom: '各琴弦与手指准确度高度平衡，音色清澈统一！',
        causeAndTip: '运弓与左手按弦手架配合默契，音准与节奏控制力上佳。',
        recommendedAction: '建议进入下一阶段曲目，或提速 5-10 BPM 挑战节奏跟练。',
        isWeakness: false,
      ));
      priorityRecommendations.add('基础极其扎实！建议进入下一难度乐谱或提高练习BPM。');
    }

    return PracticeDiagnosticReport(
      score: score,
      totalNotes: total,
      inTuneCount: inTuneCount,
      sharpCount: sharpCount,
      flatCount: flatCount,
      missedCount: missedCount,
      overallScore: overallScore,
      performanceGrade: performanceGrade,
      intonationScore: intonationScore,
      fingerBalanceScore: fingerBalanceScore,
      stringControlScore: stringControlScore,
      completionScore: completionScore,
      fingerStats: fingerStats,
      stringStats: stringStats,
      diagnostics: diagnostics,
      priorityRecommendations: priorityRecommendations,
    );
  }
}
