import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:xml/xml.dart';
import 'score_model.dart';

/// Practice and assessment currently operate on one melodic line.
class MuseScoreParser {
  static const _single = '检测到多个声部或和弦。请在制谱软件中只导出大提琴的单声部旋律再导入。';
  static const _badFile = '无法读取此乐谱，请检查文件并重新导出 MusicXML 或 MuseScore 分谱。';
  static const _maxXmlBytes = 12 * 1024 * 1024;

  static Future<MusicalScore?> parseFromBytes(
    Uint8List bytes,
    String fileName, {
    void Function(String)? onError,
  }) async {
    try {
      final name = fileName.toLowerCase();
      if (name.endsWith('.mscz') || name.endsWith('.mxl')) {
        final zip = ZipDecoder().decodeBytes(bytes);
        final files = zip.files.where(
          (e) => e.isFile && !e.name.toLowerCase().startsWith('meta-inf/'),
        );
        final container = zip.findFile('META-INF/container.xml');
        ArchiveFile? target;
        if (container != null && container.size < 65536) {
          final xml = XmlDocument.parse(utf8.decode(container.content));
          final path = xml
              .findAllElements('rootfile')
              .firstOrNull
              ?.getAttribute('full-path');
          if (path != null) target = zip.findFile(path);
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
      return parseMusicXmlString(
        utf8.decode(bytes),
        fileName,
        onError: onError,
      );
    } catch (_) {
      onError?.call(_badFile);
      return null;
    }
  }

  static MusicalScore? parseMusicXmlString(
    String xmlString,
    String titleFallback, {
    void Function(String)? onError,
  }) {
    try {
      final root = XmlDocument.parse(xmlString).rootElement;
      return switch (root.name.local) {
        'score-partwise' => _parse(root, titleFallback, false),
        'museScore' || 'Score' => _parse(root, titleFallback, true),
        'score-timewise' => throw const FormatException(
          '请导出按分谱排列的 MusicXML（score-partwise）。',
        ),
        _ => throw const FormatException(_badFile),
      };
    } on FormatException catch (e) {
      onError?.call(e.message);
    } catch (_) {
      onError?.call(_badFile);
    }
    return null;
  }

  static MusicalScore _parse(XmlElement root, String fallback, bool native) {
    final score = native && root.name.local != 'Score'
        ? root.getElement('Score')
        : root;
    if (score == null) throw const FormatException(_badFile);
    final parts = score.findElements(native ? 'Staff' : 'part').toList();
    if (parts.length > 1) throw const FormatException(_single);
    final part = parts.singleOrNull ?? (native ? score : null);
    if (part == null) throw const FormatException(_badFile);
    final bars = part.findElements(native ? 'Measure' : 'measure').toList();
    if (bars.isEmpty) throw const FormatException('没有找到可练习的小节。');
    if ([
          'backup',
          'forward',
          'chord',
          'location',
        ].any((tag) => part.findAllElements(tag).isNotEmpty) ||
        part
                .findAllElements('voice')
                .where((v) => !native)
                .map((v) => v.innerText.trim())
                .toSet()
                .length >
            1) {
      throw const FormatException(_single);
    }
    if ([
      'grace',
      'Tuplet',
      'time-modification',
      'transpose',
    ].any((tag) => part.findAllElements(tag).isNotEmpty)) {
      throw const FormatException('暂不支持倚音、连音组或移调分谱，请先导出简化的单声部旋律。');
    }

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
    final tempos = native
        ? part
              .findAllElements('Tempo')
              .map((e) => e.getElement('tempo')?.innerText)
        : part.findAllElements('sound').map((e) => e.getAttribute('tempo'));
    final bpmList = tempos.nonNulls
        .map((s) => (double.tryParse(s) ?? 0) * (native ? 60 : 1))
        .toList();
    if (bpmList.any((t) => !t.isFinite || t <= 0)) {
      throw const FormatException('乐谱速度无效，请设置有效的 BPM。');
    }
    final bpm = bpmList.firstOrNull ?? 80.0;
    final measures = <ScoreMeasure>[];
    int numerator = 4, denominator = 4, divisions = 1, id = 0;
    double beat = 0;
    ScoreClef clef = ScoreClef.bass;
    String? key;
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
      String? field(String tag) =>
          seq.findAllElements(tag).firstOrNull?.innerText.trim();
      int read(String tag, int prev) {
        final value = field(tag);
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
        const keys = [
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
        ];
        const minor = [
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
        ];
        if (index >= 0 && index < keys.length) {
          key = field('mode') == 'minor'
              ? '${minor[index]} minor'
              : '${keys[index]} Major';
        }
      }
      final sign = field(native ? 'concertClefType' : 'sign');
      if (sign != null) {
        clef = switch (sign) {
          'F' => ScoreClef.bass,
          'G' => ScoreClef.treble,
          'C4' => ScoreClef.tenor,
          'C' when field('line') == '4' => ScoreClef.tenor,
          _ => throw FormatException('第 $number 小节的谱号暂不支持，请改用低音、次中音或高音谱号。'),
        };
      }

      final notes = <ScoreNote>[];
      final start = beat;
      for (final n in seq.childElements) {
        final tag = n.name.local;
        if (native ? tag != 'Chord' && tag != 'Rest' : tag != 'note') continue;
        final rest = native ? tag == 'Rest' : n.getElement('rest') != null;
        final d = native
            ? _nativeDuration(n, expected)
            : (double.tryParse(n.getElement('duration')?.innerText ?? '') ??
                      0) /
                  divisions;
        if (!d.isFinite || d <= 0 || d > expected + 1e-6) {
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
          if (midi < 36 || midi > 84) {
            throw FormatException('第 $number 小节的音高超出当前跟练范围 C2–C6，请核对分谱。');
          }
        }
        notes.add(
          ScoreNote(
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
        beat += d;
      }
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
    final result = MusicalScore(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title.isEmpty ? fallbackTitle : title,
      composer: composer ?? '导入分谱',
      keySignature: key ?? '未标调号',
      tempoBpm: bpm,
      measures: measures,
      teachingFocus: bpmList.toSet().length > 1
          ? '按开头速度练习，暂不自动变速'
          : '单声部练习，注意音准和节拍',
    );
    if (result.totalNotesCount == 0) {
      throw const FormatException('只有休止符，未找到可跟练的音符。');
    }
    return result;
  }

  static double _nativeDuration(XmlElement n, double measureLength) {
    final value = switch (n.getElement('durationType')?.innerText.trim()) {
      'measure' => measureLength,
      'whole' => 4.0,
      'half' => 2.0,
      'quarter' => 1.0,
      'eighth' => .5,
      '16th' => .25,
      '32nd' => .125,
      '64th' => .0625,
      _ => throw const FormatException('存在未支持的时值，请改用 MusicXML 分谱。'),
    };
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
