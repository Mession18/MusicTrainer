import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'keyboard_study.dart';

/// Touch and MIDI measure fresh key attacks, never microphone accuracy.
/// Keep separate best results for timed and self-paced rounds.
class KeyboardProgress extends ChangeNotifier {
  KeyboardProgress({this.directory});
  final Directory? directory;
  static final shared = KeyboardProgress();
  final _records =
      <String, ({int attempts, int best, int last, int? reviewBar})>{};
  int get total => _records.values.fold(0, (n, r) => n + r.attempts);
  int get passed => _records.values.where((e) => e.best == 100).length;
  String _key(String id, bool timed) => '${timed ? "beat" : "step"}/$id';
  ({int attempts, int best, int last, int? reviewBar})? result(
    String id, {
    bool timed = false,
  }) => _records[_key(id, timed)];

  File? _file;
  bool temporary = false;
  Future<void>? _initializing;
  Future<void> _saving = Future.value();
  Future<void> initialize() => _initializing ??= _load();
  Future<void> _load() async {
    try {
      final dir = directory ?? await getApplicationSupportDirectory();
      final file = File('${dir.path}/keyboard-v1.json');
      if (await file.exists()) {
        final entries = jsonDecode(await file.readAsString()) as Map;
        for (final key in entries.keys) {
          final v = entries[key];
          if ((key, v) case (
            String id,
            [int attempts, int best, int last, int? bar],
          )) {
            if (attempts > 0 && best >= last && last >= 0 && best <= 100) {
              _records[id] = (
                attempts: attempts,
                best: best,
                last: last,
                reviewBar: bar,
              );
              continue;
            }
          }
          // Keep readable results, but don't overwrite an unknown or damaged
          // entry when the next session finishes.
          temporary = true;
        }
      }
      if (!temporary) _file = file;
    } on Object {
      // Avoid replacing unreadable data.
      temporary = true;
    }
    notifyListeners();
  }

  Future<void> finish(KeyboardRun run) async {
    if (!run.done || run.study.bar != null || !run.receivedInput) {
      return;
    }
    await initialize();
    final key = _key(run.study.id, run.timed);
    final prior = _records[key];
    final score = run.accuracy;
    _records[key] = (
      attempts: (prior?.attempts ?? 0) + 1,
      best: prior == null || score > prior.best ? score : prior.best,
      last: score,
      reviewBar: run.reviewBar,
    );
    notifyListeners();
    final file = _file;
    if (file == null) return;
    _saving = _saving.then((_) async {
      try {
        final temp = File('${file.path}.tmp');
        final json = {
          for (final e in _records.entries)
            e.key: [
              e.value.attempts,
              e.value.best,
              e.value.last,
              e.value.reviewBar,
            ],
        };
        await temp.writeAsString(jsonEncode(json), flush: true);
        await temp.rename(file.path);
      } on Object {
        temporary = true;
        notifyListeners();
      }
    });
    await _saving;
  }
}
