import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/audio/note_converter.dart';
import '../core/cello/cello_constants.dart';
import '../core/cello/fingerboard_mapper.dart';

/// Interactive Cello Fingerboard Widget displaying the 4 strings (C, G, D, A),
/// position markers, target note finger placement, and real-time live pitch intonation guidance.
class CelloFingerboardWidget extends StatelessWidget {
  final int? targetMidi;
  final NoteInfo? currentDetectedNote;
  final CelloPosition? activePosition;
  final bool showHandFrame;

  const CelloFingerboardWidget({
    super.key,
    this.targetMidi,
    this.currentDetectedNote,
    this.activePosition,
    this.showHandFrame = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 180,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2124),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(60),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: const Color(0xFF3E444A), width: 1.5),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: CustomPaint(
          size: const Size(double.infinity, 180),
          painter: CelloFingerboardPainter(
            targetMidi: targetMidi,
            currentDetectedNote: currentDetectedNote,
            activePosition: activePosition,
            showHandFrame: showHandFrame,
          ),
        ),
      ),
    );
  }
}

class CelloFingerboardPainter extends CustomPainter {
  final int? targetMidi;
  final NoteInfo? currentDetectedNote;
  final CelloPosition? activePosition;
  final bool showHandFrame;

  CelloFingerboardPainter({
    this.targetMidi,
    this.currentDetectedNote,
    this.activePosition,
    this.showHandFrame = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double width = size.width;
    final double height = size.height;

    // 1. Draw Fingerboard Wood Grain (Dark Ebony background)
    final boardPaint = Paint()..color = const Color(0xFF1A1C1E);
    canvas.drawRect(Rect.fromLTWH(0, 0, width, height), boardPaint);

    // 2. Draw Nut (琴枕) at top/left. We render horizontally: Nut on left, bridge towards right.
    const double nutWidth = 14.0;
    final nutPaint = Paint()..color = const Color(0xFFD4AC0D); // Bone/ivory color
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(8, 20, nutWidth, 140),
        const Radius.circular(3),
      ),
      nutPaint,
    );

