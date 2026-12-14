import 'dart:convert';
import 'dart:io';
import '../instruments/instrument.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class PracticeBookmark {
  final String scoreId;
  final int index;
  final double tempo;
  final int start;
  final int? end;
  final bool loop, waitForPitch;
  const PracticeBookmark(
    this.scoreId,
    this.index,
    this.tempo, {
    this.start = 0,
    this.end,
    this.loop = false,
    this.waitForPitch = false,
  });

  factory PracticeBookmark.fromJson(Map data) {
    final tempo = (data['tempo'] as num).toDouble();
    if (!tempo.isFinite || tempo <= 0) throw const FormatException('无效练习速度');
    return PracticeBookmark(
      data['id'] as String,
      data['index'] as int,
      tempo,
      start: data['start'] as int? ?? 0,
      end: data['end'] as int?,
      loop: data['loop'] as bool? ?? false,
      waitForPitch: data['step'] as bool? ?? false,
    );
  }
  Map<String, Object?> toJson() => {
    'id': scoreId,
    'index': index,
    'tempo': tempo,
    'start': start,
    'end': end,
    'loop': loop,
    'step': waitForPitch,
  };
  static final _positions = <Instrument, ValueNotifier<PracticeBookmark?>>{};
  static ValueNotifier<PracticeBookmark?> get current =>
      forInstrument(Instrument.cello);
  static ValueNotifier<PracticeBookmark?> forInstrument(Instrument kind) =>
      _positions[kind] ??= ValueNotifier<PracticeBookmark?>(null);
  static final _files = <Instrument, File>{};
  static Future<void> _writes = Future.value();

  static Future<void> get pendingWrites => _writes;
  static Future<void> initialize({
    Instrument instrument = Instrument.cello,
    Directory? directory,
  }) async {
    try {
      // A rapid profile switch can overlap a queued atomic write.
      await _writes;
      final dir = directory ?? await getApplicationSupportDirectory();
      final suffix = instrument == Instrument.cello
          ? ''
          : '-${instrument.name}';
      final file = _files[instrument] = File(
        '${dir.path}/practice-bookmark$suffix.json',
      );
      forInstrument(instrument).value = null;
      if (!await file.exists()) return;
      final data = jsonDecode(await file.readAsString()) as Map;
      forInstrument(instrument).value = PracticeBookmark.fromJson(data);
    } catch (e) {
      debugPrint('Cannot restore practice bookmark: $e');
    }
  }

  void save({Instrument instrument = Instrument.cello}) {
    forInstrument(instrument).value = this;
    final file = _files[instrument];
    if (file == null) return;
    _writes = _writes
        .then((_) async {
          final tmp = File('${file.path}.tmp');
          await tmp.writeAsString(jsonEncode(toJson()), flush: true);
          await tmp.rename(file.path);
        })
        .catchError((Object e) {
          debugPrint('Bookmark write error: $e');
        });
  }
}
