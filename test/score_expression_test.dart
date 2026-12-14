import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/score/midi_parser.dart';
import 'package:cello_practice/core/score/musescore_parser.dart';
import 'package:cello_practice/core/score/note_evidence.dart';
import 'package:cello_practice/core/score/practice_diagnostic_engine.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_import.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';

String _note({
  String step = 'D',
  int octave = 3,
  String mark = '',
  int beats = 1,
  String tie = '',
  String attributes = '',
}) =>
    '<note $attributes><pitch><step>$step</step><octave>$octave</octave></pitch>'
    '<duration>$beats</duration>$tie<voice>1</voice><notations>$mark</notations></note>';
String _direction(String content, {String more = ''}) =>
    '<direction><direction-type>$content</direction-type>$more</direction>';
String _level(String mark) => _direction('<dynamics><$mark/></dynamics>');
String _wedge(String type) => _direction('<wedge type="$type" number="2"/>');
String _xml(String content) =>
    '<score-partwise><part><measure>$content</measure></part></score-partwise>';
MusicalScore _read(String content) =>
    MuseScoreParser.parseMusicXmlString(_xml(content), 'temp')!;
const _begin = '<slur type="start" number="3"/>';
const _end = '<slur type="stop" number="3"/>';
const _dot = '<articulations><staccato/></articulations>';
final _bank = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());
Int16List _render(
  MusicalScore score, {
  bool natural = true,
  int start = 0,
  int? end,
}) {
  final bytes = BytesBuilder();
  ScoreWave(
    score: score,
    tempoBpm: 60,
    cello: _bank,
    includeMelody: true,
    includeMetronome: false,
    expressive: natural,
    startIndex: start,
    endIndex: end,
    loop: true,
  ).chunks().forEach(bytes.add);
  return Int16List.sublistView(bytes.takeBytes(), 44);
}

double _rms(Int16List pcm, double at) {
  final start = (at * scoreSampleRate).round();
  final window = pcm.getRange(start, start + 3300);
  return math.sqrt(
    window.fold<double>(0, (sum, s) => sum + s * s) / window.length,
  );
}

