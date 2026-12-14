import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'sight_cards.dart';

/// Static sight-reading example or live phrase with a moving focus. All
/// marks use written letter positions, even for enharmonically equal sounds.
class SightStaff extends StatelessWidget {
  final SightCard card;
  final int? focus;
  final List<bool>? marked;
  final bool compact;
  const SightStaff({
    super.key,
    required this.card,
    this.focus,
    this.marked,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: card.description,
    child: LayoutBuilder(
      builder: (_, box) {
        final wrap = card.bars == 2 && box.maxWidth < 406;
        final rows = wrap ? 2 : 1;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int row = 0; row < rows; row++)
              CustomPaint(
                size: Size(
                  box.maxWidth,
                  compact
                      ? 88
                      : wrap
                      ? 106
                      : 142,
                ),
                painter: _Score(card, focus, marked, row, wrap),
              ),
          ],
        );
      },
    ),
  );
}

class _Score extends CustomPainter {
  final SightCard card;
  final int? focus;
  final List<bool>? marked;
  final int row;
  final bool wrap;
  _Score(this.card, this.focus, this.marked, this.row, this.wrap);

  static const _ink = Color(0xff173f37), _accent = Color(0xffa54e19);
  static final _lines = Paint()
    ..color = const Color(0xff718c84)
    ..strokeWidth = 1.1;
  static final _fill = Paint()..color = _ink;
  @override
  void paint(Canvas canvas, Size size) {
    final bars = wrap ? 1 : card.bars;
    final count = card.notes.length;
    final scale = math.min(
      size.height / 142,
      size.width / (68 + count * 25 / (wrap ? 2 : 1)),
    );
    if (scale <= 0) return;
    final w = size.width / scale;
    canvas.save();
    canvas.translate(0, size.height / 2);
    canvas.scale(scale);
    for (int i = -2; i <= 2; i++) {
      final y = 12.0 * i;
      canvas.drawLine(Offset(0, y), Offset(w, y), _lines);
    }
    _clef(canvas);
    final meter = card.endTick >= 8;
    if (meter && row == 0) {
      final digit = TextPainter(
        text: const TextSpan(
          text: '4',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: _ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      for (final y in [-12.0, 12.0]) {
        digit.paint(canvas, Offset(44 - digit.width / 2, y - digit.height / 2));
      }
      digit.dispose();
    }
    final inset = meter && row == 0 ? 57.0 : 37.0;
    final span = (w - inset) / bars;
    for (int i = 1; i <= bars; i++) {
      final x = inset + i * span - 1;
      canvas.drawLine(Offset(x, -24), Offset(x, 24), _lines);
    }
    final x = <double>[];
    final y = <double>[];
    double? stemTop, stemBottom;
    final stemsUp =
        (card.notes.first.step + card.notes.last.step) < card.clef.center * 2;
    for (final (i, n) in card.notes.indexed) {
      final bar = n.at ~/ 8;
      final notes = card.notes.where((p) => p.at ~/ 8 == bar).toList();
      final dx = card.together || notes.length == 1
          ? .5
          : (notes.indexOf(n) + .54) / notes.length;
      final offset =
          card.together && i == 1 && n.step - card.notes.first.step == 1
          ? (stemsUp ? 12.0 : -12.0)
          : 0.0;
      x.add(inset + ((bar - row) + dx) * span + offset);
      y.add((card.clef.center - n.step) * 6.0);
    }
    for (final (i, n) in card.notes.indexed) {
      if (wrap && n.at ~/ 8 != row) continue;
      final tone = marked == null
          ? _ink
          : marked![i]
          ? const Color(0xff0e6842)
          : _accent;
      final pen = Paint()..color = tone;
      final active =
          focus == i ||
          (focus == null &&
              card.skill == SightSkill.accidentals &&
              i == count - 1);
      if (active) {
        final frame = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x[i] - 2, 0),
            width: 27,
            height: math.max(68, y[i].abs() * 2 + 20),
          ),
          const Radius.circular(6),
        );
        canvas.drawRRect(frame, Paint()..color = const Color(0x2839ac85));
        canvas.drawRRect(
          frame,
          Paint()
            ..color = const Color(0xff288e69)
            ..style = PaintingStyle.stroke,
        );
      }
      for (double j = 36; j <= y[i].abs(); j += 12) {
        final py = y[i].sign * j;
        canvas.drawLine(Offset(x[i] - 11, py), Offset(x[i] + 11, py), _lines);
      }
      if (n.sign case final sign?) {
        double position = card.together ? x.reduce(math.min) : x[i];
        if (card.together && i > 0 && card.notes[i - 1].sign != null) {
          position -= 11;
        }
        _mark(canvas, position - 14, y[i], sign);
      }
      canvas.save();
      canvas.translate(x[i], y[i]);
      canvas.rotate(-.31);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: n.ticks == 8 ? 18 : 14,
          height: 10,
        ),
        pen,
      );
      if (n.ticks >= 4) {
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 10, height: 5),
          Paint()..color = Colors.white,
        );
      }
      canvas.restore();
      if (marked != null) {
        final py = y[i] > 35 ? -43.0 : 47.0;
        if (marked![i]) {
          canvas.drawCircle(Offset(x[i], py), 2.7, pen);
        } else {
          pen.strokeWidth = 2;
          for (final d in [-4.0, 4.0]) {
            canvas.drawLine(
              Offset(x[i] - 4, py + d),
              Offset(x[i] + 4, py - d),
              pen,
            );
          }
        }
      }
      if (card.together) {
        stemTop = math.min(stemTop ?? y[i], y[i]);
        stemBottom = math.max(stemBottom ?? y[i], y[i]);
        continue;
      }
      if (n.ticks == 8) continue;
      if (n.ticks == 1) {
        if (n.at.isOdd) continue;
        final up = y[i] + y[i + 1] > 0;
        final edge = up ? 6.2 : -6.2;
        final beam = (up
            ? math.min(y[i], y[i + 1]) - 29
            : math.max(y[i], y[i + 1]) + 29);
        for (int k = i; k <= i + 1; k++) {
          canvas.drawLine(
            Offset(x[k] + edge, y[k]),
            Offset(x[k] + edge, beam),
            pen..strokeWidth = 1.5,
          );
        }
        canvas.drawLine(
          Offset(x[i] + edge, beam),
          Offset(x[i + 1] + edge, beam),
          pen..strokeWidth = 4,
        );
      } else {
        final up = y[i] > 0;
        final stem = x[i] + (up ? 6.2 : -6.2);
        canvas.drawLine(
          Offset(stem, y[i]),
          Offset(stem, y[i] + (up ? -33 : 33)),
          pen..strokeWidth = 1.5,
        );
      }
    }
    if (card.together) {
      final stem = x.first + (stemsUp ? 6.2 : -6.2);
      canvas.drawLine(
        Offset(stem, stemTop! - (stemsUp ? 32 : 0)),
        Offset(stem, stemBottom! + (stemsUp ? 0 : 32)),
        Paint()
          ..color = _ink
          ..strokeWidth = 1.55,
      );
    }
    canvas.restore();
  }

  void _mark(Canvas canvas, double x, double y, int sign) {
    final pen = Paint()
      ..color = _accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.save();
    canvas.translate(x, y);
    if (sign == -1) {
      canvas.drawPath(
        Path()
          ..moveTo(-2, -15)
          ..lineTo(-2, 5)
          ..cubicTo(10, -2, 1, -9, -2, -2),
        pen,
      );
    } else if (sign == 0) {
      canvas.drawPath(
        Path()
          ..moveTo(-3, -11)
          ..lineTo(-3, 5)
          ..lineTo(3, 3)
          ..lineTo(3, 11)
          ..moveTo(3, 3)
          ..lineTo(3, -5)
          ..lineTo(-3, -3),
        pen,
      );
    } else {
      for (final d in [-1.0, 1.0]) {
        canvas.drawLine(
          Offset(2.2 * d, -9 - d),
          Offset(2.2 * d, 9 - d),
          pen..strokeWidth = 1.25,
        );
        canvas.drawLine(
          Offset(-4.7, 3 * d + 1),
          Offset(4.7, 3 * d - 1),
          pen..strokeWidth = 2.5,
        );
      }
    }
    canvas.restore();
  }

  // Match the instrument sheets' vector clefs without depending on a
  // platform font. The C clef centre moves up one line in tenor clef.
  void _clef(Canvas canvas) {
    canvas.save();
    canvas.translate(3, -24);
    final pen = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    switch (card.clef) {
      case SightClef.treble:
        canvas.drawPath(
          Path()
            ..moveTo(13, 42)
            ..cubicTo(1, 33, 22, 22, 25, 36)
            ..cubicTo(28, 53, 0, 52, 2, 33)
            ..cubicTo(2, 22, 30, 3, 14, -13)
            ..cubicTo(2, 1, 28, 58, 14, 61)
            ..quadraticBezierTo(4, 63, 7, 55),
          pen,
        );
        canvas.drawCircle(const Offset(7, 55), 3, _fill);
      case SightClef.bass:
        canvas.drawCircle(const Offset(5, 12), 4, _fill);
        canvas.drawPath(
          Path()
            ..moveTo(3, 12)
            ..cubicTo(1, -3, 23, -4, 20, 14)
            ..quadraticBezierTo(18, 27, 1, 35),
          pen,
        );
        for (final y in [6.0, 18.0]) {
          canvas.drawCircle(Offset(26, y), 2, _fill);
        }
      case SightClef.alto:
      case SightClef.tenor:
        if (card.clef == SightClef.tenor) canvas.translate(0, -12);
        canvas.drawRect(const Rect.fromLTWH(1, 0, 5, 48), _fill);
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
            pen..strokeWidth = 2.6,
          );
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Score old) =>
      old.card != card ||
      old.focus != focus ||
      old.marked != marked ||
      old.row != row ||
      old.wrap != wrap;
}