    // Draw "Nut" label
    final nutLabelPainter = TextPainter(
      text: const TextSpan(
        text: '琴枕',
        style: TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    nutLabelPainter.paint(canvas, const Offset(9, 6));

    // 3. Draw Position Guidelines & Labels across the board
    // We map 12 semitones horizontally along fingerboard length:
    // Scale length is logarithmic or semi-proportional
    final double boardStart = 8 + nutWidth;
    final double boardEnd = width - 15;
    final double boardLength = boardEnd - boardStart;

    // Standard cello position semitone markers:
    // 1: Half position, 2: 1st pos, 4: 2nd pos, 5: 3rd pos, 7: 4th pos (Neck joint), 12: Octave/Thumb pos
    final List<Map<String, dynamic>> positionMarkers = [
      {'semitones': 1, 'label': '半把位', 'color': Colors.grey.shade700},
      {'semitones': 2, 'label': '1把位', 'color': Colors.blueGrey.shade600},
      {'semitones': 4, 'label': '2把位', 'color': Colors.grey.shade700},
      {'semitones': 5, 'label': '3把位', 'color': Colors.grey.shade700},
      {'semitones': 7, 'label': '4把位★', 'color': const Color(0xFFE67E22)}, // 4th pos is key landmark
      {'semitones': 12, 'label': '拇指/八度', 'color': const Color(0xFF9B59B6)},
    ];

    for (final marker in positionMarkers) {
      final int semitones = marker['semitones'] as int;
      final double x = boardStart + _semitonesToX(semitones, boardLength);

      final linePaint = Paint()
        ..color = (marker['color'] as Color).withAlpha(120)
        ..strokeWidth = 1.0;
      canvas.drawLine(Offset(x, 22), Offset(x, 158), linePaint);

      // Label at top
      final labelPainter = TextPainter(
        text: TextSpan(
          text: marker['label'] as String,
          style: TextStyle(
            color: marker['color'] as Color,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      labelPainter.paint(canvas, Offset(x - labelPainter.width / 2, 6));
    }

    // 4. Draw 4 Strings (C, G, D, A) horizontally
    // String IV: C2 (Bottom, thickest)
    // String III: G2
    // String II: D3
    // String I: A3 (Top, thinnest)
    final strings = [
      {'name': 'A (I弦)', 'openMidi': 57, 'y': 40.0, 'thickness': 1.6, 'color': const Color(0xFFE0E0E0)},
      {'name': 'D (II弦)', 'openMidi': 50, 'y': 75.0, 'thickness': 2.4, 'color': const Color(0xFFCCCCCC)},
      {'name': 'G (III弦)', 'openMidi': 43, 'y': 110.0, 'thickness': 3.4, 'color': const Color(0xFFB8860B)},
      {'name': 'C (IV弦)', 'openMidi': 36, 'y': 145.0, 'thickness': 4.4, 'color': const Color(0xFFCD7F32)},
    ];

    for (final s in strings) {
      final double y = s['y'] as double;
      final double thickness = s['thickness'] as double;
      final Color sColor = s['color'] as Color;

      // String line
      final stringPaint = Paint()
        ..color = sColor
        ..strokeWidth = thickness;
      canvas.drawLine(Offset(boardStart, y), Offset(boardEnd, y), stringPaint);

      // String name on left
      final namePainter = TextPainter(
        text: TextSpan(
          text: s['name'] as String,
          style: TextStyle(color: sColor, fontSize: 10, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      namePainter.paint(canvas, Offset(width - 52, y - 6));
    }

    // 5. Draw Target Note Finger Marker
    if (targetMidi != null && targetMidi! >= 36) {
      final fingering = FingerboardMapper.getRecommendedFingering(targetMidi!);
      if (fingering != null) {
        final targetY = _getStringY(fingering.string);
        final double targetX = fingering.semitonesFromNut == 0
            ? boardStart - 4 // Open string marker
            : boardStart + _semitonesToX(fingering.semitonesFromNut, boardLength);

        // Draw Hand Frame Silhouette Guide (Left-hand arched posture)
        if (showHandFrame && fingering.semitonesFromNut > 0 && fingering.finger.number > 0) {
          _drawHandFrameGuide(canvas, fingering, boardStart, boardLength, height);
        }

        // Draw pulsing halo
        final haloPaint = Paint()
          ..color = const Color(0xFF2ECC71).withAlpha(100)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(Offset(targetX, targetY), 14, haloPaint);

        // Target circle
        final targetPaint = Paint()
          ..color = const Color(0xFF2ECC71)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(Offset(targetX, targetY), 9, targetPaint);

        // Finger number text
        final fingerText = fingering.finger.number == 0
            ? '0'
            : fingering.finger.number == -1 ? '♮' : '${fingering.finger.number}';
        final fPainter = TextPainter(
          text: TextSpan(
            text: fingerText,
            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        fPainter.paint(canvas, Offset(targetX - fPainter.width / 2, targetY - fPainter.height / 2));
      }
    }

    // 6. Draw Real-time Detected Note Live Marker
    if (currentDetectedNote != null && currentDetectedNote!.frequency > 50) {
      CelloFingering? activeFingering;
      double centsDev = currentDetectedNote!.cents;
      PitchStatus pitchStatus = currentDetectedNote!.status;

      // If we have a target note, anchor the pitch feedback to the target note's string!
      if (targetMidi != null && targetMidi! >= 36) {
        activeFingering = FingerboardMapper.getRecommendedFingering(targetMidi!);
        final evaluated = NoteConverter.evaluateAgainstTarget(
          currentDetectedNote!.frequency,
          targetMidi!,
        );
        centsDev = evaluated.cents;
        pitchStatus = evaluated.status;
      } else {
        final detectedMidi = currentDetectedNote!.midiNote;
        activeFingering = FingerboardMapper.getRecommendedFingering(detectedMidi);
      }

      if (activeFingering != null) {
        final detectedY = _getStringY(activeFingering.string);
        // Include cents continuous displacement along the fingerboard!
        final continuousSemitones = activeFingering.semitonesFromNut + (centsDev / 100.0);
        final detectedX = activeFingering.semitonesFromNut == 0 && centsDev.abs() < 15
            ? boardStart - 4 // Open string
            : boardStart + _semitonesToX(continuousSemitones.clamp(0.0, 16.0), boardLength);

        Color feedbackColor = const Color(0xFF2ECC71); // In tune
        if (pitchStatus == PitchStatus.sharp) {
          feedbackColor = const Color(0xFFE67E22); // Orange / Sharp
        } else if (pitchStatus == PitchStatus.flat) {
          feedbackColor = const Color(0xFF3498DB); // Blue / Flat
        }

        // Live detector pulsing ring
        final livePaint = Paint()
          ..color = feedbackColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0;
        canvas.drawCircle(Offset(detectedX, detectedY), 13, livePaint);

        // Center dot
        final centerPaint = Paint()..color = feedbackColor;
        canvas.drawCircle(Offset(detectedX, detectedY), 4.5, centerPaint);

        // Intonation correction arrow & cents deviation tag
        if (pitchStatus == PitchStatus.sharp) {
          // Sharp -> slide left towards nut!
          _drawSlideArrow(
            canvas,
            detectedX,
            detectedY - 18,
            isSlideLeft: true,
            color: feedbackColor,
            text: '◀ 微退 +${centsDev.toInt()}c (偏高)',
          );
        } else if (pitchStatus == PitchStatus.flat) {
          // Flat -> slide right towards bridge!
          _drawSlideArrow(
            canvas,
            detectedX,
            detectedY - 18,
            isSlideLeft: false,
            color: feedbackColor,
            text: '微进 ${centsDev.toInt()}c (偏低) ▶',
          );
        } else {
          // In tune
          _drawSlideArrow(
            canvas,
            detectedX,
            detectedY - 18,
            isSlideLeft: false,
            color: feedbackColor,
            text: '✓ 音准标准',
          );
        }
      }
    }
  }

  void _drawSlideArrow(
    Canvas canvas,
    double x,
    double y, {
    required bool isSlideLeft,
    required Color color,
    String? text,
  }) {
    final displayText = text ?? (isSlideLeft ? '◀ 指尖微退 (偏高)' : '指尖微进 (偏低) ▶');
    final painter = TextPainter(
      text: TextSpan(
        text: displayText,
        style: TextStyle(color: color, fontSize: 9.5, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, Offset(x - painter.width / 2, y));
  }

  double _getStringY(CelloString string) {
    switch (string) {
      case CelloString.stringI: return 40.0;
      case CelloString.stringII: return 75.0;
      case CelloString.stringIII: return 110.0;
      case CelloString.stringIV: return 145.0;
    }
  }

  double _semitonesToX(num semitones, double boardLength) {
    // Semi-logarithmic physical string distribution: x = L * (1 - 2^(-s/12))
    // For cello 12 semitones takes about 50% of the active neck string
    final double fraction = 1.0 - math.pow(2.0, -semitones / 12.0);
    return (fraction * 1.8 * boardLength).clamp(0.0, boardLength);
  }

  void _drawHandFrameGuide(
    Canvas canvas,
    CelloFingering targetFingering,
    double boardStart,
    double boardLength,
    double height,
  ) {
    final int activeFinger = targetFingering.finger.number;
    if (activeFinger <= 0) return;

    final double y = _getStringY(targetFingering.string);
    // Base semitones for finger 1 in current position hand frame
    final int baseSemitones = math.max(1, targetFingering.semitonesFromNut - (activeFinger - 1));

    // Calculate x coordinates for all 4 fingers in the hand frame
    final fingerXs = <int, double>{};
    for (int f = 1; f <= 4; f++) {
      final s = baseSemitones + (f - 1);
      fingerXs[f] = boardStart + _semitonesToX(s, boardLength);
    }

    final double x1 = fingerXs[1]!;
    final double x2 = fingerXs[2]!;
    final double x4 = fingerXs[4]!;

    // 1. Draw Arched Knuckle Hand Frame Bridge (拱形手型骨架)
    final archPath = Path()
      ..moveTo(x1, y - 4)
      ..quadraticBezierTo((x1 + x4) / 2, y - 24, x4, y - 4);

    final archPaint = Paint()
      ..color = const Color(0xFF00CEC9).withAlpha(160)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawPath(archPath, archPaint);

    // Subtle fill under hand frame arch
    final fillPath = Path()
      ..moveTo(x1, y - 4)
      ..quadraticBezierTo((x1 + x4) / 2, y - 24, x4, y - 4)
      ..lineTo(x4, y)
      ..lineTo(x1, y)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF00CEC9).withAlpha(45),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTRB(x1, y - 24, x4, y));
    canvas.drawPath(fillPath, fillPaint);

    // Hand frame badge at the apex of the arch
    final archTitlePainter = TextPainter(
      text: const TextSpan(
        text: '手型骨架',
        style: TextStyle(
          color: Color(0xFF00CEC9),
          fontSize: 8,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    archTitlePainter.paint(
      canvas,
      Offset((x1 + x4) / 2 - archTitlePainter.width / 2, y - 24 - archTitlePainter.height),
    );

    // 2. Draw ghost placement circles for inactive fingers (1, 2, 3, 4)
    for (int f = 1; f <= 4; f++) {
      final fx = fingerXs[f]!;
      if (f != activeFinger) {
        final ghostPaint = Paint()
          ..color = const Color(0xFF81ECEC).withAlpha(120)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2;
        canvas.drawCircle(Offset(fx, y), 8, ghostPaint);

        final labelPainter = TextPainter(
          text: TextSpan(
            text: '$f',
            style: const TextStyle(
              color: Color(0xFF81ECEC),
              fontSize: 9,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        labelPainter.paint(canvas, Offset(fx - labelPainter.width / 2, y - labelPainter.height / 2));
      }
    }

    // 3. Thumb Opposition Anchor (大拇指对准2指下方)
    final double thumbY = math.min(height - 12, y + 16);
    final thumbGuidePaint = Paint()
      ..color = const Color(0xFFFDCB6E).withAlpha(130)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawLine(Offset(x2, y + 6), Offset(x2, thumbY - 2), thumbGuidePaint);

    final thumbPainter = TextPainter(
      text: const TextSpan(
        text: '👍 拇指对位',
        style: TextStyle(
          color: Color(0xFFFDCB6E),
          fontSize: 8,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    thumbPainter.paint(canvas, Offset(x2 - thumbPainter.width / 2, thumbY - 2));
  }

  @override
  bool shouldRepaint(covariant CelloFingerboardPainter oldDelegate) {
    return oldDelegate.targetMidi != targetMidi ||
        oldDelegate.currentDetectedNote != currentDetectedNote ||
        oldDelegate.activePosition != activePosition ||
        oldDelegate.showHandFrame != showHandFrame;
  }
}
