part of 'practice_history_manager.dart';

// Values double as persisted flags. New categories must not renumber these.
enum ReviewSkill {
  pitch(1, '音准'),
  onset(2, '起音'),
  duration(4, '时值'),
  stability(8, '长音稳定'),
  gap(16, '衔接');

  const ReviewSkill(this.bit, this.label);
  final int bit;
  final String label;
}

/// Three bytes per score position: the printed MIDI pitch, the measurements
/// actually available, and their issue flags. No detector frames or audio.
/// A missing observation can never be interpreted as a successful retest.
class NoteReviewSummary {
  static const _flat = 32, _all = 31;
  final Uint8List _data;
  NoteReviewSummary._(this._data);

  static NoteReviewSummary? fromReport(PracticeDiagnosticReport report) {
    final start = report.startIndex, end = report.endIndex;
    final notes = report.score.allNotes;
    if (!report.hasEvidence ||
        report.waitForPitch ||
        start < 0 ||
        start > end ||
        end >= notes.length ||
        report.results.length != end - start + 1) {
      return null;
    }
    final data = Uint8List(3 * report.results.length);
    final issues = {for (final i in report.noteIssues) i.index: i};
    var any = false;
    for (var i = start; i <= end; i++) {
      final n = notes[i], result = report.results[i - start];
      if (n.isRest ||
          !n.isEvaluated ||
          result.status == null ||
          n.evaluationStatus != result.status ||
          n.midi <= 0 ||
          n.midi > 127) {
        continue;
      }
      final issue = issues[i];
      int observed = 0, problems = 0;
      if (issue?.cents case final cents?) {
        observed |= ReviewSkill.pitch.bit;
        problems |= ReviewSkill.pitch.bit;
        if (cents < 0) problems |= _flat;
      } else if (result.status == PitchStatus.inTune) {
        observed |= ReviewSkill.pitch.bit;
      }

      final sound = n.soundWindow;
      if (sound?.stability != null) observed |= ReviewSkill.stability.bit;
      if (issue?.stability != null) problems |= ReviewSkill.stability.bit;
      if (result.timed && sound != null && !n.tiedFromPrevious) {
        bool attack = true;
        if (i > start) {
          final prev = notes[i - 1], left = prev.soundWindow;
          if (prev.isEvaluated &&
              !prev.isRest &&
              prev.evaluationStatus != null &&
              left != null &&
              left.segment == sound.segment &&
              (prev.startBeat + prev.durationBeats - n.startBeat).abs() <
                  .00001) {
            observed |= ReviewSkill.gap.bit;
            if (issue?.gapMs != null) problems |= ReviewSkill.gap.bit;
            attack =
                left.trailingMs + sound.leadingMs >= 46 ||
                (left.centerCents - sound.centerCents).abs() >= 50;
          }
        }
        if (attack || result.late) observed |= ReviewSkill.onset.bit;
        if (result.late) problems |= ReviewSkill.onset.bit;
        if (result.short ||
            (n.durationBeats >= 1.5 &&
                report.tempoBpm > 0 &&
                report.score.timeline.secondsBetween(
                      n.startBeat,
                      n.startBeat + n.durationBeats,
                      report.tempoBpm,
                    ) >=
                    .8)) {
          observed |= ReviewSkill.duration.bit;
        }
        if (result.short) problems |= ReviewSkill.duration.bit;
      }
      if (observed == 0) continue;
      final at = (i - start) * 3;
      data[at] = n.midi;
      data[at + 1] = observed;
      data[at + 2] = problems;
      any = true;
    }
    return any ? NoteReviewSummary._(data) : null;
  }

  late final String _encoded = '1.${base64Encode(_data)}';
  String toJson() => _encoded;

  static NoteReviewSummary? _read(Object? value) {
    if (value is! String || !value.startsWith('1.') || value.length > 100000) {
      return null;
    }
    try {
      final data = base64Decode(value.substring(2));
      if (data.isEmpty || data.length % 3 != 0) return null;
      for (var i = 0; i < data.length; i += 3) {
        final midi = data[i], observed = data[i + 1], problems = data[i + 2];
        if (midi > 127 ||
            (midi == 0) != (observed == 0) ||
            observed > _all ||
            (problems & ~(observed | _flat)) != 0 ||
            (problems & _flat != 0 && problems & ReviewSkill.pitch.bit == 0)) {
          return null;
        }
      }
      return NoteReviewSummary._(data);
    } on FormatException {
      return null;
    }
  }

  bool _matches(PracticeRecord r, MusicalScore score) {
    final start = r.rangeStart, end = r.rangeEnd;
    return !r.waitForPitch &&
        r.recognizedNotes > 0 &&
        r.scoreId == score.id &&
        start != null &&
        end != null &&
        start >= 0 &&
        end < score.allNotes.length &&
        (end - start + 1) * 3 == _data.length;
  }
}

/// A review belongs to a score position, not a note name. A corrected pitch
/// does not also clear a previously measured timing or continuity problem.
class NoteReview {
  final MusicalScore score;
  final int index, days;
  final ReviewSkill skill;
  final DateTime lastSeen;
  final DateTime? improvedAt;
  final double bpm;
  final bool _flat;

  const NoteReview._(
    this.score,
    this.index,
    this.skill,
    this.days,
    this.lastSeen,
    this.improvedAt,
    this.bpm,
    this._flat,
  );

