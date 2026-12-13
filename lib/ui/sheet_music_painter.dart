import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/audio/note_converter.dart';
import '../core/score/score_model.dart';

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
  final ValueChanged<int>? onNoteTapped;

  const SheetMusicWidget({
    super.key,
    required this.score,
    required this.activeNoteIndex,
    this.currentDetectedNote,
    this.pitchTrajectory = const [],
    this.pitchCandles = const [],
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
        85.0 + widget.activeNoteIndex * ScoreCanvasPainter.noteSpacing;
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
              ((absoluteX - 85.0 + (ScoreCanvasPainter.noteSpacing / 2)) /
                      ScoreCanvasPainter.noteSpacing)
                  .floor();

          if (tappedIndex >= 0 && tappedIndex < allNotes.length) {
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
              activeNoteIndex: widget.activeNoteIndex,
              currentDetectedNote: widget.currentDetectedNote,
              pitchTrajectory: widget.pitchTrajectory,
              pitchCandles: widget.pitchCandles,
            ),
          ),
        ),
      );
    },
  );
}

class ScoreCanvasPainter extends CustomPainter {
  final MusicalScore score;
  final int activeNoteIndex;
  final NoteInfo? currentDetectedNote;
  final List<PitchTrajectoryPoint> pitchTrajectory;
  final List<NotePitchCandle> pitchCandles;

  ScoreCanvasPainter({
    required this.score,
    required this.activeNoteIndex,
    this.currentDetectedNote,
    this.pitchTrajectory = const [],
    this.pitchCandles = const [],
  });

  static const double staffTop = 85.0;
  static const double lineSpacing = 12.0; // Distance between staff lines
  static const double noteSpacing = 58.0;

