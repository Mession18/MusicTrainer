import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../instruments/instrument.dart';
import 'score_model.dart';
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

  static bool expanded(String? key) =>
      key?.endsWith(MuseScoreParser.repeatSuffix) ?? false;

  ImportPart select(String? key) {
    final part = key == null
        ? parts.where((p) => p.score != null).singleOrNull
        : parts
              .where(
                (p) =>
                    (p.key == key ||
                        p.key == '$key${MuseScoreParser.repeatSuffix}') &&
                    p.score != null,
              )
              .firstOrNull;
    if (part == null) throw const FormatException('请选择要练习的分谱或 MIDI 音轨。');
    return part;
  }

  static Future<ScoreImport> read(
    Uint8List bytes,
    String name, {
    Instrument instrument = Instrument.cello,
    bool expandRepeats = true,
  }) async {
    if (bytes.length > maxBytes) {
      throw const FormatException('文件超过 12 MB，请按乐章拆分后再导入。');
    }
    if (bytes.isEmpty) throw const FormatException('所选文件为空。');
    if (!extensions.contains(name.split('.').last.toLowerCase())) {
      throw const FormatException('请选择 MuseScore、MusicXML 或 MIDI 文件。');
    }
    final input = (bytes, name, instrument, expandRepeats);
    return bytes.length >= 16384 ? compute(_parse, input) : _parse(input);
  }

  static ImportPart _arrange(
    ImportPart part,
    Instrument kind,
    ScoreClef clef,
    bool midi,
  ) {
    final s = part.score;
    if (s == null) return part;
    final notes = s.allNotes.where((n) => !n.isRest);
    final bass =
        kind.isKeyboard &&
        midi &&
        notes.isNotEmpty &&
        notes.map((n) => n.midi).reduce((a, b) => a + b) / notes.length < 60;
    final measures = <ScoreMeasure>[];
    for (final bar in s.measures) {
      final staff = kind.isKeyboard ? (bass ? ScoreClef.bass : bar.clef) : clef;
      measures.add(
        ScoreMeasure(
          number: bar.number,
          clef: staff,
          isPickup: bar.isPickup,
          timeSignatureNumerator: bar.timeSignatureNumerator,
          timeSignatureDenominator: bar.timeSignatureDenominator,
          notes: [
            for (final n in bar.notes)
              n.copyForScore(celloFingering: false, clef: staff),
          ],
        ),
      );
    }
    return ImportPart(
      part.key,
      part.label,
      MusicalScore(
        id: s.id,
        title: s.title,
        composer: s.composer,
        instrument: kind,
        keySignature: s.keySignature,
        tempoBpm: s.tempoBpm,
        tempoChanges: s.tempoChanges,
        stageLevel: s.stageLevel,
        difficultyStars: s.difficultyStars,
        tags: s.tags,
        teachingFocus: kind.isKeyboard
            ? '按选定的单旋律分手练习，先不用踏板。'
            : '先按谱唱名，再用慢速检查每次换弦后的起音。',
        measures: measures,
        pianoSources: s.pianoSources,
      ),
      notice: part.notice,
    );
  }

  static ScoreImport _parse((Uint8List, String, Instrument, bool) input) {
    final (bytes, name, kind, expandRepeats) = input;
    final clef = switch (kind) {
      Instrument.violin => ScoreClef.treble,
      Instrument.viola => ScoreClef.alto,
      Instrument.piano => ScoreClef.treble,
      Instrument.cello => ScoreClef.bass,
    };
    final midi = RegExp(r'\.midi?$', caseSensitive: false).hasMatch(name);
    final parser = midi ? MidiParser.parse : MuseScoreParser.parseParts;
    final raw = parser(
      bytes,
      name,
      minMidi: kind.minMidi,
      maxMidi: kind.maxMidi,
      defaultClef: clef,
      expandRepeats: expandRepeats,
    );
    final parts = kind == Instrument.cello
        ? raw
        : [for (final part in raw) _arrange(part, kind, clef, midi)];
    if (!parts.any((p) => p.score != null)) {
      throw FormatException(parts.firstOrNull?.error ?? '未找到可跟练的旋律。');
    }
    return ScoreImport._(bytes, name, parts);
  }
}
