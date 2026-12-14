import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data' show Int16List;
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import 'audio_progress.dart';
import 'note_converter.dart';
import 'pitch_detector.dart';

enum AudioServiceState { stopped, starting, recording, error }

/// One recording lease at a time. The owner is checked both when queuing
/// and when executing an operation, including after a permission prompt.
class AudioRecorderService {
  static final _shared = AudioRecorderService._();
  factory AudioRecorderService() => _shared;
  AudioRecorderService._()
    : _packets = AudioProgress(const Duration(seconds: 4));
  @visibleForTesting
  AudioRecorderService.testing(
    AudioRecorder recorder, {
    Duration packetTimeout = const Duration(seconds: 4),
  }) : _recorder = recorder,
       _packets = AudioProgress(packetTimeout);

  final AudioProgress _packets;

  AudioRecorder? _recorder;
  AudioRecorder get _input => _recorder ??= AudioRecorder();
  final _pitches = StreamController<NoteInfo?>.broadcast();
  final _states = StreamController<AudioServiceState>.broadcast();
  Stream<NoteInfo?> get pitchStream => _pitches.stream;
  Stream<AudioServiceState> get stateStream => _states.stream;
  AudioServiceState _state = AudioServiceState.stopped;
  AudioServiceState get state => _state;
  String? lastError;
  final double referenceA4 = 440;
  Object? _owner;
  Future<bool>? _starting;
  int _revision = 0;
  Future<void> _tail = Future.value();
  StreamSubscription<Uint8List>? _subscription;
  StreamSubscription<RecordState>? _recorderState;
  Isolate? _worker;
  ReceivePort? _output;
  bool _nativeOpen = false;

  void _set(AudioServiceState state) {
    _state = state;
    _states.add(state);
  }

