import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class PracticeBookmark {
  final String scoreId;
  final int index;
  final double tempo;
  const PracticeBookmark(this.scoreId, this.index, this.tempo);
  static final current = ValueNotifier<PracticeBookmark?>(null);
  static File? _file;
  static Future<void> _writes = Future.value();

  static Future<void> initialize() async {
    try {
      final dir = await getApplicationSupportDirectory();
      final file = _file = File('${dir.path}/practice-bookmark.json');
      if (!await file.exists()) return;
      final data = jsonDecode(await file.readAsString()) as Map;
      current.value = PracticeBookmark(
        data['id'] as String,
        data['index'] as int,
        (data['tempo'] as num).toDouble(),
      );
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
          await tmp.writeAsString(
            jsonEncode({'id': scoreId, 'index': index, 'tempo': tempo}),
            flush: true,
          );
          await tmp.rename(file.path);
        })
        .catchError((Object e) {
          debugPrint('Bookmark write error: $e');
        });
  }
}
