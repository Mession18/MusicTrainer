import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../core/audio/audio_recorder_service.dart';
import '../core/audio/note_converter.dart';
import '../core/instruments/instrument.dart';
import '../core/audio/tone_audio_service.dart';

/// Scope recorder requests, startup callbacks and reference tones to this page.
mixin AudioPage<T extends StatefulWidget> on State<T> {
  AudioRecorderService get inputService => AudioRecorderService();
  ToneAudioService get toneService => ToneAudioService();
  late final _recorder = inputService;
  final _lease = Object();
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<NoteInfo?>? _pitch;
  StreamSubscription<AudioServiceState>? _state;
  int _generation = 0, _previewId = 0;
  bool micBusy = false;
  bool listening = false;
  String? audioError;
  int _muteUntil = 0;
  bool get previewing => DateTime.now().millisecondsSinceEpoch < _muteUntil;
  ToneAudioService? _tones;
  ToneAudioService get tones => _tones ??= toneService;
  void onPitch(NoteInfo? note);
  void onInterrupted();

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () {
        if (mounted) onInterrupted();
      },
    );
  }

  Future<bool> startMic({
    void Function(Uint8List)? onPcm,
    bool keyboard = false,
  }) async {
    if (micBusy || listening) return false;
    final request = ++_generation;
    setState(() {
      micBusy = true;
      audioError = null;
    });
    final ok = await _recorder.start(_lease, onPcm: onPcm, keyboard: keyboard);
    if (!mounted || request != _generation) return false;
    setState(() {
      micBusy = false;
      listening = ok;
      if (!ok) audioError = _recorder.lastError ?? '拾音中断，请重试';
    });
    if (!ok) return false;
    _state = _recorder.stateStream.listen((state) {
      if (mounted &&
          request == _generation &&
          state == AudioServiceState.error) {
        audioError = _recorder.lastError;
        onInterrupted();
      }
    });
    _pitch = _recorder.pitchStream.listen((note) {
      if (mounted && listening && request == _generation && !previewing) {
        onPitch(note);
      }
    });
    return true;
  }

  void releaseAudio() {
    ++_generation;
    ++_previewId;
    _muteUntil = 0;
    micBusy = listening = false;
    _pitch?.cancel();
    _state?.cancel();
    _pitch = null;
    _state = null;
    unawaited(_recorder.stop(_lease));
    _tones?.stop();
    _tones = null;
  }

  Future<void> preview(
    int midi, {
    double seconds = .85,
    Instrument instrument = Instrument.cello,
  }) async {
    final request = ++_previewId;
    _muteUntil = DateTime.now().millisecondsSinceEpoch + 10000;
    if (listening) onPitch(null);
    try {
      await tones.playMidiNote(
        midi,
        durationSeconds: seconds,
        instrument: instrument,
      );
      final message = tones.lastError;
      if (mounted && request == _previewId && message != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted && request == _previewId) {
        _muteUntil =
            DateTime.now().millisecondsSinceEpoch +
            (seconds * 1000).round() +
            250;
      }
    }
  }

  Widget errorNotice() => Material(
    color: const Color(0xffffead9),
    borderRadius: BorderRadius.circular(16),
    child: Padding(
      padding: const EdgeInsets.only(left: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              audioError ?? '无法开启拾音',
              style: const TextStyle(color: Color(0xff783413)),
            ),
          ),
          TextButton(onPressed: openAppSettings, child: const Text('去设置')),
        ],
      ),
    ),
  );

  @override
  void dispose() {
    _lifecycle.dispose();
    releaseAudio();
    super.dispose();
  }
}

String pitchHint(double cents, {required bool open}) {
  if (cents.abs() <= 10) return '保持稳定';
  if (cents.abs() > 65) return '先核对音名和琴弦';
  if (open) return '核对空弦，必要时先调音';
  return cents > 0 ? '往琴枕方向微移' : '往琴桥方向微移';
}

String pitchLabel(double cents) {
  if (cents.abs() <= 10) return '✓ 音准稳定';
  return '${cents > 0 ? '↑ 偏高' : '↓ 偏低'} ${cents.abs().round()} 音分';
}

String stringName(String name) =>
    name.split('(').last.replaceAll(')', '').replaceAll('弦', ' 弦');

class PracticeActions extends StatelessWidget {
  final VoidCallback? back, next;
  final VoidCallback toggle;
  final bool playing, busy;
  final String startLabel;
  const PracticeActions({
    super.key,
    required this.toggle,
    required this.playing,
    required this.busy,
    this.back,
    this.next,
    this.startLabel = '开始练习',
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          IconButton(
            tooltip: '上一个音',
            onPressed: back,
            icon: const Icon(Icons.skip_previous_rounded),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: FilledButton.icon(
              onPressed: toggle,
              icon: Icon(
                playing || busy
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
              ),
              label: Text(
                busy
                    ? '取消'
                    : playing
                    ? '暂停'
                    : startLabel,
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: '下一个音',
            onPressed: next,
            icon: const Icon(Icons.skip_next_rounded),
          ),
        ],
      ),
    ),
  );
}
