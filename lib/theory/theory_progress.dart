import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'theory_content.dart';
import 'theory_path.dart';

/// The theory notebook never reads or writes instrument histories.
class TheoryProgress extends ChangeNotifier {
  static final shared = TheoryProgress();
  TheoryProgress({this.directory, DateTime Function()? now})
    : _clock = now ?? DateTime.now;
  TheoryProgress.memory({DateTime Function()? now})
    : directory = null,
      _clock = now ?? DateTime.now {
    ready = true;
    _load = Future.value();
    _today();
  }

  final Directory? directory;
  final DateTime Function() _clock;
  final _correct = <String>{};
  final _wrong = <String>{};
  final _tried = <String, int>{};
  final _done = <String>{};
  int _attempts = 0, _hits = 0;
  String? _day;
  List<String> _plan = [];
  String? _last;
  bool ready = false, temporary = false, _disposed = false;
  File? _file;
  Future<void>? _load;
  Future<void> _pending = Future.value();

  final _reviews = ReviewSchedule();
  final _workouts = <LabResult>[];
  final _checks = <int, TheoryCheck>{};
  List<LabResult> get workouts => List.unmodifiable(_workouts);
  TheoryCheck? check(int stage) => _checks[stage];
  List<TheoryQuestion> paper(int stage) =>
      theoryPaper(stage, _checks[stage]?.attempts ?? 0);
  int get today => theoryDay(_clock());
  List<TheoryQuestion> get due => [
    for (final id in _reviews.due(today))
      if (passed(id)) theoryQuestions[id]!,
  ];
  TheoryLesson get nextLesson => theoryLessons.firstWhere(
    (l) => count(l.questions) < l.questions.length,
    orElse: () => theoryLessons.first,
  );

  void recordWorkout(
    LabTrack track,
    String skill,
    int level,
    int correct,
    int total,
  ) {
    if (!ready ||
        total < 1 ||
        level < 1 ||
        level > 3 ||
        correct < 0 ||
        correct > total ||
        skill.isEmpty) {
      return;
    }
    _today();
    _workouts.insert(0, LabResult(track, skill, today, level, correct, total));
    if (_workouts.length > 120) _workouts.removeLast();
    _save();
  }

  void finishCheck(
    int stage,
    List<TheoryQuestion> paper,
    List<TheoryQuestion> missed,
  ) {
    if (!ready || stage < 0 || stage > theoryStages.length || paper.isEmpty) {
      return;
    }
    final errors = missed
        .where(paper.contains)
        .map((q) => q.id)
        .toSet()
        .toList();
    final prior = _checks[stage];
    final correct = paper.length - errors.length;
    final best =
        prior != null && prior.total == paper.length && prior.best > correct
        ? prior.best
        : correct;
    _checks[stage] = TheoryCheck(
      stage,
      (prior?.attempts ?? 0) + 1,
      paper.length,
      correct,
      best,
      errors,
    );
    _save();
  }

  int get attempts => _attempts;
  int get hits => _hits;
  int get mastered => _correct.length;
  bool passed(String id) => _correct.contains(id);
  int count(Iterable<TheoryQuestion> qs) =>
      qs.where((q) => passed(q.id)).length;
  List<TheoryQuestion> get mistakes => [
    for (final id in _wrong) theoryQuestions[id]!,
  ];
  List<TheoryQuestion> get remainingToday => [
    for (final id in _plan)
      if (!_done.contains(id)) theoryQuestions[id]!,
  ];
  int get dailyCount => _plan.length;
  int get dailyDone => _done.length;
  TheoryLesson? get lastLesson =>
      theoryLessons.where((l) => l.id == _last).firstOrNull;

  Future<void> initialize() => _load ??= _restore();
  Future<void> get saved => _pending;

