import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/audio/audio_recorder_service.dart';
import '../core/audio/note_converter.dart';
import '../core/audio/tone_audio_service.dart';
import '../core/score/practice_diagnostic_engine.dart';
import '../core/score/practice_history_manager.dart';
import '../core/score/score_model.dart';
import 'fingerboard_widget.dart';
import 'practice_report_dialog.dart';
import 'sheet_music_painter.dart';

enum PracticeMode {
  demo(
    label: '名家示范',
    subtitle: '整曲范奏 · 听赏读谱',
    icon: Icons.headphones,
    badgeText: '🎧 范奏听赏中 · 麦克风已自动休眠防干扰',
    badgeColor: Color(0xFF6C5CE7),
  ),
  tempoFollow(
    label: '节拍实练',
    subtitle: '原声流式伴奏 · 走线评测',
    icon: Icons.timer,
    badgeText: '🎧 伴音同步播放中 · 麦克风高精度拾音与走线评测',
    badgeColor: Color(0xFF2ECC71),
  ),
  waitForPitch(
    label: '等音演练',
    subtitle: '逐音等候 · 试听防窜音',
    icon: Icons.music_note,
    badgeText: '● 等音识谱中 · 请拉响对应音符 (点击🔊试听)',
    badgeColor: Color(0xFF00CEC9),
  );

  final String label;
  final String subtitle;
  final IconData icon;
  final String badgeText;
  final Color badgeColor;
  const PracticeMode({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.badgeText,
    required this.badgeColor,
  });
}

enum CelloTrackMode {
  metronomeOnly(label: '纯节拍器 (防窜音)', icon: Icons.timer),
  solo(label: '静音实练 (纯看谱)', icon: Icons.volume_off),
  melodyOnly(label: '耳机跟练 (纯琴声)', icon: Icons.headphones),
  full(label: '琴声+节拍 (耳机模式)', icon: Icons.volume_up);

  final String label;
  final IconData icon;
  const CelloTrackMode({required this.label, required this.icon});
}

class PracticeScreen extends StatefulWidget {
  final MusicalScore initialScore;
  final PracticeMode? initialMode;

  const PracticeScreen({
    super.key,
    required this.initialScore,
    this.initialMode,
  });

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  late MusicalScore _score;
  final AudioRecorderService _audioService = AudioRecorderService();
  final ToneAudioService _toneService = ToneAudioService();
  StreamSubscription<NoteInfo?>? _pitchSubscription;
  StreamSubscription<Duration>? _scorePositionSub;
  StreamSubscription<void>? _scoreCompleteSub;

  PracticeMode _mode = PracticeMode.tempoFollow;
  CelloTrackMode _trackMode = CelloTrackMode.full;
  bool _showHandFrame = true;
  DateTime? _sessionStartTime;
  bool _isPlaying = false;
  int _activeNoteIndex = 0;
  NoteInfo? _currentDetectedNote;
  DateTime _lastDetectedPitchTime = DateTime.fromMillisecondsSinceEpoch(0);

  // Real-time staff pitch trajectory and live note tracking
  final List<PitchTrajectoryPoint> _pitchTrajectory = [];
  final Map<int, NotePitchCandle> _pitchCandleMap = {}; // noteIndex -> candle
  DateTime _currentNoteStartTime = DateTime.now();
  int _currentNotePitchSamples = 0;
  int _currentNoteInTuneSamples = 0;

  // Guard against microphone picking up phone speaker's own reference tone in wait-for-pitch mode
  DateTime _ignoreMicUntil = DateTime.fromMillisecondsSinceEpoch(0);

  // Tempo and metronome
  double _tempoBpm = 60.0;
  Timer? _tempoTimer;
  int _inTuneHoldCounter = 0;

  // A-B Looper & Slow-Down Practice
  bool _isLoopActive = false;
  int _loopStartIndex = 0;
  int _loopEndIndex = 0;
  bool _showLoopPanel = false;
  double _speedMultiplier = 1.0;

  // Statistics for current session
  int _inTuneCount = 0;
  int _sharpCount = 0;
  int _flatCount = 0;
  int _missedCount = 0;

