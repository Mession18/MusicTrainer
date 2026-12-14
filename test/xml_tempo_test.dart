import 'dart:convert';
import 'dart:io';

import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_import.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter_test/flutter_test.dart';

const _pitch = '<pitch><step>D</step><octave>3</octave></pitch>';
String _note(int duration) =>
    '<note>$_pitch<duration>$duration</duration></note>';
String _sound(int bpm) => '<sound tempo="$bpm"/>';
String _print(int perMinute) =>
    '''<direction><direction-type><metronome>
   <beat-unit>eighth</beat-unit><beat-unit-dot/><per-minute>$perMinute</per-minute>
   </metronome></direction-type></direction>''';
String _xml(String lead, {String? conductor}) =>
    '''<score-partwise>
  ${conductor == null ? '' : '<part id="p">$conductor</part>'}
  <part id="c">$lead</part></score-partwise>''';
String _tempo(num rate) => '<Tempo><tempo>$rate</tempo></Tempo>';
const _chord =
    '<Chord><durationType>eighth</durationType><Note><pitch>50</pitch></Note></Chord>';
Iterable<(double, double)> _changes(MusicalScore score) =>
    score.tempoChanges.map((t) => (t.beat, t.bpm));

void main() {
  test('Legacy tempo placement and unlocatable marks keep a usable base', () async {
    final native =
        '<Score><Staff>${_tempo(1.5)}<Measure><voice>$_chord</voice></Measure></Staff></Score>';
    final score = (await ScoreImport.read(
      utf8.encode(native),
      'old.mscx',
    )).select('').score!;
    expect(score.tempoBpm, 90);
    expect(score.tempoChanges, isEmpty);
    final xml = _xml(
      '<measure><sound tempo="88"><offset>bad</offset></sound>${_note(1)}</measure>',
    );
    final part = (await ScoreImport.read(
      utf8.encode(xml),
      'offset.xml',
    )).select('');
    expect(part.score!.tempoBpm, 88);
    expect(part.score!.tempoChanges, isEmpty);
    expect(part.notice, contains('定速'));
  });

  test(
    'Bad or out-of-range values keep valid marks and clearly identify limits',
    () async {
      final xml = _xml(
        '<measure>${_sound(84)}${_note(1)}${_sound(400)}${_note(1)}${_sound(900)}${_note(1)}${_sound(5)}${_note(1)}</measure>',
      );
      final part = (await ScoreImport.read(
        utf8.encode(xml),
        'fast.xml',
      )).select('');
      expect(part.score!.tempoBpm, 84);
      expect(_changes(part.score!), [(1, 300), (3, 10)]);
      expect(part.notice, contains('10–300 BPM'));
    },
  );

  test(
    'Top staff tempo follows pickup, chords, backup, divisions and local override',
    () async {
      final conductor =
          '''<measure>
      <attributes><divisions>4</divisions></attributes>
      ${_sound(72)}${_note(4)}
      </measure><measure>
      <attributes><divisions>8</divisions></attributes>
      ${_note(16)}
      <note><chord/>$_pitch<duration>16</duration></note>
      ${_sound(120)}
      <backup><duration>16</duration></backup>
      <forward><duration>4</duration></forward>${_sound(90)}
      ${_note(28)}
      </measure>''';
      final lead = '''<measure>${_note(1)}</measure>
      <measure>${_note(2)}${_sound(100)}${_note(2)}</measure>''';
      final source = await ScoreImport.read(
        utf8.encode(_xml(lead, conductor: conductor)),
        'shared.musicxml',
      );
      final part = source.select('staff-1');
      final score = part.score!;
      expect(score.tempoBpm, 72);
      expect(_changes(score), [(1.5, 90), (3, 100)]);
      expect(part.notice, contains('2 处变速'));
      expect(score.allNotes.map((n) => n.startBeat), [0, 1, 3]);

      final dir = await Directory.systemTemp.createTemp();
      addTearDown(() => dir.delete(recursive: true));
      final history = PracticeHistoryManager.inDirectory(dir);
      await history.initialize();
      final old = await history.addImport(source, part);
      final reopened = PracticeHistoryManager.inDirectory(dir);
      await reopened.initialize();
      expect(_changes(reopened.findScore(old.id)!), _changes(score));
    },
  );

  test(
    'MusicXML sound offsets override visual offsets; printed marks fill the gaps',
    () async {
      final lead =
          '''<measure><attributes><divisions>8</divisions></attributes>
      ${_print(120)}
      <direction><offset sound="yes">4</offset><sound tempo="100"/></direction>
      ${_note(16)}
      <direction><offset sound="yes">4</offset><sound tempo="108"><offset>-2</offset></sound></direction>
      <direction><offset>3</offset><sound tempo="96"/></direction>
      <sound tempo="96"><offset>4</offset></sound>
      ${_note(8)}
      ${_print(80)}
      ${_note(8)}
      ${_sound(200)}</measure>''';
      final source = await ScoreImport.read(
        utf8.encode(_xml(lead)),
        'offset.xml',
      );
      final score = source.select('').score!;
      expect(score.tempoBpm, 90);
      expect(_changes(score), [(.5, 100), (1.75, 108), (2, 96), (3, 60)]);
      expect(score.allNotes, hasLength(3));
      expect(score.timeline.secondsBetween(3, 4, 90), closeTo(1, 1e-8));
    },
  );

  test(
    'MSCX speed signs inside tuplets and temporary offsets use performed durations',
    () async {
      for (final (count, normal) in [(3, 2), (5, 4), (6, 4), (7, 4)]) {
        final xml =
            '''<Score><Staff>
        <Measure len="1/8"><voice>${_tempo(1.5)}$_chord</voice></Measure>
        <Measure><voice>
        <Tuplet><actualNotes>$count</actualNotes><normalNotes>$normal</normalNotes><baseNote>eighth</baseNote></Tuplet>
        $_chord${_tempo(2)}${_chord * (count - 1)}<endTuplet/>
        <location><fractions>1/16</fractions></location>${_tempo(1.25)}
        <location><fractions>-1/16</fractions></location>$_chord
        </voice></Measure></Staff></Score>''';
        final source = await ScoreImport.read(utf8.encode(xml), 'groups.mscx');
        final score = source.select('').score!;
        expect(score.tempoBpm, 90);
        expect(score.allNotes[1].tupletSize, count);
        expect(score.allNotes[1].tupletNormal, normal);
        expect(score.allNotes.last.startBeat, closeTo(.5 + normal / 2, 1e-7));
        expect(score.tempoChanges.map((t) => t.bpm), [120, 75]);
        expect(
          score.tempoChanges.first.beat,
          closeTo(.5 + normal / (2 * count), 1e-7),
        );
        expect(score.tempoChanges.last.beat, closeTo(.75 + normal / 2, 1e-7));
        await expectLater(
          ScoreImport.read(
            utf8.encode(xml.replaceFirst('-1/16', '-1/8')),
            'shift.mscx',
          ),
          throwsFormatException,
        );
      }
    },
  );

  test(
    'Native top staff with independent voices positions global changes',
    () async {
      final xml =
          '''<Score><Staff>
        <Measure><voice>${_tempo(2)}<Rest><durationType>measure</durationType></Rest>${_tempo(1.5)}</voice>
          <voice>$_chord${_tempo(1)}</voice></Measure>
        <Measure><voice>$_chord</voice></Measure></Staff>
        <Staff><Measure><voice>$_chord$_chord</voice></Measure>
          <Measure><voice>$_chord</voice></Measure></Staff>
      </Score>''';
      final score = (await ScoreImport.read(
        utf8.encode(xml),
        'voices.mscx',
      )).select('staff-1').score!;
      expect(score.tempoBpm, 120);
      expect(_changes(score), [(.5, 60), (1, 90)]);
    },
  );

  test(
    'Unpositioned changes are reported, not shifted onto a nearby note',
    () async {
      final lead = '''<measure>${_sound(80)}
      <sound tempo="120"><offset>5</offset></sound>
      ${_note(2)}${_sound(100)}${_note(2)}</measure>''';
      final part = (await ScoreImport.read(
        utf8.encode(_xml(lead)),
        'marks.xml',
      )).select('');
      expect(part.score!.tempoBpm, 80);
      expect(_changes(part.score!), [(2, 100)]);
      expect(part.notice, contains('无法定位'));
    },
  );

  test('Very dense tempo data leaves the original score usable', () async {
    final lead =
        '<measure>${(_sound(90) + _sound(120)) * 2100}${_note(4)}</measure>';
    final part = (await ScoreImport.read(
      utf8.encode(_xml(lead)),
      'many.xml',
    )).select('');
    expect(part.score!.tempoChanges, isEmpty);
    expect(part.score!.allNotes, hasLength(1));
    expect(part.notice, contains('过密'));
  });
}
