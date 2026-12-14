import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:cello_practice/core/score/musescore_parser.dart';
import 'package:cello_practice/core/score/piano_arrangement.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_import.dart';
import 'package:flutter_test/flutter_test.dart';

const _ratio = '''<time-modification><actual-notes>3</actual-notes>
  <normal-notes>2</normal-notes><normal-type>eighth</normal-type></time-modification>''';
const _pitch = '<pitch><step>D</step><octave>3</octave></pitch>';
const _triplet = '''<duration>1</duration><type>eighth</type>$_ratio''';
const _three =
    '''<note>$_pitch$_triplet<notations><tuplet type="start"/></notations></note>
  <note><rest/>$_triplet</note>
  <note>$_pitch$_triplet<notations><tuplet type="stop"/></notations></note>''';
const _keyboard =
    '''<measure number="1">
    <attributes><divisions>4</divisions><staves>2</staves></attributes>
    <direction><sound dynamics="50"/></direction>
    <note><pitch><step>C</step><octave>4</octave></pitch>
      <duration>8</duration><voice>1</voice><staff>1</staff></note>
    <note dynamics="100"><chord/><pitch><step>E</step><octave>4</octave></pitch>
      <duration>4</duration><voice>1</voice><staff>1</staff></note>
    <direction><direction-type><dynamics><ff/></dynamics></direction-type></direction>
    <note><pitch><step>D</step><octave>4</octave></pitch><duration>8</duration>
      <tie type="start"/><voice>1</voice><staff>1</staff></note>
    <backup><duration>16</duration></backup>
    <forward><duration>4</duration></forward>
    <note><pitch><step>C</step><octave>2</octave></pitch><duration>12</duration>
      <voice>5</voice><staff>2</staff></note>
  </measure>
  <measure number="2">
    <attributes><divisions>3</divisions></attributes>
    <note><pitch><step>D</step><octave>4</octave></pitch><duration>3</duration>
      <voice>1</voice><staff>1</staff><notations><tied type="stop"/></notations></note>
    <note><pitch><step>D</step><octave>4</octave></pitch><duration>9</duration>
      <voice>1</voice><staff>1</staff></note>
    <backup><duration>12</duration></backup>
    <note><rest/><duration>9</duration><voice>5</voice><staff>2</staff></note>
    $_three
  </measure>''';
const _xml =
    '''<score-partwise version="4.0">
  <part-list>
    <score-part id="lead"><part-name>大提琴</part-name></score-part>
    <score-part id="p"><part-name>Piano</part-name></score-part>
    <score-part id="other"><part-name>Violin</part-name></score-part>
  </part-list>
  <part id="lead">
    <measure number="1"><attributes><divisions>3</divisions>
      <time><beats>4</beats><beat-type>4</beat-type></time></attributes>
      $_three<note>$_pitch<duration>9</duration></note></measure>
    <measure number="2"><note>$_pitch<duration>12</duration></note></measure>
  </part>
  <part id="p">$_keyboard</part>
  <part id="other">
    <measure number="1"><note>$_pitch<duration>4</duration></note></measure>
    <measure number="2"><note>$_pitch<duration>4</duration></note></measure>
  </part>
</score-partwise>''';

const _msStart =
    '<Tuplet><normalNotes>2</normalNotes><actualNotes>3</actualNotes><baseNote>quarter</baseNote></Tuplet>';
const _msNote =
    '<Chord><durationType>quarter</durationType><Note><pitch>50</pitch></Note></Chord>';
