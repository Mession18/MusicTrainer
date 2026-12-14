import 'dart:convert';
import 'dart:io';

import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/score/musescore_parser.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_import.dart';
import 'package:flutter_test/flutter_test.dart';

const _forward =
    '<barline location="left"><repeat direction="forward"/></barline>';
const _back =
    '<barline location="right"><repeat direction="backward" times="3"/></barline>';
const _d = '<pitch><step>D</step><octave>4</octave></pitch>';
const _e = '<pitch><step>E</step><octave>4</octave></pitch>';
const _first = '<note>$_d<duration>1</duration></note>';
const _long = '<note>$_e<duration>4</duration></note>';
const _keys =
    '''<part id="P2"><measure>$_first</measure>
    <measure>$_long</measure>
    <measure>$_long</measure>
    <measure>$_long</measure></part>''';
const _both =
    '''<score-partwise><part-list>
<score-part id="P1"><part-name>Cello</part-name></score-part>
<score-part id="P2"><part-name>Piano</part-name></score-part>
</part-list><part id="P1">
<measure><sound tempo="60"/>$_first</measure>
<measure>$_forward
<direction><direction-type><dynamics><p/></dynamics></direction-type>
<direction-type><wedge type="crescendo"/></direction-type></direction>
<note>$_d<duration>4</duration><notations><slur type="start"/></notations></note>
</measure><measure>
<sound tempo="120"/>
<note>$_e<duration>4</duration><notations><slur type="stop"/></notations></note>
<direction><direction-type><wedge type="stop"/></direction-type></direction>$_back
</measure><measure>$_long</measure></part>$_keys</score-partwise>''';

const _nativeNote =
    '<Chord><durationType>quarter</durationType><Note><pitch>64</pitch></Note></Chord>';
const _native =
    '''<Score><Staff>
<Measure><endRepeat>2</endRepeat><voice>$_nativeNote</voice></Measure>
<Measure><startRepeat/><endRepeat>3</endRepeat><voice>$_nativeNote$_nativeNote</voice></Measure>
<Measure><voice>$_nativeNote</voice></Measure></Staff></Score>''';

String _mixed(String content) =>
    '<score-partwise><part><measure><attributes><divisions>6</divisions></attributes>$content</measure></part></score-partwise>';
String _mod(
  String value,
  int length, {
  String bracket = '',
  bool rest = false,
  String base = '',
  String dot = '',
}) =>
    '<note>${rest ? "<rest/>" : _d}<duration>$length</duration><type>$value</type>$dot'
    '<time-modification><actual-notes>3</actual-notes><normal-notes>2</normal-notes>$base</time-modification>'
    '${bracket.isEmpty ? "" : '<notations><tuplet type="$bracket" number="2"/></notations>'}</note>';

