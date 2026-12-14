import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum MidiInputType { noteOn, noteOff, sustain, reset }

/// Android's monotonic clock in microseconds. Compare timestamps from the
/// same session to one another, never to DateTime.now().
class MidiInputEvent {
  final MidiInputType type;
  final int note, velocity, channel, timestampMicros;
  final bool sustain;

  const MidiInputEvent(
    this.type, {
    this.channel = 0,
    this.timestampMicros = 0,
    this.note = 0,
    this.velocity = 0,
    this.sustain = false,
  });
}

class MidiPort {
  final int deviceId, number;
  final String device, label;
  const MidiPort(this.deviceId, this.number, this.device, this.label);

  String get description =>
      '输出 ${number + 1}${label.isEmpty ? "" : " · $label"}';
}

/// One page owns the live input. A new owner releases the previous one;
/// stale native messages carry the old session and cannot score a new take.
/// No hardware is accessed until the learner opens the picker.
class MidiInput extends ChangeNotifier {
  static const _channel = MethodChannel('musictrainer/midi');
  static int _nextSession = 0;
  static MidiInput? _owner;
  final _events = StreamController<MidiInputEvent>.broadcast();
  Stream<MidiInputEvent> get events => _events.stream;
  int _session = 0;
  int _revision = 0;
  bool _disposed = false;
  bool _busy = false;
  String? _error;
  List<MidiPort> _ports = const [];
  MidiPort? _active;

  bool get connected => _active != null;
  bool get busy => _busy;
  String get name => _active?.device ?? '';
  String? get error => _error;
  List<MidiPort> get ports => _ports;
  bool isSelected(MidiPort port) =>
      port.deviceId == _active?.deviceId && port.number == _active?.number;

  void _activate() {
    if (_owner == this) return;
    final old = _owner;
    _owner = this;
    _session = ++_nextSession;
    _channel.setMethodCallHandler(_receive);
    old?._closed('键盘已切换到另一页。');
  }

  static List<MidiPort> _decodePorts(Object? raw) {
    if (raw is! List) return const [];
    return List.unmodifiable([
      for (final p in raw)
        if (p case {
          'id': int id,
          'port': int number,
          'device': String device,
          'label': String label,
        })
          MidiPort(id, number, device, label),
    ]);
  }

  Future<void> refresh() async {
    if (_disposed || _busy) return;
    _activate();
    await _request('list', null);
  }

  Future<void> connect(MidiPort port) async {
    if (_disposed || _busy || isSelected(port)) return;
    if (this != _owner) await refresh();
    if (_disposed ||
        _busy ||
        this != _owner ||
        _error != null && _ports.isEmpty) {
      return;
    }
    _releaseKeys();
    await _request('open', port);
  }

  Future<void> _request(String method, MidiPort? port) async {
    final revision = ++_revision;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      final reply = await _channel
          .invokeMethod<Object?>(method, {
            'session': _session,
            if (port != null) ...{'id': port.deviceId, 'port': port.number},
          })
          .timeout(const Duration(seconds: 8));
      if (_disposed || revision != _revision) return;
      if (port == null) {
        _ports = _decodePorts(reply);
      } else {
        _active = port;
      }
    } on Object catch (e) {
      if (_disposed || revision != _revision) return;
      if (method == 'open') unawaited(_closeNative('close'));
      _error = switch (e) {
        MissingPluginException() => '此平台未提供 Android MIDI 服务，可以使用屏幕琴键。',
        TimeoutException() => '等待键盘响应超时，请重新连接。',
        PlatformException(message: final message?) => message,
        _ => '无法读取 MIDI 设备，请刷新后重试。',
      };
    } finally {
      if (!_disposed && revision == _revision) {
        _busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> _receive(MethodCall call) async {
    final data = call.arguments;
    if (_disposed ||
        this != _owner ||
        data is! Map ||
        data['session'] != _session) {
      return;
    }
    switch (call.method) {
      case 'ports':
        _ports = _decodePorts(data['ports']);
        notifyListeners();
      case 'closed':
        _closed(data['reason'] as String? ?? '键盘已断开。');
      case 'keys':
        if (data case {
          'events': Uint8List bytes,
          'time': int t,
        } when connected) {
          _decodeEvents(bytes, t);
        }
    }
  }

  void _decodeEvents(Uint8List bytes, int micros) {
    for (int i = 0; i + 2 < bytes.length; i += 3) {
      final status = bytes[i], key = bytes[i + 1], value = bytes[i + 2];
      final type = switch (status >> 4) {
        8 => MidiInputType.noteOff,
        9 => value == 0 ? MidiInputType.noteOff : MidiInputType.noteOn,
        11 when key == 64 || key == 121 => MidiInputType.sustain,
        11 when key == 120 || key >= 123 => MidiInputType.reset,
        _ when status == 0xff => MidiInputType.reset,
        _ => null,
      };
      if (type == null || key > 127 || value > 127) continue;
      _events.add(
        MidiInputEvent(
          type,
          channel: status == 0xff ? 0 : 1 + (status & 15),
          timestampMicros: micros,
          note: status < 0xa0 ? key : 0,
          velocity: value,
          sustain: type == MidiInputType.sustain && key == 64 && value >= 64,
        ),
      );
    }
  }

  void _releaseKeys() {
    if (connected) {
      _active = null;
      _events.add(const MidiInputEvent(MidiInputType.reset));
    }
  }

  void _closed(String? reason) {
    _revision++;
    _releaseKeys();
    _busy = false;
    _error = reason;
    notifyListeners();
  }

  Future<void> _closeNative(String method) async {
    try {
      await _channel.invokeMethod<void>(method, {'session': _session});
    } on MissingPluginException {
      // No native resources to release on unsupported platforms.
    } on Object catch (e) {
      debugPrint('MIDI $method: $e');
    }
  }

  Future<void> disconnect() async {
    if (_disposed || _owner != this) return;
    final closing = _closeNative('close');
    _closed(null);
    await closing;
  }

  @override
  void dispose() {
    _disposed = true;
    if (_owner == this) {
      _owner = null;
      _channel.setMethodCallHandler(null);
      unawaited(_closeNative('detach'));
    }
    _events.close();
    super.dispose();
  }
}
