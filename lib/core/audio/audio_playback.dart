import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import 'audio_progress.dart';

/// One reusable player for each independently audible track. Commands are
/// serialized per player. A stop or replacement invalidates outstanding work
/// synchronously, even when the native player is still being prepared.
class PlaybackChannel {
  PlaybackChannel({
    required this.createPlayer,
    required this.onError,
    this.onPosition,
    this.onComplete,
    Duration progressTimeout = const Duration(seconds: 4),
  }) : _progress = AudioProgress(progressTimeout);

  final AudioProgress _progress;
  Duration? _lastPosition;

  void _monitor() {
    if (onPosition == null || !playing) return;
    _lastPosition = null;
    final version = _version;
    _progress.start(() {
      if (version != _version || _active != version) return;
      _nativeError(TimeoutException('乐谱播放进度中断'), StackTrace.current);
    });
  }

  final Future<AudioPlayer> Function() createPlayer;
  final void Function(Object error, StackTrace stack) onError;
  final void Function(Duration position)? onPosition;
  final void Function()? onComplete;

  AudioPlayer? _player;
  Future<void> _commands = Future.value();
  int _version = 0;
  int? _active;
  bool _seeking = false;
  bool _looping = false;
  bool _rateChanged = false;
  bool _disposed = false;

  PlayerState get state => _player?.state ?? PlayerState.stopped;
  bool get playing => _active == _version && state == PlayerState.playing;

  Future<bool> _run(int version, Future<void> Function() work) {
    final result = _commands.then((_) async {
      if (version != _version) return false;
      try {
        await work();
        return version == _version;
      } catch (e, stack) {
        // A failed prepare/seek can leave the platform player unusable.
        // Drop it and construct a fresh instance on the next request.
        _progress.stop();
        final failed = _player;
        _player = null;
        _looping = false;
        _rateChanged = false;
        _active = null;
        if (version == _version) onError(e, stack);
        if (failed != null) {
          try {
            await failed.dispose().timeout(const Duration(seconds: 3));
          } catch (error, trace) {
            if (version == _version) onError(error, trace);
          }
        }
        return false;
      }
    });
    _commands = result.then<void>((_) {});
    return result;
  }

  Future<AudioPlayer> _initialize() async {
    final player = await createPlayer();
    _player = player;
    // Android SoundPool truncates lengthy decoded samples and lacks seek /
    // completion notifications. A prepared MediaPlayer handles every length.
    // Release on stop so a native asynchronous seek(0) cannot race a replay.
    await player.setReleaseMode(ReleaseMode.release);
    await player.setPlayerMode(PlayerMode.mediaPlayer);
    void error(Object problem, StackTrace trace) {
      if (_player == player) _nativeError(problem, trace);
    }

    if (onPosition == null) {
      player.positionUpdater = null;
    } else {
      player.onPositionChanged.listen((time) {
        if (_player == player &&
            _active == _version &&
            !_seeking &&
            player.state == PlayerState.playing) {
          if (_lastPosition != time) {
            _progress.tick();
            _lastPosition = time;
          }
          onPosition!(time);
        }
      }, onError: error);
    }
    player.onPlayerComplete.listen((_) {
      if (_player != player || _active != _version) return;
      _active = null;
      _progress.stop();
      onComplete?.call();
    }, onError: error);
    return player;
  }

  // Stream errors during preparation are also delivered to setSource.
  // Only propagate runtime failures here so each error is shown once.
  void _nativeError(Object error, StackTrace trace) {
    if (_active != _version) return;
    _active = null;
    onError(error, trace);
    unawaited(stop());
  }

  Future<void> _fadeOut(AudioPlayer player) async {
    if (player.state != PlayerState.playing || player.volume == 0) return;
    final gain = player.volume;
    for (final factor in const [0.85, 0.5, 0.15, 0.0]) {
      await player.setVolume(gain * factor);
      await Future<void>.delayed(const Duration(milliseconds: 4));
    }
  }

  Future<void> _fadeIn(AudioPlayer player, double gain) async {
    if (gain == 0) return;
    for (final factor in const [0.15, 0.5, 0.85, 1.0]) {
      await Future<void>.delayed(const Duration(milliseconds: 3));
      await player.setVolume(gain * factor);
    }
  }

  Future<void> _halt() async {
    final player = _player;
    if (player == null) return;
    await _fadeOut(player);
    // Android's stop in loop mode seeks to zero asynchronously. Restore
    // release semantics before stop so a new source cannot race that seek.
    if (_looping) {
      await player.setReleaseMode(ReleaseMode.release);
      _looping = false;
    }
    if (player.state != PlayerState.stopped || player.source != null) {
      await player.stop();
    }
    // The Android wrapper retains its rate across files. Reset only after
    // stopping: changing speed on a prepared player can start playback.
    if (_rateChanged) {
      _rateChanged = false;
      await player.setPlaybackRate(1);
    }
  }

