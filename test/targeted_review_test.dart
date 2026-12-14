import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/instruments/lessons.dart';
import 'package:cello_practice/core/score/companion_scores.dart';
import 'package:cello_practice/core/score/note_evidence.dart';
import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/practice_diagnostic_engine.dart';
import 'package:cello_practice/core/score/sample_scores.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/practice_report_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void _play(
  ScoreNote n, {
  double cents = 0,
  double lead = 0,
  double tail = 0,
  bool complete = true,
}) {
  final evidence = NoteEvidence();
  final frames = (n.durationBeats * 44100 / 1024).round();
  for (int i = 0; i < frames; i++) {
    final silent = i < lead * frames || i >= (1 - tail) * frames;
    evidence.add(n.midi, silent ? null : cents, wait: false);
  }
  evidence.finish(n, n.durationBeats * 1000, complete: complete);
}

PracticeDiagnosticReport _report(
  MusicalScore score, {
  int start = 0,
  int? end,
  bool guided = false,
}) => PracticeDiagnosticEngine.analyze(
  score,
  startIndex: start,
  endIndex: end,
  tempoBpm: 60,
  waitForPitch: guided,
  inTuneCount: 0,
  sharpCount: 0,
  flatCount: 0,
  missedCount: 0,
);

PracticeDiagnosticReport _crossing() {
  final score = SampleScores.twinkleLittleStar;
  _play(score.allNotes[6]);
  _play(score.allNotes[7], cents: -26);
  return _report(score, start: 5, end: 9);
}