void main() {
  test(
    'repeat unfolds pickup, speed resets, dynamics, slurs and piano as a single timeline',
    () async {
      final data = await ScoreImport.read(
        utf8.encode(_both),
        'repeat.xml',
        instrument: Instrument.viola,
      );
      final part = data.parts.first;
      expect(data.select('staff-0'), same(part));
      expect(part.notice, contains('展开为 8 小节'));
      final s = part.score!;
      expect(s.measures.first.isPickup, true);
      expect(s.measures.skip(1).every((bar) => !bar.isPickup), true);
      expect(s.allNotes.map((n) => n.id), List.generate(8, (i) => i));
      expect(s.allNotes.map((n) => n.measureNumber), [1, 2, 3, 4, 5, 6, 7, 8]);
      expect(s.allNotes.map((n) => n.midi), [62, 62, 64, 62, 64, 62, 64, 64]);
      expect(s.allNotes.every((n) => n.recommendedFingering == null), true);
      expect(s.tempoChanges.map((c) => c.beat), [5, 9, 13, 17, 21]);
      expect(s.timeline.secondsBetween(0, 29, 60), 21);
      final keys = s.pianoSources.keyboard.single.notes;
      expect(keys.map((n) => n.startBeat), s.allNotes.map((n) => n.startBeat));
      expect(keys.map((n) => n.midi), [62, 64, 64, 64, 64, 64, 64, 64]);
      for (final i in [1, 3, 5]) {
        final a = s.allNotes[i], b = s.allNotes[i + 1];
        expect(a.expression.slurToNext, true);
        expect(b.expression.slurFromPrevious, true);
        expect(a.expression.dynamicMark, 'p');
        expect(a.expression.levels.first.beat, a.startBeat);
        expect(b.expression.levels.last.beat, b.startBeat + 4);
        expect(
          a.expression.levels.first.gain,
          lessThan(b.expression.levels.last.gain),
        );
      }
      s.allNotes[1].isEvaluated = true;
      expect(s.allNotes[3].isEvaluated, false);
    },
  );

  test(
    'old and expanded scores keep independent identities on disk and survive a restart',
    () async {
      final dir = await Directory.systemTemp.createTemp('repeat-');
      addTearDown(() => dir.delete(recursive: true));
      final history = PracticeHistoryManager.inDirectory(dir);
      for (final doc in [_native, _both]) {
        final bytes = utf8.encode(doc);
        final old = await ScoreImport.read(
          bytes,
          'old.xml',
          expandRepeats: false,
        );
        final original = await history.addImport(old, old.parts.first);
        final latest = await ScoreImport.read(bytes, 'old.xml');
        final added = await history.addImport(latest, latest.parts.first);
        expect(original.id, isNot(added.id));
        final after = PracticeHistoryManager.inDirectory(dir);
        await after.initialize();
        expect(after.storageWarning, isNull);
        final stored = {for (final s in after.importedScores) s.id: s};
        expect(
          stored[original.id]!.measures,
          hasLength(doc == _native ? 3 : 4),
        );
        expect(stored[added.id]!.measures, hasLength(doc == _native ? 6 : 8));
        expect(
          stored[added.id]!.allNotes.map((n) => n.startBeat),
          added.allNotes.map((n) => n.startBeat),
        );
      }
      final parsed = MuseScoreParser.parseMusicXmlString(_native, 'test')!;
      expect(parsed.measures.map((m) => m.notes.length), [1, 1, 2, 2, 2, 1]);
      expect(parsed.allNotes.last.startBeat, 8);
    },
  );

  test(
    'avoid partial expansion for jumps, alternate endings, inconsistent staves or ties across cuts',
    () {
      for (final doc in [
        _both.replaceFirst(_forward, '$_forward$_forward'),
        _both.replaceFirst(_back, ''),
        _both.replaceFirst('times="3"', 'times="10000000"'),
        _both.replaceFirst(
          _back,
          '<barline><ending number="1" type="stop"/></barline>$_back',
        ),
        _both.replaceFirst(_back, '$_back<sound dacapo="yes"/>'),
        _both.replaceFirst(_keys, _keys.replaceFirst(_long, '$_long$_back')),
        _both.replaceFirst(
          _keys,
          _keys.replaceFirst(
            _long,
            '<note>$_d<duration>4</duration><tie type="stop"/></note>',
          ),
        ),
        _both.replaceFirst(
          _first,
          '<note>$_d<duration>1</duration><tie type="start"/></note>',
        ),
        _native.replaceFirst(
          '<startRepeat/>',
          '<startRepeat/><Spanner type="Volta"/>',
        ),
      ]) {
        final part = MuseScoreParser.parseParts(
          utf8.encode(doc),
          'bad.xml',
        ).first;
        expect(part.score, isNotNull, reason: part.error);
        expect(part.key, isNot(endsWith('-repeat-v1')));
        expect(part.notice, contains('未展开反复'), reason: doc);
      }
    },
  );

  test(
    'mixed bracket values, dotted notes, rests and implicit unit groups preserve written and sounding beats',
    () async {
      const eighth = '<normal-type>eighth</normal-type>';
      final content =
          _mod('quarter', 4, bracket: 'start') +
          _mod('eighth', 2, rest: true, bracket: 'stop') +
          _mod('eighth', 3, dot: '<dot/>', base: eighth) +
          _mod('16th', 1, base: eighth) +
          _mod('eighth', 2, base: eighth);
      final file = await ScoreImport.read(
        utf8.encode(_mixed(content)),
        'mixed.musicxml',
        instrument: Instrument.piano,
      );
      final s = file.select(null).score!;
      expect(s.allNotes.map((n) => n.tupletIndex), [0, 1, 0, 1, 2]);
      expect(s.allNotes.map((n) => n.tupletCount), [2, 2, 3, 3, 3]);
      expect(s.allNotes.map((n) => n.writtenBeats), [1, .5, .75, .25, .5]);
      expect(s.allNotes[1].isRest, true);
      expect(s.measures.single.actualDurationBeats, closeTo(2, 1e-7));
      for (final wrong in [
        content.replaceFirst('duration>4', 'duration>2'),
        content.replaceFirst(
          'type="stop" number="2"',
          'type="stop" number="3"',
        ),
        content.replaceFirst('type="start"', 'type="continue"'),
        content.replaceFirst('<dot/>', ''),
        content.replaceFirst(eighth, '<normal-type>quarter</normal-type>'),
      ]) {
        expect(
          MuseScoreParser.parseMusicXmlString(_mixed(wrong), 'bad'),
          isNull,
        );
      }
    },
  );

  test('native mixed group uses the same durations for tempo, piano and melody', () {
    const group =
        '''<Tuplet><actualNotes>3</actualNotes><normalNotes>2</normalNotes><baseNote>eighth</baseNote></Tuplet>
      $_nativeNote<Tempo><tempo>2</tempo></Tempo><Rest><durationType>eighth</durationType></Rest><endTuplet/>''';
    const bar =
        '<Measure><voice><Tempo><tempo>1</tempo></Tempo>$group</voice></Measure>';
    const doc =
        '<Score><Part><Staff id="2"/><Instrument id="piano"/></Part><Staff id="1">$bar</Staff><Staff id="2">$bar</Staff></Score>';
    final s = MuseScoreParser.parseParts(
      utf8.encode(doc),
      'mixed.mscx',
    ).first.score!;
    expect(s.tempoChanges.single.beat, closeTo(2 / 3, 1e-8));
    expect(
      s.pianoSources.keyboard.single.notes.single.durationBeats,
      closeTo(2 / 3, 1e-8),
    );
    expect(s.allNotes.map((n) => n.tupletCount), [2, 2]);
    expect(s.allNotes.first.tupletSize, 3);
    expect(s.allNotes.last.tupletLabel, '三连音');
  });
}