const _msGroup = '$_msStart$_msNote$_msNote$_msNote<endTuplet/>';
const _native =
    '''<museScore version="4.50"><Score>
  <Part><Staff id="17"/><trackName>Violoncello</trackName></Part>
  <Part><Staff id="12"/><Staff id="45"/><trackName>伴奏</trackName>
    <Instrument id="piano"><instrumentId>keyboard.piano</instrumentId></Instrument></Part>
  <Staff id="17">
    <Measure len="1/4"><voice>$_msNote</voice></Measure>
    <Measure><voice>$_msGroup<Rest><durationType>half</durationType></Rest></voice></Measure>
  </Staff>
  <Staff id="12">
    <Measure len="1/4"><voice><Dynamic><subtype>p</subtype></Dynamic>
      <Chord><durationType>quarter</durationType>
        <Note><pitch>60</pitch><Spanner type="Tie"><next><location><measures>1</measures></location></next></Spanner></Note>
        <Note><pitch>64</pitch><veloType>user</veloType><velocity>101</velocity></Note>
      </Chord></voice>
    </Measure>
    <Measure>
      <voice><Chord><durationType>half</durationType>
        <Note><pitch>60</pitch><Spanner type="Tie"><prev><location><measures>-1</measures></location></prev></Spanner></Note>
      </Chord>$_msGroup</voice>
      <voice><location><fractions>1/4</fractions></location>
        <Chord><durationType>half</durationType><Note><pitch>72</pitch></Note></Chord></voice>
    </Measure>
  </Staff>
  <Staff id="45">
    <Measure len="1/4"><voice><Rest><durationType>measure</durationType></Rest></voice></Measure>
    <Measure><voice><Dynamic><velocity>92</velocity></Dynamic>
      <Chord><durationType>whole</durationType><Note><pitch>30</pitch></Note></Chord></voice></Measure>
  </Staff>
</Score></museScore>''';

