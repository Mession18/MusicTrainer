import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:xml/xml.dart';
import 'import_part.dart';
import 'piano_part.dart';
import 'score_model.dart';

part 'xml_expression.dart';
part 'xml_piano.dart';
part 'xml_repeats.dart';
part 'xml_tempo.dart';
part 'xml_tempo_lines.dart';
part 'xml_triplets.dart';

/// Practice and assessment currently operate on one melodic line.
class MuseScoreParser {
  static const _single = '检测到多个声部或和弦。请在制谱软件中只导出所练的单声部旋律再导入。';
  static const _badFile = '无法读取此乐谱，请检查文件并重新导出 MusicXML 或 MuseScore 分谱。';
  static const _maxXmlBytes = 12 * 1024 * 1024;
  static const repeatSuffix = '-repeat-v1';

  static Future<MusicalScore?> parseFromBytes(
    Uint8List bytes,
    String fileName, {
    int minMidi = 36,
    int maxMidi = 84,
    ScoreClef defaultClef = ScoreClef.bass,
    bool expandRepeats = true,
    void Function(String)? onError,
  }) async {
    try {
      final parts = parseParts(
        bytes,
        fileName,
        minMidi: minMidi,
        maxMidi: maxMidi,
        defaultClef: defaultClef,
        expandRepeats: expandRepeats,
      );
      if (parts.length != 1) throw const FormatException(_single);
      if (parts.single.score == null) {
        throw FormatException(parts.single.error!);
      }
      return parts.single.score;
    } on FormatException catch (e) {
      onError?.call(e.message);
      return null;
    }
  }

