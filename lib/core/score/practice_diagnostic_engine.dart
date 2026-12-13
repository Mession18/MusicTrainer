import '../audio/note_converter.dart';
import '../cello/cello_constants.dart';
import '../cello/position_exercises.dart';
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

/// A comparison retains counts only, never a chain of previous reports.
typedef PreviousPass = ({
  double tempoBpm,
  int inTuneCount,
  int accuracy,
  int coverage,
  int timedCount,
  int shortCount,
  int lateCount,
});

typedef NoteResult = ({PitchStatus? status, bool timed, bool late, bool short});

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
  final String? focusTip;
  final bool checkTuning;
  final int startIndex;
  final int endIndex;
  final bool waitForPitch;
  final double tempoBpm;
  final PreviousPass? previousPass;
  // The player reuses ScoreNote objects. Copy values before it resets the
  // score, so a smaller review section can be compared with the same notes.
  final List<NoteResult> results;
  final int timedCount;
  final int lateCount;
  final int shortCount;
  int get recognizedCount => inTuneCount + sharpCount + flatCount;
  bool get hasEvidence => recognizedCount > 0;

  const PracticeDiagnosticReport({
    this.suggestedStartIndex,
    this.suggestedEndIndex,
    this.focusText,
    this.focusTip,
    this.checkTuning = false,
    this.startIndex = 0,
    this.endIndex = -1,
    this.waitForPitch = false,
    this.tempoBpm = 0,
    this.previousPass,
    this.results = const [],
    this.timedCount = 0,
    this.lateCount = 0,
    this.shortCount = 0,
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
  static PreviousPass? _compare(
    PracticeDiagnosticReport? previous,
    MusicalScore score,
    int start,
    int end,
    int total,
    bool wait,
  ) {
    if (previous == null ||
        previous.score.id != score.id ||
        previous.waitForPitch != wait ||
        previous.startIndex > start ||
        previous.endIndex < end ||
        previous.results.length <= end - previous.startIndex ||
        total == 0) {
      return null;
    }
    int heard = 0, good = 0, timed = 0, late = 0, short = 0;
    for (int i = start; i <= end; i++) {
      final before = previous.score.allNotes[i], now = score.allNotes[i];
      if (before.midi != now.midi ||
          before.durationBeats != now.durationBeats ||
          before.startBeat != now.startBeat ||
          before.isRest != now.isRest) {
        return null;
      }
      final result = previous.results[i - previous.startIndex];
      if (result.status == null || now.isRest) continue;
      heard++;
      if (result.status == PitchStatus.inTune) good++;
      if (result.timed) timed++;
      if (result.late) late++;
      if (result.short) short++;
    }
    if (heard == 0) return null;
    return (
      tempoBpm: previous.tempoBpm,
      inTuneCount: good,
      accuracy: (100 * good / heard).round(),
      coverage: (100 * heard / total).round(),
      timedCount: timed,
      lateCount: late,
      shortCount: short,
    );
  }

  static PracticeDiagnosticReport analyze(
    MusicalScore score, {
    required int inTuneCount,
    required int sharpCount,
    required int flatCount,
    required int missedCount,
    int startIndex = 0,
    int? endIndex,
    bool waitForPitch = false,
    double? tempoBpm,
    PracticeDiagnosticReport? previous,
  }) {
    final notes = score.allNotes;
    final start = startIndex.clamp(0, notes.length);
    final end = (endIndex ?? notes.length - 1).clamp(-1, notes.length - 1);
    final fingers = {for (final f in CelloFinger.values) f: FingerStat(f)};
    final strings = {for (final s in CelloString.values) s: StringStat(s)};
    var total = 0, good = 0, high = 0, low = 0;
    var upperTotal = 0, upperGood = 0;
    final errors = <int, int>{};
    final weakPositions = <CelloFinger, Map<CelloPosition, int>>{};
    final results = <NoteResult>[];
    var timed = 0, late = 0, short = 0;
    int? focus;

    for (var i = start; i <= end; i++) {
      final note = notes[i];
      final status = note.isRest ? null : note.evaluationStatus;
      final timing = waitForPitch || status == null ? null : note.timing;
      final result = (
        status: status,
        timed: timing != null,
        late: timing?.late ?? false,
        short: timing?.short ?? false,
      );
      results.add(result);
      if (note.isRest) continue;
      total++;
      if (status == null) continue;
      if (result.timed) timed++;
      if (result.late) late++;
      if (result.short) short++;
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
      if (status != PitchStatus.inTune || result.late || result.short) {
        errors.update(note.measureNumber, (v) => v + 1, ifAbsent: () => 1);
      }
      if (status != PitchStatus.inTune && fingering != null) {
        final positions = weakPositions.putIfAbsent(fingering.finger, () => {});
        positions.update(fingering.position, (v) => v + 1, ifAbsent: () => 1);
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
    String? focusText, focusTip;
    bool checkTuning = false;
    if (errors.isNotEmpty) {
      final measure = errors.entries
          .reduce((x, y) => x.value >= y.value ? x : y)
          .key;
      for (var i = start; i <= end; i++) {
        final n = notes[i];
        if (n.measureNumber != measure) continue;
        a ??= i;
        b = i;
        final result = results[i - start];
        if (n.isRest || result.status == null) continue;
        if (result.status == PitchStatus.inTune &&
            !result.late &&
            !result.short) {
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
        final bar = score.measures.firstWhere((m) => m.number == measure);
        final beat = bar.beatNumberAt(n.startBeat);
        final repeated =
            bar.notes.where((other) => other.midi == n.midi).length > 1;
        final where =
            '第 $measure 小节${repeated ? '第 $beat 拍' : ''} · ${n.displayName}';
        final time = n.timing;
        if (n.evaluationStatus != PitchStatus.inTune) {
          final high = n.evaluationStatus == PitchStatus.sharp;
          final amount = cents != null && cents.isFinite && cents.abs() >= 1
              ? ' ${cents.abs().round()} 音分'
              : '';
          focusText = '$where ${high ? '偏高' : '偏低'}$amount';
          final fingering = n.recommendedFingering;
          if (fingering?.finger == CelloFinger.open) {
            checkTuning = true;
            focusTip = '先核对琴弦，再用调音器检查 ${n.displayName} 空弦。';
          } else if (fingering == null || (cents?.abs() ?? 0) > 65) {
            focusTip = '先听参考音，核对用弦和音名，再单独拉准这个音。';
          } else {
            focusTip = '先听参考音。按谱面指法，落指点向${high ? '弦枕' : '琴码'}微移，再接上前后两音。';
          }
        } else if (time != null && time.late) {
          focusText = '$where 较晚听到琴声';
          final offset =
              (n.startBeat - bar.startBeat + bar.pickupOffset) / bar.beatStep -
              (beat - 1);
          focusTip = offset.abs() < .001
              ? '先数两遍节拍，提前准备好弓，在第 $beat 拍起音。'
              : '先拍出第 $beat 拍里的细分节奏，再按谱面位置起音。';
        } else if (time != null && time.short) {
          final beats = n.durationBeats / bar.beatStep;
          final expected = beats.toStringAsFixed(beats % 1 == 0 ? 0 : 2);
          final detected = (time.soundFraction * beats).toStringAsFixed(1);
          focusText = '$where 长音偏短';
          focusTip = '谱面 $expected 拍，约有 $detected 拍听到琴声。先数拍分配弓长，再拉足时值。';
        }
      }
    }
    final diagnostics = <SkillDiagnosticItem>[];
    for (final finger in [CelloFinger.fourth, CelloFinger.first]) {
      final stat = fingers[finger]!;
      if (stat.totalNotes < 2 || stat.accuracy >= 75) continue;
      final weakest = weakPositions[finger]!.entries
          .reduce((a, b) => a.value >= b.value ? a : b)
          .key;
      final exercises = CelloPositionExercises.allGroups;
      final group = exercises.indexWhere((g) => g.targetPosition == weakest);
      if (group < 0) continue;
      diagnostics.add(
        SkillDiagnosticItem(
          skillTitle: '${finger.label} 音准',
          statusLevel: '建议慢练',
          symptom:
              '按谱面推荐指法，${stat.totalNotes} 个音中有 ${stat.sharpNotes} 个偏高、${stat.flatNotes} 个偏低。',
          causeAndTip: '先听参考音，再慢速落指，注意相邻音之间的距离。',
          recommendedAction: '${exercises[group].chipLabel}练习',
          recommendedPositionIndex: group,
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
      diagnostics.add(
        SkillDiagnosticItem(
          skillTitle: '${string.name} 音准',
          statusLevel: '建议慢练',
          symptom: '按谱面推荐用弦，${stat.totalNotes} 个音中有 ${stat.inTuneNotes} 个音准达标。',
          causeAndTip: '先核对空弦，再分小节练习，留意换弦后的第一个音。',
          recommendedAction: '四弦空弦长弓练习',
          recommendedScoreId: 'open_strings_warmup',
          isWeakness: true,
        ),
      );
    }
    int mean(Iterable<int> values) => values.isEmpty
        ? 0
        : (values.reduce((a, b) => a + b) / values.length).round();
    return PracticeDiagnosticReport(
      score: score,
      startIndex: start,
      endIndex: end,
      tempoBpm: tempoBpm ?? score.tempoBpm,
      waitForPitch: waitForPitch,
      previousPass: results.any((r) => r.status != null)
          ? _compare(previous, score, start, end, total, waitForPitch)
          : null,
      results: List.unmodifiable(results),
      timedCount: timed,
      shortCount: short,
      lateCount: late,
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
      focusTip: focusTip,
      checkTuning: checkTuning,
    );
  }
}