  @override
  void initState() {
    super.initState();
    _score = widget.initialScore;
    if (widget.initialMode != null) {
      _mode = widget.initialMode!;
    }
    _tempoBpm = _score.tempoBpm;
    _loopEndIndex = math.min(8, _score.allNotes.length - 1);
    _toneService.preloadScoreNotes(_score);
    _resetPractice();

    if (widget.initialMode != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_isPlaying) {
          _startPractice();
        }
      });
    }
  }

  void _resetPractice() {
    _stopPractice();
    setState(() {
      _activeNoteIndex = 0;
      _score.resetAllEvaluations();
      _inTuneCount = 0;
      _sharpCount = 0;
      _flatCount = 0;
      _missedCount = 0;
      _inTuneHoldCounter = 0;
      _pitchTrajectory.clear();
      _pitchCandleMap.clear();
      _currentNotePitchSamples = 0;
      _currentNoteInTuneSamples = 0;
      _currentNoteStartTime = DateTime.now();
      _currentDetectedNote = null;
    });
  }

  void _togglePlayPause() async {
    if (_isPlaying) {
      _stopPractice();
    } else {
      await _startPractice();
    }
  }

  Future<void> _startPractice() async {
    _sessionStartTime ??= DateTime.now();
    _currentNoteStartTime = DateTime.now();
    _currentNotePitchSamples = 0;
    _currentNoteInTuneSamples = 0;

    if (_mode == PracticeMode.demo) {
      // ==========================================
      // MODE 1: 名家示范 (DEMO)
      // Microphone is completely OFF to eliminate any speaker bleed or false grading!
      // ==========================================
      _audioService.stop();
      _pitchSubscription?.cancel();
      _pitchSubscription = null;
      setState(() {
        _isPlaying = true;
        _currentDetectedNote = null;
        _pitchTrajectory.clear();
      });

      final currentNote = (_activeNoteIndex < _score.allNotes.length)
          ? _score.allNotes[_activeNoteIndex]
          : _score.allNotes.first;
      final startPositionMs = ((60000.0 / _tempoBpm) * currentNote.startBeat).toInt();

      await _toneService.playScore(_score, tempoBpm: _tempoBpm, startPositionMs: startPositionMs);

      _scorePositionSub?.cancel();
      _scorePositionSub = _toneService.onScorePositionChanged.listen((pos) {
        if (!mounted || !_isPlaying || _mode != PracticeMode.demo) return;
        final currentSec = pos.inMilliseconds / 1000.0;
        final currentBeat = currentSec * (_tempoBpm / 60.0);

        for (int i = 0; i < _score.allNotes.length; i++) {
          final n = _score.allNotes[i];
          if (currentBeat >= n.startBeat && currentBeat < n.startBeat + n.durationBeats) {
            if (_activeNoteIndex != i) {
              setState(() {
                _activeNoteIndex = i;
              });
            }
            break;
          }
        }
      });

      _scoreCompleteSub?.cancel();
      _scoreCompleteSub = _toneService.onScorePlayerComplete.listen((_) {
        if (!mounted || !_isPlaying) return;
        _finishPracticeSession();
      });

      return;
    }

    if (_mode == PracticeMode.tempoFollow) {
      // ==========================================
      // MODE 2: 节拍实练 (TEMPO FOLLOW)
      // High-fidelity continuous accompaniment (Melody + Woodblock Metronome)
      // Microphone is ON simultaneously for real-time acoustic pitch evaluation!
      // ==========================================
      final ok = await _audioService.start();
      if (!ok) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('无法开启麦克风，请检查录音权限')),
          );
        }
        return;
      }

      setState(() {
        _isPlaying = true;
        _currentDetectedNote = null;
      });

      _pitchSubscription?.cancel();
      _pitchSubscription = _audioService.pitchStream.listen(_onPitchDetected);

      final currentNote = (_activeNoteIndex < _score.allNotes.length)
          ? _score.allNotes[_activeNoteIndex]
          : _score.allNotes.first;
      final startPositionMs = ((60000.0 / _tempoBpm) * currentNote.startBeat).toInt();

      final bool includeMelody = (_trackMode == CelloTrackMode.full || _trackMode == CelloTrackMode.melodyOnly);
      final bool includeMetronome = (_trackMode == CelloTrackMode.full || _trackMode == CelloTrackMode.metronomeOnly);

      await _toneService.playScore(
        _score,
        tempoBpm: _tempoBpm,
        startPositionMs: startPositionMs,
        includeMelody: includeMelody,
        includeMetronome: includeMetronome,
        volume: _trackMode == CelloTrackMode.solo ? 0.0 : 0.95,
      );

      _scorePositionSub?.cancel();
      _scorePositionSub = _toneService.onScorePositionChanged.listen((pos) {
        if (!mounted || !_isPlaying || _mode != PracticeMode.tempoFollow) return;
        final currentSec = pos.inMilliseconds / 1000.0;
        final currentBeat = currentSec * (_tempoBpm / 60.0);

        // A-B Looper check
        if (_isLoopActive) {
          final loopEndNote = _score.allNotes[_loopEndIndex];
          final loopEndBeat = loopEndNote.startBeat + loopEndNote.durationBeats;
          if (currentBeat >= loopEndBeat) {
            final loopStartNote = _score.allNotes[_loopStartIndex];
            final loopStartMs = ((60000.0 / _tempoBpm) * loopStartNote.startBeat).toInt();
            _toneService.seekScore(Duration(milliseconds: loopStartMs));
            setState(() {
              _evaluateNoteAt(_activeNoteIndex);
              _activeNoteIndex = _loopStartIndex;
              _currentNotePitchSamples = 0;
              _currentNoteInTuneSamples = 0;
              _currentNoteStartTime = DateTime.now();
              for (int i = _loopStartIndex; i <= _loopEndIndex; i++) {
                _score.allNotes[i].resetEvaluation();
              }
            });
            return;
          }
        }

        // Advance active note and evaluate preceding note
        for (int i = 0; i < _score.allNotes.length; i++) {
          final n = _score.allNotes[i];
          if (currentBeat >= n.startBeat && currentBeat < n.startBeat + n.durationBeats) {
            if (_activeNoteIndex != i) {
              setState(() {
                _evaluateNoteAt(_activeNoteIndex);
                _activeNoteIndex = i;
                _currentNotePitchSamples = 0;
                _currentNoteInTuneSamples = 0;
                _currentNoteStartTime = DateTime.now();
              });
            }
            break;
          }
        }
      });

      _scoreCompleteSub?.cancel();
      _scoreCompleteSub = _toneService.onScorePlayerComplete.listen((_) {
        if (!mounted || !_isPlaying) return;
        _evaluateNoteAt(_activeNoteIndex);
        _finishPracticeSession();
      });

      return;
    }

    // ==========================================
    // MODE 3: 等音演练 (WAIT FOR PITCH)
    // Microphone is ON for real-time acoustic pitch recognition
    // App stays quiet and waits for student to play the in-tune note!
    // ==========================================
    final ok = await _audioService.start();
    if (!ok) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('无法开启麦克风，请检查录音权限')),
        );
      }
      return;
    }

    setState(() {
      _isPlaying = true;
      _currentDetectedNote = null;
    });

    _pitchSubscription?.cancel();
    _pitchSubscription = _audioService.pitchStream.listen(_onPitchDetected);
  }

  void _stopPractice() {
    _tempoTimer?.cancel();
    _tempoTimer = null;
    _pitchSubscription?.cancel();
    _pitchSubscription = null;
    _scorePositionSub?.cancel();
    _scorePositionSub = null;
    _scoreCompleteSub?.cancel();
    _scoreCompleteSub = null;

    _audioService.stop();
    _toneService.stop();

    setState(() {
      _isPlaying = false;
      _currentDetectedNote = null;
    });
  }

  void _evaluateNoteAt(int noteIndex) {
    if (noteIndex < 0 || noteIndex >= _score.allNotes.length) return;
    final note = _score.allNotes[noteIndex];
    if (note.isRest) return;

    if (_currentNotePitchSamples > 0) {
      if ((_currentNoteInTuneSamples / _currentNotePitchSamples) >= 0.30) {
        note.evaluationStatus = PitchStatus.inTune;
        _inTuneCount++;
      } else if (note.detectedCents != null && note.detectedCents! > 0) {
        note.evaluationStatus = PitchStatus.sharp;
        _sharpCount++;
      } else {
        note.evaluationStatus = PitchStatus.flat;
        _flatCount++;
      }
      note.isEvaluated = true;
    } else {
      note.isEvaluated = true;
      _missedCount++;
    }
  }

  void _switchTrackMode(CelloTrackMode newMode) async {
    setState(() => _trackMode = newMode);
    if (_isPlaying && _mode == PracticeMode.tempoFollow) {
      final currentNote = (_activeNoteIndex < _score.allNotes.length)
          ? _score.allNotes[_activeNoteIndex]
          : _score.allNotes.first;
      final startPositionMs = ((60000.0 / _tempoBpm) * currentNote.startBeat).toInt();

      final bool includeMelody = (newMode == CelloTrackMode.full || newMode == CelloTrackMode.melodyOnly);
      final bool includeMetronome = (newMode == CelloTrackMode.full || newMode == CelloTrackMode.metronomeOnly);

      await _toneService.playScore(
        _score,
        tempoBpm: _tempoBpm,
        startPositionMs: startPositionMs,
        includeMelody: includeMelody,
        includeMetronome: includeMetronome,
        volume: newMode == CelloTrackMode.solo ? 0.0 : 0.95,
      );
    }
  }

  void _changeTempo(double delta) async {
    final newTempo = (_tempoBpm + delta).clamp(40.0, 180.0);
    if ((newTempo - _tempoBpm).abs() < 0.1) return;
    setState(() => _tempoBpm = newTempo);

    if (_isPlaying && (_mode == PracticeMode.demo || _mode == PracticeMode.tempoFollow)) {
      final currentNote = (_activeNoteIndex < _score.allNotes.length)
          ? _score.allNotes[_activeNoteIndex]
          : _score.allNotes.first;
      final startPositionMs = ((60000.0 / _tempoBpm) * currentNote.startBeat).toInt();

      final bool includeMelody = (_mode == PracticeMode.demo) ||
          (_trackMode == CelloTrackMode.full || _trackMode == CelloTrackMode.melodyOnly);
      final bool includeMetronome = (_mode != PracticeMode.demo) &&
          (_trackMode == CelloTrackMode.full || _trackMode == CelloTrackMode.metronomeOnly);

      await _toneService.playScore(
        _score,
        tempoBpm: _tempoBpm,
        startPositionMs: startPositionMs,
        includeMelody: includeMelody,
        includeMetronome: includeMetronome,
        volume: (_mode == PracticeMode.tempoFollow && _trackMode == CelloTrackMode.solo) ? 0.0 : 0.95,
      );
    }
  }

  void _onPitchDetected(NoteInfo? detected) {
    if (!mounted || !_isPlaying || _mode == PracticeMode.demo) return;

    // Guard microphone from hearing speaker reference tone
    if (DateTime.now().isBefore(_ignoreMicUntil)) {
      return;
    }

    final now = DateTime.now();
    if (detected != null && detected.frequency >= 50) {
      _lastDetectedPitchTime = now;
      setState(() {
        _currentDetectedNote = detected;
      });
    } else if (now.difference(_lastDetectedPitchTime).inMilliseconds > 450) {
      if (_currentDetectedNote != null) {
        setState(() {
          _currentDetectedNote = null;
        });
      }
    }

    if (_activeNoteIndex >= _score.allNotes.length) return;
    final targetNote = _score.allNotes[_activeNoteIndex];

    if (targetNote.isRest) {
      if (_mode == PracticeMode.waitForPitch) {
        _advanceToNextNote();
      }
      return;
    }

    if (detected == null || detected.frequency < 50) return;

    final evaluated = NoteConverter.evaluateAgainstTarget(
      detected.frequency,
      targetNote.midi,
    );

    // Calculate Y on staff for trajectory (0.25px per cent = ±12.5px for a quarter tone)
    final targetY = ScoreCanvasPainter.getYForMidi(targetNote.midi);
    final double pitchY = targetY - (evaluated.cents * 0.25);

    // Calculate X along note duration
    final double noteBaseX = 85.0 + _activeNoteIndex * ScoreCanvasPainter.noteSpacing;
    final double noteDurationMs = (60000.0 / _tempoBpm) * targetNote.durationBeats;
    final int elapsedMs = DateTime.now().difference(_currentNoteStartTime).inMilliseconds;
    final double progress = (elapsedMs / math.max(80.0, noteDurationMs)).clamp(0.0, 0.95);
    final double pitchX = noteBaseX + (progress * (ScoreCanvasPainter.noteSpacing - 14.0));

    setState(() {
      _pitchTrajectory.add(PitchTrajectoryPoint(
        x: pitchX,
        y: pitchY,
        cents: evaluated.cents,
        status: evaluated.status,
        noteIndex: _activeNoteIndex,
      ));
      if (_pitchTrajectory.length > 250) {
        _pitchTrajectory.removeAt(0);
      }

      // Feed K-line candlestick OHLC data for this note
      final candle = _pitchCandleMap.putIfAbsent(
        _activeNoteIndex,
        () => NotePitchCandle(noteIndex: _activeNoteIndex, openCents: evaluated.cents),
      );
      candle.addSample(evaluated.cents);

      // In tempoFollow mode, reflect status on the target note in real-time
      if (_mode == PracticeMode.tempoFollow) {
        targetNote.isEvaluated = true;
        targetNote.evaluationStatus = evaluated.status;
        targetNote.detectedCents = evaluated.cents;
        _currentNotePitchSamples++;
        if (evaluated.status == PitchStatus.inTune) {
          _currentNoteInTuneSamples++;
        }
      }
    });

    if (_mode == PracticeMode.waitForPitch) {
      if (evaluated.status == PitchStatus.inTune) {
        _inTuneHoldCounter++;
        if (_inTuneHoldCounter >= 2) {
          targetNote.isEvaluated = true;
          targetNote.evaluationStatus = PitchStatus.inTune;
          targetNote.detectedCents = evaluated.cents;
          _inTuneCount++;

          _advanceToNextNote();
        }
      } else {
        _inTuneHoldCounter = 0;
        setState(() {
          targetNote.isEvaluated = true;
          targetNote.evaluationStatus = evaluated.status;
          targetNote.detectedCents = evaluated.cents;
        });
      }
    }
  }

  void _advanceToNextNote() {
    _inTuneHoldCounter = 0;
    _currentNotePitchSamples = 0;
    _currentNoteInTuneSamples = 0;
    _currentNoteStartTime = DateTime.now();

    final maxTargetIndex = _isLoopActive
        ? math.min(_loopEndIndex, _score.allNotes.length - 1)
        : _score.allNotes.length - 1;

    if (_activeNoteIndex < maxTargetIndex) {
      setState(() {
        _activeNoteIndex++;
      });
    } else if (_isLoopActive) {
      setState(() {
        _activeNoteIndex = _loopStartIndex;
        for (int i = _loopStartIndex; i <= maxTargetIndex; i++) {
          _score.allNotes[i].resetEvaluation();
        }
      });
    } else {
      _finishPracticeSession();
    }
  }

  /// Jumps active note index when a user taps a note on the sheet music.
  /// If currently practicing, seamlessly continues from the tapped note!
  void _jumpToNote(int index) {
    if (index < 0 || index >= _score.allNotes.length) return;
    setState(() {
      _activeNoteIndex = index;
      _currentNoteStartTime = DateTime.now();
      _inTuneHoldCounter = 0;
      _currentNotePitchSamples = 0;
      _currentNoteInTuneSamples = 0;
    });

    if (_mode == PracticeMode.waitForPitch) {
      _ignoreMicUntil = DateTime.now().add(const Duration(milliseconds: 650));
    }

    if (_isPlaying && (_mode == PracticeMode.demo || _mode == PracticeMode.tempoFollow)) {
      final targetMs = ((60000.0 / _tempoBpm) * _score.allNotes[index].startBeat).toInt();
      _toneService.seekScore(Duration(milliseconds: targetMs));
    }
  }

  void _finishPracticeSession() {
    _stopPractice();
    setState(() {
      _activeNoteIndex = 0; // Return sheet music to start!
    });

    if (_mode == PracticeMode.demo) {
      _showDemoCompleteDialog();
    } else {
      _showSummaryDialog();
    }
  }

  void _showDemoCompleteDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Color(0xFF6C5CE7), size: 28),
            SizedBox(width: 8),
            Text('范奏试听完毕'),
          ],
        ),
        content: Text(
          '【${_score.title}】示范已完整播放，乐谱已自动回到起点。\n\n您现在可以切换到【节拍实练】或【等音演练】拿起大提琴亲自操练！',
          style: const TextStyle(fontSize: 14, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('留在此页'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _mode = PracticeMode.tempoFollow;
                _trackMode = CelloTrackMode.metronomeOnly;
                _resetPractice();
              });
              _startPractice();
            },
            icon: const Icon(Icons.play_arrow),
            label: const Text('开始节拍实练'),
          ),
        ],
      ),
    );
  }

  void _showSummaryDialog() {
    final durationSec = _sessionStartTime != null
        ? DateTime.now().difference(_sessionStartTime!).inSeconds
        : 60;
    _sessionStartTime = null;

    final report = PracticeDiagnosticEngine.analyze(
      _score,
      inTuneCount: _inTuneCount,
      sharpCount: _sharpCount,
      flatCount: _flatCount,
      missedCount: _missedCount,
    );

    final totalNotes = _inTuneCount + _sharpCount + _flatCount + _missedCount;
    final int accuracy = totalNotes > 0 ? ((_inTuneCount / totalNotes) * 100).round() : 0;
    final weaknesses = report.diagnostics.where((d) => d.isWeakness).toList();
    final primaryWeakness = weaknesses.isNotEmpty ? weaknesses.first.skillTitle : null;

    final record = PracticeRecord(
      id: 'rec_${DateTime.now().millisecondsSinceEpoch}',
      scoreId: _score.id,
      scoreTitle: _score.title,
      timestamp: DateTime.now(),
      durationSeconds: math.max(10, durationSec),
      totalNotes: math.max(1, totalNotes),
      inTuneNotes: _inTuneCount,
      accuracy: accuracy,
      stageLevel: _score.stageLevel,
      primaryWeakness: primaryWeakness,
    );
    PracticeHistoryManager().addRecord(record);

    PracticeReportDialog.show(
      context,
      report: report,
      onRetry: _resetPractice,
    );
  }

  @override
  void dispose() {
    _stopPractice();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentTargetNote = (_activeNoteIndex < _score.allNotes.length)
        ? _score.allNotes[_activeNoteIndex]
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_score.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text(
              '${_score.composer} · ${_score.keySignature}',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          // Hand Frame Overlay Toggle
          IconButton(
            icon: Icon(
              Icons.back_hand,
              color: _showHandFrame ? const Color(0xFF00CEC9) : Colors.grey,
              size: 20,
            ),
            tooltip: _showHandFrame ? '手型骨架透视: 已开启' : '手型骨架透视: 已隐藏',
            onPressed: () {
              setState(() {
                _showHandFrame = !_showHandFrame;
              });
            },
          ),
          // A-B Looper Panel Toggle
          IconButton(
            icon: Icon(
              Icons.repeat,
              color: _isLoopActive
                  ? const Color(0xFFE67E22)
                  : (_showLoopPanel ? const Color(0xFF6C5CE7) : Colors.grey),
              size: 20,
            ),
            tooltip: 'A-B 分段慢练',
            onPressed: () {
              setState(() {
                _showLoopPanel = !_showLoopPanel;
              });
            },
          ),
          // Track Mode Popup (for TempoFollow mode)
          if (_mode == PracticeMode.tempoFollow)
            PopupMenuButton<CelloTrackMode>(
              icon: Icon(
                _trackMode.icon,
                color: const Color(0xFF2ECC71),
                size: 20,
              ),
              tooltip: '伴音输出: ${_trackMode.label}',
              onSelected: (mode) => _switchTrackMode(mode),
              itemBuilder: (context) => CelloTrackMode.values.map((mode) => PopupMenuItem(
                value: mode,
                child: Row(
                  children: [
                    Icon(mode.icon, color: const Color(0xFF6C5CE7), size: 18),
                    const SizedBox(width: 8),
                    Text(mode.label, style: const TextStyle(fontSize: 13)),
                  ],
                ),
              )).toList(),
            ),
        ],
      ),
      body: Column(
        children: [
          // 1. Practice Mode Segmented Bar
          _buildModeSelectorBar(),

          // 2. Active Mode Acoustic Status Banner (Mic vs Speaker separation status)
          _buildModeAcousticBanner(),

          // 3. Current Target Note Status Banner (Live cents deviation, fingering, audition button)
          _buildTargetNoteBanner(currentTargetNote),

          // 4. A-B Loop & Slow Practice Toolbar
          _buildLoopToolbar(),

          // 5. Visual Pendulum & Beat Pulse Indicator
          _buildBeatPulseIndicator(currentTargetNote),

          // 6. Dynamic Sheet Music Canvas with interactive note jumping & live pitch trajectory
          Expanded(
            flex: 3,
            child: Container(
              color: const Color(0xFFF9FAFC),
              alignment: Alignment.center,
              child: SheetMusicWidget(
                score: _score,
                activeNoteIndex: _activeNoteIndex,
                currentDetectedNote: _currentDetectedNote,
                pitchTrajectory: _pitchTrajectory,
                pitchCandles: _pitchCandleMap.values.toList(),
                onNoteTapped: _jumpToNote,
              ),
            ),
          ),

          // 7. Cello Interactive Fingerboard (4 strings + active pitch slide guide)
          Expanded(
            flex: 3,
            child: CelloFingerboardWidget(
              targetMidi: currentTargetNote?.midi,
              currentDetectedNote: _currentDetectedNote,
              showHandFrame: _showHandFrame,
            ),
          ),

          // 8. Practice Control Bar & Metronome
          _buildControlBar(),
        ],
      ),
    );
  }

  Widget _buildModeSelectorBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      color: Colors.white,
      child: SegmentedButton<PracticeMode>(
        segments: [
          ButtonSegment(
            value: PracticeMode.demo,
            icon: const Icon(Icons.headphones, size: 16),
            label: const Text('名家示范'),
          ),
          ButtonSegment(
            value: PracticeMode.tempoFollow,
            icon: const Icon(Icons.timer, size: 16),
            label: const Text('节拍实练'),
          ),
          ButtonSegment(
            value: PracticeMode.waitForPitch,
            icon: const Icon(Icons.music_note, size: 16),
            label: const Text('等音演练'),
          ),
        ],
        selected: {_mode},
        onSelectionChanged: (newSelection) async {
          final wasPlaying = _isPlaying;
          if (_isPlaying) _stopPractice();
          setState(() {
            _mode = newSelection.first;
            if (_mode == PracticeMode.tempoFollow) {
              _trackMode = CelloTrackMode.full;
            }
          });
          if (wasPlaying) {
            await _startPractice();
          }
        },
      ),
    );
  }

  Widget _buildModeAcousticBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      color: _mode.badgeColor.withAlpha(20),
      child: Row(
        children: [
          Icon(_mode.icon, size: 14, color: _mode.badgeColor),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _mode.badgeText,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: _mode.badgeColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (_mode == PracticeMode.tempoFollow) ...[
            const SizedBox(width: 6),
            InkWell(
              onTap: () {
                CelloTrackMode next;
                if (_trackMode == CelloTrackMode.full) {
                  next = CelloTrackMode.metronomeOnly;
                } else if (_trackMode == CelloTrackMode.metronomeOnly) {
                  next = CelloTrackMode.melodyOnly;
                } else {
                  next = CelloTrackMode.full;
                }
                _switchTrackMode(next);
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _trackMode == CelloTrackMode.full || _trackMode == CelloTrackMode.melodyOnly
                      ? const Color(0xFF6C5CE7)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _trackMode == CelloTrackMode.full || _trackMode == CelloTrackMode.melodyOnly
                        ? const Color(0xFF6C5CE7)
                        : Colors.grey.shade400,
                    width: 1.0,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _trackMode.icon,
                      size: 13,
                      color: _trackMode == CelloTrackMode.full || _trackMode == CelloTrackMode.melodyOnly
                          ? Colors.white
                          : Colors.black87,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _trackMode == CelloTrackMode.full
                          ? '琴声+节拍'
                          : _trackMode == CelloTrackMode.melodyOnly
                              ? '纯琴声'
                              : '纯节拍器',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: _trackMode == CelloTrackMode.full || _trackMode == CelloTrackMode.melodyOnly
                            ? Colors.white
                            : Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBeatPulseIndicator(ScoreNote? currentTargetNote) {
    if (currentTargetNote == null) return const SizedBox.shrink();

    final measure = _score.measures.firstWhere(
      (m) => m.number == currentTargetNote.measureNumber,
      orElse: () => _score.measures.first,
    );
    final int beatsPerMeasure = measure.timeSignatureNumerator;
    final int currentBeat = (currentTargetNote.startBeat % beatsPerMeasure).floor() + 1;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        border: Border(
          bottom: BorderSide(color: Colors.grey.shade300, width: 0.8),
        ),
      ),
      child: Row(
        children: [
          // Measure info tag
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF34495E),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '第${currentTargetNote.measureNumber}小节 · ${measure.timeSignatureNumerator}/${measure.timeSignatureDenominator}',
              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 8),
          if (_isLoopActive)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFE67E22).withAlpha(30),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFFE67E22), width: 0.8),
              ),
              child: Text(
                '🔄 A-B 循环 (${_loopStartIndex + 1}→${_loopEndIndex + 1})',
                style: const TextStyle(color: Color(0xFFE67E22), fontSize: 10, fontWeight: FontWeight.bold),
              ),
            ),
          const Spacer(),
          // Beat pulse lights
          Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(beatsPerMeasure, (index) {
              final beatNum = index + 1;
              final isCurrent = beatNum == currentBeat;
              final isDownbeat = beatNum == 1;

              Color pulseColor = isDownbeat ? const Color(0xFFE67E22) : const Color(0xFF6C5CE7);

              return AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                margin: const EdgeInsets.symmetric(horizontal: 2.5),
                padding: EdgeInsets.symmetric(horizontal: isCurrent ? 7 : 5, vertical: 2),
                decoration: BoxDecoration(
                  color: isCurrent ? pulseColor : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isCurrent ? pulseColor : Colors.grey.shade300,
                    width: isCurrent ? 1.5 : 1.0,
                  ),
                  boxShadow: isCurrent
                      ? [
                          BoxShadow(
                            color: pulseColor.withAlpha(90),
                            blurRadius: 5,
                            spreadRadius: 1,
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isDownbeat && isCurrent) ...[
                      const Icon(Icons.flash_on, size: 9, color: Colors.white),
                      const SizedBox(width: 1),
                    ],
                    Text(
                      '$beatNum${isDownbeat ? '强' : ''}',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                        color: isCurrent ? Colors.white : Colors.black54,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildLoopToolbar() {
    if (!_showLoopPanel) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      color: const Color(0xFFEDF2F7),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              // A-B Switch
              InkWell(
                onTap: () {
                  setState(() {
                    _isLoopActive = !_isLoopActive;
                  });
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _isLoopActive ? const Color(0xFFE67E22) : Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isLoopActive ? Icons.repeat_one : Icons.repeat,
                        size: 13,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        _isLoopActive ? '循环中' : '已停用',
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),

              // Set A Point button
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  setState(() {
                    _loopStartIndex = _activeNoteIndex;
                    if (_loopEndIndex <= _loopStartIndex) {
                      _loopEndIndex = math.min(_activeNoteIndex + 4, _score.allNotes.length - 1);
                    }
                  });
                },
                child: Text('设A点 (${_loopStartIndex + 1})', style: const TextStyle(fontSize: 11)),
              ),
              const SizedBox(width: 4),

              // Set B Point button
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  setState(() {
                    _loopEndIndex = math.max(_activeNoteIndex, _loopStartIndex + 1);
                  });
                },
                child: Text('设B点 (${_loopEndIndex + 1})', style: const TextStyle(fontSize: 11)),
              ),

              const Spacer(),
              // Close button
              IconButton(
                icon: const Icon(Icons.close, size: 16),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () {
                  setState(() {
                    _showLoopPanel = false;
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 4),
          // Speed Presets Row (0.5x, 0.75x, 1.0x)
          Row(
            children: [
              const Text('慢练倍速:', style: TextStyle(fontSize: 11, color: Colors.black87, fontWeight: FontWeight.bold)),
              const SizedBox(width: 6),
              ...[0.5, 0.75, 1.0].map((rate) {
                final isSelected = (_speedMultiplier - rate).abs() < 0.01;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      rate == 0.5 ? '0.5x 慢速' : rate == 0.75 ? '0.75x 稳固' : '1.0x 原速',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        color: isSelected ? Colors.white : Colors.black87,
                      ),
                    ),
                    selected: isSelected,
                    selectedColor: const Color(0xFF6C5CE7),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    visualDensity: VisualDensity.compact,
                    onSelected: (val) {
                      if (val) {
                        setState(() {
                          _speedMultiplier = rate;
                        });
                        _changeTempo((_score.tempoBpm * rate) - _tempoBpm);
                      }
                    },
                  ),
                );
              }),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTargetNoteBanner(ScoreNote? target) {
    if (target == null) return const SizedBox.shrink();

    final fingering = target.recommendedFingering;
    final detectedCents = _currentDetectedNote != null
        ? NoteConverter.calculateCents(_currentDetectedNote!.frequency, NoteConverter.midiToFrequency(target.midi))
        : 0.0;

    Color badgeColor = Colors.grey;
    String statusText = '请演奏当前音符';
    String guideText = '等待发音...';

    if (_mode == PracticeMode.demo) {
      badgeColor = const Color(0xFF6C5CE7);
      statusText = '名家示范演奏中';
      guideText = '请专注听辨音色与指法';
    } else if (_currentDetectedNote != null && _currentDetectedNote!.frequency > 50) {
      if (detectedCents.abs() <= 10) {
        badgeColor = const Color(0xFF2ECC71);
        statusText = '✓ 音准完美！';
        guideText = '保持当前手型';
      } else if (detectedCents > 10) {
        badgeColor = const Color(0xFFE67E22);
        statusText = '↑ 偏高 +${detectedCents.toInt()} 音分';
        guideText = '手指往琴枕微调 ◀';
      } else {
        badgeColor = const Color(0xFF3498DB);
        statusText = '↓ 偏低 ${detectedCents.toInt()} 音分';
        guideText = '手指往琴身延伸 ▶';
      }
    } else if (target.isEvaluated && target.detectedCents != null) {
      final c = target.detectedCents!;
      if (target.evaluationStatus == PitchStatus.inTune) {
        badgeColor = const Color(0xFF2ECC71);
        statusText = '✓ 音准良好';
        guideText = '保持当前手型';
      } else if (c > 0) {
        badgeColor = const Color(0xFFE67E22);
        statusText = '↑ 偏高 +${c.toInt()} 音分';
        guideText = '手指往琴枕微调 ◀';
      } else {
        badgeColor = const Color(0xFF3498DB);
        statusText = '↓ 偏低 ${c.toInt()} 音分';
        guideText = '手指往琴身延伸 ▶';
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      color: badgeColor.withAlpha(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Left side: Target Note Box + Audition button + Fingering
          Expanded(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2C3E50),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    target.displayName,
                    style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
                // Audition button to hear reference note
                IconButton(
                  icon: const Icon(Icons.volume_up, size: 20, color: Color(0xFF2C3E50)),
                  tooltip: '试听目标音 (自动休眠麦克风防自检)',
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  constraints: const BoxConstraints(),
                  onPressed: () {
                    // Suppress microphone input during playback + reverberation
                    _ignoreMicUntil = DateTime.now().add(const Duration(milliseconds: 950));
                    _toneService.playMidiNote(target.midi, durationSeconds: 0.8);
                  },
                ),
                const SizedBox(width: 4),
                if (fingering != null)
                  Expanded(
                    child: Text(
                      '${fingering.string.name.split(' ')[0]} ${fingering.position.shortName} · ${fingering.finger.label}',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.black87),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Right side: 2 rows (Row 1: Cents Badge, Row 2: Finger direction action)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Line 1: Cents status tag
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    statusText,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 2),
                // Line 2: Finger direction hint
                Text(
                  guideText,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: badgeColor == Colors.grey ? Colors.grey.shade600 : badgeColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildControlBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(15),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Reset button
            IconButton(
              onPressed: _resetPractice,
              icon: const Icon(Icons.refresh),
              tooltip: '重新开始 (重置回起点)',
            ),

            // Tempo Controller (BPM)
            Row(
              children: [
                const Icon(Icons.speed, size: 20, color: Colors.grey),
                const SizedBox(width: 4),
                Text('${_tempoBpm.toInt()} BPM', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline, size: 20),
                  onPressed: () => _changeTempo(-5),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline, size: 20),
                  onPressed: () => _changeTempo(5),
                ),
              ],
            ),

            // Big Start/Pause Button
            ElevatedButton.icon(
              onPressed: _togglePlayPause,
              icon: Icon(_isPlaying ? Icons.pause : (_mode == PracticeMode.demo ? Icons.headphones : Icons.play_arrow)),
              label: Text(_isPlaying
                  ? '暂停'
                  : (_mode == PracticeMode.demo ? '播放示范' : '开始练琴')),
              style: ElevatedButton.styleFrom(
                backgroundColor: _isPlaying ? Colors.amber.shade700 : _mode.badgeColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
