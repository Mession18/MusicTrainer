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

  int get accuracy => totalNotes > missedNotes
      ? ((inTuneNotes / (totalNotes - missedNotes)) * 100).round()
      : 0;
  double get avgCents => (totalNotes - missedNotes) > 0
      ? sumCents / (totalNotes - missedNotes)
      : 0.0;
}

/// Performance statistics for a specific cello string (IV, III, II, I).
class StringStat {
  final CelloString string;
  int totalNotes = 0;
  int inTuneNotes = 0;
  int sharpNotes = 0;
  int flatNotes = 0;

  StringStat(this.string);

  int get accuracy =>
      totalNotes > 0 ? ((inTuneNotes / totalNotes) * 100).round() : 0;
}

/// Represents a diagnosed technical skill issue or strength with pedagogical prescription.
class SkillDiagnosticItem {
  final String skillTitle;
  final String statusLevel; // '需重点提升', '良好', '优秀', '需留意'
  final String symptom;
  final String causeAndTip;
  final String recommendedAction;
  final int?
  recommendedPositionIndex; // Jump to CelloPositionExercises group index
  final String? recommendedScoreId; // Jump to specific score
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

  final int? suggestedStartIndex;
  final int? suggestedEndIndex;
  final String? focusText;
  int get recognizedCount => inTuneCount + sharpCount + flatCount;
  bool get hasEvidence => recognizedCount > 0;

