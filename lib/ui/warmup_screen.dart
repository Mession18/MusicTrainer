import 'dart:async';
import 'package:flutter/material.dart';
import '../core/audio/note_converter.dart';
import '../core/cello/warmup_routine.dart';
import 'audio_page.dart';
import 'fingerboard_widget.dart';

class WarmupScreen extends StatefulWidget {
  const WarmupScreen({super.key});
  @override
  State<WarmupScreen> createState() => _WarmupScreenState();
}

class _WarmupScreenState extends State<WarmupScreen>
    with AudioPage<WarmupScreen> {
  final phases = DailyWarmupRoutine.phases;
  Timer? timer;
  int phaseIndex = 0, index = 0, elapsed = 0, sounded = 0;
  WarmupPhase get phase => phases[phaseIndex];
  WarmupStepItem get step => phase.steps[index];
  late int remaining = step.targetHoldSeconds;
  double? cents;

  @override
  void onPitch(NoteInfo? note) {
    setState(
      () => cents = note == null
          ? null
          : NoteConverter.evaluateAgainstTarget(
              note.frequency,
              step.midi,
            ).cents,
    );
  }

  @override
  void onInterrupted() {
    timer?.cancel();
    releaseAudio();
    setState(() => cents = null);
  }

  Future<void> _toggle() async {
    if (listening || micBusy) {
      onInterrupted();
      return;
    }
    if (!await startMic()) return;
    preview(step.midi);
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !listening) return;
      elapsed++;
      if (cents != null && !previewing) sounded++;
      if (remaining <= 1) {
        _move(1);
      } else {
        setState(() => remaining--);
      }
    });
  }

  void _move(int direction) {
    if (index + direction >= phase.steps.length &&
        phaseIndex + 1 == phases.length) {
      onInterrupted();
      final summary = '计时 $elapsed 秒，约 $sounded 秒检测到音高。\n手型和运弓需要自行对照检查。';
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: const Text('本次热身结束'),
          content: Text(summary),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
      elapsed = sounded = phaseIndex = index = 0;
      remaining = step.targetHoldSeconds;
      return;
    }
    setState(() {
      index += direction;
      if (index >= phase.steps.length) {
        index = 0;
        phaseIndex++;
      }
      if (index < 0) {
        phaseIndex--;
        index = phase.steps.length - 1;
      }
      cents = null;
      remaining = step.targetHoldSeconds;
    });
    if (listening) preview(step.midi);
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = cents;
    final compact =
        MediaQuery.sizeOf(context).height < 700 ||
        MediaQuery.textScalerOf(context).scale(16) >= 21;
    return Scaffold(
      appBar: AppBar(title: const Text('五分钟热身')),
      bottomNavigationBar: PracticeActions(
        playing: listening,
        busy: micBusy,
        toggle: _toggle,
        startLabel: elapsed == 0 ? '开始热身' : '继续热身',
        back: index > 0 || phaseIndex > 0 ? () => _move(-1) : null,
        next:
            micBusy ||
                (!listening &&
                    index == phase.steps.length - 1 &&
                    phaseIndex + 1 == phases.length)
            ? null
            : () => _move(1),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text(
              phase.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (!compact) ...[
              Text(phase.instruction),
              const SizedBox(height: 16),
            ],
            Card(
              child: Padding(
                padding: EdgeInsets.all(compact ? 12 : 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '第 ${index + 1} / ${phase.steps.length} 步  ·  ${step.noteName}',
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            step.title,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => preview(step.midi),
                          tooltip: '试听',
                          icon: const Icon(Icons.volume_up_outlined),
                        ),
                      ],
                    ),
                    Text(
                      '剩余 $remaining 秒',
                      style: const TextStyle(fontSize: 20),
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: 1 - remaining / step.targetHoldSeconds,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (audioError != null)
              errorNotice()
            else
              Text(
                c == null ? (listening ? '等待琴声' : '准备热身') : pitchLabel(c),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            if (c != null)
              Text(pitchHint(c, open: step.fingering.finger.number == 0)),
            CelloFingerboardWidget(
              targetMidi: step.midi,
              targetFingering: step.fingering,
              activePosition: step.position,
            ),
            Text(
              step.techniqueFocus,
              style: const TextStyle(fontSize: 16, height: 1.6),
            ),
            if (compact) ...[
              const SizedBox(height: 12),
              Text(phase.instruction),
            ],
          ],
        ),
      ),
    );
  }
}
