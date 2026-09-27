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

class SheetMusicWidget extends StatefulWidget {
  final MusicalScore score;
  final int activeNoteIndex;
  final NoteInfo? currentDetectedNote;
  final List<PitchTrajectoryPoint> pitchTrajectory;
  final ValueChanged<int>? onNoteTapped;

  const SheetMusicWidget({
    super.key,
    required this.score,
    required this.activeNoteIndex,
    this.currentDetectedNote,
    this.pitchTrajectory = const [],
    this.onNoteTapped,
  });

  @override
  State<SheetMusicWidget> createState() => _SheetMusicWidgetState();
}

class _SheetMusicWidgetState extends State<SheetMusicWidget> {
  final ScrollController _scrollController = ScrollController();

  @override
  void didUpdateWidget(covariant SheetMusicWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeNoteIndex != widget.activeNoteIndex) {
      _scrollToActiveNote();
    }
  }

  void _scrollToActiveNote() {
    if (!_scrollController.hasClients) return;
    if (widget.activeNoteIndex == 0) {
      _scrollController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
      return;
    }

    final targetX = 85.0 + widget.activeNoteIndex * ScoreCanvasPainter.noteSpacing;
    final screenWidth = MediaQuery.of(context).size.width;
    final targetOffset = math.max(0.0, targetX - screenWidth / 2);

    _scrollController.animateTo(
      math.min(_scrollController.position.maxScrollExtent, targetOffset),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final allNotes = widget.score.allNotes;
    final totalWidth = math.max(MediaQuery.of(context).size.width, 140.0 + allNotes.length * ScoreCanvasPainter.noteSpacing);

    return GestureDetector(
      onTapUp: (details) {
        final scrollOffset = _scrollController.hasClients ? _scrollController.offset : 0.0;
        final absoluteX = details.localPosition.dx + scrollOffset;
        final tappedIndex = ((absoluteX - 85.0 + (ScoreCanvasPainter.noteSpacing / 2)) / ScoreCanvasPainter.noteSpacing).floor();

        if (tappedIndex >= 0 && tappedIndex < allNotes.length) {
          widget.onNoteTapped?.call(tappedIndex);
        }
      },
      child: SingleChildScrollView(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: CustomPaint(
          size: Size(totalWidth, 230),
          painter: ScoreCanvasPainter(
            score: widget.score,
            activeNoteIndex: widget.activeNoteIndex,
            currentDetectedNote: widget.currentDetectedNote,
            pitchTrajectory: widget.pitchTrajectory,
          ),
        ),
      ),
    );
  }
}

class ScoreCanvasPainter extends CustomPainter {
  final MusicalScore score;
  final int activeNoteIndex;
  final NoteInfo? currentDetectedNote;
  final List<PitchTrajectoryPoint> pitchTrajectory;

  ScoreCanvasPainter({
    required this.score,
    required this.activeNoteIndex,
    this.currentDetectedNote,
    this.pitchTrajectory = const [],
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

    // 1. Draw 5 staff lines
    for (int i = 0; i < 5; i++) {
      final y = staffTop + i * lineSpacing;
      canvas.drawLine(Offset(10, y), Offset(size.width - 10, y), staffPaint);
    }

    // 2. Draw Clef (Bass Clef 𝄢 F-clef symbol for cello)
    _drawBassClef(canvas, 20, staffTop);

    // 3. Draw Notes & Measure Bars
    double currentX = 85.0;
    int currentMeasureNum = 1;

    for (int i = 0; i < score.allNotes.length; i++) {
      final note = score.allNotes[i];

      // Draw measure bar if measure changed
      if (note.measureNumber != currentMeasureNum) {
        currentMeasureNum = note.measureNumber;
        final barPaint = Paint()
          ..color = Colors.grey.shade400
          ..strokeWidth = 1.5;
        canvas.drawLine(
          Offset(currentX - 15, staffTop),
          Offset(currentX - 15, staffTop + 4 * lineSpacing),
          barPaint,
        );

        // Measure number text
        final textPainter = TextPainter(
          text: TextSpan(
            text: '$currentMeasureNum',
            style: TextStyle(color: Colors.grey.shade500, fontSize: 10, fontWeight: FontWeight.bold),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        textPainter.paint(canvas, Offset(currentX - 12, staffTop - 18));
      }

      final isActive = (i == activeNoteIndex);
      _drawNote(canvas, note, currentX, isActive);

      currentX += noteSpacing;
    }

    // 4. Draw Real-time Pitch Trajectory Curve (音频高低走线)
    _drawPitchTrajectory(canvas);
  }

  /// Draws the linear pitch trajectory curve on the staff
  void _drawPitchTrajectory(Canvas canvas) {
    if (pitchTrajectory.length < 2) return;

    for (int i = 0; i < pitchTrajectory.length - 1; i++) {
      final p1 = pitchTrajectory[i];
      final p2 = pitchTrajectory[i + 1];

      // Don't connect points if there's a huge horizontal gap (e.g. jumped notes)
      if ((p2.x - p1.x).abs() > noteSpacing * 1.5) continue;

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
    Color dotColor = latest.status == PitchStatus.inTune ? const Color(0xFF2ECC71) : const Color(0xFFE67E22);
    canvas.drawCircle(Offset(latest.x, latest.y), 6.0, Paint()..color = dotColor.withAlpha(100));
    canvas.drawCircle(Offset(latest.x, latest.y), 3.5, Paint()..color = dotColor);
  }

  /// Draws a stylized Bass Clef on the staff
  void _drawBassClef(Canvas canvas, double x, double y) {
    final textPainter = TextPainter(
      text: const TextSpan(
        text: '𝄢',
        style: TextStyle(
          color: Color(0xFF2C3E50),
          fontSize: 48,
          fontFamily: 'serif',
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    textPainter.paint(canvas, Offset(x, y - 8));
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
      case 0: case 1: noteLetterStep = 0; break; // C
      case 2: case 3: noteLetterStep = 1; break; // D
      case 4: noteLetterStep = 2; break;         // E
      case 5: case 6: noteLetterStep = 3; break; // F
      case 7: case 8: noteLetterStep = 4; break; // G
      case 9: case 10: noteLetterStep = 5; break; // A
      case 11: noteLetterStep = 6; break;        // B
      default: noteLetterStep = 0;
    }

    final totalDiatonicSteps = (octave - 3) * 7 + (noteLetterStep - 1);
    return totalDiatonicSteps;
  }

  void _drawNote(Canvas canvas, ScoreNote note, double x, bool isActive) {
    if (note.isRest) {
      _drawRest(canvas, x, isActive);
      return;
    }

    final noteY = getYForMidi(note.midi);

    // Active Note Highlight Column
    if (isActive) {
      final highlightPaint = Paint()
        ..color = const Color(0xFF6C5CE7).withAlpha(35)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, staffTop + 2 * lineSpacing), width: 34, height: 120),
          const Radius.circular(8),
        ),
        highlightPaint,
      );

      // Focus border
      final borderPaint = Paint()
        ..color = const Color(0xFF6C5CE7).withAlpha(120)
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, staffTop + 2 * lineSpacing), width: 34, height: 120),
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
          noteColor = const Color(0xFF2ECC71); // Green
          break;
        case PitchStatus.sharp:
          noteColor = const Color(0xFFE67E22); // Orange
          break;
        case PitchStatus.flat:
          noteColor = const Color(0xFF3498DB); // Blue
          break;
        default:
          noteColor = Colors.red.shade400;
          break;
      }
    } else if (isActive) {
      noteColor = const Color(0xFF6C5CE7); // Purple focus
    }

