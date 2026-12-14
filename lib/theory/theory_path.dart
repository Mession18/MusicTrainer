import 'dart:math' as math;
import 'theory_content.dart';

/// The three workshops score rounds, not individual curriculum questions.
enum LabTrack {
  ear('听音'),
  sight('读谱'),
  rhythm('节奏');

  final String label;
  const LabTrack(this.label);
}

class LabResult {
  final LabTrack track;
  final String skill;
  final int day, level, correct, total;
  const LabResult(
    this.track,
    this.skill,
    this.day,
    this.level,
    this.correct,
    this.total,
  );
  double get accuracy => correct / total;
  List<Object> toJson() => [track.name, skill, day, level, correct, total];
  static LabResult? read(Object? raw) {
    if (raw case [
      String key,
      String skill,
      int day,
      int level,
      int correct,
      int total,
    ]) {
      final track = LabTrack.values.where((e) => e.name == key).firstOrNull;
      if (track != null &&
          skill.isNotEmpty &&
          day.abs() < 365000 &&
          level >= 1 &&
          level <= 3 &&
          total > 0 &&
          correct >= 0 &&
          correct <= total) {
        return LabResult(track, skill, day, level, correct, total);
      }
    }
    return null;
  }
}

typedef LabTarget = ({LabTrack track, String skill, int level});

/// Local date expressed as an ordinal, independent of DST or wall-clock time.
int theoryDay(DateTime clock) {
  final d = clock.toLocal();
  return DateTime.utc(
    d.year,
    d.month,
    d.day,
  ).difference(DateTime.utc(2000)).inDays;
}

class ReviewSchedule {
  static const waits = [1, 3, 7, 14, 30];
  final Map<String, ({int day, int step})> _review = {};
  Map<String, List<int>> toJson() => {
    for (final e in _review.entries) e.key: [e.value.day, e.value.step],
  };
  void restore(Object? raw) {
    if (raw is! Map) return;
    for (final id in theoryQuestions.keys) {
      if (raw[id] case [int day, int step]) {
        if (step >= 0 && step < waits.length) {
          _review[id] = (day: day, step: step);
        }
      }
    }
  }

  void update(String id, bool correct, int today) {
    if (!correct) {
      _review.remove(id);
      return;
    }
    final prior = _review[id];
    // Repeating an easy item several times in one sitting isn't spaced recall.
    if (prior != null && prior.day > today) return;
    final step = prior == null ? 0 : math.min(prior.step + 1, waits.length - 1);
    _review[id] = (day: today + waits[step], step: step);
  }

  List<String> due(int today) =>
      _review.keys.where((id) => _review[id]!.day <= today).toList()
        ..sort((a, b) => _review[a]!.day.compareTo(_review[b]!.day));
}

/// Stage 0 samples one item per stage. Each unit check rotates two questions
/// from each lesson, including practical work. Never grade the correction pass.
List<TheoryQuestion> theoryPaper(int stage, int round) {
  if (stage == 0) {
    return [
      for (final s in theoryStages)
        s.questions.elementAt((round + s.number - 1) % s.questions.length),
    ];
  }
  final unit = theoryStages.firstWhere((s) => s.number == stage);
  return [
    for (final (i, l) in unit.lessons.indexed)
      for (int j = 0; j < 2; j++)
        l.questions[(i + round * 2 + j) % l.questions.length],
  ]..shuffle(math.Random(stage * 257 + round));
}

class TheoryCheck {
  final int stage, attempts, total, correct, best;
  final List<String> missed;
  const TheoryCheck(
    this.stage,
    this.attempts,
    this.total,
    this.correct,
    this.best,
    this.missed,
  );
  bool get passed => correct * 5 >= total * 4;
  String? get recommendation {
    if (missed.isEmpty) return null;
    for (final lesson in theoryLessons) {
      if (lesson.questions.any((q) => missed.contains(q.id))) return lesson.id;
    }
    return null;
  }

  List<Object> toJson() => [stage, attempts, total, correct, best, missed];
  static TheoryCheck? read(Object? raw) {
    if (raw case [
      int stage,
      int attempts,
      int total,
      int correct,
      int best,
      List ids,
    ]) {
      if (stage >= 0 &&
          stage <= theoryStages.length &&
          attempts > 0 &&
          total > 0 &&
          correct >= 0 &&
          correct <= best &&
          best <= total) {
        final errors = ids
            .whereType<String>()
            .where(theoryQuestions.containsKey)
            .toSet()
            .toList();
        if (errors.length == total - correct) {
          return TheoryCheck(stage, attempts, total, correct, best, errors);
        }
      }
    }
    return null;
  }
}
