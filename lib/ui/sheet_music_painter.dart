import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/audio/note_converter.dart';
import '../core/score/score_model.dart';

class SheetMusicWidget extends StatelessWidget {
  final MusicalScore score;
  final int activeNoteIndex;
  final NoteInfo? currentDetectedNote;

  const SheetMusicWidget({
    super.key,
    required this.score,
    required this.activeNoteIndex,
    this.currentDetectedNote,
  });

  @override
  Widget build(BuildContext context) {
    // Horizontal scrolling canvas for score viewing
    final allNotes = score.allNotes;
    // Calculate total required width based on notes count
    final totalWidth = math.max(MediaQuery.of(context).size.width, 100.0 + allNotes.length * 60.0);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: CustomPaint(
        size: Size(totalWidth, 220),
        painter: ScoreCanvasPainter(
          score: score,
          activeNoteIndex: activeNoteIndex,
          currentDetectedNote: currentDetectedNote,
        ),
      ),
    );
  }
}

class ScoreCanvasPainter extends CustomPainter {
  final MusicalScore score;
  final int activeNoteIndex;
  final NoteInfo? currentDetectedNote;

  ScoreCanvasPainter({
    required this.score,
    required this.activeNoteIndex,
    this.currentDetectedNote,
  });

  static const double staffTop = 80.0;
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

    // Bass clef starts on line 4 (F3) which is staffTop + lineSpacing
    textPainter.paint(canvas, Offset(x, y - 8));
  }

  /// Computes the vertical Y position on the bass clef staff for a given MIDI note.
  /// Line 5 (top line): A3 (MIDI 57) -> staffTop
  /// Space 4: G3 (MIDI 55) -> staffTop + 0.5 * lineSpacing
  /// Line 4: F3 (MIDI 53) -> staffTop + 1.0 * lineSpacing
  /// Space 3: E3 (MIDI 52) -> staffTop + 1.5 * lineSpacing
  /// Line 3: D3 (MIDI 50) -> staffTop + 2.0 * lineSpacing
  /// Space 2: C3 (MIDI 48) -> staffTop + 2.5 * lineSpacing
  /// Line 2: B2 (MIDI 47) -> staffTop + 3.0 * lineSpacing
  /// Space 1: A2 (MIDI 45) -> staffTop + 3.5 * lineSpacing
  /// Line 1 (bottom line): G2 (MIDI 43) -> staffTop + 4.0 * lineSpacing
  /// Below: F2 (MIDI 41) -> 4.5
  /// Line below: E2 (MIDI 40) -> 5.0
  /// Space below: D2 (MIDI 38) -> 5.5
  /// Line below: C2 (MIDI 36) -> 6.0
  double _getYForMidi(int midi) {
    // Map diatonic step relative to D3 (MIDI 50, center line = staffTop + 2 * lineSpacing)
    // Diatonic step calculation
    final diatonicStepsFromD3 = _getDiatonicStepsFromD3(midi);
    final centerLineY = staffTop + 2.0 * lineSpacing;
    // Each diatonic step is half a line spacing (6.0 px)
    return centerLineY - (diatonicStepsFromD3 * (lineSpacing / 2.0));
  }

  int _getDiatonicStepsFromD3(int midi) {
    // Base reference: D3 = MIDI 50 -> step 0
    final octave = (midi ~/ 12) - 1;
    final semitone = midi % 12;

    int noteLetterStep;
    switch (semitone) {
      case 0: case 1: noteLetterStep = 0; break; // C
      case 2: case 3: noteLetterStep = 1; break; // D
      case 4: noteLetterStep = 2; break;         // E
      case 5: case 6: noteLetterStep = 3; break; // F
      case 7: case 8: noteLetterStep = 4; break; // G
      case 9: case 10: noteLetterStep = 5; break;// A
      case 11: noteLetterStep = 6; break;        // B
      default: noteLetterStep = 1;
    }

    final totalDiatonicStep = (octave * 7) + noteLetterStep;
    final d3DiatonicStep = (3 * 7) + 1; // Octave 3, step D=1
    return totalDiatonicStep - d3DiatonicStep;
  }

  void _drawNote(Canvas canvas, ScoreNote note, double x, bool isActive) {
    if (note.isRest) {
      // Draw rest symbol
      final textPainter = TextPainter(
        text: TextSpan(
          text: '𝄽',
          style: TextStyle(color: Colors.grey.shade700, fontSize: 24),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, Offset(x - 6, staffTop + lineSpacing));
      return;
    }

    final noteY = _getYForMidi(note.midi);

    // Color decision based on evaluation or active state
    Color noteColor = const Color(0xFF2C3E50);
    if (note.isEvaluated) {
      switch (note.evaluationStatus) {
        case PitchStatus.inTune:
          noteColor = const Color(0xFF2ECC71); // Green (in tune)
          break;
        case PitchStatus.sharp:
          noteColor = const Color(0xFFE67E22); // Orange/Red (sharp)
          break;
        case PitchStatus.flat:
          noteColor = const Color(0xFF2980B9); // Blue (flat)
          break;
        default:
          noteColor = Colors.grey;
      }
    } else if (isActive) {
      noteColor = const Color(0xFF8E44AD); // Purple glow for current note
    }

    // Draw active background highlight / halo
    if (isActive) {
      final glowPaint = Paint()
        ..color = noteColor.withAlpha(45)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, staffTop + 2 * lineSpacing), width: 36, height: 110),
          const Radius.circular(8),
        ),
        glowPaint,
      );

      // Active triangle indicator above note
      final arrowPaint = Paint()..color = noteColor..style = PaintingStyle.fill;
      final arrowPath = Path()
        ..moveTo(x, staffTop - 24)
        ..lineTo(x - 6, staffTop - 34)
        ..lineTo(x + 6, staffTop - 34)
        ..close();
      canvas.drawPath(arrowPath, arrowPaint);
    }

    // Draw ledger lines if outside staff (above top line or below bottom line)
    final ledgerPaint = Paint()
      ..color = Colors.grey.shade500
      ..strokeWidth = 1.2;

    // Top ledger lines (above staffTop)
    if (noteY < staffTop) {
      for (double ly = staffTop - lineSpacing; ly >= noteY - 2; ly -= lineSpacing) {
        canvas.drawLine(Offset(x - 12, ly), Offset(x + 12, ly), ledgerPaint);
      }
    }
    // Bottom ledger lines (below staffTop + 4 * lineSpacing)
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
      // Stem up on right side
      canvas.drawLine(Offset(x + 5.5, noteY), Offset(x + 5.5, noteY - 32), stemPaint);
    } else {
      // Stem down on left side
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

  @override
  bool shouldRepaint(covariant ScoreCanvasPainter oldDelegate) {
    return oldDelegate.activeNoteIndex != activeNoteIndex ||
        oldDelegate.currentDetectedNote != currentDetectedNote ||
        oldDelegate.score != score;
  }
}
