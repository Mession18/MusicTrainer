import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import 'note_converter.dart';
import 'pitch_detector.dart';

/// State of the audio recording & pitch detection service
enum AudioServiceState {
  stopped,
  starting,
  recording,
  paused,
  error,
}

/// Service that handles microphone audio capture and feeds PCM data
/// to the YIN pitch detection engine in real-time.
class AudioRecorderService {
  static final AudioRecorderService _instance = AudioRecorderService._internal();
  factory AudioRecorderService() => _instance;
  AudioRecorderService._internal();

  final AudioRecorder _recorder = AudioRecorder();
  late final YinPitchDetector _pitchDetector = YinPitchDetector(
    sampleRate: 44100,
    bufferSize: 2048,
    threshold: 0.15,
  );

  StreamSubscription<Uint8List>? _recordSubscription;
  final StreamController<NoteInfo?> _pitchStreamController =
      StreamController<NoteInfo?>.broadcast();
  final StreamController<AudioServiceState> _stateStreamController =
      StreamController<AudioServiceState>.broadcast();

  AudioServiceState _state = AudioServiceState.stopped;
  AudioServiceState get state => _state;

  Stream<NoteInfo?> get pitchStream => _pitchStreamController.stream;
  Stream<AudioServiceState> get stateStream => _stateStreamController.stream;

  // Sliding buffer for accumulating 16-bit PCM samples
  final int _bufferSize = 2048;
  late final Int16List _pcmBuffer = Int16List(_bufferSize);
  int _bufferWritePos = 0;

  // Base A4 reference frequency (default 440.0Hz, some orchestras use 442.0Hz)
  double referenceA4 = 440.0;
  double centsTolerance = 10.0;

  void _setState(AudioServiceState newState) {
    _state = newState;
    _stateStreamController.add(newState);
  }

  /// Request microphone permission
  Future<bool> requestPermission() async {
    final status = await Permission.microphone.request();
    return status.isGranted;
  }

  /// Starts real-time listening and pitch detection.
  Future<bool> start() async {
    if (_state == AudioServiceState.recording) return true;

    _setState(AudioServiceState.starting);

    try {
      final hasPermission = await _recorder.hasPermission();
      if (!hasPermission) {
        final granted = await requestPermission();
        if (!granted) {
          _setState(AudioServiceState.error);
          return false;
        }
      }

      // Start 44.1kHz mono PCM 16-bit stream with direct mic source and no ducking
      final recordStream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 44100,
          numChannels: 1,
          autoGain: false,
          echoCancel: false,
          noiseSuppress: false,
          androidConfig: AndroidRecordConfig(
            audioSource: AndroidAudioSource.mic,
            manageBluetooth: false,
            muteAudio: false,
            audioManagerMode: AudioManagerMode.modeNormal,
          ),
        ),
      );

      _bufferWritePos = 0;
      _pcmBuffer.fillRange(0, _bufferSize, 0);

      _recordSubscription = recordStream.listen(
        _onAudioChunkReceived,
        onError: (err) {
          debugPrint('Audio recording error: $err');
          _setState(AudioServiceState.error);
        },
        onDone: () {
          _setState(AudioServiceState.stopped);
        },
      );

      _setState(AudioServiceState.recording);
      return true;
    } catch (e) {
      debugPrint('Failed to start audio recorder: $e');
      _setState(AudioServiceState.error);
      return false;
    }
  }

  /// Process incoming byte stream
  void _onAudioChunkReceived(Uint8List chunk) {
    if (chunk.isEmpty) return;

    // Convert bytes (little-endian 16-bit signed PCM) to Int16
    final byteData = ByteData.sublistView(chunk);
    final sampleCount = chunk.length ~/ 2;

    for (int i = 0; i < sampleCount; i++) {
      final sample = byteData.getInt16(i * 2, Endian.little);
      _pcmBuffer[_bufferWritePos] = sample;
      _bufferWritePos++;

      // When we have filled the buffer, run pitch detection
      if (_bufferWritePos >= _bufferSize) {
        _analyzeBuffer();
        // Shift buffer by half to have 50% overlap for responsiveness
        final half = _bufferSize ~/ 2;
        _pcmBuffer.setRange(0, half, _pcmBuffer.sublist(half, _bufferSize));
        _bufferWritePos = half;
      }
    }
  }

  /// Run YIN pitch detection on current buffer
  void _analyzeBuffer() {
    final result = _pitchDetector.getPitch(_pcmBuffer);

    if (result != null && result.clarity >= 0.50) {
      final noteInfo = NoteConverter.frequencyToNote(
        result.pitch,
        a4: referenceA4,
        toleranceCents: centsTolerance,
        confidence: result.clarity,
      );
      _pitchStreamController.add(noteInfo);
    } else {
      // Signal silence or unvoiced frame
      _pitchStreamController.add(null);
    }
  }

  /// Stop listening
  Future<void> stop() async {
    if (_state == AudioServiceState.stopped) return;

    await _recordSubscription?.cancel();
    _recordSubscription = null;

    try {
      await _recorder.stop();
    } catch (_) {}

    _setState(AudioServiceState.stopped);
    _pitchStreamController.add(null);
  }

  /// Dispose resources
  Future<void> dispose() async {
    await stop();
    await _pitchStreamController.close();
    await _stateStreamController.close();
    await _recorder.dispose();
  }
}