  const PracticeDiagnosticReport({
    this.suggestedStartIndex,
    this.suggestedEndIndex,
    this.focusText,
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

/// Each note contributes once, even after a seek or a loop. Pitch accuracy
/// describes the notes we heard. Coverage also includes skipped or silent notes.
class PracticeDiagnosticEngine {
  static PracticeDiagnosticReport analyze(
    MusicalScore score, {
    required int inTuneCount,
    required int sharpCount,
    required int flatCount,
    required int missedCount,
    int startIndex = 0,
    int? endIndex,
  }) {
    final notes = score.allNotes;
    final start = startIndex.clamp(0, notes.length);
    final end = (endIndex ?? notes.length - 1).clamp(-1, notes.length - 1);
    final fingers = {for (final f in CelloFinger.values) f: FingerStat(f)};
    final strings = {for (final s in CelloString.values) s: StringStat(s)};
    var total = 0, good = 0, high = 0, low = 0;
    var upperTotal = 0, upperGood = 0;
    final errors = <int, int>{};
    int? focus;

    for (var i = start; i <= end; i++) {
      final note = notes[i];
      if (note.isRest) continue;
      total++;
      final status = note.evaluationStatus;
      if (status == null) continue;
      final fingering = note.recommendedFingering;
      final f = fingers[fingering?.finger];
      final s = strings[fingering?.string];
      f?.totalNotes++;
      s?.totalNotes++;
      f?.sumCents += note.detectedCents ?? 0;
      if (fingering?.position == CelloPosition.fourth) {
        upperTotal++;
        if (status == PitchStatus.inTune) upperGood++;
      }
      switch (status) {
        case PitchStatus.inTune:
          good++;
          f?.inTuneNotes++;
          s?.inTuneNotes++;
        case PitchStatus.sharp:
          high++;
          f?.sharpNotes++;
          s?.sharpNotes++;
        case PitchStatus.flat:
          low++;
          f?.flatNotes++;
          s?.flatNotes++;
      }
      if (status != PitchStatus.inTune) {
        errors.update(note.measureNumber, (v) => v + 1, ifAbsent: () => 1);
      }
    }

    // Allow clients with only aggregate statistics. Never mix their cumulative
    // counters with the latest note evaluations, or with a partial selection.
    if (good + high + low == 0 &&
        start == 0 &&
        end == notes.length - 1 &&
        !notes.any((n) => n.isEvaluated)) {
      final limit = total - missedCount.clamp(0, total);
      good = inTuneCount.clamp(0, limit);
      high = sharpCount.clamp(0, limit - good);
      low = flatCount.clamp(0, limit - good - high);
    }
    final heard = good + high + low;
    final accuracy = heard == 0 ? 0 : (100 * good / heard).round();
    final coverage = total == 0 ? 0 : (100 * heard / total).round();
    final grade = switch (heard) {
      0 => '未识别到有效琴声',
      _ when heard < total => '只统计已识别的音符',
      _ when accuracy >= 90 => '音准稳定',
      _ when accuracy >= 70 => '继续巩固',
      _ => '建议放慢速度',
    };

    int? a, b;
    String? focusText;
    if (errors.isNotEmpty) {
      final measure = errors.entries
          .reduce((x, y) => x.value >= y.value ? x : y)
          .key;
      for (var i = start; i <= end; i++) {
        final n = notes[i];
        if (n.measureNumber != measure) continue;
        a ??= i;
        b = i;
        if (n.isRest ||
            n.evaluationStatus == null ||
            n.evaluationStatus == PitchStatus.inTune) {
          continue;
        }
        if (focus == null ||
            (n.detectedCents?.abs() ?? 0) >
                (notes[focus].detectedCents?.abs() ?? 0)) {
          focus = i;
        }
      }
      if (focus != null) {
        final n = notes[focus];
        final cents = n.detectedCents;
        final direction = n.evaluationStatus == PitchStatus.sharp ? '偏高' : '偏低';
        final amount = cents != null && cents.isFinite && cents.abs() >= 1
            ? ' ${cents.abs().round()} 音分'
            : '';
        focusText = '第 $measure 小节 · ${n.displayName} $direction$amount';
      }
    }
    final diagnostics = <SkillDiagnosticItem>[];
    for (final finger in [CelloFinger.fourth, CelloFinger.first]) {
      final stat = fingers[finger]!;
      if (stat.totalNotes < 2 || stat.accuracy >= 75) continue;
      final isFourth = finger == CelloFinger.fourth;
      diagnostics.add(
        SkillDiagnosticItem(
          skillTitle: '${finger.label} 音准',
          statusLevel: '建议慢练',
          symptom:
              '按谱面推荐指法，${stat.totalNotes} 个音中有 ${stat.sharpNotes} 个偏高、${stat.flatNotes} 个偏低。',
          causeAndTip: '先听参考音，再慢速落指，注意相邻音之间的距离。',
          recommendedAction: isFourth ? '第 1 把位练习' : '半把位练习',
          recommendedPositionIndex: isFourth ? 1 : 0,
          isWeakness: true,
        ),
      );
    }
    if (upperTotal >= 4 && upperGood * 4 < upperTotal * 3) {
      diagnostics.add(
        SkillDiagnosticItem(
          skillTitle: '第 4 把位音准',
          statusLevel: '建议慢练',
          symptom: '推荐第 4 把位的 $upperTotal 个音中，有 $upperGood 个音准达标。',
          causeAndTip: '从相邻的低把位开始，慢速换把后核对目标音。',
          recommendedAction: '第 4 把位练习',
          recommendedPositionIndex: 4,
          isWeakness: true,
        ),
      );
    }
    for (final string in [CelloString.stringI, CelloString.stringIV]) {
      final stat = strings[string]!;
      if (stat.totalNotes < 4 || stat.accuracy >= 70) continue;
      final isA = string == CelloString.stringI;
      diagnostics.add(
        SkillDiagnosticItem(
          skillTitle: '${string.name} 音准',
          statusLevel: '建议慢练',
          symptom: '按谱面推荐用弦，${stat.totalNotes} 个音中有 ${stat.inTuneNotes} 个音准达标。',
          causeAndTip: '先核对空弦，再分小节练习，留意换弦后的第一个音。',
          recommendedAction: isA ? '练习《天鹅》' : '练习《多曹尔练习曲 No. 1》',
          recommendedScoreId: isA ? 'the_swan_theme' : 'dotzauer_etude_1',
          isWeakness: true,
        ),
      );
    }
    int mean(Iterable<int> values) => values.isEmpty
        ? 0
        : (values.reduce((a, b) => a + b) / values.length).round();
    return PracticeDiagnosticReport(
      score: score,
      totalNotes: total,
      inTuneCount: good,
      sharpCount: high,
      flatCount: low,
      missedCount: total - heard,
      overallScore: accuracy,
      intonationScore: accuracy,
      completionScore: coverage,
      performanceGrade: grade,
      fingerBalanceScore: mean(
        fingers.values
            .where((s) => s.totalNotes > 0 && s.finger != CelloFinger.open)
            .map((s) => s.accuracy),
      ),
      stringControlScore: mean(
        strings.values.where((s) => s.totalNotes > 0).map((s) => s.accuracy),
      ),
      fingerStats: fingers,
      stringStats: strings,
      diagnostics: diagnostics,
      priorityRecommendations: diagnostics
          .map((d) => d.recommendedAction)
          .toList(),
      suggestedStartIndex: a,
      suggestedEndIndex: b,
      focusText: focusText,
    );
  }
}
