import 'dart:convert';
import 'dart:math' as math;

import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/score/musescore_parser.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter_test/flutter_test.dart';

const _key =
    '<note><pitch><step>D</step><octave>3</octave></pitch><duration>1</duration></note>';
const _from =
    '<direction><direction-type><words>rit.</words></direction-type><direction-type><dashes type="start" number="2"/></direction-type></direction>';
const _to =
    '<direction><direction-type><dashes type="stop" number="2"/></direction-type><sound tempo="60"/></direction>';
const _repeat =
    '<barline location="right"><repeat direction="backward"/></barline>';
const _xml =
    '''<score-partwise><part><measure><sound tempo="120"/>$_from$_key$_key$_key$_key$_to$_repeat</measure></part></score-partwise>''';

const _chord =
    '<Chord><durationType>quarter</durationType><Note><pitch>55</pitch></Note></Chord>';
const _native =
    '''<Score><Staff><Measure><voice>
  <Tempo><tempo>1</tempo></Tempo>$_chord
  <Spanner type="GradualTempoChange">
  <GradualTempoChange><tempoChangeType>accelerando</tempoChangeType>
  <tempoChangeFactor>2</tempoChangeFactor></GradualTempoChange><next/></Spanner>
  $_chord</voice></Measure><Measure><voice>$_chord
  <Tempo><tempo>1</tempo></Tempo>
  <Spanner type="GradualTempoChange"><prev/></Spanner>$_chord
  </voice></Measure></Staff></Score>''';

void main() {
  test(
    'linear BPM changes roundtrip time through a held note, a loop and count-in',
    () {
      final part = MuseScoreParser.parseParts(
        utf8.encode(_xml),
        'ramp.xml',
      ).single;
      expect(part.notice, contains('连续渐快或渐慢'));
      final s = part.score!;
      expect(s.tempoChanges.map((c) => c.rampStartBeat), [0, 4]);
      expect(s.tempoChanges.map((c) => c.rampEndBpm), [60, 60]);
      final t = s.timeline;
      expect(t.bpmAt(-1, 120), 120);
      expect(t.bpmAt(1.5, 120), 97.5);
      expect(t.bpmAt(3, 120), 75);
      expect(t.bpmAt(4, 120), 120);
      expect(t.bpmAt(5.5, 60), 48.75);
      expect(t.bpmAt(8, 120), 60);
      expect(t.secondsBetween(0, 8, 120), closeTo(8 * math.log(2), 1e-8));
      for (final speed in [60.0, 120.0, 185.0]) {
        for (final start in [-1.0, 0.0, 1.5, 5.0]) {
          for (double end = -1; end < 9; end += .07) {
            final elapsed = t.secondsBetween(start, end, speed);
            expect(t.beatAfter(start, elapsed, speed), closeTo(end, 1e-7));
          }
        }
      }
      final wave = ScoreWave(
        score: s,
        tempoBpm: 120,
        startIndex: 1,
        includeMelody: false,
        includeMetronome: true,
        loop: true,
      );
      final length = wave.chunks().fold(0, (sum, c) => sum + c.length);
      expect(
        length,
        44 + 2 * (scoreSampleRate * t.secondsBetween(1, 8, 120)).round(),
      );
    },
  );

  test(
    'native factor gives an arrival velocity even with an immediate a tempo',
    () {
      final s = MuseScoreParser.parseMusicXmlString(_native, 'A')!;
      final c = s.tempoChanges.single;
      expect(c.rampStartBeat, 1);
      expect(c.rampEndBpm, 120);
      expect(c.bpm, 60);
      expect(s.timeline.bpmAt(2, 60), 90);
      expect(s.timeline.bpmAt(3, 60), 60);
      expect(
        s.timeline.secondsBetween(0, 4, 60),
        closeTo(2 + 2 * math.log(2), 1e-8),
      );
    },
  );

  test(
    'do not infer a ramp from unpaired text, no target, conflicting direction or a missing initial tempo',
    () {
      for (final doc in [
        _xml.replaceFirst(_to, ''),
        _xml.replaceFirst('<sound tempo="60"/>', ''),
        _xml.replaceFirst('<sound tempo="120"/>', ''),
        _xml.replaceFirst('rit.', 'accel.'),
        _xml.replaceFirst('number="2"', 'number="3"'),
        _xml.replaceFirst('<dashes type="start" number="2"/>', ''),
        _xml.replaceFirst(_key, '$_key<sound tempo="80"/>'),
        _native.replaceFirst('<tempoChangeFactor>2</tempoChangeFactor>', ''),
      ]) {
        final part = MuseScoreParser.parseParts(
          utf8.encode(doc),
          'missing.xml',
        ).first;
        expect(part.notice, contains('略过渐变'), reason: doc);
        expect(
          part.score!.tempoChanges.every((c) => c.rampStartBeat == null),
          true,
        );
      }
    },
  );

  test('invalid ramp geometry cannot poison the playback map', () {
    for (final change in [
      const TempoChange(2, 60, rampStartBeat: -1),
      const TempoChange(2, 60, rampStartBeat: 2),
      const TempoChange(2, 60, rampStartBeat: 0, rampEndBpm: 0),
      const TempoChange(2, 60, rampStartBeat: 0, rampEndBpm: double.nan),
    ]) {
      expect(() => TempoMap(90, [change]), throwsArgumentError);
    }
  });
}
