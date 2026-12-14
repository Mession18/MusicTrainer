import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/audio/note_converter.dart';
import '../core/instruments/instrument.dart';
import '../core/score/score_model.dart';
import '../core/score/phrase_plan.dart';

/// Represents a single live pitch point for the real-time intonation trajectory curve
class PitchTrajectoryPoint {
  final double x;
  final double y;
  final double cents;
  final PitchStatus status;
  final int noteIndex;

  const PitchTrajectoryPoint({
    required this.x,
    required this.y,
    required this.cents,
    required this.status,
    required this.noteIndex,
  });
}

/// Per-note OHLC pitch candle (like a stock candlestick / K-line chart).
/// Records the open, close, high, low pitch deviations (in cents) during
/// the time the student is playing that note.
class NotePitchCandle {
  final int noteIndex;
  double openCents; // First detected pitch deviation (cents from target)
  double closeCents; // Last detected pitch deviation
  double highCents; // Highest pitch deviation (most sharp)
  double lowCents; // Lowest pitch deviation (most flat)
  int sampleCount;

  NotePitchCandle({
    required this.noteIndex,
    required this.openCents,
    this.closeCents = 0.0,
    this.highCents = double.negativeInfinity,
    this.lowCents = double.infinity,
    this.sampleCount = 0,
  });

  void addSample(double cents) {
    if (sampleCount == 0) openCents = cents;
    closeCents = cents;
    if (cents > highCents) highCents = cents;
    if (cents < lowCents) lowCents = cents;
    sampleCount++;
  }

  /// True if at least 2 samples recorded (enough for a meaningful candle)
  bool get isValid => sampleCount >= 2;
}

class SheetMusicWidget extends StatefulWidget {
  final MusicalScore score;
  final int activeNoteIndex;
  final NoteInfo? currentDetectedNote;
  final List<PitchTrajectoryPoint> pitchTrajectory;
  final List<NotePitchCandle> pitchCandles;
  final List<BowMark>? bowMarks;
  final int rangeStart;
  final int? rangeEnd;
  final ValueChanged<int>? onNoteTapped;

  const SheetMusicWidget({
    super.key,
    required this.score,
    required this.activeNoteIndex,
    this.currentDetectedNote,
    this.pitchTrajectory = const [],
    this.pitchCandles = const [],
    this.bowMarks,
    this.rangeStart = 0,
    this.rangeEnd,
    this.onNoteTapped,
  });

  @override
  State<SheetMusicWidget> createState() => _SheetMusicWidgetState();
}

class _SheetMusicWidgetState extends State<SheetMusicWidget> {
  ScrollController? _controller;
  double? _previousWidth;

  double _offset(double width, double maxOffset) {
    if (widget.activeNoteIndex <= 0) return 0;
    final targetX =
        ScoreCanvasPainter.firstX +
        widget.activeNoteIndex * ScoreCanvasPainter.noteSpacing;
    return (targetX - width / 2).clamp(0.0, maxOffset);
  }

  @override
  void didUpdateWidget(covariant SheetMusicWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.score != widget.score) {
      _recenterAfterLayout();
    } else if (oldWidget.activeNoteIndex != widget.activeNoteIndex) {
      _scrollToActiveNote(animate: true);
    }
  }

  void _recenterAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scrollToActiveNote();
    });
  }

  void _scrollToActiveNote({bool animate = false}) {
    final controller = _controller;
    if (controller == null ||
        !controller.hasClients ||
        !controller.position.hasContentDimensions) {
      return;
    }
    final pos = controller.position;
    final target = _offset(pos.viewportDimension, pos.maxScrollExtent);
    if (animate) {
      controller.animateTo(
        target,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
      );
    } else {
      controller.jumpTo(target);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final allNotes = widget.score.allNotes;
      final width = constraints.hasBoundedWidth
          ? constraints.maxWidth
          : MediaQuery.sizeOf(context).width;
      final totalWidth = math.max(
        width,
        140.0 + allNotes.length * ScoreCanvasPainter.noteSpacing,
      );
      final controller = _controller ??= ScrollController(
        initialScrollOffset: _offset(width, totalWidth - width),
        keepScrollOffset: false,
      );
      if (_previousWidth != null && _previousWidth != width) {
        _recenterAfterLayout();
      }
      _previousWidth = width;

      return GestureDetector(
        onTapUp: (details) {
          final scrollOffset = controller.hasClients ? controller.offset : 0.0;
          final absoluteX = details.localPosition.dx + scrollOffset;
          final tappedIndex =
              ((absoluteX -
                          ScoreCanvasPainter.firstX +
                          (ScoreCanvasPainter.noteSpacing / 2)) /
                      ScoreCanvasPainter.noteSpacing)
                  .floor();

          if (tappedIndex >= 0 &&
              tappedIndex < allNotes.length &&
              tappedIndex >= widget.rangeStart &&
              tappedIndex <= (widget.rangeEnd ?? allNotes.length - 1)) {
            widget.onNoteTapped?.call(tappedIndex);
          }
        },
        child: SingleChildScrollView(
          controller: controller,
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: CustomPaint(
            size: Size(totalWidth, 230),
            painter: ScoreCanvasPainter(
              score: widget.score,
              viewport: allNotes.length > 48 ? controller : null,
              activeNoteIndex: widget.activeNoteIndex,
              currentDetectedNote: widget.currentDetectedNote,
              pitchTrajectory: widget.pitchTrajectory,
              pitchCandles: widget.pitchCandles,
              bowMarks: widget.bowMarks,
              rangeStart: widget.rangeStart,
              rangeEnd: widget.rangeEnd,
            ),
          ),
        ),
      );
    },
  );
}