  String get location {
    final n = score.allNotes[index];
    final bar = score.measures.firstWhere((m) => m.number == n.measureNumber);
    final beat = bar.beatNumberAt(n.startBeat);
    final peers = bar.notes
        .where((p) => !p.isRest && bar.beatNumberAt(p.startBeat) == beat)
        .toList();
    final ordinal = peers.length > 1 ? '第 ${peers.indexOf(n) + 1} 音' : '';
    return '第 ${bar.number} 小节第 $beat 拍$ordinal · ${n.displayName}';
  }

  String get observation => switch (skill) {
    ReviewSkill.pitch => _flat ? '偏低' : '偏高',
    ReviewSkill.onset => '起音偏晚',
    ReviewSkill.duration => '长音偏短',
    ReviewSkill.stability => '长音音高起伏',
    ReviewSkill.gap => '衔接时未持续识别到音高',
  };

  String get tip => switch (skill) {
    ReviewSkill.pitch => '先听参考音，唱出目标音，再跟拍核对音高。',
    ReviewSkill.onset => '先打两遍拍子，数清细分再起音。',
    ReviewSkill.duration => '先分配弓长，数足拍子再收音。',
    ReviewSkill.stability => '先不加揉弦，留意长音中段的音高。',
    ReviewSkill.gap => '先听相邻两音，若要连贯，试着在下一音前再收音。',
  };

  // Include the approach and release, and always keep tied notes together.
  int get start {
    final notes = score.allNotes;
    int i = index;
    if (i > 0 && !notes[i - 1].isRest) i--;
    while (i > 0 && notes[i].tiedFromPrevious) {
      i--;
    }
    return i;
  }

  int get end {
    final notes = score.allNotes;
    int i = index;
    if (i + 1 < notes.length && !notes[i + 1].isRest) i++;
    while (i + 1 < notes.length && notes[i + 1].tiedFromPrevious) {
      i++;
    }
    return i;
  }

  bool measuredIn(PracticeRecord r) {
    final s = r.noteReview;
    if (s == null ||
        !s._matches(r, score) ||
        index < r.rangeStart! ||
        index > r.rangeEnd!) {
      return false;
    }
    final at = (index - r.rangeStart!) * 3;
    return s._data[at] == score.allNotes[index].midi &&
        s._data[at + 1] & skill.bit != 0;
  }

  bool flaggedIn(PracticeRecord r) =>
      measuredIn(r) &&
      r.noteReview!._data[(index - r.rangeStart!) * 3 + 2] & skill.bit != 0;
}

class NoteReviewBook {
  final List<NoteReview> pending, improved;
  const NoteReviewBook._(this.pending, this.improved);

  /// Rebuild from local evidence. Removing an imported score hides its
  /// reviews until the identical part is imported again.
  factory NoteReviewBook.generate(
    Iterable<PracticeRecord> records,
    MusicalScore? Function(String) findScore,
  ) {
    final ordered =
        records.where((r) => r.noteReview != null && !r.waitForPitch).toList()
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final states = <(String, int, ReviewSkill), NoteReview>{};
    final seen = <String>{};
    for (final r in ordered) {
      final s = r.noteReview!;
      final score = findScore(r.scoreId);
      if (score == null || !s._matches(r, score) || !seen.add(r.id)) continue;
      final time = r.timestamp.toLocal();
      final bpm = r.tempoBpm;
      for (int at = 0; at < s._data.length; at += 3) {
        final observed = s._data[at + 1], problems = s._data[at + 2];
        if (observed == 0 || (problems == 0 && states.isEmpty)) continue;
        final index = r.rangeStart! + at ~/ 3;
        final n = score.allNotes[index];
        if (n.isRest || n.midi != s._data[at]) continue;
        for (final skill in ReviewSkill.values) {
          if (observed & skill.bit == 0) continue;
          final key = (score.id, index, skill);
          final old = states[key];
          if (problems & skill.bit != 0) {
            final last = old?.lastSeen;
            final newDay =
                last == null ||
                time.year != last.year ||
                time.month != last.month ||
                time.day != last.day;
            final days = old == null || old.improvedAt != null
                ? 1
                : old.days + (newDay ? 1 : 0);
            states[key] = NoteReview._(
              score,
              index,
              skill,
              days,
              time,
              null,
              bpm != null && bpm.isFinite && bpm > 0 ? bpm : score.tempoBpm,
              problems & NoteReviewSummary._flat != 0,
            );
          } else if (old != null &&
              old.improvedAt == null &&
              r.rangeFinished &&
              time.isAfter(old.lastSeen)) {
            if (old.days < 2) {
              states.remove(key);
            } else {
              states[key] = NoteReview._(
                score,
                index,
                skill,
                old.days,
                old.lastSeen,
                time,
                old.bpm,
                old._flat,
              );
            }
          }
        }
      }
    }
    final pending =
        states.values.where((v) => v.days >= 2 && v.improvedAt == null).toList()
          ..sort((a, b) {
            final byDays = b.days.compareTo(a.days);
            if (byDays != 0) return byDays;
            final byTime = a.lastSeen.compareTo(b.lastSeen);
            if (byTime != 0) return byTime;
            final byIndex = a.index.compareTo(b.index);
            return byIndex != 0
                ? byIndex
                : a.skill.index.compareTo(b.skill.index);
          });
    final improved = states.values.where((v) => v.improvedAt != null).toList()
      ..sort((a, b) => b.improvedAt!.compareTo(a.improvedAt!));
    return NoteReviewBook._(
      List.unmodifiable(pending),
      List.unmodifiable(improved),
    );
  }
}
