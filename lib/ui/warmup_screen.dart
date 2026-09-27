import 'dart:async';
import 'package:flutter/material.dart';
import '../core/audio/audio_recorder_service.dart';
import '../core/audio/note_converter.dart';
import '../core/audio/tone_audio_service.dart';
import '../core/cello/warmup_routine.dart';
import 'fingerboard_widget.dart';

/// Interactive guided 5-Minute Daily Cello Warm-Up Screen
class WarmupScreen extends StatefulWidget {
  const WarmupScreen({super.key});

  @override
  State<WarmupScreen> createState() => _WarmupScreenState();
}

class _WarmupScreenState extends State<WarmupScreen> {
  final AudioRecorderService _audioService = AudioRecorderService();
  final ToneAudioService _toneService = ToneAudioService();
  StreamSubscription<NoteInfo?>? _pitchSubscription;

  int _currentPhaseIndex = 0;
  int _currentStepIndex = 0;
  bool _isPlaying = false;
  int _remainingSeconds = 15;
  Timer? _countdownTimer;

  NoteInfo? _currentDetectedNote;

  @override
  void initState() {
    super.initState();
    _resetStepTimer();
  }

  WarmupPhase get _currentPhase => DailyWarmupRoutine.phases[_currentPhaseIndex];
  WarmupStepItem get _currentStep => _currentPhase.steps[_currentStepIndex];

  void _resetStepTimer() {
    _remainingSeconds = _currentStep.targetHoldSeconds;
  }

  void _togglePlayPause() async {
    if (_isPlaying) {
      _stopRoutine();
    } else {
      await _startRoutine();
    }
  }

