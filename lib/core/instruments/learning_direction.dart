import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../score/practice_history_manager.dart';
import '../score/practice_bookmark.dart';
import 'instrument.dart';

/// The original profile and paths are kept intact. null selects theory.
class LearningDirection {
  static final current = ValueNotifier<Instrument?>(Instrument.cello);
  static File? _file;
  static final _ready = <Instrument, Future<void>>{};
  static Future<void> _prepare(Instrument? kind) async {
    if (kind == null || kind == Instrument.cello) return;
    await (_ready[kind] ??= Future.wait([
      PracticeHistoryManager.forInstrument(kind).initialize(),
      PracticeBookmark.initialize(instrument: kind),
    ]).then((_) {}));
  }

  static Future<void> restore({Directory? directory}) async {
    try {
      final folder = directory ?? await getApplicationSupportDirectory();
      final file = _file = File('${folder.path}/direction.txt');
      if (!await file.exists()) return;
      final saved = (await file.readAsString()).trim();
      final kind = saved == 'theory' ? null : Instrument.values.byName(saved);
      await _prepare(kind);
      current.value = kind;
    } on Object catch (error) {
      debugPrint('Cannot load learning direction: $error');
    }
  }

  static Future<bool> select(Instrument? kind) async {
    await _prepare(kind);
    final file = _file;
    var saved = false;
    if (file != null) {
      try {
        final tmp = File('${file.path}.tmp');
        await tmp.writeAsString(kind?.name ?? 'theory', flush: true);
        await tmp.rename(file.path);
        saved = true;
      } on Object catch (error) {
        debugPrint('Cannot save direction: $error');
      }
    }
    current.value = kind;
    return saved;
  }
}
