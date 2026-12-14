part of 'practice_diagnostic_engine.dart';

/// One completed note, with all the observations for that position merged.
/// Does not keep live ScoreNotes, frame data, recordings or earlier reports.
class NoteIssue {
  final int index, measureNumber, beat;
  final String noteName, location, detail, tip;
  final double? cents;
  final bool late, short;
  final int? stability, gapMs;
  final String _primary;
  final bool _checkTuning;

  const NoteIssue._({
    required this.index,
    required this.measureNumber,
    required this.beat,
    required this.noteName,
    required this.location,
    required this.detail,
    required this.tip,
    required this.cents,
    required this.late,
    required this.short,
    required this.stability,
    required this.gapMs,
    required this._primary,
    required this._checkTuning,
  });

  static List<NoteIssue> _collect(
    MusicalScore score,
    int start,
    int end,
    _SoundFeedback feedback, {
    required bool guided,
  }) {
    final issues = <NoteIssue>[];
    var offset = 0;
    for (final bar in score.measures) {
      if (offset > end) break;
      final first = offset;
      offset += bar.notes.length;
      if (offset <= start) continue;
      // Count in the full printed beat, even when the selected range starts
      // on its second note. A rest isn't a pitched note in that count.
      final totals = <int, int>{}, seen = <int, int>{};
      for (final n in bar.notes) {
        if (n.isRest) continue;
        totals.update(
          bar.beatNumberAt(n.startBeat),
          (v) => v + 1,
          ifAbsent: () => 1,
        );
      }
      for (final (local, n) in bar.notes.indexed) {
        final index = first + local;
        if (index > end) break;
        if (n.isRest) continue;
        final beat = bar.beatNumberAt(n.startBeat);
        final ordinal = seen.update(beat, (v) => v + 1, ifAbsent: () => 1);
        if (index < start || !n.isEvaluated) continue;
        final status = n.evaluationStatus;
        final raw = n.detectedCents;
        const tolerance = NoteConverter.inTuneCentsThreshold;
        final cents =
            raw != null &&
                raw.isFinite &&
                ((status == PitchStatus.sharp && raw > tolerance) ||
                    (status == PitchStatus.flat && raw < -tolerance))
            ? raw
            : null;
        final timing = guided || n.tiedFromPrevious || status == null
            ? null
            : n.timing;
        final late = timing?.late ?? false;
        final keyboard = score.instrument.isKeyboard;
        final short = !keyboard && (timing?.short ?? false);
        final gap = feedback.gapBefore[index];
        final stability = guided || keyboard ? null : n.soundWindow?.stability;
        final wavering =
            stability != null && stability < _SoundFeedback.stabilityThreshold;
        if (cents == null && !late && !short && gap == null && !wavering) {
          continue;
        }

        final extra = totals[beat]! > 1 ? '第 $ordinal 音' : '';
        final location = '第 ${bar.number} 小节第 $beat 拍$extra';
        final high = status == PitchStatus.sharp;
        final direction = high ? '偏高' : '偏低';
        final pitch = cents == null
            ? null
            : cents.abs().round() <= tolerance
            ? '$direction超过 ${tolerance.round()} 音分'
            : '$direction ${cents.abs().round()} 音分';
        final observations = [
          ?pitch,
          if (late) '起音偏晚',
          if (short) '长音偏短',
          if (wavering) '长音稳定 $stability%',
          if (gap != null) '与前音之间约 $gap 毫秒未识别到音高',
        ];
        final String primary, tip;
        var checkTuning = false;
        if (pitch != null && (cents!.abs() >= 15 || !(late || short))) {
          primary = pitch;
          if (keyboard) {
            tip = '先试听 ${n.displayName}，核对黑白键和八度，再单独弹一次。';
          } else if (score.instrument.placement(
                n.midi,
                preferredString: n.studioString,
                position: n.studioPosition,
              )
              case final p?) {
            final where = score.instrument.guide(
              n.midi,
              preferredString: n.studioString,
              position: n.studioPosition,
            );
            tip = p.offset == 0
                ? '先在工具里试听 ${n.displayName}，再单独核对$where 的音高。'
                : cents.abs() > 65
                ? '先唱 ${n.displayName}，在指板上核对$where，再慢拉。'
                : '先核对$where，试着让落指点向${high ? "弦枕" : "琴码"}微移。';
          } else if (n.recommendedFingering == null || cents.abs() > 65) {
            tip = '先听参考音，核对用弦和音名，再单独拉准这个音。';
          } else if (n.recommendedFingering!.finger == CelloFinger.open) {
            checkTuning = true;
            tip = '先核对琴弦，再用调音器检查 ${n.displayName} 空弦。';
          } else {
            tip = '先听参考音，再试着将落指点向${high ? "弦枕" : "琴码"}微移。';
          }
        } else if (late) {
          primary = '较晚听到琴声';
          final offset =
              (n.startBeat - bar.startBeat + bar.pickupOffset) / bar.beatStep -
              (beat - 1);
          tip = offset.abs() < .001
              ? (keyboard
                    ? '先数到第 $beat 拍再落键，手指提前停在目标键上方。'
                    : '先数两遍节拍，提前准备好弓，在第 $beat 拍起音。')
              : '先拍出第 $beat 拍里的细分节奏，再按谱面位置起音。';
        } else if (short) {
          primary = '长音偏短';
          final beats = n.durationBeats / bar.beatStep;
          final expected = beats.toStringAsFixed(beats % 1 == 0 ? 0 : 2);
          final detected = (timing!.soundFraction * beats).toStringAsFixed(1);
          tip = '谱面 $expected 拍，约有 $detected 拍听到琴声。先数拍分配弓长，再拉足时值。';
        } else if (gap != null) {
          primary = '衔接间隙';
          tip = '先听这两音之间的停顿。若想更连贯，试着拉到接近下一音再收。';
        } else {
          primary = '长音中段音高有起伏';
          tip = '先不加揉弦，听参考音后慢拉，留意中段音高能否保持平稳。';
        }
        issues.add(
          NoteIssue._(
            index: index,
            measureNumber: bar.number,
            beat: beat,
            noteName: n.displayName,
            location: location,
            detail: observations.join(' · '),
            tip: tip,
            cents: cents,
            late: late,
            short: short,
            stability: wavering ? stability : null,
            gapMs: gap,
            primary: primary,
            checkTuning: checkTuning,
          ),
        );
      }
    }
    return List.unmodifiable(issues);
  }

