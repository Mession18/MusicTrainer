import 'cello_curriculum.dart';
import 'phrase_plan.dart';
import 'practice_history_manager.dart';
import 'score_model.dart';

class DailyTask {
  final String title, cue;
  final MusicalScore score;
  final int start, end;
  final double bpm;
  final bool loop;
  final NoteReview? review;

  const DailyTask(
    this.title,
    this.cue,
    this.score,
    this.start,
    this.end,
    this.bpm, {
    this.loop = false,
    this.review,
  });

  String get bars {
    final first = score.allNotes[start].measureNumber;
    final last = score.allNotes[end].measureNumber;
    return first == last ? '第 $first 小节' : '第 $first–$last 小节';
  }

  bool _coveredBy(PracticeRecord r) =>
      r.covers(score, start, end) && (review == null || review!.measuredIn(r));
}

class DailyPlan {
  final DateTime day;
  final List<DailyTask> tasks;
  final Set<int> completed;
  final bool custom;
  const DailyPlan._(this.day, this.tasks, this.completed, this.custom);

  int? get next =>
      tasks.asMap().keys.where((i) => !completed.contains(i)).firstOrNull;

  static DateTime dayOf(DateTime time) {
    final local = time.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  /// Build the recommendations solely from earlier days. A fresh take can
  /// change today's progress, but cannot move the goal while practising.
  factory DailyPlan.generate({
    required DateTime now,
    required List<PracticeRecord> records,
    required MusicalScore? Function(String) findScore,
    NoteReviewBook? priorReviews,
    String? choice,
    List<MusicalScore> studio = const [],
  }) {
    final day = dayOf(now);
    final tomorrow = DateTime(day.year, day.month, day.day + 1);
    final prior = <PracticeRecord>[];
    final today = <PracticeRecord>[];
    for (final r in records) {
      if (r.waitForPitch || r.recognizedNotes <= 0) continue;
      if (r.timestamp.isBefore(day)) {
        prior.add(r);
      } else if (r.timestamp.isBefore(tomorrow) &&
          r.complete &&
          r.rangeFinished) {
        today.add(r);
      }
    }
    prior.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final selected = choice == null ? null : findScore(choice);
    final tasks = <DailyTask>[];
    if (studio.isNotEmpty) {
      DailyTask lesson(MusicalScore s, String title) => DailyTask(
        title,
        s.teachingFocus,
        s,
        // Match the library's launch range for imported parts with a lead-in.
        s.importStart ?? 0,
        s.allNotes.length - 1,
        s.tempoBpm,
      );
      // Keep the day's assignment stable. The first two tasks revisit
      // fundamentals from this stage. All three advance with the course.
      final pending = studio.indexWhere(
        (s) => !prior.any(lesson(s, '')._coveredBy),
      );
      final first = pending == -1
          ? ((day.difference(DateTime(2000)).inDays ~/ 4) %
                    ((studio.length + 3) ~/ 4)) *
                4
          : pending ~/ 4 * 4;
      final warm = studio[first];
      final basic = studio[(first + 1).clamp(0, studio.length - 1)];
      final review = _focus(
        prior,
        findScore,
        priorReviews ?? NoteReviewBook.generate(prior, findScore),
      );
      // A recurring review replaces slot two. Keep an unfinished second
      // lesson accessible even if the same review persists across days.
      final needBasic = review != null && pending == first + 1;
      final practice = needBasic
          ? basic
          : studio[(pending < first + 2 ? first + 2 : pending).clamp(
              0,
              studio.length - 1,
            )];
      tasks.addAll([
        lesson(warm, '准备练习'),
        review ?? lesson(basic, '基本功'),
        selected == null ? lesson(practice, '今日课程') : lesson(selected, '自选曲目'),
      ]);
    } else {
      final lessons = CelloCurriculumManager.allSteps;
      final first = lessons.first;
      final warm = DailyTask(
        '空弦热身',
        '按 C、G、D、A 换弦，每根弦拉足四拍。',
        first.score,
        first.startIndex,
        first.endIndex,
        first.score.tempoBpm,
      );
      final focus =
          _focus(
            prior,
            findScore,
            priorReviews ?? NoteReviewBook.generate(prior, findScore),
          ) ??
          DailyTask(
            '换弦与节拍',
            '从 A 弦逐根回到 C 弦，每音两拍。最后的低音 C 拉足四拍。',
            first.score,
            first.endIndex + 1,
            first.score.allNotes.length - 1,
            first.score.tempoBpm,
          );
      final study = selected == null
          ? _study(prior, lessons, findScore)
          : _piece(selected, '自选曲目');
      tasks.addAll([warm, focus, study]);
    }

    // Count one pass once. Prefer exact sections before considering longer
    // passes, e.g. a whole piece that also contains the day's review bar.
    final assigned = <String, int>{};
    bool match(int i, Set<String> seen, {required bool exact}) {
      final task = tasks[i];
      for (final r in today) {
        if (!task._coveredBy(r)) continue;
        if (exact && (r.rangeStart != task.start || r.rangeEnd != task.end)) {
          continue;
        }
        if (!seen.add(r.id)) continue;
        // A full take may already be counted for another task that a shorter
        // take can also satisfy. Keep both credits regardless of their order.
        final other = assigned[r.id];
        if (other == null || match(other, seen, exact: exact)) {
          assigned[r.id] = i;
          return true;
        }
      }
      return false;
    }

    final completed = <int>{};
    for (final exact in [true, false]) {
      for (final i in tasks.asMap().keys) {
        if (!completed.contains(i) && match(i, {}, exact: exact)) {
          completed.add(i);
        }
      }
    }
    return DailyPlan._(
      day,
      List.unmodifiable(tasks),
      Set.unmodifiable(completed),
      selected != null,
    );
  }

  static bool _valid(MusicalScore score, int? start, int? end) =>
      start != null &&
      end != null &&
      start >= 0 &&
      end >= start &&
      end < score.allNotes.length &&
      score.allNotes.getRange(start, end + 1).any((n) => !n.isRest);

  static DailyTask? _focus(
    List<PracticeRecord> prior,
    MusicalScore? Function(String) findScore,
    NoteReviewBook reviews,
  ) {
    if (reviews.pending.firstOrNull case final review?) {
      return DailyTask(
        '错音复习',
        '${review.location}。已有 ${review.days} 天出现${review.skill.label}问题，上次${review.observation}。${review.tip}',
        review.score,
        review.start,
        review.end,
        review.bpm,
        review: review,
      );
    }
    for (final r in prior.take(5)) {
      final score = findScore(r.scoreId);
      if (score == null) continue;
      // Don't immediately resurrect a corrected issue through an older
      // whole-bar recommendation from the same attempt.
      if (reviews.improved.any(
        (item) => r.timestamp.isBefore(item.improvedAt!) && item.flaggedIn(r),
      )) {
        continue;
      }
      final review = _valid(score, r.reviewStart, r.reviewEnd);
      final issue = r.primaryWeakness ?? '';
      final scores = {
        '音准': r.accuracy,
        if (r.rhythmScore != null) '节奏': r.rhythmScore!,
        if (r.stabilityScore != null) '长音': r.stabilityScore!,
      };
      final weakest = scores.keys.reduce(
        (a, b) => scores[a]! <= scores[b]! ? a : b,
      );
      final skill = switch (issue) {
        _ when issue.contains('长音') => '长音',
        _ when issue.contains('较晚') || issue.contains('节奏') => '节奏',
        _ when issue.contains('偏高') || issue.contains('偏低') => '音准',
        _ when (r.gapCount ?? 0) > 0 || issue.contains('衔接') => '衔接',
        _ when scores[weakest]! < 90 => weakest,
        _ when review || issue.isNotEmpty => '难点',
        _ => null,
      };
      if (skill == null) continue;
      final evidence = switch (skill) {
        _ when issue.isNotEmpty => issue,
        '衔接' => '上次有 ${r.gapCount} 处衔接信号偏弱',
        '难点' => '上次建议复习的选段',
        '音准' => '上次跟拍音准达标 ${r.accuracy}%',
        _ => '上次跟拍$skill ${scores[skill]} 分',
      };
      final tip = score.instrument.isKeyboard
          ? (skill == '节奏' ? '先打出节拍，数到目标拍再落键。' : '先听目标音，慢弹这段，核对八度与黑白键。')
          : switch (skill) {
              '长音' when issue.contains('偏短') => '起弓前先分好弓长，听尾音能否持续到下一拍。',
              '长音' => '先听示范，再慢拉长音，留意中段音高是否平稳。',
              '节奏' => '先用手打拍子，再让每个音的起弓对齐节拍。',
              '衔接' => '先听相邻两音，提前准备换弓或落指，休止仍要数足。',
              '音准' => '先听示范，唱出目标音，再慢拉核对音高。',
              _ => '先听一遍示范，再跟着节拍慢拉。',
            };
      final (start, end) = review
          ? (r.reviewStart!, r.reviewEnd!)
          : _reviewFallback(score, r);
      return DailyTask(
        '$skill复习',
        '${evidence.endsWith('。') ? evidence : '$evidence。'}$tip',
        score,
        start,
        end,
        score.tempoBpm * .75,
        loop: true,
      );
    }
    return null;
  }

  // Earlier reports may only identify the measure in the feedback text.
  static (int, int) _reviewFallback(MusicalScore score, PracticeRecord record) {
    final match = RegExp(
      r'第\s*(\d+)\s*小节',
    ).firstMatch(record.primaryWeakness ?? '');
    if (match != null) {
      final bar = int.tryParse(match[1]!);
      final start = score.allNotes.indexWhere((n) => n.measureNumber == bar);
      final end = score.allNotes.lastIndexWhere((n) => n.measureNumber == bar);
      if (_valid(score, start, end)) return (start, end);
    }
    if (_valid(score, record.rangeStart, record.rangeEnd)) {
      return (record.rangeStart!, record.rangeEnd!);
    }
    return _opening(score);
  }

  static DailyTask _study(
    List<PracticeRecord> prior,
    List<CurriculumStep> lessons,
    MusicalScore? Function(String) findScore,
  ) {
    for (final r in prior) {
      if (r.scoreId == lessons.first.score.id) continue;
      final score = findScore(r.scoreId);
      if (score == null) continue;
      final range = _valid(score, r.rangeStart, r.rangeEnd);
      if (range && (!r.rangeFinished || !r.complete)) {
        return DailyTask(
          '接着上次练',
          '从上次选段的开头慢拉一遍，先把整句连起来。',
          score,
          r.rangeStart!,
          r.rangeEnd!,
          score.tempoBpm * .75,
        );
      }
      final lesson = lessons.where((s) => s.score.id == r.scoreId).firstOrNull;
      if (lesson == null) {
        if (!range) return _piece(score, '接着上次练');
        final phrases = PhrasePlan.forScore(score)?.phrases;
        final next = phrases
            ?.where((p) => p.start == r.rangeEnd! + 1)
            .firstOrNull;
        if (next != null) {
          return DailyTask(
            '接着练下一句',
            next.cue,
            score,
            next.start,
            next.end,
            score.tempoBpm * .75,
          );
        }
        if (r.rangeEnd! < score.allNotes.length - 1) {
          final after = r.rangeEnd! + 1;
          if (score.allNotes.skip(after).any((n) => !n.isRest)) {
            return _piece(score, '接着上次练', after: after);
          }
        }
      }
      break;
    }
    for (final lesson in lessons.skip(1)) {
      final task = DailyTask(
        '第 ${lesson.stepNumber} 课',
        lesson.objective,
        lesson.score,
        lesson.startIndex,
        lesson.endIndex,
        lesson.score.tempoBpm * .75,
      );
      if (!prior.any(task._coveredBy)) return task;
    }
    return _piece(lessons.last.score, '回顾进阶曲目');
  }

  // Imported scores may begin with several measures of rests. Select a
  // short playable excerpt, without assigning editorial phrases to imports.
  static (int, int) _opening(MusicalScore score, {int after = 0}) {
    final notes = score.allNotes;
    final first = notes.indexWhere((n) => !n.isRest, after);
    final bar = notes[first].measureNumber;
    var start = first;
    while (start > after && notes[start - 1].measureNumber == bar) {
      start--;
    }
    final limit = notes.indexWhere((n) => n.measureNumber >= bar + 4, first);
    return (start, limit < 0 ? notes.length - 1 : limit - 1);
  }

  static DailyTask _piece(MusicalScore score, String title, {int after = 0}) {
    final phrase = after == 0
        ? PhrasePlan.forScore(score)?.phrases.firstOrNull
        : null;
    final (start, end) = phrase == null
        ? _opening(score, after: after)
        : (phrase.start, phrase.end);
    return DailyTask(
      title,
      phrase?.cue ?? '先唱出开头两个音，再合着节拍慢拉整段。',
      score,
      start,
      end,
      score.tempoBpm * .75,
    );
  }
}