  Future<void> _startRoutine() async {
    final ok = await _audioService.start();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('无法开启麦克风，请检查录音权限')),
      );
      return;
    }

    setState(() {
      _isPlaying = true;
    });

    _pitchSubscription = _audioService.pitchStream.listen((note) {
      if (mounted) {
        setState(() {
          _currentDetectedNote = note;
        });
      }
    });

    // Play tone for current step
    _toneService.playMidiNote(_currentStep.midi, durationSeconds: 1.5);

    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || !_isPlaying) return;
      if (_remainingSeconds > 1) {
        setState(() {
          _remainingSeconds--;
        });
      } else {
        _advanceToNextStep();
      }
    });
  }

  void _stopRoutine() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _pitchSubscription?.cancel();
    _pitchSubscription = null;
    _audioService.stop();
    _toneService.stop();

    setState(() {
      _isPlaying = false;
      _currentDetectedNote = null;
    });
  }

  void _advanceToNextStep() {
    if (_currentStepIndex + 1 < _currentPhase.steps.length) {
      setState(() {
        _currentStepIndex++;
        _resetStepTimer();
      });
      _toneService.playMidiNote(_currentStep.midi, durationSeconds: 1.5);
    } else if (_currentPhaseIndex + 1 < DailyWarmupRoutine.phases.length) {
      // Transition to next phase
      setState(() {
        _currentPhaseIndex++;
        _currentStepIndex = 0;
        _resetStepTimer();
      });
      _toneService.playMidiNote(_currentStep.midi, durationSeconds: 1.5);
    } else {
      // Finished all 3 phases
      _stopRoutine();
      _showCompletionDialog();
    }
  }

  void _previousStep() {
    if (_currentStepIndex > 0) {
      setState(() {
        _currentStepIndex--;
        _resetStepTimer();
      });
      _toneService.playMidiNote(_currentStep.midi, durationSeconds: 1.2);
    } else if (_currentPhaseIndex > 0) {
      setState(() {
        _currentPhaseIndex--;
        _currentStepIndex = _currentPhase.steps.length - 1;
        _resetStepTimer();
      });
      _toneService.playMidiNote(_currentStep.midi, durationSeconds: 1.2);
    }
  }

  void _showCompletionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Text('🎉', style: TextStyle(fontSize: 26)),
            SizedBox(width: 8),
            Text('热身完成！肌肉已唤醒', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '恭喜完成每日 5 分钟科学热身！\n\n'
              '✓ 长弓运弓平面已平稳建立\n'
              '✓ 1把位指根关节弹性与间距已校准\n'
              '✓ 1↔4把位大臂同轴滑移通道已通畅\n\n'
              '现在是进入练习曲和经典作品的最佳状态！',
              style: TextStyle(height: 1.5, fontSize: 14, color: Colors.black87),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF6C5CE7),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _currentPhaseIndex = 0;
                _currentStepIndex = 0;
                _resetStepTimer();
              });
            },
            child: const Text('准备开始今日练琴'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _stopRoutine();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final step = _currentStep;
    final phase = _currentPhase;

    // Pitch evaluation against current warmup step
    final detectedCents = _currentDetectedNote != null && _currentDetectedNote!.frequency > 50
        ? NoteConverter.calculateCents(_currentDetectedNote!.frequency, NoteConverter.midiToFrequency(step.midi))
        : 0.0;

    Color badgeColor = Colors.grey;
    String statusText = '请拉响目标音';
    String guideText = '等待发音...';

    if (_currentDetectedNote != null && _currentDetectedNote!.frequency > 50) {
      if (detectedCents.abs() <= 12) {
        badgeColor = const Color(0xFF2ECC71);
        statusText = '✓ 音准完美！共鸣饱满';
        guideText = '保持手臂自然下沉重力';
      } else if (detectedCents > 12) {
        badgeColor = const Color(0xFFE67E22);
        statusText = '↑ 偏高 +${detectedCents.toInt()} 音分';
        guideText = '指尖往琴枕微滑放松';
      } else {
        badgeColor = const Color(0xFF3498DB);
        statusText = '↓ 偏低 ${detectedCents.toInt()} 音分';
        guideText = '指尖往琴身延伸站立';
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('每日 5 分钟科学热身', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: '热身科学原理',
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('科学热身原则'),
                  content: Text(phase.instruction, style: const TextStyle(fontSize: 14, height: 1.5)),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('了解')),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. Phase Tabs Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: Colors.white,
            child: Row(
              children: List.generate(DailyWarmupRoutine.phases.length, (idx) {
                final isCurrent = idx == _currentPhaseIndex;
                final isDone = idx < _currentPhaseIndex;
                return Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: isCurrent
                          ? const Color(0xFF6C5CE7)
                          : isDone
                              ? const Color(0xFF2ECC71).withAlpha(40)
                              : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isCurrent
                            ? const Color(0xFF6C5CE7)
                            : isDone
                                ? const Color(0xFF2ECC71)
                                : Colors.grey.shade300,
                      ),
                    ),
                    child: Column(
                      children: [
                        Text(
                          '阶段 ${idx + 1}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: isCurrent ? Colors.white : Colors.black87,
                          ),
                        ),
                        Text(
                          idx == 0 ? '慢长弓' : idx == 1 ? '1把位手架' : '换把滑移',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                            color: isCurrent ? Colors.white70 : Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),

          // 2. Active Step Hero Banner
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [const Color(0xFF2C3E50), const Color(0xFF34495E)],
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(25),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                // Note badge & audition
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6C5CE7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    step.noteName,
                    style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.volume_up, color: Colors.white, size: 22),
                  tooltip: '听示范音',
                  onPressed: () {
                    _toneService.playMidiNote(step.midi, durationSeconds: 1.5);
                  },
                ),
                const SizedBox(width: 8),
                // Title and step progress
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.title,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '小步骤 ${_currentStepIndex + 1} / ${phase.steps.length} · 建议保持 ${step.targetHoldSeconds} 秒',
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                // Timer circle
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF00CEC9), width: 2.5),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$_remainingSeconds',
                    style: const TextStyle(color: Color(0xFF00CEC9), fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ],
            ),
          ),

          // 3. Technique Focus Guidance Card
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 14),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF9E6),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFFD56B)),
            ),
            child: Row(
              children: [
                const Icon(Icons.lightbulb_outline, size: 18, color: Color(0xFFD48806)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    step.techniqueFocus,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF874D00), fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),

          // 4. Live Pitch Intonation Feedback (Two-line status)
          Container(
            margin: const EdgeInsets.only(top: 8, left: 14, right: 14),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: badgeColor.withAlpha(20),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: badgeColor.withAlpha(100)),
            ),
            child: Row(
              children: [
                Icon(Icons.mic, size: 18, color: badgeColor),
                const SizedBox(width: 8),
                Text(
                  statusText,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: badgeColor),
                ),
                const Spacer(),
                Text(
                  guideText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: badgeColor == Colors.grey ? Colors.grey.shade600 : badgeColor.withAlpha(220),
                  ),
                ),
              ],
            ),
          ),

          // 5. Fingerboard with Hand Frame Silhouette
          Expanded(
            child: CelloFingerboardWidget(
              targetMidi: step.midi,
              currentDetectedNote: _currentDetectedNote,
              showHandFrame: true,
            ),
          ),

          // 6. Bottom Navigation and Play/Pause Controls
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(15),
                  blurRadius: 6,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Prev Step
                  OutlinedButton.icon(
                    onPressed: (_currentPhaseIndex == 0 && _currentStepIndex == 0) ? null : _previousStep,
                    icon: const Icon(Icons.skip_previous, size: 18),
                    label: const Text('上一步'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),

                  // Big Play/Pause
                  ElevatedButton.icon(
                    onPressed: _togglePlayPause,
                    icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                    label: Text(_isPlaying ? '暂停' : '开始热身'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isPlaying ? Colors.amber.shade700 : const Color(0xFF6C5CE7),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                    ),
                  ),

                  // Next Step
                  OutlinedButton.icon(
                    onPressed: _advanceToNextStep,
                    icon: const Icon(Icons.skip_next, size: 18),
                    label: const Text('下一步'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
