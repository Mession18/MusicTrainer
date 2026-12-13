import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_import.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

// The piano isn't playable as a monophonic line. Its global markings still
// belong to both cello parts. Staff IDs deliberately differ from list indices.
const _native = '''<museScore version="4.0"><Score>
  <metaTag name="workTitle">对答</metaTag><metaTag name="composer">练习室</metaTag>
  <Part><Staff id="3"/><trackName>钢琴</trackName></Part>
  <Part><Staff id="7"/><Instrument><longName>大提琴 I</longName></Instrument></Part>
  <Part><Staff id="8"/><trackName>大提琴 II</trackName></Part>
  <Staff id="3">
    <Measure><voice>
      <TimeSig><sigN>3</sigN><sigD>4</sigD></TimeSig>
      <Tempo><tempo>1.6</tempo></Tempo>
      <Chord><durationType>half</durationType><dots>1</dots>
        <Note><pitch>60</pitch></Note><Note><pitch>64</pitch></Note>
      </Chord>
    </voice></Measure>
    <Measure><voice><Rest><durationType>measure</durationType></Rest></voice></Measure>
  </Staff>
  <Staff id="7">
    <Measure><voice>
      <Chord><durationType>half</durationType><dots>1</dots>
        <Note><pitch>50</pitch><tpc>16</tpc>
          <Spanner type="Tie"><next><location><measures>1</measures></location></next></Spanner>
        </Note>
      </Chord>
    </voice></Measure>
    <Measure><voice>
      <Chord><durationType>quarter</durationType>
        <Note><pitch>50</pitch><Spanner type="Tie"><prev><location><measures>-1</measures></location></prev></Spanner></Note>
      </Chord>
      <Chord><durationType>half</durationType><Note><pitch>50</pitch></Note></Chord>
    </voice></Measure>
  </Staff>
  <Staff id="8">
    <Measure><voice><Chord><durationType>half</durationType><dots>1</dots><Note><pitch>43</pitch></Note></Chord></voice></Measure>
    <Measure><voice><Rest><durationType>measure</durationType></Rest></voice></Measure>
  </Staff>
</Score></museScore>''';

const _tempo = '<sound tempo="96"/>';
const _xml =
    '''<score-partwise version="4.0">
  <work><work-title>对答</work-title></work>
  <identification><creator type="composer">练习室</creator></identification>
  <part-list>
    <score-part id="keys"><part-name>钢琴</part-name></score-part>
    <score-part id="lead"><part-name>大提琴 I</part-name></score-part>
    <score-part id="bass"><part-name>大提琴 II</part-name></score-part>
  </part-list>
  <part id="keys">
    <measure number="1">
      <attributes><divisions>1</divisions><time><beats>3</beats><beat-type>4</beat-type></time></attributes>
      <direction>$_tempo</direction>
      <note><pitch><step>C</step><octave>4</octave></pitch><duration>3</duration></note>
      <note><chord/><pitch><step>E</step><octave>4</octave></pitch><duration>3</duration></note>
    </measure>
    <measure number="2"><note><rest/><duration>3</duration></note></measure>
  </part>
  <part id="lead">
    <measure number="1">
      <attributes><divisions>4</divisions></attributes>
      <note><pitch><step>D</step><octave>3</octave></pitch><duration>12</duration><tie type="start"/></note>
    </measure>
    <measure number="2">
      <note><pitch><step>D</step><octave>3</octave></pitch><duration>4</duration><tie type="stop"/></note>
      <note><pitch><step>D</step><octave>3</octave></pitch><duration>8</duration></note>
    </measure>
  </part>
  <part id="bass">
    <measure number="1"><attributes><divisions>1</divisions></attributes>
      <note><pitch><step>G</step><octave>2</octave></pitch><duration>3</duration></note>
    </measure>
    <measure number="2"><note><rest/><duration>3</duration></note></measure>
  </part>
</score-partwise>''';

const _single = '''<score-partwise version="3.1">
  <work><work-title>长弓</work-title></work>
  <part id="solo"><measure number="1">
    <note><pitch><step>A</step><octave>3</octave></pitch><duration>4</duration></note>
  </measure></part>
</score-partwise>''';

