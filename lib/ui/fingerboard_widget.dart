import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/audio/note_converter.dart';
import '../core/cello/cello_constants.dart';
import '../core/cello/fingerboard_mapper.dart';

/// Interactive Cello Fingerboard Widget displaying the 4 strings (C, G, D, A),
/// position markers, target note finger placement, and real-time live pitch intonation guidance.
class CelloFingerboardWidget extends StatelessWidget {
  final int? targetMidi;
  final CelloFingering? targetFingering;
  final NoteInfo? currentDetectedNote;
  final CelloPosition? activePosition;
  final bool showHandFrame;

  const CelloFingerboardWidget({
    super.key,
    this.targetMidi,
    this.targetFingering,
    this.currentDetectedNote,
    this.activePosition,
    this.showHandFrame = true,
  });

  @override
  Widget build(BuildContext context) {
    final painter = CelloFingerboardPainter(
      targetMidi: targetMidi,
      targetFingering: targetFingering,
      currentDetectedNote: currentDetectedNote,
      activePosition: activePosition,
      showHandFrame: showHandFrame,
    );
    return Semantics(
      label: painter.fingering?.toString() ?? '大提琴指板',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: CustomPaint(
            size: const Size(double.infinity, 180),
            painter: painter,
          ),
        ),
      ),
    );
  }
}

class CelloFingerboardPainter extends CustomPainter {
  final int? targetMidi;
  final CelloFingering? targetFingering;
  final NoteInfo? currentDetectedNote;
  final CelloPosition? activePosition;
  final bool showHandFrame;

  CelloFingerboardPainter({
    this.targetMidi,
    this.targetFingering,
    this.currentDetectedNote,
    this.activePosition,
    this.showHandFrame = true,
  });

  // A lesson's explicit string and finger take precedence over a generic
  // same-pitch alternative. The target and live marker share this frame.
  late final CelloFingering? fingering =
      targetFingering ??
      (targetMidi == null
          ? null
          : FingerboardMapper.getRecommendedFingering(
              targetMidi!,
              preferredPosition: activePosition,
            ));