void main() {
  test(
    'Piano hand changes point to the marked thumb crossing only when heard',
    () {
      final s = studioLessons(Instrument.piano)[8].score;
      final p = PhrasePlan.forStudio(s).phrases.first;
      final (a, b) = p.connection!;
      _play(s.allNotes[a]);
      expect(_report(s, start: a, end: b).transition, isNull);
      _play(s.allNotes[b], cents: -25);
      final report = _report(s, start: a, end: b);
      expect(report.transition!.title, contains('右手衔接'));
      expect(report.transition!.tip, contains('掌下'));
      expect(_report(s, start: a, end: b, guided: true).transition, isNull);
    },
  );
  for (final kind in [Instrument.violin, Instrument.viola]) {
    test(
      '${kind.name} third-position unison against an open string is not a shift',
      () {
        final lessons = studioLessons(kind);
        final s = lessons[25].score;
        final notes = s.allNotes;
        _play(notes[1]);
        _play(notes[2], cents: 22);
        final change = _report(s, start: 1, end: 2).transition!;
        expect(change.title, contains('同音换弦'));
        expect(change.tip, contains('三把位二指'));
        final shifted = lessons.skip(24).map((l) => l.score).firstWhere((
          score,
        ) {
          final line = score.allNotes;
          for (int i = 1; i < line.length; i++) {
            if (line[i - 1].shiftsTo(line[i], kind)) return true;
          }
          return false;
        });
        final line = shifted.allNotes;
        final j = line.indexWhere(
          (note) => note.id > 0 && line[note.id - 1].shiftsTo(note, kind),
        );
        _play(line[j - 1]);
        _play(line[j], cents: -21);
        final pair = _report(shifted, start: j - 1, end: j).transition!;
        expect(
          pair.title,
          contains(line[j].studioPosition == 3 ? '换到三把位' : '回到一把位'),
        );
        expect(pair.tip, contains(line[j].displayName));
      },
    );
  }
  test(
    'a measured timing issue takes priority over small pitch deviations',
    () {
      final score = SampleScores.openStringsWarmup;
      _play(score.allNotes[0], cents: 11);
      _play(score.allNotes[1], cents: 12, tail: .5);
      _play(score.allNotes[2]);
      final report = _report(score);
      expect(report.focusText, contains('第 2 小节'));
      expect(report.focusText, contains('长音偏短'));
      expect(report.transition!.start, 1);
      expect(report.sharpCount, 2);
      expect(report.shortCount, 1);
    },
  );

  test('a fast pair identifies which note inside the beat was off', () {
    final score = SampleScores.bachSuiteNo1Prelude;
    _play(score.allNotes[0]);
    _play(score.allNotes[1], cents: 28);
    final report = _report(score, end: 1);
    expect(report.focusText, contains('第 1 拍第 2 音'));
    expect(report.transition!.start, 0);
  });

  test('review can cross a barline but the tempo loop stays in its bar', () {
    final r = _crossing();
    final pair = r.transition!;
    expect((pair.start, pair.end), (6, 7));
    expect(pair.title, contains('A3 → G3'));
    expect(pair.title, contains('换弦'));
    expect(pair.tip, contains('A 弦'));
    expect(pair.tip, contains('D 弦'));
    expect(r.focusText, contains('第 3 小节第 1 拍'));
    expect(r.focusText, contains('偏低 26 音分'));
    expect((r.suggestedStartIndex, r.suggestedEndIndex), (7, 9));
    expect(r.recognizedCount, 2);
    expect(r.overallScore, 50);
    expect(r.completionScore, 40);
    expect(_report(r.score, start: 7).transition, isNull);
    expect(_report(r.score, end: 6).transition, isNull);
    expect(_report(r.score, guided: true).transition, isNull);
  });

  test('The second weak pickup keeps its identity inside a full measure', () {
    final score = CompanionScores.all.firstWhere((s) => s.id == 'cp_farmer');
    final p = PhrasePlan.forScore(score)!.phrases[1];
    _play(score.allNotes[p.start]);
    _play(score.allNotes[p.start + 1], cents: 22);
    final pair = _report(score, start: p.start, end: p.end).transition!;
    expect(pair.title, contains('弱起接强拍'));
    expect(pair.start, p.start);
  });

  for (final (score, first, label, tip) in [
    (SampleScores.twinkleLittleStar, 0, '同音换弓', '停弓'),
    (SampleScores.odeToJoyCello, 1, '半音衔接', '2 指'),
    (SampleScores.odeToJoyCello, 12, '附点节奏', '第四格'),
    (SampleScores.greensleeves, 0, '弱起接强拍', '第一拍'),
    (SampleScores.greensleeves, 1, '换把', '3把位'),
  ]) {
    test('score-specific drill for $label', () {
      _play(score.allNotes[first]);
      _play(score.allNotes[first + 1], cents: 21);
      final r = _report(score, start: first, end: first + 1);
      final pair = r.transition!;
      expect((pair.start, pair.end), (first, first + 1));
      expect(pair.title, contains(label));
      expect(pair.tip, contains(tip));
    });
  }

  test('short notes focus on the release and late entries on the approach', () {
    final score = SampleScores.openStringsWarmup;
    final notes = score.allNotes;
    _play(notes[0]);
    _play(notes[1], tail: .5);
    _play(notes[2]);
    final early = _report(score);
    expect(early.transition!.start, 1);
    expect(early.transition!.end, 2);
    expect(early.focusText, contains('长音偏短'));
    _play(notes[1], lead: .26);
    final late = _report(score);
    expect(late.transition!.start, 0);
    expect(late.transition!.end, 1);
    expect(late.focusText, contains('较晚听到琴声'));
    expect(late.overallScore, 100);
  });

  test(
    'partial notes, minor deviations and silence do not imply bad transitions',
    () {
      final score = SampleScores.twinkleLittleStar;
      final a = score.allNotes[1], b = score.allNotes[2];
      _play(a);
      _play(b, cents: 11);
      expect(_report(score).transition, isNull);
      _play(b, lead: 1);
      expect(_report(score).transition, isNull);
      _play(b, cents: -25, complete: false);
      final partial = _report(score);
      expect(partial.transition, isNull);
      expect(partial.focusText, isNull);
      expect(partial.recognizedCount, 2);
      _play(a, complete: false);
      _play(b, cents: 20);
      expect(_report(score).transition, isNull);
      _play(a, tail: 1);
      expect(_report(score).transition, isNull);
    },
  );

  test('rests and unwritten gaps never connect the notes on either side', () {
    for (final rest in [false, true]) {
      final notes = [
        for (int i = 0; i <= 2; i++)
          if (i != 1 || rest)
            ScoreNote(
              id: i,
              midi: i == 1 ? 0 : 50,
              noteName: 'D',
              octave: 3,
              isRest: i == 1,
              durationBeats: 1,
              startBeat: i.toDouble(),
              measureNumber: 1,
            ),
      ];
      final score = MusicalScore(
        id: 'gap',
        title: '休止',
        composer: '',
        measures: [
          ScoreMeasure(number: 1, notes: notes, timeSignatureNumerator: 3),
        ],
      );
      _play(notes.first);
      _play(notes.last, cents: 25);
      final result = _report(score);
      expect(result.totalNotes, 2);
      expect(result.transition, isNull);
      expect(result.focusText, contains('第 3 拍'));
    }
  });

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('drill and return preserve inclusive bounds at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final session = _crossing();
      final events = <String>[];
      final guided = _report(session.score, start: 6, end: 7, guided: true);
      final empty = _report(SampleScores.twinkleLittleStar, guided: true);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  for (final (button, report) in [
                    ('start', session),
                    ('done', guided),
                    ('silent', empty),
                  ])
                    TextButton(
                      onPressed: () => PracticeReportDialog.show(
                        context,
                        report: report,
                        onRetry: () {},
                        onPracticeTransition: (a, b) =>
                            events.add('drill $a-$b'),
                        onStopReplay: () => events.add('stop'),
                        onPracticeRange: (_, _) {},
                        onRetestRange: (_, _) {},
                        onReturnToPhrase: report.waitForPitch
                            ? () => events.add('return')
                            : null,
                      ),
                      child: Text(button),
                    ),
                ],
              ),
            ),
          ),
        ),
      );

      Future<void> press(String label) async {
        final finder = find.text(label);
        if (finder.evaluate().isEmpty) {
          await tester.scrollUntilVisible(finder, 100);
        }
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await press('start');
      await tester.scrollUntilVisible(find.text('75% 速度循环'), 100);
      expect(find.text('75% 速度循环'), findsOneWidget);
      expect(find.text('原速复测'), findsOneWidget);
      await press('逐音拆练这两音');
      expect(events, ['stop', 'drill 6-7']);
      for (final label in ['done', 'silent']) {
        events.clear();
        await press(label);
        expect(find.text('原速跟练'), findsNothing);
        expect(find.text('逐音拆练这两音'), findsNothing);
        await press('回到原段跟练');
        expect(events, ['stop', 'return']);
      }
    });
  }
}