void main() {
  test(
    'preserve printed dynamics across bars and reload without changing the pitches',
    () async {
      final content = _xml(
        '${_level("p")}${_wedge("crescendo")}${_note(mark: _begin)}${_note()}'
        '</measure><measure>${_note(step: "F", mark: _end)}${_wedge("stop")}${_level("ff")}${_note(mark: _dot)}',
      );
      final dir = await Directory.systemTemp.createTemp('score-marks-');
      addTearDown(() => dir.delete(recursive: true));
      final history = PracticeHistoryManager.inDirectory(dir);
      final score = await history.importScore(
        utf8.encode(content),
        'song.musicxml',
      );
      final after = PracticeHistoryManager.inDirectory(dir);
      await after.initialize();
      for (final s in [score, after.importedScores.single]) {
        final marks = s.allNotes.map((n) => n.expression).toList();
        expect(s.hasExpression, isTrue);
        expect(s.allNotes.map((n) => n.midi), [50, 50, 53, 50]);
        expect(s.allNotes[1].tiedFromPrevious, isFalse);
        expect(marks.map((n) => n.slurToNext), [true, true, false, false]);
        expect(marks.map((n) => n.slurFromPrevious), [
          false,
          true,
          true,
          false,
        ]);
        expect(marks.map((n) => n.hairpin), [1, 1, 1, 0]);
        expect(marks.map((n) => n.dynamicMark), ['p', null, null, 'ff']);
        expect(marks.last.staccato, isTrue);
        expect(marks[1].levels.first.gain, marks.first.levels.last.gain);
        expect(marks[2].levels.last.gain, marks.last.levels.first.gain);
        expect(
          marks[1].attackVelocity(1),
          lessThan(marks[2].attackVelocity(2)),
        );
      }
    },
  );

  test(
    'hairpin spans one tied sound; excerpt starts at the written level, steady playback ignores all markings',
    () {
      String part(String from, String to, String type) =>
          '${_level(from)}${_wedge(type)}'
          '${_note(beats: 2, tie: '<tie type="start"/>')}</measure><measure>'
          '${_note(beats: 2, tie: '<tie type="stop"/>')}${_wedge("stop")}${_level(to)}';
      final up = _read(part('pp', 'ff', 'crescendo'));
      final down = _read(part('ff', 'pp', 'diminuendo'));
      expect(down.allNotes.last.expression.hairpin, -1);
      final ascending = _render(up), falling = _render(down);
      expect(ascending, hasLength(4 * scoreSampleRate));
      expect(_rms(ascending, .28), lessThan(.7 * _rms(falling, .28)));
      expect(_rms(ascending, 3.5), greaterThan(1.5 * _rms(falling, 3.5)));
      expect(_rms(ascending, 1.94), greaterThan(100));
      expect(
        _rms(_render(up, start: 1), 1.4),
        greaterThan(1.4 * _rms(_render(down, start: 1), 1.4)),
      );
      expect(
        listEquals(_render(up, natural: false), _render(down, natural: false)),
        isTrue,
      );
    },
  );

  test(
    'slur explicitly crosses a printed barline, but rests and dots interrupt it',
    () {
      final slur = _read(
        '${_note(mark: _begin)}</measure><measure>${_note(step: "F", mark: _end)}',
      );
      final plain = _read('${_note()}</measure><measure>${_note(step: "F")}');
      expect(listEquals(_render(slur), _render(plain)), isFalse);
      expect(
        listEquals(
          _render(slur, natural: false),
          _render(plain, natural: false),
        ),
        isTrue,
      );
      final cut = _read(
        '${_note(mark: _begin)}${_note(mark: _dot)}<note><rest/><duration>1</duration></note>${_note(mark: _end)}',
      );
      expect(cut.hasWrittenSlurs, isFalse);
      final pcm = _render(cut);
      expect(pcm, hasLength(4 * scoreSampleRate));
      expect(_rms(pcm, 1.77), 0);
      expect(_rms(pcm, 2.42), 0);
      expect(_rms(_render(cut, natural: false), 1.77), greaterThan(200));
    },
  );

  test(
    'piano decay keeps onset and pitch feedback without bow diagnostics',
    () async {
      final doc = _xml('${_note(beats: 2)}${_note(step: "F", beats: 2)}');
      final source = await ScoreImport.read(
        utf8.encode(doc),
        'keys.xml',
        instrument: Instrument.piano,
      );
      final score = source.select(null).score!;
      for (final (i, n) in score.allNotes.indexed) {
        final e = NoteEvidence();
        for (int f = 0; f < 86; f++) {
          final at = f - i * 24;
          e.add(
            n.midi,
            at >= 0 && at < 12 ? (i == 0 ? 0 : 38) : null,
            wait: false,
          );
        }
        e.finish(n, 2000, keyboard: true);
        expect(n.soundWindow!.stability, isNull);
        expect(n.timing!.short, isFalse);
      }
      final r = PracticeDiagnosticEngine.analyze(
        score,
        inTuneCount: 0,
        flatCount: 0,
        sharpCount: 0,
        missedCount: 0,
      );
      expect(r.inTuneCount, 1);
      expect(r.lateCount, 1);
      expect(r.rhythmSamples, 2);
      expect(r.shortCount, 0);
      expect(r.gapCount, isNull);
      expect(r.gapDetail, isNull);
      expect(r.stabilityScore, isNull);
      expect(r.transition, isNull);
      expect(r.focusTip, contains('黑白键'));
    },
  );

  test('staccato release is neither an unintended gap nor a short sustain', () {
    for (final dot in [true, false]) {
      final score = _read(
        '${_note(mark: dot ? _dot : "", beats: 2)}${_note(step: "F", beats: 2)}',
      );
      for (final (i, n) in score.allNotes.indexed) {
        final e = NoteEvidence();
        for (int f = 0; f < 86; f++) {
          e.add(n.midi, i == 0 && f >= 49 ? null : 0, wait: false);
        }
        e.finish(n, 2000);
      }
      final r = PracticeDiagnosticEngine.analyze(
        score,
        inTuneCount: 0,
        flatCount: 0,
        sharpCount: 0,
        missedCount: 0,
      );
      expect(r.inTuneCount, 2);
      expect(r.shortCount, dot ? 0 : 1);
      expect(r.gapCount, dot ? isNull : 1);
      expect(r.rhythmSamples, 2);
    }
  });

  test(
    'scope MusicXML playback dynamics to selected staff and voice, support offsets',
    () async {
      final first = _direction(
        '<dynamics><f/></dynamics>',
        more: '<sound dynamics="100"/>',
      );
      final hidden = _direction(
        '<dynamics><pp/></dynamics>',
        more: '<voice>2</voice>',
      );
      final otherStaff = _direction(
        '<dynamics><pp/></dynamics>',
        more: '<staff>2</staff>',
      );
      final doc =
          '<score-partwise><part><measure>$first$hidden$otherStaff'
          '<sound dynamics="50"><offset>1</offset></sound>'
          '${_note(beats: 2)}${_note(attributes: 'dynamics="75"')}</measure></part><part><measure>${_note()}</measure></part></score-partwise>';
      final parts = MuseScoreParser.parseParts(utf8.encode(doc), 'multi.xml');
      final e = parts.first.score!.allNotes.first.expression;
      expect(e.dynamicMark, 'f');
      expect(e.levels.last.beat, 1);
      expect(e.levels.map((p) => p.gain), [
        NoteExpression.velocityGain(90),
        NoteExpression.velocityGain(45),
      ]);
      expect(parts.first.score!.allNotes.last.expression.velocity, 68);
      expect(parts.last.score!.hasExpression, isFalse);
    },
  );

  test(
    'MuseScore dynamic, numbered spanners, detached bow and in-note offset',
    () {
      String chord(int pitch, [String other = '']) =>
          '<Chord><durationType>quarter</durationType>$other<Note><pitch>$pitch</pitch></Note></Chord>';
      final parsed = MuseScoreParser.parseMusicXmlString('''
      <museScore><Score><Staff><Measure><voice>
        <Dynamic><subtype>f</subtype><velocity>96</velocity></Dynamic>
        <Spanner type="HairPin"><HairPin><subtype>1</subtype></HairPin><next/></Spanner>
        ${chord(52, '<Spanner type="Slur"><Slur/><next/></Spanner>')}
        ${chord(50, '<Spanner type="Slur"><prev/></Spanner>')}
        <location><fractions>1/8</fractions></location>
        <Spanner type="HairPin"><prev/></Spanner>
        <Dynamic><subtype>p</subtype></Dynamic>
        <location><fractions>-1/8</fractions></location>
        ${chord(55, '<Articulation><subtype>articStaccatoAbove</subtype></Articulation>')}
        <Chord><durationType>quarter</durationType><Note><pitch>57</pitch><veloType>user</veloType><velocity>74</velocity></Note></Chord>
      </voice></Measure></Staff></Score></museScore>''', 'native')!;
      final marks = parsed.allNotes.map((n) => n.expression).toList();
      expect(marks.first.slurToNext, isTrue);
      expect(marks[1].slurFromPrevious, isTrue);
      expect(marks[2].staccato, isTrue);
      expect(marks[2].levels.last.beat, 2.5);
      expect(marks[2].levels.last.ramp, isTrue);
      expect(marks.first.levels.first.gain, NoteExpression.velocityGain(96));
      expect(
        marks.last.levels.first.gain,
        lessThan(marks[1].levels.first.gain),
      );
      expect(parsed.allNotes.last.startBeat, 3);
      expect(marks.last.velocity, 74);
    },
  );

  test(
    'orphan wedges, bad offsets and orphan slurs warn without affecting the rest of the score',
    () {
      final file = _xml(
        '${_wedge("crescendo")}<sound dynamics="99"><offset>NaN</offset></sound>${_note(mark: _begin)}${_note()}',
      );
      final item = MuseScoreParser.parseParts(
        utf8.encode(file),
        'bad.xml',
      ).single;
      expect(item.notice, contains('连弓'));
      expect(item.score!.hasExpression, isFalse);
    },
  );

  test('MIDI velocities follow the chosen melody and transposed octave', () {
    final bytes = Uint8List.fromList([
      ...ascii.encode('MThd'),
      0,
      0,
      0,
      6,
      0,
      0,
      0,
      1,
      0,
      100,
      ...ascii.encode('MTrk'),
      0,
      0,
      0,
      28,
      for (final v in [24, 65, 116]) ...[0, 0x90, 43, v, 100, 0x80, 43, 0],
      0,
      0xff,
      47,
      0,
    ]);
    final s = MidiParser.parse(
      bytes,
      'v.mid',
      minMidi: 55,
      maxMidi: 90,
      defaultClef: ScoreClef.treble,
    ).single.score!;
    expect(s.allNotes.map((n) => n.expression.velocity), [24, 65, 116]);
    expect(s.allNotes.map((n) => n.midi), [55, 55, 55]);
    expect(s.allNotes.first.clef, ScoreClef.treble);
    final pcm = _render(s);
    expect(_rms(pcm, 2.24), greaterThan(1.8 * _rms(pcm, .24)));
  });

  test(
    'C3 clef and instrument ranges survive revoicing with their original marks',
    () async {
      final body = _xml(
        '<attributes><clef><sign>C</sign><line>3</line></clef></attributes>'
        '${_level("mp")}${_note(octave: 6)}',
      );
      expect(MuseScoreParser.parseMusicXmlString(body, 'v'), isNull);
      final s = await ScoreImport.read(
        utf8.encode(body),
        'alt.xml',
        instrument: Instrument.viola,
      );
      final n = s.parts.first.score!.allNotes.single;
      expect(n.midi, 86);
      expect(n.expression.dynamicMark, 'mp');
      expect(n.clef, ScoreClef.alto);
      expect(n.recommendedFingering, isNull);
      expect(
        MuseScoreParser.parseMusicXmlString(
          body,
          'v',
          maxMidi: 86,
        )!.allNotes.first.clef,
        ScoreClef.alto,
      );
    },
  );
}