  Future<T> _serial<T>(Future<T> Function() operation) {
    final result = _tail.then((_) => operation());
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  Future<bool> start(
    Object owner, {
    void Function(Uint8List)? onPcm,
    bool keyboard = false,
  }) {
    if (identical(owner, _owner)) {
      if (_starting != null) return _starting!;
      if (state == AudioServiceState.recording) return Future.value(true);
    }
    final ticket = ++_revision;
    _owner = owner;
    bool valid() => ticket == _revision;
    return _starting =
        _serial(() async {
          if (!valid()) return false;
          await _close();
          if (!valid()) return false;
          _set(AudioServiceState.starting);
          lastError = null;
          try {
            // record requests permission itself. Never chain a second system prompt.
            if (!await _input.hasPermission()) {
              if (valid()) {
                lastError = '麦克风未授权。可以继续看谱或听示范。';
                _set(AudioServiceState.error);
              }
              return false;
            }
            if (!valid()) return false;
            final port = _output = ReceivePort();
            final ready = Completer<SendPort>();
            var pending = 0;
            void interrupted() {
              if (!valid()) return;
              lastError = '拾音已中断，请检查麦克风后重试';
              _set(AudioServiceState.error);
              unawaited(stop(owner));
            }

            port.listen((event) {
              if (event is SendPort) {
                ready.complete(event);
              } else if (valid()) {
                if (event == true) {
                  pending--;
                } else if (event == null || event is NoteInfo) {
                  _pitches.add(event as NoteInfo?);
                } else {
                  interrupted();
                }
              }
            });
            _worker = await Isolate.spawn(_listen, (
              port.sendPort,
              keyboard,
            ), onError: port.sendPort);
            final sink = await ready.future.timeout(const Duration(seconds: 4));
            if (!valid()) return false;
            final stream = await _input.startStream(
              const RecordConfig(
                encoder: AudioEncoder.pcm16bits,
                sampleRate: 44100,
                numChannels: 1,
                // Let record_android size AudioRecord from the device minimum.
                // PcmPitchProcessor maintains its own fixed analysis window.
                androidConfig: AndroidRecordConfig(
                  audioSource: AndroidAudioSource.mic,
                  manageBluetooth: false,
                  muteAudio: false,
                  audioManagerMode: AudioManagerMode.modeNormal,
                ),
              ),
            );
            _nativeOpen = true;
            if (!valid()) return false;
            _subscription = stream.listen(
              (chunk) {
                if (!valid() || chunk.isEmpty) return;
                _packets.tick();
                onPcm?.call(chunk);
                // Bound latency on slow devices. Reset the overlap after a gap.
                if (pending >= 6) {
                  if (pending == 6) {
                    sink.send(false);
                    pending++;
                  }
                  return;
                }
                pending++;
                sink.send(chunk);
              },
              onError: (Object _) => interrupted(),
              onDone: interrupted,
            );
            _recorderState = _input.onStateChanged().listen(
              (s) {
                if (s == RecordState.pause || s == RecordState.stop) {
                  interrupted();
                }
              },
              onError: (Object _) => interrupted(),
              onDone: interrupted,
            );
            if (!valid()) return false;
            _packets.start(interrupted);
            _set(AudioServiceState.recording);
            return true;
          } catch (e) {
            debugPrint('Cannot start microphone: $e');
            if (valid()) {
              lastError = '无法开启拾音，请关闭占用麦克风的应用后重试';
              _set(AudioServiceState.error);
            }
            await _close();
            return false;
          } finally {
            if (!valid()) await _close();
          }
        }).whenComplete(() {
          if (valid()) _starting = null;
        });
  }

  Future<void> stop(Object owner) {
    if (!identical(owner, _owner)) return Future.value();
    _owner = null;
    _starting = null;
    ++_revision;
    return _serial(() async {
      await _close();
      _set(AudioServiceState.stopped);
    });
  }

  Future<void> _close() async {
    _packets.stop();
    _worker?.kill(priority: Isolate.immediate);
    _worker = null;
    _output?.close();
    _output = null;
    // A disconnected input may reject stream cancellation. Always attempt
    // both subscriptions and the native stop before accepting a new lease.
    final subscriptions = [_recorderState, _subscription];
    _recorderState = null;
    _subscription = null;
    for (final sub in subscriptions.nonNulls) {
      try {
        await sub.cancel().timeout(const Duration(seconds: 2));
      } catch (e) {
        debugPrint('Microphone stream close failed: $e');
      }
    }
    if (_nativeOpen) {
      _nativeOpen = false;
      try {
        await _input.stop().timeout(const Duration(seconds: 3));
      } catch (e) {
        debugPrint('Microphone stop failed: $e');
        try {
          await _input.dispose().timeout(const Duration(seconds: 2));
        } catch (_) {}
        _recorder = null;
      }
    }
  }

  static void _listen((SendPort, bool) config) {
    final (out, keyboard) = config;
    final input = ReceivePort();
    final processor = PcmPitchProcessor(keyboard: keyboard);
    out.send(input.sendPort);
    input.listen((data) {
      if (data is Uint8List) {
        processor.add(data, out.send);
      } else {
        processor.reset();
        out.send(null);
      }
      out.send(true);
    });
  }
}

/// Keep odd trailing bytes across chunks and use a 50% overlapping YIN window.
class PcmPitchProcessor {
  PcmPitchProcessor({bool keyboard = false})
    : _detector = YinPitchDetector(keyboard: keyboard);
  final YinPitchDetector _detector;
  final _buffer = Int16List(2048);
  int _pos = 0;
  int? _low;

  void reset() {
    _pos = 0;
    _low = null;
  }

  void add(Uint8List chunk, void Function(NoteInfo?) emit) {
    for (final b in chunk) {
      if (_low == null) {
        _low = b;
        continue;
      }
      _buffer[_pos++] = _low! | (b << 8);
      _low = null;
      if (_pos == _buffer.length) {
        final pitch = _detector.getPitch(_buffer);
        emit(
          pitch == null || pitch.clarity < 0.7
              ? null
              : NoteConverter.frequencyToNote(
                  pitch.pitch,
                  confidence: pitch.clarity,
                ),
        );
        _buffer.setRange(0, 1024, _buffer, 1024);
        _pos = 1024;
      }
    }
  }
}