  @override
  void paint(Canvas canvas, Size size) {
    final staffPaint = Paint()
      ..color = Colors.grey.shade600
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    if (size.isEmpty) return;
    canvas.save();
    // Keep the horizontal hit-test scale unchanged on compact screens.
    canvas.scale(1.0, math.min(1.0, size.height / 207));
    // 1. Draw 5 staff lines
    for (int i = 0; i < 5; i++) {
      final y = staffTop + i * lineSpacing;
      canvas.drawLine(Offset(10, y), Offset(size.width - 10, y), staffPaint);
    }

    final first = score.measures.firstOrNull;
    if (first != null) {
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
    }

    // 3. Draw Notes & Measure Bars
    double currentX = 85.0;
    int currentMeasureNum = first?.number ?? 1;
    int barIndex = 0;
    final priorAlterations = <String, String?>{};

    for (int i = 0; i < score.allNotes.length; i++) {
      final note = score.allNotes[i];

      // Draw measure bar if measure changed
      if (note.measureNumber != currentMeasureNum) {
        currentMeasureNum = note.measureNumber;
        priorAlterations.clear();
        final previous = score.measures[barIndex];
        final bar = score.measures[++barIndex];
        if (previous.clef != bar.clef ||
            previous.timeSignatureNumerator != bar.timeSignatureNumerator ||
            previous.timeSignatureDenominator != bar.timeSignatureDenominator) {
          final clefName = switch (bar.clef) {
            ScoreClef.bass => 'F',
            ScoreClef.tenor => 'C',
            ScoreClef.treble => 'G',
          };
          _musicLabel(
            canvas,
            '$clefName ${bar.timeSignatureNumerator}/${bar.timeSignatureDenominator}',
            currentX - 21,
            staffTop - 31,
            11,
          );
        }
        final barPaint = Paint()
          ..color = Colors.grey.shade400
          ..strokeWidth = 1.5;
        canvas.drawLine(
          Offset(currentX - 26, staffTop),
          Offset(currentX - 26, staffTop + 4 * lineSpacing),
          barPaint,
        );

        // Measure number text
        final textPainter = TextPainter(
          text: TextSpan(
            text: '$currentMeasureNum',
            style: TextStyle(
              color: Colors.grey.shade500,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        textPainter.paint(canvas, Offset(currentX - 12, staffTop - 18));
      }

      final isActive = (i == activeNoteIndex);
      final location = '${note.noteName[0]}${note.octave}';
      final natural =
          priorAlterations[location] != null && note.accidental == null;
      _drawNote(canvas, note, currentX, isActive, natural);
      priorAlterations[location] = note.accidental;

      currentX += noteSpacing;
    }

    // 4. Draw Real-time Pitch Trajectory Curve (音频高低走线 ECG心电图式连续音高线)
    _drawPitchTrajectory(canvas);

    // 5. Draw K-line Candlestick per note (股市K线图式 音高OHLC柱)
    _drawPitchCandles(canvas);
    canvas.restore();
  }

  /// Draws the linear pitch trajectory curve on the staff
  void _drawPitchTrajectory(Canvas canvas) {
    if (pitchTrajectory.length < 2) return;

    for (int i = 0; i < pitchTrajectory.length - 1; i++) {
      final p1 = pitchTrajectory[i];
      final p2 = pitchTrajectory[i + 1];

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
  void _drawPitchCandles(Canvas canvas) {
    if (pitchCandles.isEmpty) return;

    // Scale matches trajectory: 0.25 pixels per cent (±12.5px for a quarter tone)
    const double centsScale = 0.25;

    for (final candle in pitchCandles) {
      if (!candle.isValid) continue;
      if (candle.noteIndex < 0 || candle.noteIndex >= score.allNotes.length) {
        continue;
      }

      final note = score.allNotes[candle.noteIndex];
      if (note.isRest) continue;

      final double noteX = 85.0 + candle.noteIndex * noteSpacing;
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
      case ScoreClef.tenor:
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
    // D3, A3 and B4 are the center lines of bass, tenor and treble.
    final center = switch (note.clef) {
      ScoreClef.bass => 3 * 7 + 1,
      ScoreClef.tenor => 3 * 7 + 5,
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

  void _drawNote(
    Canvas canvas,
    ScoreNote note,
    double x,
    bool isActive,
    bool natural,
  ) {
    if (note.isRest) {
      _drawRest(canvas, x, isActive, note.durationBeats);
      return;
    }

    final noteY = getYForNote(note);

    // Active Note Highlight Column
    if (isActive) {
      final highlightPaint = Paint()
        ..color = const Color(0xFF166854).withAlpha(35)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x, staffTop + 2 * lineSpacing),
            width: 34,
            height: 120,
          ),
          const Radius.circular(8),
        ),
        highlightPaint,
      );

      // Focus border
      final borderPaint = Paint()
        ..color = const Color(0xFF166854).withAlpha(120)
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x, staffTop + 2 * lineSpacing),
            width: 34,
            height: 120,
          ),
          const Radius.circular(8),
        ),
        borderPaint,
      );
    }

    // Color based on evaluation status
    Color noteColor = Colors.black87;
    if (note.isEvaluated) {
      switch (note.evaluationStatus) {
        case PitchStatus.inTune:
          noteColor = const Color(0xFF137653);
          break;
        case PitchStatus.sharp:
          noteColor = const Color(0xFFA14A0E);
          break;
        case PitchStatus.flat:
          noteColor = const Color(0xFF2164A4);
          break;
        default:
          noteColor = const Color(0xFF788380); // No stable pitch detected.
          break;
      }
    } else if (isActive) {
      noteColor = const Color(0xFF166854);
    }

    // Draw Ledger Lines if note is above or below staff
    final ledgerPaint = Paint()
      ..color = Colors.grey.shade600
      ..strokeWidth = 1.2;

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

    final rhythm = rhythmFor(note.durationBeats);
    // Long values use open heads. Dots are placed in spaces.
    final headPaint = Paint()
      ..color = noteColor
      ..strokeWidth = 2
      ..style = rhythm.base >= 2 ? PaintingStyle.stroke : PaintingStyle.fill;

    canvas.save();
    canvas.translate(x, noteY);
    canvas.rotate(-math.pi / 8.0);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 12.0, height: 8.5),
      headPaint,
    );
    canvas.restore();

    // Draw Stem
    final stemPaint = Paint()
      ..color = noteColor
      ..strokeWidth = 1.4;

    final dir = noteY >= staffTop + 2 * lineSpacing ? -1.0 : 1.0;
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

    // Draw Note Name Text below staff
    final namePainter = TextPainter(
      text: TextSpan(
        text: note.displayName,
        style: TextStyle(
          color: isActive ? noteColor : Colors.grey.shade700,
          fontSize: 11,
          fontWeight: isActive ? FontWeight.bold : FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    namePainter.paint(
      canvas,
      Offset(x - namePainter.width / 2, staffTop + 4 * lineSpacing + 32),
    );

    // Draw fingering hint (e.g. "I 1")
    if (note.recommendedFingering != null) {
      final fingering = note.recommendedFingering!;
      final fStr =
          '${fingering.string.name.split(' ')[0]}·${fingering.finger.number == -1 ? "♮" : fingering.finger.number}指';
      final fPainter = TextPainter(
        text: TextSpan(
          text: fStr,
          style: TextStyle(
            color: const Color(0xff8e4e26),
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      fPainter.paint(
        canvas,
        Offset(x - fPainter.width / 2, staffTop + 4 * lineSpacing + 49),
      );
    }

    // If evaluated, show intonation feedback tag (+12 cents, -8 cents, 准)
    if (note.isEvaluated && note.detectedCents != null) {
      final cents = note.detectedCents!;
      String tag;
      if (note.evaluationStatus == PitchStatus.inTune) {
        tag = '✓ 准';
      } else if (cents > 0) {
        tag = '↑+${cents.toInt()}c';
      } else {
        tag = '↓${cents.toInt()}c';
      }

      final tagPainter = TextPainter(
        text: TextSpan(
          text: tag,
          style: TextStyle(
            color: noteColor,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tagPainter.paint(canvas, Offset(x - tagPainter.width / 2, staffTop - 36));
    }
  }

  void _drawRest(Canvas canvas, double x, bool isActive, double duration) {
    final color = isActive ? const Color(0xff166854) : Colors.black87;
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
    _musicLabel(
      canvas,
      '休止',
      x,
      staffTop + 4 * lineSpacing + 38,
      11,
      color: color,
    );
  }

  @override
  bool shouldRepaint(covariant ScoreCanvasPainter oldDelegate) {
    return oldDelegate.activeNoteIndex != activeNoteIndex ||
        oldDelegate.currentDetectedNote != currentDetectedNote ||
        oldDelegate.pitchTrajectory != pitchTrajectory ||
        oldDelegate.pitchCandles != pitchCandles ||
        oldDelegate.score != score;
  }
}