void main() {
  test('Legacy MSCX remains playable with stale measure length hints', () async {
    for (final hint in ['1/8', '5/4', '', '4/0']) {
      final xml =
          '''<Score><Staff><Measure len="$hint"><voice>$_msNote</voice></Measure>
        <Measure><voice>$_msNote</voice></Measure></Staff></Score>''';
      final part = (await ScoreImport.read(
        utf8.encode(xml),
        'old.mscx',
      )).select('');
      expect(part.score!.allNotes.map((n) => n.startBeat), [0, 1]);
    }
    final pickup = '''<Score><Staff><Measure len="1/8"><voice>
      <Rest><durationType>measure</durationType></Rest></voice></Measure>
      <Measure><voice>$_msNote</voice></Measure></Staff></Score>''';
    final score = (await ScoreImport.read(
      utf8.encode(pickup),
      'pickup.mscx',
    )).select('').score!;
    expect(score.measures.last.startBeat, .5);
  });

  test(
    'Alternating meters reuse matching backing only, including cached failures',
    () async {
      String staff(String id, int beats) =>
          '''<part id="$id"><measure><attributes><time><beats>$beats</beats>
        <beat-type>$beats</beat-type></time></attributes>
        <note>$_pitch<duration>4</duration></note></measure></part>''';
      final xml =
          '''<score-partwise>
      <part-list><score-part id="p"><part-name>Piano</part-name></score-part></part-list>
      ${staff('a', 4)}${staff('b', 2)}${staff('c', 4)}${staff('d', 2)}${staff('p', 4)}
      </score-partwise>''';
      final parts = (await ScoreImport.read(
        utf8.encode(xml),
        'meters.xml',
      )).parts;
      expect(parts[1].notice, contains('拍号不符'));
      expect(parts[3].score!.pianoSources.available, isEmpty);
      expect(
        parts[2].score!.pianoSources.keyboard.single,
        same(parts[0].score!.pianoSources.keyboard.single),
      );
    },
  );

  test('Very different timelines bound extra work without dropping a melody', () {
    final staves = [
      for (var i = 0; i < 120; i++)
        '<part id="s$i"><measure><note>$_pitch<duration>${2 + i / 120}</duration></note></measure></part>',
    ].join();
    final keys = '''<part id="p"><measure>${'<print/>' * 13000}
      <note>$_pitch<duration>1</duration></note></measure></part>''';
    final xml = '''<score-partwise>
      <part-list><score-part id="p"><part-name>Piano</part-name></score-part></part-list>
      $staves$keys</score-partwise>''';
    final parts = MuseScoreParser.parseParts(utf8.encode(xml), 'large.xml');
    expect(parts, hasLength(121));
    expect(parts.every((p) => p.score != null), isTrue);
    expect(parts.first.score!.pianoSources.keyboard, hasLength(1));
    expect(parts[119].notice, contains('未用作钢琴伴奏'));
    expect(parts[119].score!.pianoSources.available, isEmpty);
  });

  test(
    'MusicXML aligns hands, chord durations, dynamics, ties, rests and divisions',
    () async {
      final source = await ScoreImport.read(
        utf8.encode(_xml),
        'ensemble.musicxml',
      );
      final part = source.select('staff-0');
      expect(part.notice, isNull);
      final score = part.score!;
      expect(score.allNotes.map((n) => n.tripletIndex), [0, 1, 2, null, null]);
      expect(score.allNotes[1].isRest, isTrue);
      expect(score.allNotes[1].writtenBeats, .5);
      expect(score.allNotes[2].startBeat, closeTo(2 / 3, 1e-8));
      expect(score.measures.last.startBeat, 4);
      final arrangement = PianoArrangement(score);
      final notes = arrangement.notes(PianoStyle.original);
      expect(arrangement.tracks.single.key, 'staff-1');
      expect(notes.map((n) => n.midi), [60, 64, 36, 62, 62, 50, 50]);
      expect(notes.map((n) => n.startBeat), [
        0,
        0,
        1,
        2,
        5,
        7,
        closeTo(7 + 2 / 3, 1e-8),
      ]);
      expect(notes.map((n) => n.durationBeats), [2, 1, 3, 3, 3, 1 / 3, 1 / 3]);
      expect(notes[0].velocity, closeTo(45 / 127, 1e-8));
      expect(notes[1].velocity, closeTo(90 / 127, 1e-8));
      expect(notes[2].velocity, notes.first.velocity);
      expect(notes[3].velocity, greaterThan(notes[2].velocity));
      expect(source.parts[1].score, isNull);
      expect(
        source.parts.last.score!.pianoSources.keyboard.single,
        same(arrangement.tracks.single),
      );
    },
  );

  test(
    'MSCZ keeps two piano staves, independent voices, a pickup and bar-line ties',
    () async {
      final zip = Archive()..addFile(ArchiveFile.string('score.mscx', _native));
      final bytes = ZipEncoder().encodeBytes(zip);
      final source = await ScoreImport.read(bytes, '合奏.mscz');
      final melody = source.select('staff-0');
      expect(melody.notice, isNull);
      final score = melody.score!;
      expect(score.measures.first.isPickup, isTrue);
      expect(score.measures.last.startBeat, 1);
      expect(score.allNotes.map((n) => n.tripletIndex), [null, 0, 1, 2, null]);
      expect(score.allNotes[2].durationBeats, 2 / 3);
      expect(score.allNotes[2].writtenBeats, 1);
      final tracks = PianoArrangement(score);
      expect(tracks.keyboards.map((t) => t.key), ['staff-1', 'staff-2']);
      final right = tracks.notes(PianoStyle.original, 'staff-1');
      expect(right.map((n) => n.midi), [60, 64, 72, 50, 50, 50]);
      expect(right.first.durationBeats, 3);
      expect(right.first.velocity, lessThan(.6));
      expect(right[1].velocity, closeTo(101 / 127, 1e-8));
      expect(right[2].startBeat, 2);
      expect(right[3].startBeat, 3);
      final bass = tracks.notes(PianoStyle.original, 'staff-2').single;
      expect((bass.midi, bass.startBeat, bass.durationBeats), (30, 1, 4));
      expect(bass.velocity, closeTo(92 / 127, 1e-8));
      expect(tracks.notes(PianoStyle.original), hasLength(7));
      final dir = await Directory.systemTemp.createTemp();
      addTearDown(() => dir.delete(recursive: true));
      final history = PracticeHistoryManager.inDirectory(dir);
      final saved = await history.addImport(source, melody);
      final reopened = PracticeHistoryManager.inDirectory(dir);
      await reopened.initialize();
      final restored = reopened.findScore(saved.id)!;
      expect(restored.allNotes[2].tripletIndex, 1);
      expect(restored.pianoSources.keyboard, hasLength(2));
    },
  );

  test(
    'An unusable backing is reported without suppressing the playable melody',
    () async {
      for (final broken in [
        _keyboard.replaceFirst('<backup><duration>16', '<backup><duration>17'),
        _keyboard.replaceFirst('<note>', '<note><grace/>'),
        _keyboard.replaceFirst(
          '<staves>2</staves>',
          '<time><beats>3</beats><beat-type>4</beat-type></time>',
        ),
        _keyboard.replaceFirst(
          '<duration>4</duration>',
          '<duration>10</duration>',
        ),
        _keyboard.replaceFirst('<actual-notes>3', '<actual-notes>5'),
        '<measure/>',
      ]) {
        final result = await ScoreImport.read(
          utf8.encode(_xml.replaceFirst(_keyboard, broken)),
          'p.xml',
        );
        final lead = result.select('staff-0');
        expect(lead.score!.pianoSources.available, isEmpty);
        expect(lead.notice, contains('未用作钢琴伴奏'));
        expect(lead.score!.allNotes.first.tripletIndex, 0);
      }
      final ms = await ScoreImport.read(
        utf8.encode(_native.replaceFirst('<fractions>1/4', '<fractions>8/4')),
        'bad.mscx',
      );
      final lead = ms.select('staff-0');
      expect(lead.notice, contains('第 2 小节'));
      expect(lead.score!.pianoSources.keyboard.single.key, 'staff-2');
    },
  );

  test(
    'Only identified keyboards are offered and a selected line never accompanies itself',
    () async {
      const keys =
          '<measure><note>$_pitch<duration>4</duration></note></measure>';
      for (final description in [
        '<part-name>钢琴</part-name>',
        '<part-name>伴奏</part-name><score-instrument><instrument-sound>keyboard.piano.grand</instrument-sound></score-instrument>',
        '<midi-instrument><midi-program>1</midi-program></midi-instrument>',
      ]) {
        final xml = _xml
            .replaceFirst(_keyboard, '$keys$keys')
            .replaceFirst('<part-name>Piano</part-name>', description);
        final file = await ScoreImport.read(utf8.encode(xml), 'e.xml');
        expect(file.select('staff-1').score!.pianoSources.available, isEmpty);
        expect(
          file.select('staff-0').score!.pianoSources.available.single.key,
          'staff-1',
        );
      }
      for (final description in [
        '<part-name>Violin</part-name>',
        '<part-name>Flute</part-name><midi-instrument><midi-program>1</midi-program></midi-instrument>',
        '<part-name>Piano Accordion</part-name>',
        '<instrument-sound>accordion.piano</instrument-sound>',
      ]) {
        final other = _xml.replaceFirst(
          '<part-name>Piano</part-name>',
          description,
        );
        final file = await ScoreImport.read(utf8.encode(other), 'other.xml');
        expect(file.select('staff-0').score!.pianoSources.available, isEmpty);
      }
      final file = await ScoreImport.read(
        utf8.encode(
          _native.replaceFirst(
            'Instrument id="piano"',
            'Instrument id="custom-12"',
          ),
        ),
        'custom.mscx',
      );
      expect(file.select('staff-0').score!.pianoSources.keyboard, hasLength(2));
    },
  );

  test(
    'Unsupported, nested, mismatched and incomplete tuplets fail explicitly',
    () {
      final bad = [
        for (final group in [
          _msGroup.replaceFirst('actualNotes>3', 'actualNotes>5'),
          _msGroup.replaceFirst(_msNote, ''),
          _msGroup.replaceFirst(_msNote, '$_msStart$_msNote'),
          _msGroup.replaceFirst('durationType>quarter', 'durationType>eighth'),
          _msGroup.replaceFirst('<endTuplet/>', ''),
        ])
          '<Score><Staff><Measure><voice>$group</voice></Measure></Staff></Score>',
        for (final group in [
          _three.replaceFirst(_ratio, ''),
          _three.replaceFirst('actual-notes>3', 'actual-notes>5'),
          _three.replaceFirst('type>eighth', 'type>quarter'),
          _three.replaceFirst('<tuplet type="stop"/>', ''),
          _three.replaceFirst(
            '<tuplet type="start"/>',
            '<tuplet type="start"/><tuplet type="start" number="2"/>',
          ),
        ])
          '<score-partwise><part><measure><attributes><divisions>3</divisions></attributes>$group</measure></part></score-partwise>',
      ];
      for (final xml in bad) {
        String? error;
        final result = MuseScoreParser.parseMusicXmlString(
          xml,
          'bad',
          onError: (message) => error = message,
        );
        expect(result, isNull, reason: xml);
        expect(error, contains('三连音'), reason: xml);
      }
    },
  );
}