  // Rank substantial pitch errors ahead of small deviations. A clear timing
  // or sustain issue outranks an isolated borderline pitch measurement.
  int get _priority =>
      (cents?.abs().round().clamp(0, 100) ?? 0) +
      (late || short ? 18 : 0) +
      (gapMs == null ? 0 : 15) +
      (stability == null ? 0 : 15);
}

/// Inclusive original-score indices, never indices into the issue list.
class PracticeDrill {
  final int start, end;
  final NoteIssue focus;
  final String title, tip;

  const PracticeDrill._(this.start, this.end, this.focus, this.title, this.tip);

  static List<PracticeDrill> _plan(
    List<ScoreNote> notes,
    List<NoteIssue> issues,
    int start,
    int end,
  ) {
    if (issues.isEmpty) return const [];
    final ranked = issues.toList()
      ..sort((a, b) {
        final difference = b._priority.compareTo(a._priority);
        return difference != 0 ? difference : a.index.compareTo(b.index);
      });
    final used = <int>{};
    final drills = <PracticeDrill>[];
    bool usable(int i) =>
        i >= start &&
        i <= end &&
        !used.contains(i) &&
        !notes[i].isRest &&
        notes[i].isEvaluated &&
        notes[i].evaluationStatus != null;
    bool joined(int left) {
      if (!usable(left) || !usable(left + 1)) return false;
      final a = notes[left], b = notes[left + 1];
      if ((a.startBeat + a.durationBeats - b.startBeat).abs() >= .00001) {
        return false;
      }
      final p = a.soundWindow, q = b.soundWindow;
      return p == null || q == null || p.segment == q.segment;
    }

    bool continues(int i) =>
        i + 1 < notes.length && notes[i + 1].tiedFromPrevious;
    for (final issue in ranked) {
      final index = issue.index;
      if (!usable(index)) continue;
      var a = index, b = index;
      if (issue.gapMs != null) {
        if (joined(index - 1)) {
          a--;
        } else if (issue.cents == null && !issue.late && !issue.short) {
          continue;
        }
      }
      // A tie is a single attack. Never make a player start on its second
      // half, split it across drills, or reach outside the chosen range.
      while (notes[a].tiedFromPrevious && b - a < 3 && joined(a - 1)) {
        a--;
      }
      while (continues(b) && b - a < 3 && joined(b)) {
        b++;
      }
      if (notes[a].tiedFromPrevious || continues(b)) continue;
      if (b - a < 3 && joined(a - 1) && !notes[a - 1].tiedFromPrevious) a--;
      if (b - a < 3 && joined(b) && !continues(b + 1)) b++;
      final selected = notes.getRange(a, b + 1);
      final names = selected
          .map((n) => n.tiedFromPrevious ? '延音' : n.displayName)
          .join(' → ');
      final tip = selected.any((n) => n.tiedFromPrevious)
          ? '延音线内保持同一个音，不重新起音。${issue.tip}'
          : issue.tip;
      drills.add(PracticeDrill._(a, b, issue, names, tip));
      for (var i = a; i <= b; i++) {
        used.add(i);
      }
      if (drills.length == 3) break;
    }
    return List.unmodifiable(drills);
  }
}
