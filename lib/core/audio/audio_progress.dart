import 'dart:async';

/// Monitor transport activity, never amplitude. Silent PCM packets and a
/// moving cursor during written rests are both healthy. At most one timer
/// is armed, even when Android delivers many small packets per second.
class AudioProgress {
  final Duration timeout;
  final Stopwatch _sinceLast = Stopwatch();
  Timer? _timer;
  AudioProgress(this.timeout);

  void start(void Function() lost) {
    stop();
    _sinceLast
      ..reset()
      ..start();
    void check() {
      final left = timeout - _sinceLast.elapsed;
      if (left > Duration.zero) {
        _timer = Timer(left, check);
        return;
      }
      stop();
      lost();
    }

    _timer = Timer(timeout, check);
  }

  void tick() => _sinceLast.reset();

  void stop() {
    _timer?.cancel();
    _timer = null;
    _sinceLast.stop();
  }
}