Uint8List _compressed(String xml, String extension) {
  final root = 'scores/full.$extension';
  final archive = Archive()
    ..addFile(ArchiveFile.string('preview.$extension', '<not-a-score/>'))
    ..addFile(
      ArchiveFile.string('score_style.mss', '<museScore><Style/></museScore>'),
    )
    ..addFile(
      ArchiveFile.string(
        'META-INF/container.xml',
        '<container><rootfiles><rootfile full-path="score_style.mss"/><rootfile full-path="$root"/></rootfiles></container>',
      ),
    )
    ..addFile(ArchiveFile.string(root, xml));
  return ZipEncoder().encodeBytes(archive);
}

PracticeRecord _pass(String scoreId) => PracticeRecord(
  id: 'pass',
  scoreId: scoreId,
  scoreTitle: '对答',
  timestamp: DateTime.utc(2026, 12, 1),
  durationSeconds: 12,
  totalNotes: 3,
  inTuneNotes: 2,
  accuracy: 67,
  stageLevel: '我的导入',
  rhythmScore: 50,
  stabilityScore: 93,
  gapCount: 0,
  rangeStart: 0,
  rangeEnd: 2,
  tempoBpm: 96,
);

void main() {
  for (final (filename, bytes) in [
    ('合奏.mscx', utf8.encode(_native)),
    ('合奏.MSCZ', _compressed(_native, 'mscx')),
    ('合奏.musicxml', utf8.encode(_xml)),
    ('合奏.MXL', _compressed(_xml, 'musicxml')),
  ]) {
    test(
      '$filename previews the right staff and preserves shared markings',
      () async {
        final source = await ScoreImport.read(bytes, filename);
        final parts = source.parts;
        expect(parts, hasLength(3));
        expect(parts[0].label, contains('钢琴'));
        expect(parts[0].score, isNull);
        expect(parts[0].error, contains('和弦'));
        expect(() => source.idFor(parts[0]), throwsFormatException);
        expect(() => source.select(null), throwsFormatException);
        expect(() => source.select('missing'), throwsFormatException);
        expect(parts[1].label, endsWith('大提琴 I'));
        expect(parts[2].label, endsWith('大提琴 II'));
        expect(source.idFor(parts[1]), isNot(source.idFor(parts[2])));
        final melody = source.select(parts[1].key).score!;
        expect(melody.title, '对答');
        expect(melody.composer, contains('练习室'));
        expect(melody.composer, contains('大提琴 I'));
        expect(melody.tempoBpm, 96);
        expect(melody.measures.map((m) => m.durationBeats), [3, 3]);
        expect(melody.allNotes.map((n) => n.displayName), ['D3', 'D3', 'D3']);
        expect(melody.allNotes.map((n) => n.startBeat), [0, 3, 4]);
        expect(melody.allNotes.map((n) => n.durationBeats), [3, 1, 2]);
        expect(melody.allNotes.map((n) => n.tiedFromPrevious), [
          false,
          true,
          false,
        ]);
        final bass = source.select(parts[2].key).score!;
        expect(bass.allNotes.first.midi, 43);
        expect(bass.allNotes.last.isRest, isTrue);
        expect(bass.allNotes.last.durationBeats, 3);
        expect(bass.tempoBpm, 96);
      },
    );
  }

  test(
    'an independent second voice disables only its own MuseScore staff',
    () async {
      final twoVoices = _native
          .replaceFirst('<Note><pitch>64</pitch></Note>', '')
          .replaceFirst(
            '</voice>',
            '</voice><voice><Rest><durationType>measure</durationType></Rest></voice>',
          );
      final source = await ScoreImport.read(
        utf8.encode(twoVoices),
        'voices.mscx',
      );
      expect(source.parts.first.error, contains('声部'));
      expect(source.parts[1].score!.tempoBpm, 96);
      expect(source.parts[2].score!.totalNotesCount, 1);
    },
  );

  test(
    'MusicXML converts dotted metronome beats and prefers playback tempo',
    () async {
      const mark = '''<direction-type><metronome>
      <beat-unit>quarter</beat-unit><beat-unit-dot/><per-minute>72</per-minute>
    </metronome></direction-type>''';
      final plain = mark.replaceFirst('<beat-unit-dot/>', '');
      for (final (direction, bpm) in [
        (mark, 108),
        ('$mark$_tempo', 96),
        (plain, 72),
        (plain.replaceFirst('quarter', 'half'), 144),
        (plain.replaceFirst('quarter', 'eighth'), 36),
        (plain.replaceFirst('quarter', '16th'), 18),
        (plain.replaceFirst('quarter', 'whole'), 288),
      ]) {
        final bytes = utf8.encode(_xml.replaceFirst(_tempo, direction));
        final source = await ScoreImport.read(bytes, 'metronome.xml');
        expect(source.parts[1].score!.tempoBpm, bpm);
        expect(source.parts[1].notice, isNull);
      }
    },
  );

  test(
    'large file keeps unsupported staves separate from its one playable line',
    () async {
      final bytes = utf8.encode(
        _xml
            .replaceFirst('<octave>2</octave>', '<octave>0</octave>')
            .padRight(17000),
      );
      final source = await ScoreImport.read(bytes, 'ensemble.musicxml');
      expect(source.parts.last.error, isNotNull);
      expect(source.select(null), same(source.parts[1]));
      final renamed = await ScoreImport.read(bytes, 'copy.xml');
      expect(
        source.idFor(source.select(null)),
        renamed.idFor(renamed.select(null)),
      );
      expect(() => source.idFor(renamed.select(null)), throwsFormatException);
    },
  );

  test(
    'zero rhythm and stability scores and a positive gap count survive JSON',
    () {
      final json = _pass('imported').toJson()
        ..['rhythmScore'] = 0
        ..['stabilityScore'] = 0
        ..['gapCount'] = 2;
      final record = PracticeRecord.fromJson(json);
      expect(
        (record.rhythmScore, record.stabilityScore, record.gapCount),
        (0, 0, 2),
      );
      expect(record.toJson(), json);
    },
  );

  test(
    'malformed files and scores without a playable line are rejected',
    () async {
      for (final (name, bytes) in [
        ('empty.mscx', Uint8List(0)),
        ('large.mxl', Uint8List(ScoreImport.maxBytes + 1)),
        ('notes.pdf', utf8.encode(_single)),
        ('broken.mscz', utf8.encode('not a ZIP')),
        (
          'broken.mxl',
          ZipEncoder().encodeBytes(
            Archive()..addFile(ArchiveFile.string('cover.png', 'none')),
          ),
        ),
        ('broken.xml', utf8.encode('<score-partwise>')),
        ('other.xml', utf8.encode('<score-timewise/>')),
        (
          'silent.xml',
          utf8.encode(
            _single.replaceFirst(
              '<pitch><step>A</step><octave>3</octave></pitch>',
              '<rest/>',
            ),
          ),
        ),
        (
          'tempo.xml',
          utf8.encode(_xml.replaceFirst(_tempo, '<sound tempo="NaN"/>')),
        ),
      ]) {
        await expectLater(
          ScoreImport.read(bytes, name),
          throwsFormatException,
          reason: name,
        );
      }
    },
  );

  group('persisted imports', () {
    late Directory dir;
    Future<PracticeHistoryManager> open() async {
      final history = PracticeHistoryManager.inDirectory(dir);
      await history.initialize();
      return history;
    }

    File file(String name) => File('${dir.path}/$name');

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('score-parts-');
    });
    tearDown(() => dir.delete(recursive: true));

    test(
      'content and selected staff, not filename, identify a saved part',
      () async {
        final bytes = _compressed(_native, 'mscx');
        final source = await ScoreImport.read(bytes, 'first.mscz');
        final h = await open();
        final first = source.parts[1], second = source.parts[2];
        await expectLater(
          h.importScore(bytes, 'ambiguous.mscz'),
          throwsFormatException,
        );
        await expectLater(
          h.addImport(source, source.parts[0]),
          throwsFormatException,
        );
        expect(h.importedScores, isEmpty);
        final a = await h.addImport(source, first);
        final b = await h.importScore(
          bytes,
          'second.mscz',
          partKey: second.key,
        );
        expect(a.id, source.idFor(first));
        expect(b.id, source.idFor(second));
        expect(
          await h.importScore(bytes, 'renamed.mscz', partKey: first.key),
          same(a),
        );
        expect(h.importedScores, hasLength(2));
        final reopened = await open();
        expect(reopened.storageWarning, isNull);
        expect(
          reopened.importedScores.map((s) => s.id),
          unorderedEquals([a.id, b.id]),
        );
        expect(reopened.findScore(a.id)!.allNotes[1].tiedFromPrevious, isTrue);
        expect(reopened.findScore(b.id)!.allNotes.first.midi, 43);
        expect((await reopened.addImport(source, second)).id, b.id);
        expect(reopened.importedScores, hasLength(2));
      },
    );

    test(
      'removing one part retains history, links and the original file',
      () async {
        final bytes = _compressed(_xml, 'musicxml');
        final original = file('original.mxl');
        await original.writeAsBytes(bytes);
        final source = await ScoreImport.read(bytes, 'original.mxl');
        final h = await open();
        final a = await h.addImport(source, source.parts[1]);
        final b = await h.addImport(source, source.parts[2]);
        h.linkStudy('lesson', a.id);
        h.addRecord(_pass(a.id));
        await h.pendingWrites;
        await h.removeImport(a.id);
        expect(h.findScore(a.id), isNull);
        expect(h.records.single.scoreId, a.id);
        final reopened = await open();
        expect(reopened.storageWarning, isNull);
        expect(reopened.linkedScore('lesson'), isNull);
        expect(reopened.importedScores.single.id, b.id);
        final record = reopened.records.single;
        expect(
          (record.rhythmScore, record.stabilityScore, record.gapCount),
          (50, 93, 0),
        );
        expect(record.toJson(), _pass(a.id).toJson());
        expect(await original.readAsBytes(), bytes);
        final restored = await reopened.importScore(
          bytes,
          'new.mxl',
          partKey: source.parts[1].key,
        );
        expect(restored.id, record.scoreId);
        expect(reopened.linkedScore('lesson'), same(restored));
        expect(reopened.records, hasLength(1));
      },
    );

    test(
      'a pre-part single-line archive retains its byte-derived ID and references',
      () async {
        final bytes = utf8.encode(_single);
        final id = 'import_${sha256.convert(bytes)}';
        await file('$id.score').writeAsString(
          jsonEncode({
            'name': 'legacy.musicxml',
            'content': base64Encode(bytes),
          }),
        );
        await file('studies.json').writeAsString(
          jsonEncode({
            'links': {'old': id},
            'done': ['old'],
          }),
        );
        final older = _pass(id).toJson()
          ..remove('rhythmScore')
          ..remove('stabilityScore')
          ..remove('gapCount');
        await file('history.json').writeAsString(jsonEncode([older]));
        final h = await open();
        expect(h.storageWarning, isNull);
        expect(h.linkedScore('old')?.title, '长弓');
        expect(h.reviewed('old'), isTrue);
        final record = h.records.single;
        expect(record.scoreId, id);
        expect(
          (record.rhythmScore, record.stabilityScore, record.gapCount),
          (null, null, null),
        );
        expect((await h.importScore(bytes, 'renamed.xml')).id, id);
        expect(h.importedScores.single.allNotes.single.midi, 57);
      },
    );

    test(
      'a corrupt or mislabelled part cannot silently replace another',
      () async {
        final source = await ScoreImport.read(utf8.encode(_xml), 'parts.xml');
        final h = await open();
        final a = await h.addImport(source, source.parts[1]);
        final b = await h.addImport(source, source.parts[2]);
        await file(
          '${a.id}.score',
        ).writeAsString(await file('${b.id}.score').readAsString());
        await file('broken.score').writeAsString('invalid file');
        final reopened = await open();
        expect(reopened.storageWarning, isNotNull);
        expect(reopened.findScore(a.id), isNull);
        expect(reopened.importedScores.single.id, b.id);
        expect((await reopened.addImport(source, source.parts[1])).id, a.id);
        expect(reopened.findScore(a.id)!.allNotes.first.midi, 50);
      },
    );
  });
}
