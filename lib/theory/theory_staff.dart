import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'theory_content.dart';

/// A small, non-scrolling notation example. Ledger lines follow the written
/// letter rather than the sounding pitch (e.g. B flat stays on the B line).
class TheoryStaff extends StatelessWidget {
  const TheoryStaff({super.key, required this.question, required this.reveal});
  final TheoryQuestion question;
  final bool reveal;

  @override
  Widget build(BuildContext context) {
    final q = question;
    final notation = [
      for (final (i, midi) in q.pitches.indexed)
        if (!reveal && i == q.gap)
          '空位'
        else if (!reveal && q.kind == TheoryKind.staff)
          _describe(q, midi)
        else
          spoken(q.label(midi)),
    ];
    return Semantics(
      image: true,
      label: '${q.clef.label}，${notation.join('、')}',
      child: CustomPaint(
        size: const Size(double.infinity, 130),
        painter: _Staff(q, reveal),
      ),
    );
  }

  String _describe(TheoryQuestion q, int midi) {
    final level = staffStep(midi, flat: q.flat) - q.clef.middle + 4;
    final name = q.label(midi);
    final mark = name.contains('♭')
        ? '降号'
        : name.contains('♯')
        ? '升号'
        : '';
    if (level < 0) return '$mark 下加一线';
    if (level > 8) return '$mark 上加一线';
    return '$mark 第${level ~/ 2 + 1}${level.isEven ? '线' : '间'}';
  }
}

class _Staff extends CustomPainter {
  final TheoryQuestion q;
  final bool reveal;
  _Staff(this.q, this.reveal);

  static const ink = Color(0xff173f37);
  static const accent = Color(0xffab581e);

  @override
  void paint(Canvas canvas, Size size) {
    const unit = 12.0, top = 42.0;
    final thin = Paint()
      ..color = const Color(0xff6d837c)
      ..strokeWidth = 1.1;
    for (int i = 0; i < 5; i++) {
      final y = top + i * unit;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), thin);
    }
    canvas.drawLine(
      Offset(size.width - 1, top),
      Offset(size.width - 1, top + 4 * unit),
      thin,
    );
    _clef(canvas, top);
    final dx = (size.width - 40) / q.pitches.length;
    final width = math.min(14.0, dx * .53);
    final dictation = q.kind == TheoryKind.dictation;
    if (dictation) {
      canvas.drawLine(
        const Offset(40, top) + Offset(4 * dx, 0),
        Offset(40 + 4 * dx, top + unit * 4),
        thin,
      );
    }
    for (final (i, midi) in q.pitches.indexed) {
      final x = q.pitches.length == 1 ? size.width * .56 : 40 + dx * (i + .54);
      final step = staffStep(midi, flat: q.flat) - q.clef.middle;
      final y = top + 2 * unit - step * unit / 2;
      if (i == q.gap && !reveal) {
        _blank(canvas, x, dx);
        continue;
      }
      final color = reveal && (q.gap == i || q.kind == TheoryKind.staff)
          ? const Color(0xff09714e)
          : ink;
      final pen = Paint()..color = color;
      for (int j = 6; j <= step.abs(); j += 2) {
        final line = top + 2 * unit - step.sign * j * unit / 2;
        canvas.drawLine(
          Offset(x - width * .8, line),
          Offset(x + width * .8, line),
          thin,
        );
      }
      if (q.gap == i || q.kind == TheoryKind.staff && reveal) {
        canvas.drawCircle(
          Offset(x, y),
          11,
          Paint()..color = const Color(0x343eb582),
        );
      }
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(-.34);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: width, height: width * .72),
        pen,
      );
      canvas.restore();
      final stem = x + (step < 0 ? 1 : -1) * (width / 2 - 1);
      canvas.drawLine(
        Offset(stem, y),
        Offset(stem, y + (step < 0 ? -29 : 29)),
        pen..strokeWidth = 1.5,
      );
      final name = q.label(midi);
      if (name.contains('♯') || name.contains('♭')) {
        _alter(canvas, x - width * .5 - 6, y, name.contains('♭'));
      }
    }
  }

  void _alter(Canvas canvas, double x, double y, bool flat) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..color = accent
      ..strokeWidth = 1.45;
    if (flat) {
      canvas.drawPath(
        Path()
          ..moveTo(x - 2, y - 15)
          ..lineTo(x - 2, y + 5)
          ..cubicTo(x + 10, y - 2, x + 1, y - 9, x - 2, y - 2),
        pen,
      );
    } else {
      for (final d in [-1.0, 1.0]) {
        canvas.drawLine(
          Offset(x + 2 * d, y - 9 - d),
          Offset(x + 2 * d, y + 9 - d),
          pen..strokeWidth = 1.25,
        );
        canvas.drawLine(
          Offset(x - 4, y + 3 * d + 1),
          Offset(x + 4, y + 3 * d - 1),
          pen..strokeWidth = 2.3,
        );
      }
    }
  }

  void _blank(Canvas canvas, double x, double dx) {
    final marker = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(x, 65),
        width: math.min(30, dx * .88),
        height: 78,
      ),
      const Radius.circular(8),
    );
    canvas.drawRRect(marker, Paint()..color = const Color(0xffffedce));
    canvas.drawRRect(
      marker,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = accent
        ..strokeWidth = 1.2,
    );
    canvas.drawPath(
      Path()
        ..moveTo(x - 4, 61)
        ..cubicTo(x - 4, 55, x + 4, 55, x + 4, 61)
        ..cubicTo(x + 4, 64, x, 64, x, 67),
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(Offset(x, 72), 1.5, Paint()..color = accent);
  }

  void _clef(Canvas canvas, double top) {
    final pen = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = ink;
    canvas.save();
    canvas.translate(4, top);
    switch (q.clef) {
      case ReadingClef.treble:
        canvas.drawPath(
          Path()
            ..moveTo(13, 42)
            ..cubicTo(1, 33, 22, 22, 25, 36)
            ..cubicTo(28, 53, 0, 52, 2, 33)
            ..cubicTo(2, 22, 30, 3, 14, -13)
            ..cubicTo(2, 1, 28, 58, 14, 61)
            ..quadraticBezierTo(4, 63, 7, 55),
          pen..strokeWidth = 2.5,
        );
        canvas.drawCircle(const Offset(7, 55), 3, fill);
      case ReadingClef.alto:
        canvas.drawRect(const Rect.fromLTWH(1, 0, 5, 48), fill);
        canvas.drawLine(
          const Offset(9, 0),
          const Offset(9, 48),
          pen..strokeWidth = 1.4,
        );
        for (final d in [-1.0, 1.0]) {
          canvas.drawPath(
            Path()
              ..moveTo(10, 24)
              ..lineTo(15, 24 + 9 * d)
              ..cubicTo(26, 24 - 3 * d, 29, 24 + 28 * d, 15, 24 + 22 * d),
            pen..strokeWidth = 2.7,
          );
        }
      case ReadingClef.bass:
        canvas.drawCircle(const Offset(5, 12), 4, fill);
        canvas.drawPath(
          Path()
            ..moveTo(3, 12)
            ..cubicTo(1, -3, 23, -4, 20, 14)
            ..quadraticBezierTo(18, 27, 1, 35),
          pen,
        );
        for (final y in [6.0, 18.0]) {
          canvas.drawCircle(Offset(26, y), 2, fill);
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Staff old) => old.q != q || old.reveal != reveal;
}
