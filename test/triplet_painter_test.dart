import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/sheet_music_painter.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _width = 480;
const _first = ScoreCanvasPainter.firstX;
const _step = ScoreCanvasPainter.noteSpacing;

MusicalScore _score({
  int bars = 1,
  double written = 1,
  bool meterChange = false,
  bool tuplets = true,
  bool rest = true,
}) {
  // In each bar, three notes in the time of two, then three ordinary
  // values of the same printed duration for direct glyph comparisons.
  final measures = <ScoreMeasure>[];
  var time = 0.0;
  for (int bar = 1; bar <= bars; bar++) {
    final notes = <ScoreNote>[];
    for (int i = 0; i < 6; i++) {
      final silent = rest && i % 3 == 1;
      final duration = i < 3 ? written * 2 / 3 : written;
      notes.add(
        ScoreNote(
          id: (bar - 1) * 6 + i + 1,
          midi: silent ? 0 : 52,
          noteName: silent ? 'R' : 'E',
          octave: silent ? 0 : 3,
          durationBeats: duration,
          startBeat: time,
          measureNumber: bar,
          isRest: silent,
          tripletIndex: tuplets && i < 3 ? i : null,
        ),
      );
      time += duration;
    }
    final doubleMeter = meterChange && bar.isEven;
    measures.add(
      ScoreMeasure(
        number: bar,
        timeSignatureNumerator: doubleMeter ? 10 : 5,
        timeSignatureDenominator: ((doubleMeter ? 8 : 4) / written).round(),
        notes: notes,
      ),
    );
  }
  return MusicalScore(
    id: 'tuplet',
    title: 'Triplets',
    composer: '',
    measures: measures,
  );
}

Future<Uint8List> _render(
  ScoreCanvasPainter painter,
  int height, {
  double offset = 0,
  int width = _width,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..translate(-offset, 0);
  painter.paint(
    canvas,
    Size(140 + painter.score.allNotes.length * _step, height.toDouble()),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final data = await image.toByteData();
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

int _alpha(Uint8List pixels, int x, int y) => pixels[(_width * y + x) * 4 + 3];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Notes and rests use the written value, with a single bracket and numeral',
    () async {
      for (final written in [4.0, 2.0, 1.0, .5, .25]) {
        final score = _score(written: written);
        final pixels = await _render(
          ScoreCanvasPainter(score: score, activeNoteIndex: -1),
          230,
        );
        // Half and whole note heads, stems, flags and all rest shapes
        // must match their ordinary counterparts below the bracket.
        for (int i = 0; i < 3; i++) {
          final note = score.allNotes[i];
          expect(note.durationBeats, closeTo(written * 2 / 3, 1e-8));
          expect(note.writtenBeats, closeTo(written, 1e-8));
          List<int> glyph(int index) {
            final x = (_first + _step * index).toInt();
            return [
              for (int row = 51; row < 173; row++)
                // Exclude the extra digit of the 5/16 time signature.
                for (int col = x - 11; col <= x + 11; col++)
                  _alpha(pixels, col, row),
            ];
          }

          final a = glyph(i), b = glyph(i + 3);
          // Translating a curved edge can change antialiasing by a few
          // alpha levels. Allow less than one opaque pixel across the glyph.
          var difference = 0;
          for (int k = 0; k < a.length; k++) {
            difference += (a[k] - b[k]).abs();
          }
          expect(difference, lessThan(255), reason: 'value $written at $i');
        }
        // Check both hook ends, the gap around 3, and the ordinary group.
        final y = (17 * (1.4 + .55)).floor();
        for (final x in [78, 110, 143, 176, 208]) {
          expect(_alpha(pixels, x, y), greaterThan(80), reason: 'x=$x');
        }
        for (final x in [78, 208]) {
          expect(_alpha(pixels, x, y + 4), greaterThan(80));
        }
        for (final x in [134, 151, 230, 259, 317, 375]) {
          expect(_alpha(pixels, x, y), 0, reason: 'x=$x at $written');
        }
      }
    },
  );

  for (final height in [110, 158, 230]) {
    test(
      'Brackets avoid bar numbers, meter and bow arcs at height $height',
      () async {
        Future<Uint8List> render(bool tuplets) => _render(
          ScoreCanvasPainter(
            score: _score(
              bars: 2,
              meterChange: true,
              tuplets: tuplets,
              rest: false,
            ),
            activeNoteIndex: 0,
            bowMarks: [
              for (int i = 0; i < 4; i++) ...[
                BowMark.down,
                BowMark.carry,
                BowMark.carry,
              ],
            ],
          ),
          height,
        );
        final triplet = await render(true);
        final plain = await render(false);
        final row = (height / 12).clamp(11.0, 17.0);
        final header = (row * 3.2).floor() * _width * 4;
        expect(
          listEquals(triplet.sublist(0, header), plain.sublist(0, header)),
          isTrue,
        );
        final y = (row * (3.2 + .55)).floor();
        expect(_alpha(triplet, 143, y), greaterThan(80));
        expect(_alpha(triplet, 110, y), greaterThan(80));
        expect(
          _alpha(triplet, 427, y),
          greaterThan(80),
        ); // next bar's left hook
      },
    );
  }

  test(
    'A one-rest selection retains the entire rhythmic group and dims the next',
    () async {
      final bytes = await _render(
        ScoreCanvasPainter(
          score: _score(bars: 2),
          activeNoteIndex: 1,
          rangeStart: 1,
          rangeEnd: 1,
        ),
        230,
      );
      final y = (17 * (1.4 + .55)).floor();
      int red(int x) => bytes[(_width * y + x) * 4];
      // The two arms extend beyond both selection edges.
      expect(red(100), lessThan(50));
      expect(red(190), lessThan(50));
      expect(red(448), greaterThan(110));
    },
  );

  testWidgets('The scrolling painter retains either end of a clipped triplet', (
    tester,
  ) async {
    const width = 240, height = 158;
    final score = _score(bars: 20);
    final taps = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: width.toDouble(),
            height: height.toDouble(),
            child: SheetMusicWidget(
              score: score,
              activeNoteIndex: 0,
              onNoteTapped: taps.add,
            ),
          ),
        ),
      ),
    );
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    final painter = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<ScoreCanvasPainter>()
        .single;
    expect(painter.viewport, isNotNull);
    const start = 60;
    const x = _first + start * _step;
    for (final offset in [x - width + 1, x + _step, x + 2 * _step + 2]) {
      position.jumpTo(offset);
      await tester.pumpAndSettle();
      final same = await tester.runAsync(() async {
        final cropped = await _render(
          painter,
          height,
          offset: offset,
          width: width,
        );
        final full = await _render(
          ScoreCanvasPainter(score: score, activeNoteIndex: 0),
          height,
          offset: offset,
          width: width,
        );
        return listEquals(cropped, full);
      });
      expect(same, isTrue, reason: 'offset $offset');
    }
    position.jumpTo(x - 30);
    await tester.pumpAndSettle();
    final origin = tester.getTopLeft(find.byType(SheetMusicWidget));
    for (int i = 0; i < 3; i++) {
      await tester.tapAt(origin + Offset(30 + i * _step, 80));
    }
    expect(taps, [start, start + 1, start + 2]);
    expect(tester.takeException(), isNull);
  });
}
