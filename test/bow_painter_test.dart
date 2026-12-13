import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:cello_practice/core/audio/note_converter.dart';
import 'package:cello_practice/core/score/companion_scores.dart';
import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/sample_scores.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/sheet_music_painter.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _marks = [
  BowMark.down,
  BowMark.up,
  BowMark.carry,
  BowMark.carry,
  BowMark.down,
  BowMark.rest,
  BowMark.up,
  BowMark.carry,
  BowMark.down,
];

// Use a transparent backdrop so the stroke silhouettes are testable
// independently of device font rasterisation.
Future<Uint8List> _render(ScoreCanvasPainter painter, int height) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  painter.paint(canvas, Size(640, height.toDouble()));
  final picture = recorder.endRecording();
  final image = await picture.toImage(640, height);
  final data = await image.toByteData();
  picture.dispose();
  image.dispose();
  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Strokes include all carries and stop at rests and inclusive cuts', () {
    final score = SampleScores.openStringsWarmup;
    final full = ScoreCanvasPainter(
      score: score,
      activeNoteIndex: 1,
      bowMarks: _marks,
    );
    final clip = ScoreCanvasPainter(
      score: score,
      activeNoteIndex: 1,
      bowMarks: _marks,
      rangeStart: 1,
      rangeEnd: 2,
    );
    expect(full.bowStrokes.map((s) => (s.first, s.last)), [
      (0, 0),
      (1, 3),
      (4, 4),
      (6, 7),
      (8, 8),
    ]);
    expect(clip.bowStrokes.toList(), [(first: 1, last: 2, mark: BowMark.up)]);
    expect(clip.shouldRepaint(full), isTrue);
    final plain = ScoreCanvasPainter(score: score, activeNoteIndex: 1);
    expect(plain.bowStrokes, isEmpty);
    expect(plain.shouldRepaint(full), isTrue);
    final invalid = ScoreCanvasPainter(
      score: score,
      activeNoteIndex: 1,
      bowMarks: const [BowMark.down],
    );
    expect(invalid.bowStrokes, isEmpty);
  });

  test('Full-score phrasing can start inside a bow without extending left', () {
    final score = CompanionScores.all.firstWhere((s) => s.id == 'cp_ago');
    final plan = PhrasePlan.forScore(score)!;
    final start = plan.marks.indexOf(BowMark.carry);
    expect(start, greaterThan(0));
    final painter = ScoreCanvasPainter(
      score: score,
      activeNoteIndex: start,
      rangeStart: start,
      rangeEnd: start,
      bowMarks: plan.startingAt(start),
    );
    expect(painter.bowStrokes.single.first, start);
    expect(painter.bowStrokes.single.last, start);
    expect(painter.bowStrokes.single.mark, isNot(BowMark.carry));
  });

  test(
    'Selection brackets and dimming apply even with no suggested bowings',
    () async {
      final score = SampleScores.openStringsWarmup;
      final data = await _render(
        ScoreCanvasPainter(
          score: score,
          activeNoteIndex: 1,
          rangeStart: 1,
          rangeEnd: 2,
        ),
        230,
      );
      int red(int x, int y) => data[(640 * y + x) * 4];
      int alpha(int x, int y) => data[(640 * y + x) * 4 + 3];
      // Both brackets must span the middle of the staff.
      expect(red(117, 100), closeTo(171, 2));
      expect(red(233, 100), closeTo(171, 2));
      // Muted and active labels are both legible but use different ink.
      int darkest(int x) => [
        for (int i = x - 12; i < x + 12; i++)
          for (int y = 177; y < 194; y++)
            if (alpha(i, y) > 230) red(i, y),
      ].reduce((a, b) => a < b ? a : b);
      expect(darkest(85), greaterThan(140));
      expect(darkest(143), lessThan(90));
    },
  );

  for (final height in [120, 230]) {
    test(
      'Down bow has a square cap, up bow a V and carries one continuous slur at $height',
      () async {
        final score = SampleScores.openStringsWarmup;
        final data = await _render(
          ScoreCanvasPainter(
            score: score,
            activeNoteIndex: 2,
            bowMarks: _marks,
          ),
          height,
        );
        final row = (height / 12).clamp(11.0, 17.0);
        int alpha(int x, int y) => data[(640 * y + x) * 4 + 3];
        final cap = (row * .2 + 1).floor();
        expect(alpha(85, cap), greaterThan(220));
        expect(alpha(143, cap), 0);
        expect(alpha(143, (row * 1.1).floor()), greaterThan(80));
        expect(alpha(201, cap), 0);
        for (final x in [153, 174, 201, 215, 240]) {
          expect([
            for (int y = (row * 1.25).floor(); y < (row * 2).ceil(); y++)
              alpha(x, y),
          ], contains(greaterThan(100)));
        }
      },
    );

    test(
      'Extreme notes, live trace and cents stay out of the bow lane at $height',
      () async {
        final score = MusicalScore(
          id: 'extreme',
          title: 'Test',
          composer: 'Test',
          measures: [
            ScoreMeasure(
              number: 1,
              notes: [
                for (final (i, midi) in [84, 36, 84, 36].indexed)
                  ScoreNote(
                    id: i + 1,
                    midi: midi,
                    noteName: 'C',
                    octave: midi ~/ 12 - 1,
                    durationBeats: 1,
                    startBeat: i.toDouble(),
                    measureNumber: 1,
                  ),
              ],
            ),
          ],
        );
        final clean = await _render(
          ScoreCanvasPainter(
            score: score,
            activeNoteIndex: 1,
            bowMarks: _marks.take(4).toList(),
          ),
          height,
        );
        for (final note in score.allNotes) {
          note
            ..isEvaluated = true
            ..detectedCents = 120
            ..evaluationStatus = PitchStatus.sharp;
        }
        final tracked = await _render(
          ScoreCanvasPainter(
            score: score,
            activeNoteIndex: 1,
            bowMarks: _marks.take(4).toList(),
            pitchTrajectory: [
              for (final (i, n) in score.allNotes.indexed)
                PitchTrajectoryPoint(
                  x: 85 + 58.0 * i,
                  y: ScoreCanvasPainter.getYForNote(n) - 36,
                  cents: 144,
                  status: PitchStatus.sharp,
                  noteIndex: i,
                ),
            ],
            pitchCandles: [
              NotePitchCandle(noteIndex: 0, openCents: 0)
                ..addSample(150)
                ..addSample(-120),
            ],
          ),
          height,
        );
        final laneEnd =
            (2.2 * (height / 12).clamp(11.0, 17.0)).floor() * 640 * 4;
        expect(tracked.sublist(0, laneEnd), clean.sublist(0, laneEnd));
        expect(tracked.sublist(laneEnd), isNot(equals(clean.sublist(laneEnd))));
      },
    );
  }

  testWidgets('long score scroll preserves accidentals, ties and hit testing', (
    tester,
  ) async {
    final score = MusicalScore(
      id: 'long',
      title: 'Long score',
      composer: '',
      measures: [
        for (var bar = 0; bar < 10; bar++)
          ScoreMeasure(
            number: bar + 1,
            notes: [
              for (var i = 0; i < 16; i++)
                ScoreNote(
                  id: 16 * bar + i,
                  midi: i == 0
                      ? 54
                      : i == 12 || i == 13
                      ? 53
                      : 52,
                  noteName: i == 0
                      ? 'F#'
                      : i == 12 || i == 13
                      ? 'F'
                      : 'E',
                  octave: 3,
                  tiedFromPrevious: i == 13,
                  startBeat: bar * 4.0 + i * .25,
                  durationBeats: .25,
                  measureNumber: bar + 1,
                ),
            ],
          ),
      ],
    );
    final taps = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            height: 190,
            child: SheetMusicWidget(
              score: score,
              activeNoteIndex: 0,
              onNoteTapped: taps.add,
            ),
          ),
        ),
      ),
    );
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    const target = 16 * 6 + 12;
    const offset = target * ScoreCanvasPainter.noteSpacing;
    scroll.position.jumpTo(offset);
    await tester.pumpAndSettle();
    final origin = tester.getTopLeft(find.byType(SheetMusicWidget));
    await tester.tapAt(origin + const Offset(85, 75));
    expect(taps, [target]);

    final painter = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<ScoreCanvasPainter>()
        .single;
    expect(painter.viewport?.offset, offset);
    Future<Uint8List> section(ScoreCanvasPainter p) async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..translate(-offset, 0);
      p.paint(canvas, const Size(9500, 190));
      final picture = recorder.endRecording();
      final image = await picture.toImage(320, 190);
      final data = await image.toByteData();
      image.dispose();
      picture.dispose();
      return data!.buffer.asUint8List();
    }

    final match = await tester.runAsync(() async {
      final clipped = await section(painter);
      final full = await section(
        ScoreCanvasPainter(score: score, activeNoteIndex: 0),
      );
      return listEquals(clipped, full);
    });
    expect(match, isTrue);
  });

  testWidgets('Compact range permits both endpoints but ignores outside taps', (
    tester,
  ) async {
    final taps = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            height: 120,
            child: SheetMusicWidget(
              score: SampleScores.openStringsWarmup,
              activeNoteIndex: 1,
              rangeStart: 1,
              rangeEnd: 2,
              bowMarks: _marks,
              onNoteTapped: taps.add,
            ),
          ),
        ),
      ),
    );
    final origin = tester.getTopLeft(find.byType(SheetMusicWidget));
    for (int i = 0; i < 4; i++) {
      await tester.tapAt(origin + Offset(85 + 58.0 * i, 65));
    }
    expect(taps, [1, 2]);
    expect(tester.takeException(), isNull);
  });
}
