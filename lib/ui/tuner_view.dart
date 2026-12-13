import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/audio/note_converter.dart';
import '../core/cello/cello_constants.dart';
import 'audio_page.dart';

class CelloTunerView extends StatefulWidget {
  final NoteInfo? currentNote;
  const CelloTunerView({super.key, this.currentNote});
  @override
  State<CelloTunerView> createState() => _CelloTunerViewState();
}

class _CelloTunerViewState extends State<CelloTunerView>
    with AudioPage<CelloTunerView> {
  NoteInfo? detected;
  CelloString? target;
  @override
  void onPitch(NoteInfo? note) {
    setState(() => detected = note);
  }

  @override
  void onInterrupted() {
    releaseAudio();
    setState(() => detected = null);
  }

  @override
  Widget build(BuildContext context) {
    final compact =
        MediaQuery.sizeOf(context).height < 700 ||
        MediaQuery.textScalerOf(context).scale(16) >= 21;
    const hint = Text('轻点空弦试听并锁定目标，选择自动可识别最近的音。');
    final raw = detected ?? widget.currentNote;
    final note = raw == null || target == null
        ? raw
        : NoteConverter.evaluateAgainstTarget(raw.frequency, target!.openMidi);
    final cents = note?.cents;
    final color = cents == null
        ? Colors.grey
        : cents.abs() <= 10
        ? const Color(0xff17694a)
        : const Color(0xff9f4420);
    return Scaffold(
      appBar: AppBar(title: const Text('空弦调音')),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: FilledButton.icon(
            onPressed: listening || micBusy ? onInterrupted : startMic,
            icon: Icon(listening ? Icons.stop : Icons.mic),
            label: Text(
              micBusy
                  ? '取消'
                  : listening
                  ? '停止拾音'
                  : '开始调音',
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(compact ? 10 : 18),
          children: [
            if (audioError != null) errorNotice(),
            if (!compact) ...[hint, const SizedBox(height: 14)],
            Wrap(
              spacing: 7,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              children: [
                ChoiceChip(
                  label: const Text('自动'),
                  selected: target == null,
                  onSelected: (_) => setState(() => target = null),
                ),
                for (final s in CelloString.values.reversed)
                  ChoiceChip(
                    label: Text(s.openNoteName),
                    selected: target == s,
                    showCheckmark: false,
                    onSelected: (_) {
                      setState(() {
                        target = s;
                        detected = null;
                      });
                      preview(s.openMidi, seconds: 2);
                    },
                  ),
              ],
            ),
            SizedBox(height: compact ? 4 : 14),
            Card(
              child: Padding(
                padding: EdgeInsets.all(compact ? 10 : 20),
                child: Column(
                  children: [
                    Text(
                      target == null
                          ? '自动识别'
                          : '目标 ${target!.openNoteName} · ${target!.standardFrequency.toStringAsFixed(1)} Hz',
                    ),
                    Text(
                      raw?.noteNameWithOctave ?? '—',
                      style: TextStyle(
                        fontSize: compact ? 40 : 56,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                    Text(
                      cents == null
                          ? (listening ? '等待琴声' : '麦克风未开启')
                          : pitchLabel(cents),
                      style: TextStyle(
                        color: color,
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: compact ? 86 : 128,
                      width: compact ? 176 : 260,
                      child: CustomPaint(
                        painter: TunerMeterPainter(
                          cents: cents ?? 0,
                          statusColor: color,
                          isActive: cents != null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Row(
                      children: [
                        Expanded(
                          child: Text('−50 低', style: TextStyle(fontSize: 12)),
                        ),
                        Expanded(
                          child: Text(
                            '0 准',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            '+50 高',
                            textAlign: TextAlign.end,
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 32),
                    Text('检测频率　${raw?.frequency.toStringAsFixed(1) ?? '—'} Hz'),
                    Text(
                      '标准频率　${(target?.standardFrequency ?? note?.targetFrequency)?.toStringAsFixed(1) ?? '—'} Hz',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (compact) hint,
            const Text('基准 A4 = 440 Hz。试听期间暂停判断，等示范音结束后再拉空弦。'),
          ],
        ),
      ),
    );
  }
}

class TunerMeterPainter extends CustomPainter {
  final double cents;
  final Color statusColor;
  final bool isActive;

  TunerMeterPainter({
    required this.cents,
    required this.statusColor,
    required this.isActive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height);
    final radius = size.width / 2.2;

    // Background Arc
    final arcPaint = Paint()
      ..color = Colors.grey.shade200
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10.0
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      math.pi,
      math.pi,
      false,
      arcPaint,
    );

    // Green Center Zone (±10 cents)
    final greenZonePaint = Paint()
      ..color = const Color(0xFF2ECC71).withAlpha(160)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10.0;

    // Angle span for ±10 cents out of ±50 cents:
    // -50 cents = math.pi
    // 0 cents = 1.5 * math.pi
    // +50 cents = 2 * math.pi
    const centerAngle = 1.5 * math.pi;
    const greenSweep = (20.0 / 100.0) * math.pi; // 20 cents wide
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      centerAngle - (greenSweep / 2),
      greenSweep,
      false,
      greenZonePaint,
    );

    // Needle Angle
    // Clamped cents (-50 to +50) mapped to pi to 2*pi
    final clampedCents = cents.clamp(-50.0, 50.0);
    final needleAngle = math.pi + ((clampedCents + 50.0) / 100.0) * math.pi;

    if (isActive) {
      final needlePaint = Paint()
        ..color = statusColor
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round;

      final needleEnd = Offset(
        center.dx + (radius - 5) * math.cos(needleAngle),
        center.dy + (radius - 5) * math.sin(needleAngle),
      );
      canvas.drawLine(center, needleEnd, needlePaint);

      // Center pivot circle
      final pivotPaint = Paint()..color = statusColor;
      canvas.drawCircle(center, 7, pivotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant TunerMeterPainter oldDelegate) {
    return oldDelegate.cents != cents ||
        oldDelegate.statusColor != statusColor ||
        oldDelegate.isActive != isActive;
  }
}
