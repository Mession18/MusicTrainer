import 'package:cello_practice/core/score/pitch_trace.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/pitch_trace_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MusicalScore _score(int count, {int? rest}) => MusicalScore(
  id: 'trace',
  title: '练习',
  composer: '',
  measures: [
    ScoreMeasure(
      number: 1,
      notes: [
        for (var i = 0; i < count; i++)
          ScoreNote(
            id: i + 100,
            midi: i.isEven ? 50 : 54,
            noteName: i.isEven ? 'D' : 'F#',
            octave: 3,
            durationBeats: 1,
            startBeat: i.toDouble(),
            measureNumber: 1,
            isRest: i == rest,
          ),
      ],
    ),
  ],
);

Finder _column(int index) => find.byKey(ValueKey('trace-note-$index'));

Widget _chart(
  MusicalScore score,
  PitchTrace current, {
  int start = 0,
  int? end,
  PitchTrace? previous,
  double width = 360,
  double scale = 1,
}) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: SizedBox(
          width: width,
          child: PitchTraceChart(
            score: score,
            start: start,
            end: end ?? score.allNotes.length - 1,
            current: current,
            previous: previous,
          ),
        ),
      ),
    ),
  ),
);

PitchProfile? _profile(List<double?> frames, {bool complete = true}) {
  final builder = PitchTraceBuilder();
  for (final f in frames) {
    builder.add(9, f);
  }
  return builder
      .snapshot()
      .withCompleteNotes((i) => i == 9 && complete)
      .profile(9);
}

