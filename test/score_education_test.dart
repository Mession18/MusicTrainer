import 'dart:convert';
import 'package:cello_practice/core/cello/cello_constants.dart';
import 'package:cello_practice/core/cello/position_exercises.dart';
import 'package:cello_practice/core/cello/warmup_routine.dart';
import 'package:cello_practice/core/score/musescore_parser.dart';
import 'package:cello_practice/core/score/sample_scores.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/fingerboard_widget.dart';
import 'package:cello_practice/ui/sheet_music_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Each position drill uses its specified string, position and finger',
    () {
      for (final item in CelloPositionExercises.allGroups.expand(
        (group) => group.items,
      )) {
        final painter = CelloFingerboardPainter(
          targetMidi: item.midi,
          targetFingering: item.fingering,
        );
        final target = painter.fingering!;
        expect(target.string, item.string, reason: item.title);
        expect(target.position, item.position);
        expect(target.finger, item.finger);
        expect(target.string.openMidi + target.semitonesFromNut, item.midi);
      }
      expect(
        CelloFingerboardPainter(
          targetMidi: 57,
          activePosition: CelloPosition.fourth,
        ).fingering!.string,
        CelloString.stringII,
      );
      expect(
        SampleScores.greensleeves.allNotes.map(
          (n) => n.recommendedFingering?.position,
        ),
        containsAll([CelloPosition.second, CelloPosition.third]),
      );
    },
  );

  test(
    'Warm-up step durations agree with all three phases and total 5 minutes',
    () {
      int total = 0;
      for (final p in DailyWarmupRoutine.phases) {
        final sum = p.steps.fold<int>(0, (s, n) => s + n.targetHoldSeconds);
        expect(sum, p.totalSeconds);
        for (final step in p.steps) {
          expect(step.fingering.position, step.position);
          expect(step.fingering.string, step.string);
        }
        total += sum;
      }
      expect(total, 300);
    },
  );

  test('All built-in bars, excluding explicit pickups, match their meters', () {
    for (final score in SampleScores.allCurriculumScores) {
      var beat = 0.0;
      for (final m in score.measures) {
        expect(m.startBeat, beat);
        if (m.isPickup) {
          expect(m.number, 1);
          expect(m.actualDurationBeats, lessThan(m.durationBeats));
        } else {
          expect(
            m.actualDurationBeats,
            m.durationBeats,
            reason: '${score.id} bar ${m.number}',
          );
          expect(m.clickBeats.length, m.timeSignatureNumerator);
        }
        for (final note in m.notes) {
          if (note.noteName.contains(RegExp('[#b]'))) {
            expect(note.accidental, note.noteName.substring(1));
          }
          expect(note.startBeat, beat);
          beat += note.durationBeats;
        }
      }
    }
  });

  test('Clicks use quarter-note offsets, bar-relative accents and pickups', () {
    final gigue = SampleScores.bachSuite1Gigue.measures[1];
    expect(gigue.clickBeats, [3.0, 3.5, 4.0, 4.5, 5.0, 5.5]);
    expect(gigue.beatNumberAt(4.51), 4);
    final song = SampleScores.frenchFolkSong.measures;
    expect(song[1].clickBeats, [3.0, 4.0, 5.0]);
    expect(song[3].beatNumberAt(11), 3);
    final intro = SampleScores.greensleeves.measures;
    expect(intro.first.clickBeats, [0.0]);
    expect(intro.first.beatNumberAt(0), 3);
    expect(intro[1].beatNumberAt(1), 1);
  });

  test(
    'Flat notes retain their staff letter and durations retain their dots',
    () {
      final bb = SampleScores.bachMinuet2.allNotes.first;
      expect(bb.accidental, 'b');
      expect(
        ScoreCanvasPainter.getYForNote(bb),
        ScoreCanvasPainter.getYForMidi(59),
      );
      expect(ScoreCanvasPainter.rhythmFor(3.0), (base: 2.0, dots: 1));
      expect(ScoreCanvasPainter.rhythmFor(1.5), (base: 1.0, dots: 1));
      expect(ScoreCanvasPainter.rhythmFor(.25), (base: .25, dots: 0));
    },
  );

  const note =
      '<note><pitch><step>B</step><alter>-1</alter><octave>3</octave></pitch><duration>2</duration></note>';
  test('MusicXML keeps tempo, meter, rests, spelling and clef', () {
    final score = MuseScoreParser.parseMusicXmlString(
      '''<score-partwise><part>
      <measure><attributes><divisions>2</divisions><time><beats>3</beats><beat-type>4</beat-type></time>
      <clef><sign>C</sign><line>4</line></clef></attributes><direction><sound tempo="76"/></direction>
      $note<note><rest/><duration>4</duration></note></measure></part></score-partwise>''',
      'test',
    )!;
    expect(score.tempoBpm, 76);
    expect(score.allNotes.first.displayName, 'Bb3');
    expect(score.allNotes.first.clef, ScoreClef.tenor);
    expect(score.allNotes.last.isRest, true);
    expect(score.measures.single.clickBeats, [0, 1, 2]);
  });

  test('Multiple parts, chords and multiple voices give actionable errors', () {
    const part = '<part><measure>$note</measure></part>';
    for (final body in [
      '$part$part',
      '<part><measure>$note<note><chord/></note></measure></part>',
      '<part><measure>$note<backup><duration>2</duration></backup>$note</measure></part>',
    ]) {
      String? error;
      final result = MuseScoreParser.parseMusicXmlString(
        '<score-partwise>$body</score-partwise>',
        'test',
        onError: (msg) => error = msg,
      );
      expect(result, isNull);
      expect(error, contains('单声部'));
    }
  });

  test(
    'MuseScore single-voice imports respect dots and full-measure rests',
    () async {
      final bytes = utf8.encode(
        '''<museScore><Score><Staff><Measure><voice>
      <TimeSig><sigN>6</sigN><sigD>8</sigD></TimeSig>
      <Chord><durationType>quarter</durationType><dots>1</dots><Note><pitch>58</pitch><tpc>12</tpc></Note></Chord>
      <Rest><durationType>quarter</durationType><dots>1</dots></Rest></voice></Measure>
      <Measure><voice><Rest><durationType>measure</durationType></Rest></voice></Measure></Staff></Score></museScore>''',
      );
      final score = (await MuseScoreParser.parseFromBytes(bytes, 'test.mscx'))!;
      expect(score.allNotes.first.displayName, 'Bb3');
      expect(score.allNotes.first.durationBeats, 1.5);
      expect(score.allNotes.last.durationBeats, 3);
      expect(score.measures.last.clickBeats.length, 6);
    },
  );

  testWidgets(
    'Opening a saved note centers it within the actual staff viewport',
    (tester) async {
      final score = SampleScores.twinkleLittleStar;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 280,
              height: 180,
              child: SheetMusicWidget(score: score, activeNoteIndex: 12),
            ),
          ),
        ),
      );
      final state = tester.state<ScrollableState>(find.byType(Scrollable));
      expect(state.position.pixels, closeTo(85 + 12 * 58 - 140, 0.1));
    },
  );

  testWidgets('Compact staff and board paint without layout exceptions', (
    tester,
  ) async {
    final exercise = CelloPositionExercises.allGroups.first.items.first;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              SizedBox(
                width: 280,
                height: 120,
                child: SheetMusicWidget(
                  score: SampleScores.bachMinuet2,
                  activeNoteIndex: 0,
                ),
              ),
              SizedBox(
                width: 280,
                height: 92,
                child: CelloFingerboardWidget(
                  targetMidi: exercise.midi,
                  targetFingering: exercise.fingering,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