// Pitch range and accidental spelling are fixed even as note feedback
// changes. Index the entire score once so scrolling never changes staff
// height or loses an accidental that was set outside the viewport.
class _StaffIndex {
  final bars = <int>[];
  final naturals = <bool>[];
  final tupletStarts = <int>{};
  final hairpins = <int, (int, int)>{};
  bool markings = false;
  int overhang = 2;
  double minY = ScoreCanvasPainter.staffTop - 17;
  double maxY =
      ScoreCanvasPainter.staffTop + 4 * ScoreCanvasPainter.lineSpacing + 17;
  final bool meterChanges;

  _StaffIndex(MusicalScore score)
    : meterChanges = score.measures.any(
        (m) => ScoreCanvasPainter._changedMeter(score.measures.first, m),
      ) {
    // One continuous wedge per marked run. A viewport or an A–B selection
    // can bisect it without restarting the crescendo at each visible note.
    final notes = score.allNotes;
    for (int i = 0; i < notes.length; i++) {
      final direction = notes[i].expression.hairpin;
      if (direction == 0) continue;
      final first = i;
      while (i + 1 < notes.length &&
          notes[i + 1].expression.hairpin == direction &&
          notes[i + 1].expression.dynamicMark == null) {
        i++;
      }
      for (int j = first; j <= i; j++) {
        hairpins[j] = (first, i);
      }
    }
    final prior = <String, String?>{};
    for (final (index, measure) in score.measures.indexed) {
      prior.clear();
      for (final (local, n) in measure.notes.indexed) {
        final e = n.expression;
        if (e.dynamicMark != null ||
            e.hairpin != 0 ||
            e.slurToNext ||
            e.staccato) {
          markings = true;
        }
        // Group by notation, including rests. Never infer a tuplet from
        // quantized MIDI durations or join fragments across a bar line.
        if (n.tupletIndex == 0 &&
            local + n.tupletCount <= measure.notes.length) {
          final group = measure.notes.getRange(local, local + n.tupletCount);
          if (group.indexed.every(
            (entry) =>
                entry.$2.tupletIndex == entry.$1 &&
                entry.$2.tupletSize == n.tupletSize &&
                entry.$2.tupletCount == n.tupletCount,
          )) {
            tupletStarts.add(bars.length);
            overhang = math.max(overhang, n.tupletCount - 1);
          }
        }
        bars.add(index);
        if (n.isRest) {
          naturals.add(false);
          continue;
        }
        final y = ScoreCanvasPainter.getYForNote(n);
        minY = math.min(minY, y - 12);
        maxY = math.max(maxY, y + 12);
        final location = '${n.noteName[0]}${n.octave}';
        naturals.add(prior[location] != null && n.accidental == null);
        prior[location] = n.accidental;
      }
    }
  }
}

class ScoreCanvasPainter extends CustomPainter {
  static final _layouts = Expando<_StaffIndex>();
  final ScrollController? viewport;
  final MusicalScore score;
  final int activeNoteIndex;
  final NoteInfo? currentDetectedNote;
  final List<PitchTrajectoryPoint> pitchTrajectory;
  final List<NotePitchCandle> pitchCandles;
  final List<BowMark>? bowMarks;
  final int rangeStart;
  final int? rangeEnd;

  ScoreCanvasPainter({
    this.viewport,
    required this.score,
    required this.activeNoteIndex,
    this.currentDetectedNote,
    this.pitchTrajectory = const [],
    this.pitchCandles = const [],
    this.bowMarks,
    this.rangeStart = 0,
    this.rangeEnd,
  }) : super(repaint: viewport);

  static const double staffTop = 85.0;
  static const double lineSpacing = 12.0; // Distance between staff lines
  static const double noteSpacing = 58.0;

  bool _inside(int i) =>
      i >= rangeStart && i <= (rangeEnd ?? score.allNotes.length - 1);
  bool get _hasBows =>
      bowMarks != null && bowMarks!.length == score.allNotes.length;

  /// Each span represents one stroke. A rest or a cut in the practice
  /// range terminates it, even when the full score has a longer slur.
  Iterable<({int first, int last, BowMark mark})> get bowStrokes sync* {
    if (!_hasBows) return;
    final notes = score.allNotes;
    int i = math.max(0, rangeStart);
    final end = math.min(notes.length - 1, rangeEnd ?? notes.length - 1);
    while (i <= end) {
      final mark = bowMarks![i];
      if (notes[i].isRest || mark == BowMark.rest || mark == BowMark.carry) {
        i++;
        continue;
      }
      final start = i++;
      while (i <= end && !notes[i].isRest && bowMarks![i] == BowMark.carry) {
        i++;
      }
      yield (first: start, last: i - 1, mark: mark);
    }
  }