void main() {
  test(
    'pitch profile trims transients and compares absolute central error',
    () {
      final frames = List<double?>.generate(
        60,
        (i) => i < 6 || i >= 54
            ? -300.0
            : i < 21
            ? -16.0
            : i < 39
            ? -4.0
            : 8.0,
      );
      frames[15] = 1100;
      final profile = _profile(frames)!;
      expect(profile.centerCents, -4);
      expect(profile.driftCents, 24);
      expect(_profile(frames.reversed.toList())!.driftCents, -24);
      final before = _profile(List.filled(42, 19))!;
      expect(before.driftCents, isNull);
      expect(profile.improvementFrom(before), 15);
      expect(before.improvementFrom(profile), -15);
      expect(profile.improvementFrom(null), isNull);
      expect(profile.improvementFrom(_profile(List.filled(90, 8))), isNull);
      final noisy = _profile(List.generate(64, (i) => i.isEven ? 4 : 16));
      expect(noisy, isNotNull);
      expect(profile.improvementFrom(noisy), isNull);
    },
  );

  test(
    'insufficient, interrupted, ambiguous or unstable notes get no profile',
    () {
      expect(_profile(List.filled(31, 10)), isNull);
      expect(_profile(List.filled(60, 10), complete: false), isNull);
      expect(_profile(List.filled(60, null)), isNull);
      expect(_profile(List.filled(60, 1200)), isNull);
      expect(_profile(List.generate(60, (i) => i.isEven ? -30 : 30)), isNull);
      expect(
        _profile(List.generate(100, (i) => i >= 38 && i <= 40 ? null : 1)),
        isNull,
      );
      expect(_profile(List.generate(64, (i) => i % 3 == 0 ? null : 2)), isNull);
      final peak = _profile(
        List.generate(
          60,
          (i) => i < 21
              ? -5
              : i < 39
              ? 26
              : 9,
        ),
      );
      expect(peak!.driftCents, isNull);
    },
  );

  test(
    'frames retain gaps and snapshot remains immutable across seeks and loops',
    () {
      final trace = PitchTraceBuilder()
        ..add(6, null)
        ..add(7, double.nan)
        ..add(7, -12)
        ..add(7, null)
        ..add(7, 2)
        ..add(7, double.infinity)
        ..add(8, 0);

      final first = trace.snapshot();
      expect(first[6], isNull);
      expect(first.hasData(0, 6), isFalse);
      expect(first.hasData(7, 7), isTrue);
      expect(first[7], [null, -12, null, 2, null]);
      expect(() => first[7]![1] = 0, throwsUnsupportedError);

      trace
        ..add(7, 40)
        ..restart(8)
        ..add(8, -6);
      final second = trace.snapshot();
      expect(second[7]!.last, 40);
      expect(second[8], [-6]);
      trace.clear();
      expect(trace.snapshot().isEmpty, isTrue);
      expect(first[7]!.length, 5);
      expect(first[8], [0]);
    },
  );

  test('truncation drops the whole note, never normalizes a clipped tail', () {
    final trace = PitchTraceBuilder()..add(1, -1);
    for (int i = 0; i <= PitchTraceBuilder.maxNoteFrames; i++) {
      trace.add(2, 10);
    }
    trace
      ..add(2, 20)
      ..add(3, 15);
    final take = trace.snapshot();
    expect(take.truncated, isTrue);
    expect(take[1], [-1]);
    expect(take[2], isNull);
    expect(take[3], [15]);
    trace
      ..restart(2)
      ..add(2, -7);
    expect(trace.snapshot()[2], [-7]);
    expect(trace.snapshot().truncated, isFalse);
  });

  test('one frame budget per pass, including unvoiced time', () {
    final trace = PitchTraceBuilder();
    for (int i = 0; i < PitchTraceBuilder.maxFrames; i++) {
      trace.add(i ~/ 100, i == 0 ? -2 : null);
    }
    trace.add(5000, 8);
    final take = trace.snapshot();
    expect(take.truncated, isTrue);
    expect(take[0]!.first, -2);
    expect(take[5000], isNull);
    trace
      ..clear()
      ..add(5000, 0);
    expect(trace.snapshot().truncated, isFalse);
    expect(trace.snapshot()[5000], [0]);
  });

  testWidgets(
    'do not infer a current trace from other bars, rests or a previous take',
    (tester) async {
      final score = _score(5, rest: 1);
      final trace =
          (PitchTraceBuilder()
                ..add(0, 8)
                ..add(1, 4)
                ..add(2, null))
              .snapshot();
      final old = (PitchTraceBuilder()..add(2, 6)).snapshot();
      await tester.pumpWidget(_chart(score, trace, start: 1, previous: old));
      expect(find.text('音准轨迹'), findsNothing);
      await tester.pumpWidget(_chart(score, trace, previous: old));
      expect(find.text('音准轨迹'), findsOneWidget);
      expect(find.textContaining('上轮'), findsNothing);
    },
  );

  testWidgets(
    'relative frame positions align at different speeds and lines break on dropouts',
    (tester) async {
      final score = _score(1);
      final trace = PitchTraceBuilder();
      final previous = PitchTraceBuilder();
      for (final c in <double?>[null, 8, 11, null, -8]) {
        trace.add(0, c);
      }
      for (var i = 0; i < 15; i++) {
        previous.add(0, i == 4 || i == 5 ? 0 : null);
      }
      await tester.pumpWidget(
        _chart(score, trace.snapshot(), previous: previous.snapshot()),
      );
      final plot = tester.widget<CustomPaint>(
        find.descendant(
          of: _column(0),
          matching: find.byKey(const ValueKey('trace-plot')),
        ),
      );
      final canvas = TestRecordingCanvas();
      plot.painter!.paint(canvas, const Size(106, 106));
      final segments = [
        for (final call in canvas.invocations)
          if (call.invocation.memberName == #drawLine &&
              (call.invocation.positionalArguments.last as Paint).strokeWidth >
                  1)
            call.invocation.positionalArguments.first as Offset,
      ];
      expect(segments, hasLength(2));
      // 4.5 / 15 and 1.5 / 5 are at the same position within the note.
      expect(segments.first.dx, closeTo(segments.last.dx, .001));
      expect(segments.first.dx, closeTo(33, .001));
      expect(segments.first.dy, greaterThan(segments.last.dy));
      final lastPoint = canvas.invocations.last.invocation;
      expect(lastPoint.memberName, #drawCircle);
      expect(
        (lastPoint.positionalArguments.first as Offset).dx,
        closeTo(93, .001),
      );
    },
  );

  testWidgets(
    'tap a note for raw medians, handle absent readings and reset on range change',
    (tester) async {
      final score = _score(5, rest: 2);
      final current =
          (PitchTraceBuilder()
                ..add(0, 3)
                ..add(1, 200)
                ..add(1, 24)
                ..add(3, -15))
              .snapshot();
      final past =
          (PitchTraceBuilder()
                ..add(0, -30)
                ..add(1, null)
                ..add(1, 8))
              .snapshot();
      await tester.pumpWidget(_chart(score, current, previous: past));
      expect(find.text('上轮 -30'), findsOneWidget);
      expect(find.textContaining('超过 ±50'), findsOneWidget);
      await tester.tap(_column(1));
      await tester.pump();
      expect(find.text('F#3 中位偏差'), findsOneWidget);
      expect(find.text('本轮 +112'), findsOneWidget);
      expect(find.text('上轮 +8'), findsOneWidget);
      await tester.tap(_column(2));
      await tester.pump();
      expect(find.textContaining('休止 ·'), findsOneWidget);
      await tester.tap(_column(3));
      await tester.pump();
      expect(find.text('上轮 —'), findsOneWidget);
      await tester.pumpWidget(_chart(score, current, end: 0, previous: past));
      expect(find.text('本轮 +3'), findsOneWidget);
      expect(find.textContaining('超过 ±50'), findsNothing);
    },
  );

  testWidgets(
    'large type on a narrow screen pages only the displayed excerpt',
    (tester) async {
      final trace =
          (PitchTraceBuilder()
                ..add(1002, 9)
                ..add(1006, -16))
              .snapshot();
      await tester.pumpWidget(
        _chart(
          _score(1200),
          trace,
          start: 1002,
          end: 1199,
          width: 288,
          scale: 1.35,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(_column(1002), findsOneWidget);
      expect(_column(1006), findsNothing);
      await tester.tap(find.byTooltip('下一组音符'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_column(1006), findsOneWidget);
      expect(find.text('本轮 -16'), findsOneWidget);
      await tester.tap(find.byTooltip('上一组音符'));
      await tester.pumpAndSettle();
      expect(_column(1002), findsOneWidget);
    },
  );
}