  static List<ImportPart> parseParts(
    Uint8List bytes,
    String fileName, {
    int minMidi = 36,
    int maxMidi = 84,
    ScoreClef defaultClef = ScoreClef.bass,
    bool expandRepeats = true,
  }) {
    final range = ScoreRange(minMidi, maxMidi, defaultClef);
    try {
      final name = fileName.toLowerCase();
      if (name.endsWith('.mscz') ||
          name.endsWith('.mxl') ||
          (bytes.length >= 4 && bytes[0] == 0x50 && bytes[1] == 0x4b)) {
        final zip = ZipDecoder().decodeBytes(bytes);
        final files = zip.files.where(
          (e) => e.isFile && !e.name.toLowerCase().startsWith('meta-inf/'),
        );
        final container = zip.findFile('META-INF/container.xml');
        ArchiveFile? target;
        if (container != null && container.size < 65536) {
          final xml = XmlDocument.parse(utf8.decode(container.content));
          // MuseScore 4 may list score_style.mss before the actual score.
          // Respect the manifest's score path even with included part files.
          final paths = xml
              .findAllElements('rootfile')
              .map((e) => e.getAttribute('full-path'))
              .nonNulls;
          for (final path in paths) {
            final ext = path.toLowerCase().split('.').last;
            if (name.endsWith('.mscz')
                ? ext != 'mscx'
                : !const ['musicxml', 'xml'].contains(ext)) {
              continue;
            }
            final found = zip.findFile(path);
            if (found != null && found.isFile) {
              target = found;
              break;
            }
          }
        }
        target ??=
            files
                .where((f) => f.name.toLowerCase().endsWith('.mscx'))
                .firstOrNull ??
            files
                .where((f) => f.name.toLowerCase().endsWith('.musicxml'))
                .firstOrNull ??
            files
                .where((f) => f.name.toLowerCase().endsWith('.xml'))
                .firstOrNull;
        if (target == null || target.size > _maxXmlBytes) {
          throw const FormatException(_badFile);
        }
        bytes = target.content;
      }
      if (bytes.length > _maxXmlBytes) {
        throw const FormatException('乐谱文件过大，请按乐章拆分后再导入。');
      }

      final root = XmlDocument.parse(utf8.decode(bytes)).rootElement;
      if (root.name.local == 'score-timewise') {
        throw const FormatException('请导出按分谱排列的 MusicXML（score-partwise）。');
      }
      final native = const ['museScore', 'Score'].contains(root.name.local);
      if (!native && root.name.local != 'score-partwise') {
        throw const FormatException(_badFile);
      }
      final score = native && root.name.local != 'Score'
          ? root.getElement('Score')
          : root;
      if (score == null) throw const FormatException(_badFile);
      final staves = score.findElements(native ? 'Staff' : 'part').toList();
      if (staves.isEmpty && native) staves.add(score);
      if (staves.isEmpty || staves.length > 128) {
        throw const FormatException(_badFile);
      }
      final names = <String, String>{};
      final pianoIds = <String>{};
      if (native) {
        for (final part in score.findElements('Part')) {
          final piano = _isPiano(part, true);
          final title =
              part.getElement('trackName')?.innerText ??
              part.findAllElements('longName').firstOrNull?.innerText;
          for (final desc in part.findElements('Staff')) {
            final id = desc.getAttribute('id');
            if (id != null && title != null) names[id] = title.trim();
            if (id != null && piano) pianoIds.add(id);
          }
        }
      } else {
        for (final desc in score.findAllElements('score-part')) {
          final id = desc.getAttribute('id');
          if (id != null) {
            names[id] = desc.getElement('part-name')?.innerText.trim() ?? '';
            if (_isPiano(desc, false)) pianoIds.add(id);
          }
        }
      }
      final metadata = _metadata(score, fileName);
      final conductor = _XmlTempo.read(staves.first, native);
      final repeats = expandRepeats ? _RepeatPlan.read(staves, native) : null;
      final options = <ImportPart>[];
      final keyboards = _XmlPianos([
        for (final (index, staff) in staves.indexed)
          if (pianoIds.contains(staff.getAttribute('id')))
            _XmlPiano(index, staff, native, names[staff.getAttribute('id')]),
      ]);
      for (final (i, staff) in staves.indexed) {
        final name = names[staff.getAttribute('id')];
        final label =
            '分谱 ${i + 1}${name == null || name.isEmpty ? "" : " · $name"}';
        try {
          final warnings = <String>[];
          final written = _parse(
            root,
            fileName,
            native,
            range: range,
            metadata: metadata,
            conductor: conductor,
            notices: warnings,
            selected: staff,
            label: label,
            multiple: staves.length > 1,
            accompaniment: (grid) => keyboards.forMelody(i, grid, warnings),
          );
          final parsed = repeats?.project(written, warnings) ?? written;
          final key = staves.length == 1 ? '' : 'staff-$i';
          options.add(
            ImportPart(
              identical(parsed, written) ? key : '$key$repeatSuffix',
              label,
              parsed,
              notice: warnings.isEmpty ? null : warnings.join('\n'),
            ),
          );
        } on FormatException catch (e) {
          final piano = pianoIds.contains(staff.getAttribute('id'));
          options.add(
            ImportPart.unsupported(
              label,
              piano && e.message == _single
                  ? '这行钢琴含多个声部或和弦，不能选作单声部旋律。请选择单旋律分谱，预览时可查看伴奏是否可用。'
                  : e.message,
            ),
          );
        }
      }
      return options;
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(_badFile);
    }
  }

  static MusicalScore? parseMusicXmlString(
    String xmlString,
    String titleFallback, {
    int minMidi = 36,
    int maxMidi = 84,
    ScoreClef defaultClef = ScoreClef.bass,
    bool expandRepeats = true,
    void Function(String)? onError,
  }) {
    try {
      final range = ScoreRange(minMidi, maxMidi, defaultClef);
      final root = XmlDocument.parse(xmlString).rootElement;
      final written = switch (root.name.local) {
        'score-partwise' => _parse(root, titleFallback, false, range: range),
        'museScore' ||
        'Score' => _parse(root, titleFallback, true, range: range),
        'score-timewise' => throw const FormatException(
          '请导出按分谱排列的 MusicXML（score-partwise）。',
        ),
        _ => throw const FormatException(_badFile),
      };
      if (!expandRepeats) return written;
      final native = root.name.local != 'score-partwise';
      final score = root.getElement('Score') ?? root;
      final part = score.getElement(native ? 'Staff' : 'part') ?? score;
      return _RepeatPlan.read([part], native).project(written, []);
    } on FormatException catch (e) {
      onError?.call(e.message);
    } catch (_) {
      onError?.call(_badFile);
    }
    return null;
  }