    // Draw Ledger Lines if note is above or below staff
    final ledgerPaint = Paint()
      ..color = Colors.grey.shade600
      ..strokeWidth = 1.2;

    if (noteY < staffTop) {
      for (double ly = staffTop - lineSpacing; ly >= noteY - 2; ly -= lineSpacing) {
        canvas.drawLine(Offset(x - 12, ly), Offset(x + 12, ly), ledgerPaint);
      }
    }
    final bottomStaffLine = staffTop + 4.0 * lineSpacing;
    if (noteY > bottomStaffLine) {
      for (double ly = bottomStaffLine + lineSpacing; ly <= noteY + 2; ly += lineSpacing) {
        canvas.drawLine(Offset(x - 12, ly), Offset(x + 12, ly), ledgerPaint);
      }
    }

    // Draw Note Head (filled tilted ellipse)
    final headPaint = Paint()
      ..color = noteColor
      ..style = PaintingStyle.fill;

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

    if (noteY >= staffTop + 2 * lineSpacing) {
      canvas.drawLine(Offset(x + 5.5, noteY), Offset(x + 5.5, noteY - 32), stemPaint);
    } else {
      canvas.drawLine(Offset(x - 5.5, noteY), Offset(x - 5.5, noteY + 32), stemPaint);
    }

    // Draw accidental if needed
    if (note.accidental != null) {
      final accPainter = TextPainter(
        text: TextSpan(
          text: note.accidental == '#' ? '♯' : '♭',
          style: TextStyle(color: noteColor, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      accPainter.paint(canvas, Offset(x - 18, noteY - 11));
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
    namePainter.paint(canvas, Offset(x - namePainter.width / 2, staffTop + 4 * lineSpacing + 28));

    // Draw fingering hint (e.g. "I 1")
    if (note.recommendedFingering != null) {
      final fingering = note.recommendedFingering!;
      final fStr = '${fingering.string.name.split(' ')[0]}·${fingering.finger.number == -1 ? "♮" : fingering.finger.number}指';
      final fPainter = TextPainter(
        text: TextSpan(
          text: fStr,
          style: TextStyle(
            color: Colors.amber.shade900,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      fPainter.paint(canvas, Offset(x - fPainter.width / 2, staffTop + 4 * lineSpacing + 42));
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

  void _drawRest(Canvas canvas, double x, bool isActive) {
    final restPainter = TextPainter(
      text: TextSpan(
        text: '𝄽', // Quarter rest symbol
        style: TextStyle(
          color: isActive ? const Color(0xFF6C5CE7) : Colors.black54,
          fontSize: 32,
          fontFamily: 'serif',
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    restPainter.paint(canvas, Offset(x - restPainter.width / 2, staffTop + lineSpacing));
  }

  @override
  bool shouldRepaint(covariant ScoreCanvasPainter oldDelegate) {
    return oldDelegate.activeNoteIndex != activeNoteIndex ||
        oldDelegate.currentDetectedNote != currentDetectedNote ||
        oldDelegate.pitchTrajectory != pitchTrajectory ||
        oldDelegate.score != score;
  }
}