  Future<void> _restore() async {
    try {
      final dir = directory ?? await getApplicationSupportDirectory();
      await dir.create(recursive: true);
      final file = File('${dir.path}/theory-v1.json');
      if (await file.exists()) {
        final raw = jsonDecode(await file.readAsString()) as Map;
        if (raw['schema'] != 1) throw const FormatException();
        final stats = raw['attempts'] as Map;
        final last = raw['last'] as String?;
        final day = raw['day'] as String?;
        final hits = raw['hits'] as int, tries = raw['total'] as int;
        final solved = (raw['correct'] as List)
            .whereType<String>()
            .where(theoryQuestions.containsKey)
            .toSet();
        final plan = (raw['plan'] as List)
            .whereType<String>()
            .where(theoryQuestions.containsKey)
            .toSet()
            .take(5)
            .toList();
        final done = (raw['done'] as List)
            .whereType<String>()
            .where(plan.contains)
            .toSet();
        if (hits < 0 || tries < hits) throw const FormatException();
        for (final id in theoryQuestions.keys) {
          final n = stats[id];
          if (n is int && n > 0) {
            _tried[id] = n;
            (solved.contains(id) ? _correct : _wrong).add(id);
          }
        }
        _attempts = tries;
        _hits = hits;
        _day = day;
        _plan = plan;
        _done.addAll(done);
        _last = last;
        _reviews.restore(raw['reviews']);
        if (raw['workouts'] case final List rounds) {
          for (final row in rounds.take(120)) {
            if (LabResult.read(row) case final entry?) _workouts.add(entry);
          }
        }
        if (raw['checks'] case final List checks) {
          for (final row in checks) {
            if (TheoryCheck.read(row) case final entry?) {
              _checks[entry.stage] = entry;
            }
          }
        }
      }
      _file = file;
    } catch (_) {
      // Preserve an unreadable or newer file and keep the lesson usable.
      temporary = true;
    }
    _today();
    ready = true;
    _notify();
  }

  bool _today() {
    final now = _clock().toLocal();
    final day = '${now.year}-${now.month}-${now.day}';
    if (_day == day && _plan.isNotEmpty) return false;
    _day = day;
    _done.clear();
    final ordered = theoryQuestions.keys.toList();
    // Unanswered material follows lesson order. Once finished, rotate the
    // least-practised material so mastered items return to the daily set.
    final weakest = ordered.where(passed).toList();
    if (weakest.isNotEmpty) {
      final offset =
          DateTime.utc(
            now.year,
            now.month,
            now.day,
          ).difference(DateTime.utc(2025)).inDays %
          weakest.length;
      final priority = [...weakest.skip(offset), ...weakest.take(offset)];
      weakest.sort((a, b) {
        final byTries = _tried[a]!.compareTo(_tried[b]!);
        return byTries != 0
            ? byTries
            : priority.indexOf(a).compareTo(priority.indexOf(b));
      });
    }
    _plan = <String>{
      ..._wrong,
      ...due.take(2).map((q) => q.id),
      ...ordered.where((id) => !_tried.containsKey(id)),
      ...due.map((q) => q.id),
      ...weakest,
    }.take(5).toList();
    return true;
  }

  void refreshDay() {
    if (ready && _today()) _save();
  }

  void answer(TheoryQuestion q, bool correct) {
    if (!ready || !theoryQuestions.containsKey(q.id)) return;
    _today();
    final id = q.id;
    _attempts++;
    _tried[id] = (_tried[id] ?? 0) + 1;
    _last = lessonByQuestion[id]?.id;
    if (correct) {
      _hits++;
      _wrong.remove(id);
      _correct.add(id);
      if (_plan.contains(id)) _done.add(id);
    } else {
      _correct.remove(id);
      _wrong.add(id);
    }
    _reviews.update(id, correct, today);
    _save();
  }

  void _save() {
    final file = _file;
    if (file != null) {
      final raw = jsonEncode({
        'schema': 1,
        'total': _attempts,
        'hits': _hits,
        'attempts': _tried,
        'correct': _correct.toList(),
        'day': _day,
        'plan': _plan,
        'done': _done.toList(),
        'last': _last,
        'reviews': _reviews.toJson(),
        'workouts': _workouts.map((e) => e.toJson()).toList(),
        'checks': _checks.values.map((e) => e.toJson()).toList(),
      });
      _pending = _pending.then((_) async {
        try {
          final tmp = File('${file.path}.part');
          await tmp.writeAsString(raw, flush: true);
          await tmp.rename(file.path);
          if (temporary) {
            temporary = false;
            _notify();
          }
        } on FileSystemException {
          temporary = true;
          _notify();
        }
      });
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
