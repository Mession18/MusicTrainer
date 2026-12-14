import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'daily_plan.dart';
import '../instruments/instrument.dart';
import 'practice_history_manager.dart';
import 'score_model.dart';

/// Only a manual score choice needs storing. Progress always comes from the
/// practice history, even after closing the app in the middle of a lesson.
class DailyPlanStore extends ChangeNotifier {
  final PracticeHistoryManager history;
  final DateTime Function() _now;
  File? _file;
  Future<void> _writes = Future.value();
  late DailyPlan plan;
  List<PracticeRecord>? _earlier;
  List<MusicalScore>? _imports;
  NoteReviewBook? _earlierReviews;
  Timer? _rollover;
  ({DateTime day, String score})? _choice;
  bool _disposed = false;
  bool _changed = false;
  bool temporary = false;

  DailyPlanStore(this.history, {DateTime Function()? now})
    : _now = now ?? DateTime.now {
    refresh();
    history.changeNotifier.addListener(refresh);
  }

  void refresh() {
    final now = _now();
    final day = DailyPlan.dayOf(now);
    // A loop can add a record every few seconds. Reuse prior-day note
    // analysis until those takes or the available source scores change.
    final records = history.records;
    final earlier = records
        .where((r) => r.noteReview != null && r.timestamp.isBefore(day))
        .toList();
    final imports = history.importedScores;
    if (!listEquals(_earlier, earlier) || !listEquals(_imports, imports)) {
      _earlier = earlier;
      _imports = imports;
      _earlierReviews = NoteReviewBook.generate(earlier, history.findScore);
    }
    plan = DailyPlan.generate(
      now: now,
      records: records,
      studio: history.lessons.map((l) => l.score).toList(),
      priorReviews: _earlierReviews,
      findScore: history.findScore,
      choice: _choice?.day == day ? _choice?.score : null,
    );
    _rollover?.cancel();
    _rollover = Timer(
      DateTime(day.year, day.month, day.day + 1).difference(now),
      refresh,
    );
    notifyListeners();
  }

  Future<void> initialize({Directory? directory}) =>
      _writes = _restore(directory);

  Future<void> _restore(Directory? directory) async {
    if (kIsWeb) return;
    try {
      final dir = directory ?? await getApplicationSupportDirectory();
      final suffix = history.instrument == Instrument.cello
          ? ''
          : '-${history.instrument.name}';
      final file = _file = File('${dir.path}/daily-plan$suffix.json');
      if (!await file.exists()) return;
      final data = jsonDecode(await file.readAsString()) as Map;
      if (_disposed || _changed || data['score'] == null) return;
      _choice = (
        day: DateTime.parse(data['day'] as String),
        score: data['score'] as String,
      );
      refresh();
    } on Object catch (error) {
      debugPrint('Could not restore daily selection: $error');
    }
  }

  Future<void> choose(String? scoreId) {
    final day = DailyPlan.dayOf(_now());
    _changed = true;
    _choice = scoreId == null ? null : (day: day, score: scoreId);
    refresh();
    final data = jsonEncode({'day': day.toIso8601String(), 'score': scoreId});
    return _writes = _writes.then((_) async {
      final file = _file;
      temporary = file == null;
      if (file != null) {
        try {
          final tmp = File('${file.path}.tmp');
          await tmp.writeAsString(data, flush: true);
          await tmp.rename(file.path);
        } on Object {
          temporary = true;
        }
      }
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _rollover?.cancel();
    history.changeNotifier.removeListener(refresh);
    super.dispose();
  }
}