  static const _ink = Color(0xff123730);
  static const _mint = Color(0xffabe7c9);
  static const _gold = Color(0xffffd597);
  static const _grey = Color(0xffbfd2ca);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.drawRect(Offset.zero & size, Paint()..color = _ink);
    if (size.width < 64 || size.height < 25) return;
    final target = fingering;
    final top = size.height >= 96 ? 24.0 : 2.0;
    final dy = (size.height - top - 4) / 4;
    final radius = math.min(11.0, dy * .38);
    final left = math.min(33.0, size.width * .13);
    final right = size.width - 19;
    final reach = math.max(13, (target?.semitonesFromNut ?? 0) + 3);
    final extent = 1 - math.pow(2.0, -reach / 12);
    double x(num semitone) =>
        left +
        (right - left) *
            (1 - math.pow(2.0, -semitone.clamp(0, reach) / 12)) /
            extent;
    double y(CelloString s) => top + (3.5 - s.index) * dy;
    void label(String text, double cx, double cy, double font, Color color) {
      final p = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w600,
            fontSize: font,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: size.width);
      p.paint(
        canvas,
        Offset(
          (cx - p.width / 2).clamp(0.0, size.width - p.width),
          cy - p.height / 2,
        ),
      );
      p.dispose();
    }

    final rail = Paint()..strokeCap = StrokeCap.round;
    final guide = Paint()
      ..strokeWidth = 1
      ..color = Colors.white.withAlpha(40);
    if (top > 2) label('琴枕', left, 12, 10, _grey);
    double lastLabel = left + 15;
    for (final pos in CelloPosition.values) {
      if (pos == CelloPosition.open || pos == CelloPosition.seventh) continue;
      final sx = x(pos.shiftFromOpen);
      canvas.drawLine(Offset(sx, top), Offset(sx, top + 4 * dy), guide);
      if (top <= 2 || sx - lastLabel < 20) continue;
      final title = switch (pos) {
        CelloPosition.half => '半',
        CelloPosition.thumb => '八度',
        _ => pos.shortName.replaceAll('把位', ''),
      };
      label(title, sx, 12, 11, pos == target?.position ? _gold : _grey);
      lastLabel = sx;
    }
    canvas.drawLine(
      Offset(left, top + dy * .15),
      Offset(left, top + dy * 3.85),
      rail
        ..color = _gold
        ..strokeWidth = 4,
    );
    for (final s in CelloString.values) {
      final active = target?.string == s;
      final sy = y(s);
      final color = active ? _gold : _grey;
      label(s.openNoteName[0], left * .38, sy, math.min(14.0, dy * .65), color);
      canvas.drawLine(
        Offset(left, sy),
        Offset(right + 6, sy),
        rail
          ..color = color.withAlpha(active ? 245 : 145)
          ..strokeWidth = (3 - s.index) * .68 + 1.2,
      );
    }

    if (target != null) {
      final center = Offset(x(target.semitonesFromNut), y(target.string));
      final finger = target.finger;
      if (showHandFrame &&
          finger.number > 0 &&
          target.position != CelloPosition.thumb) {
        final start = target.position.shiftFromOpen;
        final extended = target.semitonesFromNut - start == 4;
        final frame = [
          start,
          start + (extended ? 2 : 1),
          start + (extended ? 3 : 2),
          start + (extended ? 4 : 3),
        ];
        final spacing = x(frame.last) - x(frame.last - 1);
        final ghostSize = math.min(radius * .76, spacing * .39);
        if (dy > 17) {
          final arch = Path()
            ..moveTo(x(start), center.dy - radius * .65)
            ..quadraticBezierTo(
              (x(start) + x(frame.last)) / 2,
              center.dy - dy * .74,
              x(frame.last),
              center.dy - radius * .65,
            );
          canvas.drawPath(
            arch,
            Paint()
              ..style = PaintingStyle.stroke
              ..color = _mint
              ..strokeWidth = 1.5,
          );
        }
        for (var i = 0; i < 4; i++) {
          final fx = x(frame[i]);
          if (i + 1 == finger.number ||
              (fx - center.dx).abs() < radius + ghostSize) {
            continue;
          }
          final at = Offset(fx, center.dy);
          canvas.drawCircle(at, ghostSize, Paint()..color = _ink);
          canvas.drawCircle(
            at,
            ghostSize,
            Paint()
              ..color = _mint
              ..style = PaintingStyle.stroke,
          );
          if (ghostSize > 5) {
            label('${i + 1}', fx, center.dy, ghostSize * 1.35, _mint);
          }
        }
      }
      canvas.drawCircle(center, radius, Paint()..color = _gold);
      label(
        finger == CelloFinger.thumb ? '拇' : '${finger.number}',
        center.dx,
        center.dy,
        radius * 1.31,
        _ink,
      );
    }

    final detected = currentDetectedNote;
    if (detected == null || detected.frequency < 50 || targetMidi == 0) return;
    final live =
        target ?? FingerboardMapper.getRecommendedFingering(detected.midiNote);
    if (live == null) return;
    final cents = NoteConverter.calculateCents(
      detected.frequency,
      NoteConverter.midiToFrequency(
        live.string.openMidi + live.semitonesFromNut,
      ),
    );
    final ok = cents.abs() <= NoteConverter.inTuneCentsThreshold;
    final color = ok
        ? _mint
        : cents > 0
        ? const Color(0xffff9e74)
        : const Color(0xff98d9ff);
    // The open string cannot be adjusted by moving a finger.
    final sx = x(
      live.semitonesFromNut == 0 ? 0 : live.semitonesFromNut + cents / 100,
    );
    final sy = y(live.string);
    canvas.drawCircle(
      Offset(sx, sy),
      radius + 2,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke,
    );
    if (!ok && dy >= 38) {
      final hint = cents.abs() >= 75
          ? '核对音名'
          : live.semitonesFromNut == 0
          ? '检查调弦'
          : cents > 0
          ? '← 向琴枕'
          : '向琴身 →';
      label(hint, sx, sy - 18, 10, color);
    }
  }

  @override
  bool shouldRepaint(covariant CelloFingerboardPainter oldDelegate) =>
      oldDelegate.targetMidi != targetMidi ||
      oldDelegate.targetFingering != targetFingering ||
      oldDelegate.currentDetectedNote != currentDetectedNote ||
      oldDelegate.activePosition != activePosition ||
      oldDelegate.showHandFrame != showHandFrame;
}
