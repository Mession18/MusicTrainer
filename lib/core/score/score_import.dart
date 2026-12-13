import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import 'import_part.dart';
import 'midi_parser.dart';
import 'musescore_parser.dart';

/// Parse once for the preview, then persist only the source and selected line.
/// Legacy single-staff imports retain their byte-only identity and links.
class ScoreImport {
  static const maxBytes = 12 * 1024 * 1024;
  static const extensions = [
    'mscz',
    'mscx',
    'musicxml',
    'mxl',
    'xml',
    'mid',
    'midi',
  ];
  final Uint8List bytes;
  final String name;
  final List<ImportPart> parts;
  final String _digest;
  ScoreImport._(this.bytes, this.name, this.parts)
    : _digest = sha256.convert(bytes).toString();

  String idFor(ImportPart part) {
    if (!parts.contains(part) || part.score == null) {
      throw const FormatException('请选择可用的旋律。');
    }
    final key = part.key.isEmpty
        ? _digest
        : sha256.convert(utf8.encode('$_digest/${part.key}')).toString();
    return 'import_$key';
  }

  ImportPart select(String? key) {
    final part = key == null
        ? parts.where((p) => p.score != null).singleOrNull
        : parts.where((p) => p.key == key && p.score != null).firstOrNull;
    if (part == null) throw const FormatException('请选择要练习的分谱或 MIDI 音轨。');
    return part;
  }

  static Future<ScoreImport> read(Uint8List bytes, String name) async {
    if (bytes.length > maxBytes) {
      throw const FormatException('文件超过 12 MB，请按乐章拆分后再导入。');
    }
    if (bytes.isEmpty) throw const FormatException('所选文件为空。');
    if (!extensions.contains(name.split('.').last.toLowerCase())) {
      throw const FormatException('请选择 MuseScore、MusicXML 或 MIDI 文件。');
    }
    final input = (bytes, name);
    return bytes.length >= 16384 ? compute(_parse, input) : _parse(input);
  }

  static ScoreImport _parse((Uint8List, String) input) {
    final (bytes, name) = input;
    final midi = RegExp(r'\.midi?$', caseSensitive: false).hasMatch(name);
    final parts = midi
        ? MidiParser.parse(bytes, name)
        : MuseScoreParser.parseParts(bytes, name);
    if (!parts.any((p) => p.score != null)) {
      throw FormatException(parts.firstOrNull?.error ?? '未找到可跟练的旋律。');
    }
    return ScoreImport._(bytes, name, parts);
  }
}