  static const firstX = 85.0;
  static const _bowInk = Color(0xff195d51);
  static const _boundaryInk = Color(0xffab5b20);
  static const _outsideInk = Color(0xffa2aca7);
  static double _x(int index) => firstX + index * noteSpacing;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || score.allNotes.isEmpty) return;
    final notes = score.allNotes;
    final first = score.measures.first;
    final start = math.max(0, rangeStart);
    final end = math.min(notes.length - 1, rangeEnd ?? notes.length - 1);
    final partial = start <= end && (start > 0 || end < notes.length - 1);
    final left = _x(start) - 26;
    final right = _x(end + 1) - 26;

    // Keep pitch and hit-test coordinates in the original staff space.
    // Only that space scales vertically. Reserve separate, legible bands
    // for the stroke row, slurs, signatures, note names, fingers and cents.
    final height = math.max(110.0, size.height);
    final row = (height / 12).clamp(11.0, 17.0);
    final layout = _layouts[score] ??= _StaffIndex(score);
    final changed = layout.meterChanges;
    // Keep the group start visible to the painter until the last hook exits.
    var from = 0, until = notes.length;
    final pos = viewport?.positions.singleOrNull;
    if (pos != null && pos.hasPixels && pos.hasViewportDimension) {
      final offset = (pos.pixels - firstX) / noteSpacing;
      from = math.max(0, offset.floor() - layout.overhang);
      until = math.min(
        notes.length,
        (offset + pos.viewportDimension / noteSpacing).ceil() + 3,
      );
    }
    final headerBottom = row * ((_hasBows ? 2.2 : 1.4) + (changed ? 1 : 0));
    // A score-wide band avoids collisions with bow arcs and meter changes,
    // and keeps the staff stationary when a triplet enters the viewport.
    final markings = layout.markings;
    final expressionTop =
        headerBottom + (layout.tupletStarts.isEmpty ? 0 : row * 1.15);
    final top = expressionTop + (markings ? row * 1.4 : 0);
    final bottom = height - row * 3.15;
    final minY = layout.minY, maxY = layout.maxY;
    final scale = math.min(1.0, (bottom - top) / (maxY - minY));
    // Keep short screens proportional when even the label bands cannot fit.
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(1, size.height / height);
    if (partial) {
      canvas.drawRect(
        Rect.fromLTRB(left, 1, right, bottom + row * 3),
        Paint()..color = const Color(0xfff2f8f5),
      );
    }
    if (_hasBows) _drawBows(canvas, row);

    final headerY = row * .66;
    for (int i = from; i < until; i++) {
      final note = notes[i];
      final x = _x(i);
      final barIndex = layout.bars[i];
      if (i == 0 || barIndex != layout.bars[i - 1]) {
        final current = score.measures[barIndex];
        final bar = i == 0 ? first : score.measures[layout.bars[i - 1]];
        _musicLabel(
          canvas,
          '${current.number}',
          x - 26,
          headerY,
          math.min(row - .5, 11),
          color: const Color(0xff5c7069),
        );
        if (i > 0 && _changedMeter(bar, current)) {
          final clef = switch (current.clef) {
            ScoreClef.bass => 'F',
            ScoreClef.tenor => 'C4',
            ScoreClef.alto => 'C3',
            ScoreClef.treble => 'G',
          };
          _musicLabel(
            canvas,
            '$clef ${current.timeSignatureNumerator}/${current.timeSignatureDenominator}',
            x - 26,
            headerBottom - row / 2,
            math.min(row - 1, 11),
          );
        }
      }
      if (note.tupletIndex == 0 && layout.tupletStarts.contains(i)) {
        _drawTuplet(canvas, i, note.tupletCount, headerBottom, row);
      }
      if (markings) {
        _expression(canvas, note, i, expressionTop, row, layout.hairpins[i]);
      }
      _drawLabels(canvas, note, i, bottom, row);
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, top, size.width, bottom));
    canvas.translate(0, (top + bottom - (minY + maxY) * scale) / 2);
    canvas.scale(1, scale);
    final staffPaint = Paint()
      ..color = Colors.grey.shade600
      ..strokeWidth = math.max(1.2, .85 / scale)
      ..style = PaintingStyle.stroke;
    for (int i = 0; i < 5; i++) {
      final y = staffTop + i * lineSpacing;
      canvas.drawLine(Offset(10, y), Offset(size.width - 10, y), staffPaint);
    }
    _drawClef(canvas, 15, staffTop, first.clef);
    _musicLabel(
      canvas,
      '${first.timeSignatureNumerator}',
      53,
      staffTop + 12,
      19,
    );
    _musicLabel(
      canvas,
      '${first.timeSignatureDenominator}',
      53,
      staffTop + 36,
      19,
    );
    final barPaint = Paint()
      ..color = Colors.grey.shade400
      ..strokeWidth = 1.5;
    for (int i = from; i < until; i++) {
      final note = notes[i];
      final x = _x(i);
      if (i > 0 && note.measureNumber != notes[i - 1].measureNumber) {
        canvas.drawLine(
          Offset(x - 26, staffTop),
          Offset(x - 26, staffTop + 4 * lineSpacing),
          barPaint,
        );
      }
      if (note.isRest) {
        _drawRest(canvas, x, _ink(note, i), note.writtenBeats);
        continue;
      }
      _drawNote(canvas, note, x, i, layout.naturals[i], scale);
    }
    _drawPitchTrajectory(canvas);
    _drawPitchCandles(canvas, from, until);
    canvas.restore();

    if (partial) {
      final bracket = Paint()
        ..color = _boundaryInk
        ..strokeWidth = 2.1
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (final (x, inset) in [(left, 6.0), (right, -6.0)]) {
        canvas.drawPath(
          Path()
            ..moveTo(x + inset, top + 2)
            ..lineTo(x, top + 2)
            ..lineTo(x, bottom - 2)
            ..lineTo(x + inset, bottom - 2),
          bracket,
        );
      }
    }
    canvas.restore();
  }

  static bool _changedMeter(ScoreMeasure a, ScoreMeasure b) =>
      a.clef != b.clef ||
      a.timeSignatureNumerator != b.timeSignatureNumerator ||
      a.timeSignatureDenominator != b.timeSignatureDenominator;

  void _drawTuplet(
    Canvas canvas,
    int first,
    int count,
    double top,
    double row,
  ) {
    // Cutting a practice range through the group does not change the
    // written rhythm. Dim only groups entirely outside the selected range.
    final ink = Iterable.generate(count, (i) => first + i).any(_inside)
        ? const Color(0xff173f37)
        : _outsideInk;
    final left = _x(first) - 7, right = _x(first + count - 1) + 7;
    final center = (left + right) / 2;
    final y = top + row * .55;
    final hook = row * .36;
    canvas.drawPath(
      Path()
        ..moveTo(left, y + hook)
        ..lineTo(left, y)
        ..lineTo(center - 10, y)
        ..moveTo(center + 10, y)
        ..lineTo(right, y)
        ..lineTo(right, y + hook),
      Paint()
        ..color = ink
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    _musicLabel(
      canvas,
      '${score.allNotes[first].tupletSize}',
      center,
      y,
      math.min(row, 14),
      color: ink,
    );
  }

  void _drawBows(Canvas canvas, double row) {
    final fill = Paint();
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    for (final stroke in bowStrokes) {
      final x = _x(stroke.first);
      final end = _x(stroke.last);
      final active =
          stroke.first <= activeNoteIndex && activeNoteIndex <= stroke.last;
      pen.color = fill.color = active ? _boundaryInk : _bowInk;
      final top = row * .2;
      final bottom = row * 1.1;
      if (stroke.mark == BowMark.down) {
        // Square down-bow with a heavier horizontal beam.
        canvas.drawPath(
          Path()
            ..moveTo(x - 6, bottom)
            ..lineTo(x - 6, top + 1)
            ..lineTo(x + 6, top + 1)
            ..lineTo(x + 6, bottom),
          pen,
        );
        canvas.drawRect(Rect.fromLTWH(x - 6.9, top, 13.8, 3.2), fill);
      } else {
        canvas.drawPath(
          Path()
            ..moveTo(x - 6, top)
            ..lineTo(x, bottom)
            ..lineTo(x + 6, top),
          pen,
        );
      }
      if (end > x) {
        final y = row * 1.95;
        final lift = row * .73;
        final edge = math.min(32.0, (end - x) * .2);
        // A single tapered curve links the entire stroke, including barlines.
        canvas.drawPath(
          Path()
            ..moveTo(x, y)
            ..cubicTo(x + edge, y - lift, end - edge, y - lift, end, y)
            ..cubicTo(
              end - edge,
              y - lift + 2.7,
              x + edge,
              y - lift + 2.7,
              x,
              y,
            )
            ..close(),
          fill,
        );
      }
    }
  }

  Color _ink(ScoreNote note, int index) {
    if (!_inside(index)) return _outsideInk;
    if (note.isEvaluated) {
      return switch (note.evaluationStatus) {
        PitchStatus.inTune => const Color(0xff137653),
        PitchStatus.sharp => const Color(0xffa14a0e),
        PitchStatus.flat => const Color(0xff2164a4),
        _ => const Color(0xff788380),
      };
    }
    return index == activeNoteIndex ? const Color(0xff166854) : Colors.black87;
  }

  void _expression(
    Canvas canvas,
    ScoreNote note,
    int index,
    double top,
    double row,
    (int, int)? wedge,
  ) {
    final e = note.expression;
    final x = _x(index);
    final color = _inside(index) ? _bowInk : _outsideInk;
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    if (e.dynamicMark case final mark?) {
      _musicLabel(
        canvas,
        mark,
        x - 12,
        top + .46 * row,
        math.min(12, row - .3),
        color: color,
      );
    }
    if (wedge case (final first, final last)) {
      final mark = score.allNotes[first].expression.dynamicMark;
      final start = _x(first) + (mark == null ? -16 : 8);
      final end = _x(last) + 22;
      final left = first == index ? start : x - noteSpacing / 2;
      final right = last == index ? end : x + noteSpacing / 2;
      double gap(double at) {
        final f = (at - start) / (end - start);
        return (e.hairpin == 1 ? f : 1 - f) * row * .27;
      }

      final y = top + row * .46;
      for (final sign in [-1, 1]) {
        canvas.drawLine(
          Offset(left, y + sign * gap(left)),
          Offset(right, y + sign * gap(right)),
          pen,
        );
      }
    }
    final y = top + row * 1.31;
    if (e.slurToNext && index + 1 < score.allNotes.length) {
      final next = _x(index + 1);
      final depth = row * .52;
      canvas.drawPath(
        Path()
          ..moveTo(x, y - (e.slurFromPrevious ? depth : 0))
          ..quadraticBezierTo(
            (x + next) / 2,
            y - depth * 1.3,
            next,
            y - (score.allNotes[index + 1].expression.slurToNext ? depth : 0),
          ),
        pen,
      );
    }
    if (e.staccato) {
      canvas.drawCircle(Offset(x, y - 1), 2, Paint()..color = color);
    }
  }

  void _drawLabels(
    Canvas canvas,
    ScoreNote note,
    int index,
    double base,
    double row,
  ) {
    final x = _x(index);
    final ink = _ink(note, index);
    final size = math.min(row - 1, 12.0);
    _musicLabel(
      canvas,
      note.displayName,
      x,
      base + .55 * row,
      size,
      color: ink,
    );
    if (note.recommendedFingering case final f?) {
      final finger = f.finger.number;
      final label = finger < 0
          ? '拇指'
          : finger == 0
          ? '空弦'
          : '$finger指';
      _musicLabel(
        canvas,
        '${f.string.name.split(' ')[0]}·$label',
        x,
        base + 1.58 * row,
        size,
        color: _inside(index) ? const Color(0xff8e4e26) : _outsideInk,
      );
    }
    if (!note.isRest && score.instrument != Instrument.cello) {
      final place = score.instrument.placement(
        note.midi,
        preferredString: note.studioString,
        position: note.studioPosition,
      );
      final text = note.pianoFinger != null
          ? '${note.clef == ScoreClef.bass ? "左" : "右"} · ${note.pianoFinger} 指'
          : place == null
          ? (score.instrument.isKeyboard
                ? score.instrument.guide(note.midi).split(' · ').last
                : '高把位')
          : '${NoteConverter.noteNames[score.instrument.openStrings[place.string] % 12]}·${note.studioPosition == 3 ? 'III·' : ''}${place.finger}';
      _musicLabel(
        canvas,
        text,
        x,
        base + 1.58 * row,
        math.min(size, 10.2),
        color: _inside(index) ? const Color(0xff8e4e26) : _outsideInk,
      );
    }
    final cents = note.detectedCents;
    if (_inside(index) && note.isEvaluated && cents != null && cents.isFinite) {
      final tag = note.evaluationStatus == PitchStatus.inTune
          ? '✓ 准'
          : cents > 0
          ? '↑+${cents.toInt()}c'
          : '↓${cents.toInt()}c';
      _musicLabel(
        canvas,
        tag,
        x,
        base + 2.59 * row,
        math.min(row - 1, 11),
        color: ink,
      );
    }
  }

  /// Draws the linear pitch trajectory curve on the staff
  void _drawPitchTrajectory(Canvas canvas) {
    if (pitchTrajectory.length < 2) return;

    for (int i = 0; i < pitchTrajectory.length - 1; i++) {
      final p1 = pitchTrajectory[i];
      final p2 = pitchTrajectory[i + 1];
      if (!_inside(p1.noteIndex) || !_inside(p2.noteIndex)) continue;

      // Don't connect points if jumping backward or across a large gap
      if (p2.x < p1.x || (p2.x - p1.x) > noteSpacing * 1.5) continue;

      Color segmentColor;
      if (p2.status == PitchStatus.inTune) {
        segmentColor = const Color(0xFF2ECC71); // Green
      } else if (p2.status == PitchStatus.sharp) {
        segmentColor = const Color(0xFFE67E22); // Amber
      } else {
        segmentColor = const Color(0xFF3498DB); // Blue
      }

      // Outer glow
      final glowPaint = Paint()
        ..color = segmentColor.withAlpha(80)
        ..strokeWidth = 5.0
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(Offset(p1.x, p1.y), Offset(p2.x, p2.y), glowPaint);

      // Core line
      final corePaint = Paint()
        ..color = segmentColor
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(Offset(p1.x, p1.y), Offset(p2.x, p2.y), corePaint);
    }

    // Draw pulsating indicator on latest pitch point
    final latest = pitchTrajectory.last;
    if (!_inside(latest.noteIndex)) return;
    Color dotColor = latest.status == PitchStatus.inTune
        ? const Color(0xFF2ECC71)
        : const Color(0xFFE67E22);
    canvas.drawCircle(
      Offset(latest.x, latest.y),
      6.0,
      Paint()..color = dotColor.withAlpha(100),
    );
    canvas.drawCircle(
      Offset(latest.x, latest.y),
      3.5,
      Paint()..color = dotColor,
    );
  }

  /// Draws K-line candlestick bars per note (股市K线图式音高OHLC).
  /// Each note gets a vertical bar showing:
  ///  - Wick/shadow line: full high-low cents range
  ///  - Body rectangle: open-close cents range
  ///  - Green body = pitch improved (close closer to 0 than open), red = drifted
  void _drawPitchCandles(Canvas canvas, int from, int until) {
    if (pitchCandles.isEmpty) return;

    // Scale matches trajectory: 0.25 pixels per cent (±12.5px for a quarter tone)
    const double centsScale = 0.25;

    for (final candle in pitchCandles) {
      if (!candle.isValid || !_inside(candle.noteIndex)) continue;
      if (candle.noteIndex < from || candle.noteIndex >= until) {
        continue;
      }

      final note = score.allNotes[candle.noteIndex];
      if (note.isRest) continue;

      final double noteX = _x(candle.noteIndex);
      final double targetY = getYForNote(note);

      // Convert cents deviations to Y positions (negative cents = sharp = up on staff)
      final double highY = targetY - (candle.highCents * centsScale);
      final double lowY = targetY - (candle.lowCents * centsScale);
      final double openY = targetY - (candle.openCents * centsScale);
      final double closeY = targetY - (candle.closeCents * centsScale);

      // Determine candle color: green if improved (close nearer to target), red if drifted
      final bool improved = candle.closeCents.abs() <= candle.openCents.abs();
      final Color bodyColor = improved
          ? const Color(0xFF2ECC71) // Green — improved toward target
          : const Color(0xFFE74C3C); // Red — drifted away

      // Draw wick (high-low shadow line) — offset to right of note head
      final double candleX = noteX + 14.0;
      final wickPaint = Paint()
        ..color = bodyColor.withAlpha(160)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(candleX, highY), Offset(candleX, lowY), wickPaint);

      // Draw body (open-close rectangle)
      final double bodyTop = math.min(openY, closeY);
      final double bodyBottom = math.max(openY, closeY);
      final double bodyHeight = math.max(
        2.0,
        bodyBottom - bodyTop,
      ); // Minimum 2px
      const double bodyWidth = 6.0;

      final bodyRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(candleX - bodyWidth / 2, bodyTop, bodyWidth, bodyHeight),
        const Radius.circular(1.5),
      );

      // Fill
      final bodyFillPaint = Paint()
        ..color = bodyColor.withAlpha(improved ? 200 : 180)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(bodyRect, bodyFillPaint);

      // Border
      final bodyStrokePaint = Paint()
        ..color = bodyColor
        ..strokeWidth = 0.8
        ..style = PaintingStyle.stroke;
      canvas.drawRRect(bodyRect, bodyStrokePaint);

      // Draw tiny open/close tick marks
      final tickPaint = Paint()
        ..color = bodyColor
        ..strokeWidth = 1.0;
      // Open tick (left)
      canvas.drawLine(
        Offset(candleX - bodyWidth / 2 - 2, openY),
        Offset(candleX - bodyWidth / 2, openY),
        tickPaint,
      );
      // Close tick (right)
      canvas.drawLine(
        Offset(candleX + bodyWidth / 2, closeY),
        Offset(candleX + bodyWidth / 2 + 2, closeY),
        tickPaint,
      );
    }
  }

  void _musicLabel(
    Canvas canvas,
    String text,
    double x,
    double y,
    double size, {
    Color color = const Color(0xff173f37),
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          color: color,
          fontWeight: FontWeight.bold,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(x - tp.width / 2, y - tp.height / 2));
    tp.dispose();
  }

  void _drawClef(Canvas canvas, double x, double top, ScoreClef clef) {
    // Vector strokes avoid depending on a music font installed by the device.
    final pen = Paint()
      ..color = const Color(0xff173f37)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.translate(x, top);
    final dot = Paint()..color = pen.color;
    switch (clef) {
      case ScoreClef.bass:
        canvas.drawCircle(const Offset(5, 12), 4, dot);
        canvas.drawPath(
          Path()
            ..moveTo(3, 12)
            ..cubicTo(1, -3, 23, -4, 20, 14)
            ..quadraticBezierTo(18, 27, 1, 35),
          pen,
        );
        for (final oy in [6.0, 18.0]) {
          canvas.drawCircle(Offset(26, oy), 1.9, dot);
        }
      case ScoreClef.alto:
      case ScoreClef.tenor:
        if (clef == ScoreClef.alto) canvas.translate(0, lineSpacing);
        canvas.drawLine(
          const Offset(3, -12),
          const Offset(3, 36),
          pen..strokeWidth = 5,
        );
        canvas.drawLine(
          const Offset(9, -12),
          const Offset(9, 36),
          pen..strokeWidth = 1.4,
        );
        for (final dir in [1.0, -1.0]) {
          canvas.drawPath(
            Path()
              ..moveTo(10, 12)
              ..lineTo(15, 12 + 9 * dir)
              ..cubicTo(26, 12 - 3 * dir, 29, 12 + 28 * dir, 15, 12 + 22 * dir),
            pen..strokeWidth = 2.6,
          );
        }
      case ScoreClef.treble:
        canvas.drawPath(
          Path()
            ..moveTo(13, 42)
            ..cubicTo(1, 33, 22, 22, 25, 36)
            ..cubicTo(28, 53, 0, 52, 2, 33)
            ..cubicTo(2, 22, 30, 3, 14, -13)
            ..cubicTo(2, 1, 28, 58, 14, 61)
            ..quadraticBezierTo(4, 63, 7, 55),
          pen..strokeWidth = 2.4,
        );
        canvas.drawCircle(const Offset(7, 55), 3, dot);
    }
    canvas.restore();
  }

  static double getYForNote(ScoreNote note) {
    final letter = 'CDEFGAB'.indexOf(note.noteName[0]);
    if (letter < 0) return getYForMidi(note.midi);
    // D3, A3, C4 and B4 are the center lines of bass, tenor, alto and treble.
    final center = switch (note.clef) {
      ScoreClef.bass => 3 * 7 + 1,
      ScoreClef.tenor => 3 * 7 + 5,
      ScoreClef.alto => 4 * 7,
      ScoreClef.treble => 4 * 7 + 6,
    };
    return staffTop +
        2 * lineSpacing -
        (note.octave * 7 + letter - center) * lineSpacing / 2;
  }

  static ({double base, int dots}) rhythmFor(double beats) {
    for (final base in const [4.0, 2.0, 1.0, .5, .25, .125, .0625]) {
      if ((beats - base).abs() < .0001) return (base: base, dots: 0);
      if ((beats - base * 1.5).abs() < .0001) return (base: base, dots: 1);
      if ((beats - base * 1.75).abs() < .0001) return (base: base, dots: 2);
    }
    return (base: beats, dots: 0);
  }

  void _dots(Canvas canvas, double x, double y, int count, Color color) {
    for (int i = 0; i < count; i++) {
      canvas.drawCircle(Offset(x + 10 + i * 5, y), 1.8, Paint()..color = color);
    }
  }

  /// Computes the vertical Y position on the bass clef staff for a given MIDI note.
  static double getYForMidi(int midi) {
    final diatonicStepsFromD3 = getDiatonicStepsFromD3(midi);
    final centerLineY = staffTop + 2.0 * lineSpacing;
    return centerLineY - (diatonicStepsFromD3 * (lineSpacing / 2.0));
  }

  static int getDiatonicStepsFromD3(int midi) {
    final octave = (midi ~/ 12) - 1;
    final semitone = midi % 12;

    int noteLetterStep;
    switch (semitone) {
      case 0:
      case 1:
        noteLetterStep = 0;
        break; // C
      case 2:
      case 3:
        noteLetterStep = 1;
        break; // D
      case 4:
        noteLetterStep = 2;
        break; // E
      case 5:
      case 6:
        noteLetterStep = 3;
        break; // F
      case 7:
      case 8:
        noteLetterStep = 4;
        break; // G
      case 9:
      case 10:
        noteLetterStep = 5;
        break; // A
      case 11:
        noteLetterStep = 6;
        break; // B
      default:
        noteLetterStep = 0;
    }

    final totalDiatonicSteps = (octave - 3) * 7 + (noteLetterStep - 1);
    return totalDiatonicSteps;
  }

  /// The two lesson staves share a quarter-note axis. A sustained bass
  /// note must not push later right-hand attacks out of alignment.
  void drawHandBar(Canvas canvas, ScoreMeasure bar, double width) {
    final paint = Paint()
      ..color = const Color(0xff9caea5)
      ..strokeWidth = 1.05;
    for (int j = 0; j < 5; j++) {
      final y = staffTop + j * lineSpacing;
      canvas.drawLine(Offset(0, y), Offset(width, y), paint);
    }
    for (final x in [0.0, width]) {
      canvas.drawLine(
        Offset(x, staffTop),
        Offset(x, staffTop + lineSpacing * 4),
        paint,
      );
    }
    _drawClef(canvas, 7, staffTop, bar.clef);
    _musicLabel(canvas, '${bar.timeSignatureNumerator}', 47, staffTop + 12, 18);
    _musicLabel(
      canvas,
      '${bar.timeSignatureDenominator}',
      47,
      staffTop + 36,
      18,
    );
    final layout = _layouts[score] ??= _StaffIndex(score);
    final start = score.allNotes.indexOf(bar.notes.first);
    for (final (local, n) in bar.notes.indexed) {
      final i = start + local;
      final x =
          80 +
          (n.startBeat - bar.startBeat) /
              bar.actualDurationBeats *
              (width - 88);
      if (n.isRest) {
        _drawRest(canvas, x, _ink(n, i), n.writtenBeats);
      } else {
        _drawNote(canvas, n, x, i, layout.naturals[i], 1);
        if (n.pianoFinger != null) {
          _musicLabel(
            canvas,
            '${n.pianoFinger}',
            x,
            staffTop - 42,
            14,
            color: bar.clef == ScoreClef.bass
                ? const Color(0xff9f5422)
                : _bowInk,
          );
        }
      }
    }
  }

  void _drawNote(
    Canvas canvas,
    ScoreNote note,
    double x,
    int index,
    bool natural,
    double scale,
  ) {
    final isActive = index == activeNoteIndex && _inside(index);

    final noteY = getYForNote(note);

    if (isActive) {
      final highlight = RRect.fromRectAndRadius(
        Rect.fromLTRB(
          x - 18,
          math.min(staffTop - 8, noteY - 10),
          x + 18,
          math.max(staffTop + 4 * lineSpacing + 8, noteY + 10),
        ),
        const Radius.circular(8),
      );
      canvas.drawRRect(highlight, Paint()..color = const Color(0x23166854));
      canvas.drawRRect(
        highlight,
        Paint()
          ..color = const Color(0x78166854)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    final noteColor = _ink(note, index);

    // Draw Ledger Lines if note is above or below staff
    final ledgerPaint = Paint()
      ..color = _inside(index) ? Colors.grey.shade600 : _outsideInk
      ..strokeWidth = math.max(1.2, .85 / scale);

    if (noteY < staffTop) {
      for (
        double ly = staffTop - lineSpacing;
        ly >= noteY - 2;
        ly -= lineSpacing
      ) {
        canvas.drawLine(Offset(x - 12, ly), Offset(x + 12, ly), ledgerPaint);
      }
    }
    final bottomStaffLine = staffTop + 4.0 * lineSpacing;
    if (noteY > bottomStaffLine) {
      for (
        double ly = bottomStaffLine + lineSpacing;
        ly <= noteY + 2;
        ly += lineSpacing
      ) {
        canvas.drawLine(Offset(x - 12, ly), Offset(x + 12, ly), ledgerPaint);
      }
    }

    final rhythm = rhythmFor(note.writtenBeats);
    // Long values use open heads. Dots are placed in spaces.
    final headPaint = Paint()
      ..color = noteColor
      ..strokeWidth = 2
      ..style = rhythm.base >= 2 ? PaintingStyle.stroke : PaintingStyle.fill;

    canvas.save();
    canvas.translate(x, noteY);
    canvas.rotate(-math.pi / 8.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: 12.0,
        height: (8.5 / scale).clamp(8.5, 13.0),
      ),
      headPaint,
    );
    canvas.restore();

    // Draw Stem
    final stemPaint = Paint()
      ..color = noteColor
      ..strokeWidth = 1.4;

    final dir = noteY >= staffTop + 2 * lineSpacing ? -1.0 : 1.0;
    if (note.tiedFromPrevious &&
        index > 0 &&
        _inside(index - 1) &&
        _inside(index)) {
      final left = x - noteSpacing + 6;
      final previous = getYForNote(score.allNotes[index - 1]);
      canvas.drawPath(
        Path()
          ..moveTo(left, previous - 5 * dir)
          ..cubicTo(
            left + 10,
            previous - 14 * dir,
            x - 16,
            noteY - 14 * dir,
            x - 6,
            noteY - 5 * dir,
          ),
        Paint()
          ..color = noteColor
          ..strokeWidth = 1.7
          ..style = PaintingStyle.stroke,
      );
    }
    if (rhythm.base < 4) {
      final sx = x - 5.5 * dir;
      final sy = noteY + dir * 32;
      canvas.drawLine(Offset(sx, noteY), Offset(sx, sy), stemPaint);
      for (
        double value = .5;
        value >= rhythm.base && value >= .0625;
        value /= 2
      ) {
        final yy = sy - dir * 6 * (math.log(.5 / value) / math.ln2);
        canvas.drawPath(
          Path()
            ..moveTo(sx, yy)
            ..cubicTo(
              sx + 2,
              yy - dir * 8,
              sx + 12,
              yy - dir * 5,
              sx + 8,
              yy - dir * 16,
            ),
          stemPaint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.3,
        );
      }
    }
    _dots(
      canvas,
      x,
      noteY - ((noteY - staffTop) % lineSpacing == 0 ? 6 : 0),
      rhythm.dots,
      noteColor,
    );

    // Spell each alteration explicitly, including cancellation within the bar.
    if (note.accidental != null || natural) {
      _musicLabel(
        canvas,
        switch (note.accidental) {
          '#' => '♯',
          'b' => '♭',
          _ => '♮',
        },
        x - 15,
        noteY - 1,
        18,
        color: noteColor,
      );
    }
  }

  void _drawRest(Canvas canvas, double x, Color color, double duration) {
    final pen = Paint()..color = color;
    const y = staffTop + lineSpacing * 2;
    final rhythm = rhythmFor(duration);
    if (rhythm.base >= 2) {
      canvas.drawRect(
        Rect.fromLTWH(x - 6, rhythm.base >= 4 ? y - lineSpacing : y - 5, 12, 5),
        pen,
      );
    } else if (rhythm.base >= 1) {
      canvas.drawPath(
        Path()
          ..moveTo(x - 3, y - 16)
          ..lineTo(x + 4, y - 6)
          ..lineTo(x - 2, y + 2)
          ..lineTo(x + 4, y + 8)
          ..quadraticBezierTo(x - 8, y + 4, x, y + 16),
        pen
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    } else {
      canvas.drawLine(
        Offset(x + 5, y - 8),
        Offset(x - 2, y + 12),
        pen..strokeWidth = 2,
      );
      for (
        double value = .5;
        value >= rhythm.base && value >= .0625;
        value /= 2
      ) {
        final t = math.log(.5 / value) / math.ln2;
        final center = Offset(x - 3 - 2 * t, y - 6 + 6 * t);
        canvas.drawCircle(center, 2.6, pen);
        canvas.drawLine(center, center + const Offset(8, -2), pen);
      }
    }
    _dots(canvas, x, y - 6, rhythm.dots, color);
  }

  @override
  bool shouldRepaint(covariant ScoreCanvasPainter oldDelegate) {
    return oldDelegate.viewport != viewport ||
        oldDelegate.activeNoteIndex != activeNoteIndex ||
        oldDelegate.rangeStart != rangeStart ||
        oldDelegate.rangeEnd != rangeEnd ||
        oldDelegate.bowMarks != bowMarks ||
        oldDelegate.currentDetectedNote != currentDetectedNote ||
        oldDelegate.pitchTrajectory != pitchTrajectory ||
        oldDelegate.pitchCandles != pitchCandles ||
        oldDelegate.score != score;
  }
}
