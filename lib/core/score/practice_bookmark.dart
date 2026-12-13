import 'dart:convert';
import 'dart:io';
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
  static final current = ValueNotifier<PracticeBookmark?>(null);
  static File? _file;
  static Future<void> _writes = Future.value();

  static Future<void> initialize() async {
    try {
      final dir = await getApplicationSupportDirectory();
      final file = _file = File('${dir.path}/practice-bookmark.json');
      if (!await file.exists()) return;
      final data = jsonDecode(await file.readAsString()) as Map;
      current.value = PracticeBookmark.fromJson(data);
    } catch (e) {
      debugPrint('Cannot restore practice bookmark: $e');
    }
  }

  void save() {
    current.value = this;
    final file = _file;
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
