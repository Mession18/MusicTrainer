import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/audio/audio_recorder_service.dart';
import '../core/audio/note_converter.dart';
import '../core/audio/tone_audio_service.dart';
import '../core/cello/cello_constants.dart';

class CelloTunerView extends StatefulWidget {
  final NoteInfo? currentNote;

  const CelloTunerView({
    super.key,
    this.currentNote,
  });

  @override
  State<CelloTunerView> createState() => _CelloTunerViewState();
}

class _CelloTunerViewState extends State<CelloTunerView> {
  final AudioRecorderService _audioService = AudioRecorderService();
  StreamSubscription<NoteInfo?>? _pitchSubscription;
  NoteInfo? _detectedNote;
  bool _isListening = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _startTuner();
  }

  void _startTuner() async {
    setState(() {
      _errorMessage = null;
    });
    final ok = await _audioService.start();
    if (mounted) {
      if (ok) {
        setState(() {
          _isListening = true;
        });
        _pitchSubscription?.cancel();
        _pitchSubscription = _audioService.pitchStream.listen((note) {
          if (mounted) {
            setState(() {
              _detectedNote = note;
            });
          }
        });
      } else {
        setState(() {
          _isListening = false;
          _errorMessage = '麦克风权限未授予或录音初始化失败';
        });
      }
    }
  }

  @override
  void dispose() {
    _pitchSubscription?.cancel();
    _pitchSubscription = null;
    _audioService.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final note = _detectedNote ?? widget.currentNote;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          // 0. Active Microphone Recording Indicator Badge
          _buildRecordingStatusBadge(),
          const SizedBox(height: 14),

          // 1. Cello String Quick Select / Check
          _buildQuickStringSelector(note),
          const SizedBox(height: 20),

          // 2. High Precision Pitch Gauge & Needle
          _buildPitchGaugeCard(note),
          const SizedBox(height: 20),

          // 3. Acoustic Info Row
          _buildAcousticInfoCard(note),
          const SizedBox(height: 20),

          // 4. Cello Intonation Tips
          _buildIntonationTipsCard(),
        ],
      ),
    );
  }

  Widget _buildRecordingStatusBadge() {
    if (_errorMessage != null) {
      return InkWell(
        onTap: _startTuner,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.red.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.red.shade300, width: 1.0),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 16),
              const SizedBox(width: 6),
              Text(_errorMessage!, style: const TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(width: 8),
              const Text('点击重试 ↻', style: TextStyle(color: Colors.redAccent, fontSize: 12, decoration: TextDecoration.underline)),
            ],
          ),
        ),
      );
    }

    final hasAudioSignal = _detectedNote != null && _detectedNote!.frequency > 50;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _isListening
            ? (hasAudioSignal ? const Color(0xFF2ECC71).withAlpha(20) : const Color(0xFF3498DB).withAlpha(15))
            : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _isListening
              ? (hasAudioSignal ? const Color(0xFF2ECC71) : const Color(0xFF3498DB).withAlpha(100))
              : Colors.grey.shade300,
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _isListening
                  ? (hasAudioSignal ? const Color(0xFF2ECC71) : const Color(0xFF3498DB))
                  : Colors.grey,
              boxShadow: _isListening && hasAudioSignal
                  ? [
                      BoxShadow(
                        color: const Color(0xFF2ECC71).withAlpha(150),
                        blurRadius: 6,
                        spreadRadius: 2,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            !_isListening
                ? '麦克风已停用'
                : hasAudioSignal
                    ? '● 实时拾音中 · 已捕获 ${_detectedNote!.noteNameWithOctave} (${_detectedNote!.frequency.toStringAsFixed(1)}Hz)'
                    : '● 麦克风实时拾音中 · 等待琴声传入...',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: !_isListening
                  ? Colors.grey.shade600
                  : hasAudioSignal
                      ? const Color(0xFF27AE60)
                      : const Color(0xFF2980B9),
            ),
          ),
          if (!_isListening) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _startTuner,
              child: const Text('点击开启', style: TextStyle(fontSize: 12, color: Color(0xFF6C5CE7), fontWeight: FontWeight.bold)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQuickStringSelector(NoteInfo? currentNote) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '大提琴标准空弦基准',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey),
                ),
                Text(
                  '点击卡片可听示范音 🔊',
                  style: TextStyle(fontSize: 11, color: Colors.purple.shade400, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: CelloString.values.reversed.map((s) {
                final isMatching = currentNote?.noteNameWithOctave == s.openNoteName;
                return InkWell(
                  onTap: () {
                    ToneAudioService().playMidiNote(s.openMidi, durationSeconds: 2.0);
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: isMatching ? Colors.green.shade600 : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isMatching ? Colors.green.shade800 : Colors.grey.shade300,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          s.openNoteName,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isMatching ? Colors.white : Colors.black87,
                          ),
                        ),
                        Text(
                          '${s.standardFrequency.toStringAsFixed(1)}Hz',
                          style: TextStyle(
                            fontSize: 10,
                            color: isMatching ? Colors.white70 : Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPitchGaugeCard(NoteInfo? note) {
    final cents = note?.cents ?? 0.0;
    final status = note?.status ?? PitchStatus.inTune;

    Color statusColor = Colors.grey;
    String statusText = '等待演奏大提琴...';
    if (note != null) {
      switch (status) {
        case PitchStatus.inTune:
          statusColor = const Color(0xFF2ECC71);
          statusText = '音准完美 (In Tune)';
          break;
        case PitchStatus.sharp:
          statusColor = const Color(0xFFE67E22);
          statusText = '偏高 +${cents.toStringAsFixed(1)} 音分 (Sharp)';
          break;
        case PitchStatus.flat:
          statusColor = const Color(0xFF3498DB);
          statusText = '偏低 ${cents.toStringAsFixed(1)} 音分 (Flat)';
          break;
      }
    }

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Note Display Big Text
            Text(
              note?.noteNameWithOctave ?? '--',
              style: TextStyle(
                fontSize: 64,
                fontWeight: FontWeight.w900,
                color: statusColor,
              ),
            ),

            // Status Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: statusColor.withAlpha(30),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: statusColor, width: 1.5),
              ),
              child: Text(
                statusText,
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Gauge Arc / Meter
            SizedBox(
              height: 110,
              width: 260,
              child: CustomPaint(
                painter: TunerMeterPainter(
                  cents: cents,
                  statusColor: statusColor,
                  isActive: note != null,
                ),
              ),
            ),

            // Cents Scale Labels (-50, -25, 0, +25, +50)
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('-50c (低)', style: TextStyle(fontSize: 11, color: Colors.blue)),
                Text('-25c', style: TextStyle(fontSize: 11, color: Colors.grey)),
                Text('0 (准)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.green)),
                Text('+25c', style: TextStyle(fontSize: 11, color: Colors.grey)),
                Text('+50c (高)', style: TextStyle(fontSize: 11, color: Colors.deepOrange)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAcousticInfoCard(NoteInfo? note) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _infoItem('检测频率', note != null ? '${note.frequency.toStringAsFixed(1)} Hz' : '-- Hz'),
            Container(width: 1, height: 35, color: Colors.grey.shade300),
            _infoItem('标准频率', note != null ? '${note.targetFrequency.toStringAsFixed(1)} Hz' : '-- Hz'),
            Container(width: 1, height: 35, color: Colors.grey.shade300),
            _infoItem('基准 A4', '${_audioService.referenceA4.toInt()} Hz'),
          ],
        ),
      ),
    );
  }

  Widget _infoItem(String label, String value) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildIntonationTipsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.amber.shade200),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lightbulb_outline, color: Colors.amber),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '大提琴练琴音准小贴士',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87),
                ),
                SizedBox(height: 4),
                Text(
                  '• 偏高（Sharp）：手指稍向前（琴枕方向）调整；\n• 偏低（Flat）：手指稍向后（琴桥方向）延伸；\n• 换把时，保持手型整体移动，切勿用单个手指伸探。',
                  style: TextStyle(fontSize: 12, color: Colors.black87, height: 1.4),
                ),
              ],
            ),
          ),
        ],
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
    return oldDelegate.cents != cents || oldDelegate.statusColor != statusColor || oldDelegate.isActive != isActive;
  }
}