  // Multiple melody choices should never trigger full-document metadata
  // searches for every part of a large score.
  static (String, String?) _metadata(XmlElement score, String fallback) {
    String? meta(String key) => score
        .findAllElements('metaTag')
        .where((e) => e.getAttribute('name') == key)
        .firstOrNull
        ?.innerText
        .trim();
    final fallbackTitle = fallback.replaceFirst(
      RegExp(r'\.(?:mscz|mscx|mxl|xml|musicxml)$', caseSensitive: false),
      '',
    );
    final title =
        meta('workTitle') ??
        score.findAllElements('work-title').firstOrNull?.innerText.trim() ??
        score.findAllElements('movement-title').firstOrNull?.innerText.trim() ??
        fallbackTitle;
    final composer =
        meta('composer') ??
        score
            .findAllElements('creator')
            .where((e) => e.getAttribute('type') == 'composer')
            .firstOrNull
            ?.innerText
            .trim();
    return (title.isEmpty ? fallbackTitle : title, composer);
  }

  static MusicalScore _parse(
    XmlElement root,
    String fallback,
    bool native, {
    required ScoreRange range,
    (String, String?)? metadata,
    _XmlTempo? conductor,
    List<String>? notices,
    XmlElement? selected,
    String? label,
    bool multiple = false,
    PianoSources Function(List<ScoreMeasure>)? accompaniment,
  }) {
    final score = native && root.name.local != 'Score'
        ? root.getElement('Score')
        : root;
    if (score == null) throw const FormatException(_badFile);
    final parts = score.findElements(native ? 'Staff' : 'part').toList();
    if (selected == null && parts.length > 1) {
      throw const FormatException(_single);
    }
    final part = selected ?? parts.singleOrNull ?? (native ? score : null);
    if (part == null) throw const FormatException(_badFile);
    final bars = part.findElements(native ? 'Measure' : 'measure').toList();
    if (bars.isEmpty) throw const FormatException('没有找到可练习的小节。');
    // An annotation on another voice isn't a second melody.
    final melodyVoices = native
        ? const <String>{}
        : part
              .findAllElements('note')
              .map((note) => _text(note, 'voice'))
              .nonNulls
              .toSet();
    if ([
          'backup',
          'forward',
          'chord',
        ].any((tag) => part.findAllElements(tag).isNotEmpty) ||
        part
            .findAllElements('voice')
            .any(
              (v) =>
                  v.getElement('location') != null &&
                  (!native || !_XmlTempo.onlyMarkOffsets(v)),
            ) ||
        melodyVoices.length > 1) {
      throw const FormatException(_single);
    }
    if ([
      'grace',
      'transpose',
    ].any((tag) => part.findAllElements(tag).isNotEmpty)) {
      throw const FormatException('暂不支持倚音或移调分谱，请先导出简化的单声部旋律。');
    }

    final (title, composer) = metadata ?? _metadata(score, fallback);
    final measures = <ScoreMeasure>[];
    final staff = native
        ? null
        : part
              .findAllElements('note')
              .map((n) => _text(n, 'staff') ?? '1')
              .toSet()
              .singleOrNull;
    final expression = _XmlExpression(
      native,
      melodyVoices.firstOrNull ?? '1',
      staff,
    );
    int numerator = 4, denominator = 4, divisions = 1, id = 0;
    double beat = 0;
    ScoreClef clef = range.defaultClef;
    String? key;
    ScoreNote? previous;
    bool startsTie = false;
    final reference =
        parts.firstOrNull
            ?.findElements(native ? 'Measure' : 'measure')
            .toList() ??
        [];
    for (final bar in bars) {
      final number = measures.length + 1;
      final voices = bar
          .findElements('voice')
          .where(
            (v) =>
                v.getElement('Chord') != null || v.getElement('Rest') != null,
          );
      if (voices.length > 1) throw const FormatException(_single);
      final seq = voices.firstOrNull ?? bar;
      final firstBar = number <= reference.length
          ? reference[number - 1]
          : null;
      String? field(String tag) =>
          seq.findAllElements(tag).firstOrNull?.innerText.trim();
      int read(String tag, int prev) {
        final value =
            field(tag) ??
            (const ['sigN', 'sigD', 'beats', 'beat-type'].contains(tag)
                ? firstBar?.findAllElements(tag).firstOrNull?.innerText.trim()
                : null);
        if (value == null) return prev;
        return int.tryParse(value) ??
            (throw FormatException('第 $number 小节的 $tag 数值无法识别。'));
      }

      divisions = read('divisions', divisions);
      numerator = read(native ? 'sigN' : 'beats', numerator);
      denominator = read(native ? 'sigD' : 'beat-type', denominator);
      if (divisions <= 0 ||
          numerator <= 0 ||
          numerator > 32 ||
          !const [1, 2, 4, 8, 16, 32].contains(denominator)) {
        throw FormatException('第 $number 小节的拍号或时值单位无效。');
      }
      final expected = numerator * 4.0 / denominator;
      final fifths = field(native ? 'accidental' : 'fifths');
      if (fifths != null && key == null) {
        final index = (int.tryParse(fifths) ?? 0) + 7;
        key = signatureName(index - 7, field('mode') == 'minor');
      }
      final sign = field(native ? 'concertClefType' : 'sign');
      if (sign != null) {
        clef = switch (sign) {
          'F' => ScoreClef.bass,
          'G' => ScoreClef.treble,
          'C3' => ScoreClef.alto,
          'C' when field('line') == '3' => ScoreClef.alto,
          'C4' => ScoreClef.tenor,
          'C' when field('line') == '4' => ScoreClef.tenor,
          _ => throw FormatException('第 $number 小节的谱号暂不支持，请改用低音、中音、次中音或高音谱号。'),
        };
      }

      final notes = <ScoreNote>[];
      final triplets = _Triplets(number);
      // Older imports used the meter and the notes themselves. Respect
      // pickup lengths for measure rests, but don't invalidate those imports
      // because of a stale optional len attribute.
      final length = native ? _barLength(bar, expected) ?? expected : expected;
      final start = beat;
      double offset = 0;
      for (final n in seq.childElements) {
        final tag = n.name.local;
        if (native && triplets.marker(n)) continue;
        if (native ? tag != 'Chord' && tag != 'Rest' : tag != 'note') {
          if (native && tag == 'location') {
            offset += _fraction(_text(n, 'fractions') ?? '') ?? 0;
          } else {
            expression.direction(n, beat + offset, divisions);
          }
          continue;
        }
        final rest = native ? tag == 'Rest' : n.getElement('rest') != null;
        final double d;
        final int? tripletIndex;
        if (native) {
          (d, tripletIndex) = triplets.native(n, length);
        } else {
          d =
              (double.tryParse(n.getElement('duration')?.innerText ?? '') ??
                  0) /
              divisions;
          tripletIndex = triplets.musicXml(n, d);
        }
        if (!d.isFinite || d < 1 / 4096 || d > expected + 1e-6) {
          throw FormatException('第 $number 小节有无效的音符时值。');
        }
        int midi = 0, octave = 0;
        String name = 'R';
        if (!rest) {
          if (native) {
            final chord = n.findElements('Note');
            if (chord.length != 1) throw const FormatException(_single);
            final note = chord.single;
            midi =
                int.tryParse(note.getElement('pitch')?.innerText ?? '') ?? -1;
            octave = midi ~/ 12 - 1;
            final tpc = int.tryParse(note.getElement('tpc')?.innerText ?? '');
            const tpcNames = [
              'Fb',
              'Cb',
              'Gb',
              'Db',
              'Ab',
              'Eb',
              'Bb',
              'F',
              'C',
              'G',
              'D',
              'A',
              'E',
              'B',
              'F#',
              'C#',
              'G#',
              'D#',
              'A#',
              'E#',
              'B#',
            ];
            name = tpc != null && tpc >= 6 && tpc <= 26
                ? tpcNames[tpc - 6]
                : const [
                    'C',
                    'C#',
                    'D',
                    'D#',
                    'E',
                    'F',
                    'F#',
                    'G',
                    'G#',
                    'A',
                    'A#',
                    'B',
                  ][midi % 12];
            if (name == 'B#') octave--;
            if (name == 'Cb') octave++;
          } else {
            final pitch = n.getElement('pitch');
            final step = pitch
                ?.getElement('step')
                ?.innerText
                .trim()
                .toUpperCase();
            final alter = double.tryParse(
              pitch?.getElement('alter')?.innerText ?? '0',
            );
            final natural = const {
              'C': 0,
              'D': 2,
              'E': 4,
              'F': 5,
              'G': 7,
              'A': 9,
              'B': 11,
            }[step];
            octave =
                int.tryParse(pitch?.getElement('octave')?.innerText ?? '') ??
                -1;
            if (natural == null || !const [-1, 0, 1].contains(alter)) {
              throw FormatException('第 $number 小节含无法识别的音高。');
            }
            midi = (octave + 1) * 12 + natural + alter!.toInt();
            name =
                '$step${alter == 1
                    ? "#"
                    : alter == -1
                    ? "b"
                    : ""}';
          }
          if (midi < range.minMidi || midi > range.maxMidi) {
            throw FormatException(
              '第 $number 小节的音高超出当前跟练范围 ${range.label}，请核对分谱。',
            );
          }
        }
        final spanners = n
            .findAllElements('Spanner')
            .where((e) => e.getAttribute('type') == 'Tie');
        bool tie(String type) =>
            n
                .findAllElements('tie')
                .any((e) => e.getAttribute('type') == type) ||
            n
                .findAllElements('tied')
                .any((e) => e.getAttribute('type') == type);
        final tied =
            !rest &&
            previous?.midi == midi &&
            (startsTie ||
                (native
                    ? spanners.any((e) => e.getElement('prev') != null)
                    : tie('stop')));
        startsTie =
            !rest &&
            (native
                ? (spanners.any((e) => e.getElement('next') != null) ||
                      n.findAllElements('Tie').isNotEmpty)
                : tie('start'));
        notes.add(
          ScoreNote(
            tupletIndex: tripletIndex,
            tupletSize: triplets.size,
            tupletNormal: triplets.normal,
            tiedFromPrevious: tied,
            id: id++,
            midi: midi,
            noteName: name,
            octave: octave,
            durationBeats: d,
            startBeat: beat,
            measureNumber: number,
            isRest: rest,
            clef: clef,
          ),
        );
        expression.note(n, notes.last);
        previous = notes.last;
        beat += d;
        if (id > 16000) throw const FormatException('乐谱过长，请按乐章拆分导入。');
      }
      triplets.finish(notes);
      if (notes.isEmpty || beat - start > expected + 1e-6) {
        throw FormatException('第 $number 小节为空或时值超过拍号，请核对分谱。');
      }
      measures.add(
        ScoreMeasure(
          number: number,
          notes: notes,
          clef: clef,
          timeSignatureNumerator: numerator,
          timeSignatureDenominator: denominator,
          isPickup: number == 1 && beat - start < expected - 1e-6,
        ),
      );
    }
    expression.apply(measures, notices);
    final own =
        conductor != null && (parts.isEmpty || identical(part, parts.first))
        ? conductor
        : _XmlTempo.read(part, native);
    final (bpm, changes, notice) = own.resolve(measures, conductor);
    if (notice != null) notices?.add(notice);
    final result = MusicalScore(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      composer: [
        if (composer != null && composer.isNotEmpty) composer,
        if (multiple || composer == null || composer.isEmpty) label ?? '导入分谱',
      ].join(' · '),
      tags: [native ? 'MuseScore' : 'MusicXML', ?label],
      keySignature: key ?? '未标调号',
      tempoBpm: bpm,
      tempoChanges: changes,
      measures: measures,
      pianoSources: accompaniment?.call(measures) ?? const PianoSources(),
      teachingFocus: notice ?? '单声部练习，注意音准和节拍',
    );
    if (result.totalNotesCount == 0) {
      throw const FormatException('只有休止符，未找到可跟练的音符。');
    }
    return result;
  }

  static double _nativeDuration(XmlElement n, double measureLength) {
    final type = n.getElement('durationType')?.innerText.trim();
    final value = type == 'measure'
        ? measureLength
        : _values[type] ??
              (throw const FormatException('存在未支持的时值，请改用 MusicXML 分谱。'));
    final dots = int.tryParse(n.getElement('dots')?.innerText ?? '0');
    return value *
        switch (dots) {
          0 => 1,
          1 => 1.5,
          2 => 1.75,
          _ => throw const FormatException('暂不支持该附点节奏。'),
        };
  }
}