  Future<bool> changeRate(double rate) async {
    if (!playing || !rate.isFinite || rate < .85 || rate > 1.15) return false;
    final version = _version;
    var applied = false;
    final ok = await _run(version, () async {
      final player = _player;
      if (!playing || player == null || _seeking) return;
      try {
        _rateChanged = true;
        await player.setPlaybackRate(rate);
        _rateChanged = rate != 1;
        applied = true;
      } catch (_) {
        // Unsupported speed control should leave the score at its base
        // tempo. If restoring also fails, the normal channel error path
        // releases the player rather than reusing an unknown transport.
        await player.setPlaybackRate(1);
        _rateChanged = false;
      }
    });
    return ok && applied;
  }

  Future<bool> play(
    Future<File> Function() getFile, {
    required double volume,
    int startMs = 0,
    bool loop = false,
  }) => _play(
    () async => DeviceFileSource((await getFile()).path),
    volume: volume,
    startMs: startMs,
    loop: loop,
  );

  /// Practice recordings stay in memory. Defer copying the requested range
  /// until this command owns the player and has not been superseded.
  Future<bool> playBytes(Uint8List Function() wav) => _play(
    () async => BytesSource(wav(), mimeType: 'audio/wav'),
    volume: 1,
    startMs: 0,
    loop: false,
  );

  Future<bool> _play(
    Future<Source> Function() getSource, {
    required double volume,
    required int startMs,
    required bool loop,
  }) {
    if (_disposed) return Future.value(false);
    final version = ++_version;
    _progress.stop();
    _active = null;
    final gain = volume.clamp(0.0, 1.0);
    return _run(version, () async {
      await _halt();
      if (version != _version) return;
      final player = _player ?? await _initialize();
      if (version != _version) return;
      final source = await getSource();
      if (version != _version) return;
      if (loop) {
        await player.setReleaseMode(ReleaseMode.loop);
        _looping = true;
        if (version != _version) return;
      }
      await player.setSource(source).timeout(const Duration(seconds: 15));
      if (version != _version) return;
      if (startMs > 0) {
        await player
            .seek(Duration(milliseconds: startMs))
            .timeout(const Duration(seconds: 5));
      }
      await player.setVolume(startMs > 0 ? 0 : gain);
      if (version != _version) return;
      await player.resume().timeout(const Duration(seconds: 5));
      if (version != _version) return;
      _active = version;
      _gain = gain;
      _monitor();
      if (startMs > 0) await _fadeIn(player, gain);
    });
  }

  double _gain = 1;
  int _seekNumber = 0;
  Future<void> seek(Duration position) async {
    final request = ++_seekNumber;
    await _run(_version, () async {
      final player = _player;
      if (_active != _version || player == null || request != _seekNumber) {
        return;
      }
      _progress.stop();
      _seeking = true;
      try {
        await _fadeOut(player);
        if (!playing || request != _seekNumber) return;
        await player.seek(position).timeout(const Duration(seconds: 5));
        if (_active == _version && player.state == PlayerState.playing) {
          await _fadeIn(player, _gain);
        }
      } finally {
        _seeking = false;
        _monitor();
      }
    });
  }

  Future<void> pause() async {
    await _run(_version, () async {
      if (state != PlayerState.playing) return;
      await _fadeOut(_player!);
      await _player!.pause();
      _progress.stop();
    });
  }

  Future<void> resume() async {
    await _run(_version, () async {
      if (state != PlayerState.paused) return;
      await _player!.resume().timeout(const Duration(seconds: 5));
      _monitor();
      await _fadeIn(_player!, _gain);
    });
  }

  Future<void> stop() async {
    _progress.stop();
    _active = null;
    await _run(++_version, _halt);
  }

  Future<void> dispose() async {
    _disposed = true;
    await stop();
    await _player?.dispose();
    _player = null;
  }
}

/// A bounded ring of temp files per channel. Keys live only in memory:
/// files left from an earlier version are never treated as cache hits.
/// Rendering and file writes are both on a worker isolate.
class WaveCache {
  WaveCache(this.name, this.capacity);

  final String name;
  final int capacity;
  final _slots = <Object, File>{};
  int _next = 0;
  Future<void> _writes = Future.value();

  Future<File> get(Object key, Iterable<Uint8List> Function() render) {
    final future = _writes.then((_) async {
      final existing = _slots[key];
      if (existing != null && await existing.exists()) return existing;
      final slot = _next++ % capacity;
      final path =
          '${Directory.systemTemp.path}/cello_practice_v3_${name}_$slot.wav';
      _slots.removeWhere((_, file) => file.path == path);
      await _writeInBackground(path, render);
      return _slots[key] = File(path);
    });
    // Propagate failures to callers without poisoning subsequent requests.
    _writes = future.then<void>((_) {}, onError: (Object _) {});
    return future;
  }

  // Keep the closure isolated from the player, streams and pending futures.
  static Future<void> _writeInBackground(
    String path,
    Iterable<Uint8List> Function() render,
  ) => Isolate.run(() {
    final staging = File('$path.part');
    try {
      final out = staging.openSync(mode: FileMode.write);
      try {
        for (final bytes in render()) {
          out.writeFromSync(bytes);
        }
      } finally {
        out.closeSync();
      }
      staging.renameSync(path);
    } finally {
      if (staging.existsSync()) staging.deleteSync();
    }
  });
}
