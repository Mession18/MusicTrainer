import '../audio/note_converter.dart';
import '../cello/cello_constants.dart';
import '../cello/position_exercises.dart';
import 'phrase_plan.dart';
import 'pitch_trace.dart';
import 'score_model.dart';

part 'practice_drill.dart';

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

/// An inclusive pair of adjacent score indices. The exercise describes how
/// to practise the score, never an observation of the player's hands or bow.
typedef TransitionReview = ({int start, int end, String title, String tip});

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
  final TransitionReview? transition;

  /// Immutable snapshots, in score order. The live score is reset on replay.
  final List<NoteIssue> noteIssues;

  /// Up to three non-overlapping excerpts of the original score.
  final List<PracticeDrill> drills;
  final bool checkTuning;
  final int startIndex;
  final int endIndex;
  final bool waitForPitch;
  final bool adaptive;
  final double tempoBpm;
  final PreviousPass? previousPass;
  // Session-only pitch frames. Neither PCM nor a previous report is retained.
  final PitchTrace trace;
  final PitchTrace? previousTrace;
  // The player reuses ScoreNote objects. Copy values before it resets the
  // score, so a smaller review section can be compared with the same notes.
  final List<NoteResult> results;
  final int timedCount;
  final int lateCount;
  final int shortCount;
  final int? rhythmScore;
  final int? stabilityScore;
  final int? gapCount;
  final int rhythmSamples;
  final int stabilitySamples;
  final int gapSamples;
  final String? gapDetail;
  int get recognizedCount => inTuneCount + sharpCount + flatCount;
  bool get hasEvidence => recognizedCount > 0;
  bool get hasSoundFeedback =>
      rhythmScore != null || stabilityScore != null || gapCount != null;

  const PracticeDiagnosticReport({
    this.suggestedStartIndex,
    this.suggestedEndIndex,
    this.focusText,
    this.focusTip,
    this.transition,
    this.noteIssues = const [],
    this.drills = const [],
    this.checkTuning = false,
    this.startIndex = 0,
    this.endIndex = -1,
    this.waitForPitch = false,
    this.adaptive = false,
    this.tempoBpm = 0,
    this.previousPass,
    this.trace = const PitchTrace.empty(),
    this.previousTrace,
    this.results = const [],
    this.timedCount = 0,
    this.lateCount = 0,
    this.shortCount = 0,
    this.rhythmScore,
    this.stabilityScore,
    this.gapCount,
    this.rhythmSamples = 0,
    this.stabilitySamples = 0,
    this.gapSamples = 0,
    this.gapDetail,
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

bool _adjacent(ScoreNote a, ScoreNote b) =>
    !a.isRest &&
    !b.isRest &&
    !b.tiedFromPrevious &&
    (a.startBeat + a.durationBeats - b.startBeat).abs() < .00001;

/// Independent of target-pitch accuracy. Never bridge an excluded note,
/// a rest, a tied continuation or the boundaries of a selected range.
class _SoundFeedback {
  int rhythmSamples = 0, onTime = 0;
  int stabilitySamples = 0, stabilityTotal = 0;
  final gapBefore = <int, int>{};
  int gapSamples = 0, longestMs = 0;
  int? longestAt, unsteadyAt;
  static const stabilityThreshold = 75;
  int _lowest = stabilityThreshold;

  int? get rhythmScore =>
      rhythmSamples < 2 ? null : (100 * onTime / rhythmSamples).round();
  int? get stabilityScore => stabilitySamples == 0
      ? null
      : (stabilityTotal / stabilitySamples).round();

  void add(List<ScoreNote> notes, int start, int i, bool keyboard) {
    final note = notes[i];
    final sound = note.soundWindow;
    if (!note.isEvaluated || note.isRest || sound == null) return;
    if (sound.stability case final value? when !keyboard) {
      stabilitySamples++;
      stabilityTotal += value;
      if (value < _lowest) {
        _lowest = value;
        unsteadyAt = i;
      }
    }

    final timing = note.timing;
    if (timing == null || note.tiedFromPrevious) return;
    if (i > start && _adjacent(notes[i - 1], note)) {
      final prev = notes[i - 1];
      final left = prev.soundWindow;
      if (prev.isEvaluated && left != null && left.segment == sound.segment) {
        final gap = left.trailingMs + sound.leadingMs;
        // Count only unintended interruptions. Keep the repeated-pitch
        // attack guard below even when the previous note was detached.
        final connected = !keyboard && !prev.expression.staccato;
        if (connected) gapSamples++;
        if (connected && gap >= 200) {
          gapBefore[i] = gap;
          if (gap > longestMs) {
            longestMs = gap;
            longestAt = i;
          }
        }
        // One sustained pitch is not evidence of a second attack, even if
        // the printed pitch changed. Require a break of at least two frames.
        if (gap < 46 && (left.centerCents - sound.centerCents).abs() < 50) {
          return;
        }
      }
    }
    rhythmSamples++;
    if (!timing.late && (keyboard || !timing.short)) onTime++;
  }
}

/// Each note contributes once, even after a seek or a loop. Pitch accuracy
/// describes the notes we heard. Coverage also includes skipped or silent notes.
class PracticeDiagnosticEngine {
  // Mild deviations still count in pitch accuracy. Give a measured timing
  // problem or a pitch at least 15 cents out priority for a two-note drill.
  static bool _clearIssue(ScoreNote note, {required bool guided}) {
    final t = note.timing;
    final cents = note.detectedCents;
    return (!guided && t != null && (t.late || t.short)) ||
        (cents != null && cents.isFinite && cents.abs() >= 15);
  }

  static TransitionReview? _transition(
    MusicalScore score,
    int focus,
    int start,
    int end,
  ) {
    final notes = score.allNotes;
    final target = notes[focus];
    final late = target.timing?.late ?? false;
    final short = target.timing?.short ?? false;

    bool joined(int i) {
      if (i < start || i + 1 > end) return false;
      final left = notes[i], right = notes[i + 1];
      if (left.tiedFromPrevious ||
          (i + 2 < notes.length && notes[i + 2].tiedFromPrevious)) {
        return false;
      }
      if (left.soundWindow != null &&
          right.soundWindow != null &&
          left.soundWindow!.segment != right.soundWindow!.segment) {
        return false;
      }
      for (final n in [left, right]) {
        if (n.isRest || !n.isEvaluated || n.evaluationStatus == null) {
          return false;
        }
      }
      return _adjacent(left, right);
    }

    bool dotted(int i) {
      final duration = notes[i].durationBeats;
      return const [.375, .75, 1.5, 3.0, 6.0].contains(duration) &&
          (duration - 3 * notes[i + 1].durationBeats).abs() < .00001;
    }

    final before = joined(focus - 1);
    final after = joined(focus);
    if (!before && !after) return null;
    // Practise reaching a pitch or entering on time from the preceding note.
    // Practise holding a long note until the following one begins.
    final i = after && (!before || (!late && (short || dotted(focus))))
        ? focus
        : focus - 1;
    final a = notes[i], b = notes[i + 1];
    final left = a.recommendedFingering, right = b.recommendedFingering;
    TransitionReview pair(String kind, String tip) => (
      start: i,
      end: i + 1,
      title: '${a.displayName} → ${b.displayName} · $kind',
      tip: tip,
    );
    if (score.instrument.isKeyboard) {
      if (a.pianoFinger == null || b.pianoFinger == null) return null;
      final hand = b.clef == ScoreClef.bass ? '左手' : '右手';
      return pair('$hand衔接', PhrasePlan.connectionTip(score, i, i + 1));
    }
    final bar = score.measures.firstWhere((m) => m.number == a.measureNumber);
    if (a.measureNumber != b.measureNumber &&
        (bar.isPickup ||
            (score.measures.first.isPickup &&
                PhrasePlan.forScore(score)?.containing(i).firstBar ==
                    a.measureNumber))) {
      return pair('弱起接强拍', '先拍出弱起，轻拉第一音，让第二音落在下一小节第一拍。');
    }
    if (a.shiftsTo(b, score.instrument)) {
      final landing = score.instrument.guide(
        b.midi,
        preferredString: b.studioString,
        position: b.studioPosition,
      );
      return pair(
        b.studioPosition == 3 ? '换到三把位' : '回到一把位',
        '先单独听 ${b.displayName}，再从前音减轻指压，拇指跟着手一起移动，落在 $landing。',
      );
    }
    if (dotted(i)) {
      if (bar.timeSignatureNumerator == 6 &&
          bar.timeSignatureDenominator == 8 &&
          a.durationBeats == 1.5 &&
          (a.startBeat - bar.startBeat) % 1.5 == 0) {
        return pair('复拍子', '先数满三个八分音符，再在下一大拍开头换音。');
      }
      return pair('附点节奏', '把两音分成四小格，第一音占前三格，第四格再换音。');
    }
    final from = score.instrument.placement(
      a.midi,
      preferredString: a.studioString,
      position: a.studioPosition,
    );
    final to = score.instrument.placement(
      b.midi,
      preferredString: b.studioString,
      position: b.studioPosition,
    );
    if (from != null && to != null && from.string != to.string) {
      final first = score.instrument.guide(
        a.midi,
        preferredString: a.studioString,
        position: a.studioPosition,
      );
      final next = score.instrument.guide(
        b.midi,
        preferredString: b.studioString,
        position: b.studioPosition,
      );
      return pair(
        a.midi == b.midi ? '同音换弦' : '换弦',
        '先试$first，再试$next。${a.midi == b.midi
            ? a.studioPosition == 3 || b.studioPosition == 3
                  ? "对照空弦，核对三把位二指。"
                  : "用空弦核对四指的音高。"
            : "换弦前先准备好右臂的高度。"}',
      );
    }
    if (a.midi == b.midi && left?.string == right?.string) {
      return pair('同音换弓', '先稳住音高，短暂停弓，再让第二音清楚地响起。');
    }
    if (left != null && right != null) {
      if (left.string != right.string) {
        final from = left.string.openNoteName[0],
            to = right.string.openNoteName[0];
        final open =
            left.finger == CelloFinger.open && right.finger == CelloFinger.open;
        return pair(
          '换弦',
          open
              ? '先拉 $from 弦，数足拍子再转到 $to 弦，听两音之间有没有停顿。'
              : '先按 $from 弦 → $to 弦的顺序拉空弦，再加左手。',
        );
      }
      if (left.position != right.position &&
          left.finger != CelloFinger.open &&
          right.finger != CelloFinger.open) {
        return pair(
          '换把',
          '先听第二音，再从${left.position.shortName}慢移到${right.position.shortName}，落稳后核对音高。',
        );
      }
      String finger(CelloFinger f) => switch (f) {
        CelloFinger.open => '空弦',
        CelloFinger.thumb => '拇指',
        _ => '${f.number} 指',
      };
      final gap = switch ((a.midi - b.midi).abs()) {
        1 => '半音',
        2 => '全音',
        _ => '音程',
      };
      return pair(
        '$gap衔接',
        '先唱两音，再试着从${finger(left.finger)}换到${finger(right.finger)}，同弦慢拉。',
      );
    }
    return pair('两音衔接', '先听两音并唱出音程，再把两音连起来慢拉。');
  }

  static PreviousPass? _compare(
    PracticeDiagnosticReport? previous,
    MusicalScore score,
    int start,
    int end,
    int total,
    bool wait,
    bool adaptive,
  ) {
    if (previous == null ||
        previous.score.id != score.id ||
        previous.waitForPitch != wait ||
        previous.adaptive != adaptive ||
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
          before.tiedFromPrevious != now.tiedFromPrevious ||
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
    bool adaptive = false,
    double? tempoBpm,
    PracticeDiagnosticReport? previous,
    PitchTrace trace = const PitchTrace.empty(),
  }) {
    final notes = score.allNotes;
    final start = startIndex.clamp(0, notes.length);
    final end = (endIndex ?? notes.length - 1).clamp(-1, notes.length - 1);
    final fingers = {for (final f in CelloFinger.values) f: FingerStat(f)};
    final strings = {for (final s in CelloString.values) s: StringStat(s)};
    var total = 0, good = 0, high = 0, low = 0;
    var upperTotal = 0, upperGood = 0;
    final errors = <int, int>{};
    final clearErrors = <int, int>{};
    final weakPositions = <CelloFinger, Map<CelloPosition, int>>{};
    final results = <NoteResult>[];
    final feedback = _SoundFeedback();
    var timed = 0, late = 0, short = 0;
    int? focus;

    for (var i = start; i <= end; i++) {
      final note = notes[i];
      if (!waitForPitch) {
        feedback.add(notes, start, i, score.instrument.isKeyboard);
      }
      final status = note.isRest ? null : note.evaluationStatus;
      final timing = waitForPitch || note.tiedFromPrevious || status == null
          ? null
          : note.timing;
      final result = (
        status: status,
        timed: timing != null,
        late: timing?.late ?? false,
        short: !score.instrument.isKeyboard && (timing?.short ?? false),
      );
      results.add(result);
      if (note.isRest) continue;
      total++;
      if (status == null) continue;
      if (result.timed) timed++;
      if (result.late) late++;
      if (result.short) short++;
      // A partial pitch counts toward detected notes. It cannot establish a
      // pattern of errors with a particular suggested fingering or string.
      final fingering = note.isEvaluated ? note.recommendedFingering : null;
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
      if (note.isEvaluated &&
          (status != PitchStatus.inTune || result.late || result.short)) {
        errors.update(note.measureNumber, (v) => v + 1, ifAbsent: () => 1);
        if (_clearIssue(note, guided: waitForPitch)) {
          clearErrors.update(
            note.measureNumber,
            (v) => v + 1,
            ifAbsent: () => 1,
          );
        }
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
      0
          when feedback.stabilityScore != null ||
              feedback.rhythmScore != null ||
              feedback.gapSamples > 0 =>
        '音高变化较大，未计算音准率',
      0 => '未识别到有效琴声',
      _ when heard < total => '只统计已识别的音符',
      _ when accuracy >= 90 => '音准稳定',
      _ when accuracy >= 70 => '继续巩固',
      _ => '建议放慢速度',
    };

    final issues = NoteIssue._collect(
      score,
      start,
      end,
      feedback,
      guided: waitForPitch,
    );
    int? a, b;
    String? focusText, focusTip;
    bool checkTuning = false;
    if (errors.isNotEmpty) {
      final measure = (clearErrors.isNotEmpty ? clearErrors : errors).entries
          .reduce((x, y) => x.value >= y.value ? x : y)
          .key;
      for (var i = start; i <= end; i++) {
        final n = notes[i];
        if (n.measureNumber != measure) continue;
        a ??= i;
        b = i;
        final result = results[i - start];
        if (n.isRest || !n.isEvaluated || result.status == null) continue;
        if (clearErrors.isNotEmpty && !_clearIssue(n, guided: waitForPitch)) {
          continue;
        }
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
        final issue = issues.where((item) => item.index == focus).firstOrNull;
        if (issue != null) {
          focusText = '${issue.location} · ${issue.noteName} ${issue._primary}';
          focusTip = issue.tip;
          checkTuning = issue._checkTuning;
        }
      }
    }
    String? gapDetail;
    if (feedback.longestAt case final i?) {
      final from = notes[i - 1], to = notes[i];
      final bar = score.measures.firstWhere(
        (m) => m.number == to.measureNumber,
      );
      final beat = bar.beatNumberAt(to.startBeat);
      gapDetail =
          '第 ${to.measureNumber} 小节第 $beat 拍 · ${from.displayName} → ${to.displayName}，约 ${feedback.longestMs} 毫秒未识别到音高。';
      if (focusText == null) {
        a = i - 1;
        b = i;
        focusText = gapDetail;
        focusTip = '先听这两音之间的停顿。若想更连贯，试着拉到接近下一音再收。';
      }
    } else if (focusText == null && feedback.unsteadyAt != null) {
      final i = feedback.unsteadyAt!;
      final issue = issues.firstWhere((item) => item.index == i);
      a = b = i;
      focusText = '${issue.location} · ${issue.noteName} ${issue._primary}';
      focusTip = issue.tip;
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
    final before = results.any((r) => r.status != null)
        ? _compare(previous, score, start, end, total, waitForPitch, adaptive)
        : null;
    return PracticeDiagnosticReport(
      score: score,
      startIndex: start,
      endIndex: end,
      tempoBpm: tempoBpm ?? score.tempoBpm,
      waitForPitch: waitForPitch,
      adaptive: adaptive,
      previousPass: before,
      trace: waitForPitch
          ? const PitchTrace.empty()
          : trace.withCompleteNotes((i) {
              if (i < start ||
                  i > end ||
                  !notes[i].isEvaluated ||
                  notes[i].expression.staccato) {
                return false;
              }
              final result = results[i - start];
              return result.timed && !result.late && !result.short;
            }),
      previousTrace: before == null || waitForPitch ? null : previous?.trace,
      results: List.unmodifiable(results),
      noteIssues: waitForPitch ? const [] : issues,
      drills: waitForPitch
          ? const []
          : PracticeDrill._plan(notes, issues, start, end),
      timedCount: timed,
      shortCount: short,
      lateCount: late,
      rhythmScore: feedback.rhythmScore,
      rhythmSamples: feedback.rhythmSamples,
      stabilityScore: feedback.stabilityScore,
      stabilitySamples: feedback.stabilitySamples,
      gapCount: feedback.gapSamples == 0 ? null : feedback.gapBefore.length,
      gapSamples: feedback.gapSamples,
      gapDetail: gapDetail,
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
      transition: waitForPitch || focus == null || clearErrors.isEmpty
          ? null
          : _transition(score, focus, start, end),
      checkTuning: checkTuning,
    );
  }
}
