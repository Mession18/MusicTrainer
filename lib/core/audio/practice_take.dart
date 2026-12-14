import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show ValueNotifier, debugPrint;
import 'audio_playback.dart';
import 'score_wave.dart';

/// Half-open byte offsets into one take, both on PCM16 sample boundaries.
typedef TakeClip = ({int from, int to, bool partial, int round});

extension TakeClipDuration on TakeClip {
  Duration get duration =>
      Duration(microseconds: ((to - from) * 1e6 / 88200).round());
}

typedef TakePosition = ({TakeClip? clip, Duration elapsed});
typedef _Mark = ({int note, int offset, bool cut});

/// Opt-in, Android only. Index the actual input packets using the aligned
/// practice cursor, never extrapolate recording time from a nominal tempo.
class PracticeTake {
  PracticeTake({Future<AudioPlayer> Function()? createPlayer})
    : _createPlayer = createPlayer ?? (() async => AudioPlayer());

  final Future<AudioPlayer> Function() _createPlayer;
  static const maxBytes = 44100 * 2 * 180;
  static const _minBytes = 4410; // 50 ms
  static const _page = 65536;
  final _audio = <Uint8List>[];
  final _marks = <_Mark>[];
  int _length = 0, _round = 0;
  bool _cut = false;
  bool get available => _length >= _minBytes;
  bool get atLimit => _length == maxBytes;
  final position = ValueNotifier<TakePosition?>(null);
  PlaybackChannel? _channel;

  /// A seek or pause ends the current visit, even if we resume on the
  /// very same note. Whole-take playback still includes the earlier visit.
  void interrupt() => _cut = _length != 0;

  void add(Uint8List chunk, {int noteIndex = -1}) {
    if (atLimit || chunk.isEmpty) return;
    if (_marks.isEmpty || _cut || _marks.last.note != noteIndex) {
      final offset = _length & ~1;
      if (_marks.isNotEmpty && _marks.last.offset == offset) {
        _marks.removeLast();
      }
      _marks.add((note: noteIndex, offset: offset, cut: _cut));
      _cut = false;
    }
    // Pages avoid copying a three-minute take to hear a single bar.
    final size = math.min(chunk.length, maxBytes - _length);
    for (int cursor = 0; cursor < size;) {
      final offset = _length % _page;
      if (offset == 0) _audio.add(Uint8List(_page));
      final count = math.min(size - cursor, _page - offset);
      _audio.last.setRange(offset, offset + count, chunk, cursor);
      cursor += count;
      _length += count;
    }
  }

  /// Use the latest contiguous visit. Never fill in skipped material with
  /// unrelated audio, even if it is adjacent in the microphone buffer.
  TakeClip? clip(int start, int end) {
    if (!available || start < 0 || end < start) return null;
    int last = _marks.lastIndexWhere((m) => m.note >= start && m.note <= end);
    if (last < 0) return null;
    int first = last;
    while (first > 0 &&
        !_marks[first].cut &&
        _marks[first - 1].note >= start &&
        _marks[first - 1].note + 1 == _marks[first].note) {
      first--;
    }
    final from = _marks[first].offset;
    final next = last + 1 < _marks.length ? _marks[last + 1] : null;
    final to = next?.offset ?? (_length & ~1);
    if (to - from < _minBytes) return null;
    final partial =
        _marks[first].note != start ||
        _marks[last].note != end ||
        (next?.cut ?? (_cut || atLimit));
    return (from: from, to: to, partial: partial, round: _round);
  }

  Uint8List wav([TakeClip? clip]) {
    final from = clip?.from ?? 0, to = clip?.to ?? (_length & ~1);
    if (clip != null &&
        (clip.round != _round ||
            from < 0 ||
            to > _length ||
            to < from ||
            from.isOdd ||
            to.isOdd)) {
      throw StateError('录音片段已失效');
    }
    final samples = (to - from) ~/ 2;
    final bytes = Uint8List(44 + samples * 2);
    bytes.setAll(0, waveHeader(samples, 44100));
    for (int cursor = from; cursor < to;) {
      final offset = cursor % _page;
      final count = math.min(to - cursor, _page - offset);
      final dest = 44 + cursor - from;
      bytes.setRange(dest, dest + count, _audio[cursor ~/ _page], offset);
      cursor += count;
    }
    final pcm = ByteData.sublistView(bytes, 44);
    void fade(int index, double gain) {
      final offset = index * 2;
      pcm.setInt16(
        offset,
        (pcm.getInt16(offset, Endian.little) * gain).round(),
        Endian.little,
      );
    }

    void smooth(int start, int end) {
      final count = math.min(220, (end - start) ~/ 2);
      for (int i = 0; i < count; i++) {
        fade(start + i, i / count);
        fade(end - 1 - i, i / count);
      }
    }

    int start = 0;
    if (clip == null) {
      for (final mark in _marks) {
        if (mark.cut) {
          smooth(start, mark.offset ~/ 2);
          start = mark.offset ~/ 2;
        }
      }
    }
    smooth(start, samples);
    return bytes;
  }

  PlaybackChannel _open() {
    late final PlaybackChannel channel;
    channel = PlaybackChannel(
      createPlayer: _createPlayer,
      onError: (error, _) {
        if (_channel == channel) position.value = null;
        debugPrint('Replay failed: $error');
      },
      onComplete: () {
        if (_channel == channel) position.value = null;
      },
      onPosition: (elapsed) {
        final active = position.value;
        if (_channel == channel && active != null) {
          position.value = (clip: active.clip, elapsed: elapsed);
        }
      },
    );
    return channel;
  }

  int _request = 0;
  Future<void> replay([TakeClip? clip]) async {
    if (!available || (clip != null && clip.round != _round)) return;
    final channel = _channel ??= _open();
    final request = ++_request;
    position.value = (clip: clip, elapsed: Duration.zero);
    final ok = await channel.playBytes(() => wav(clip));
    if (!ok && request == _request) throw StateError('无法回听录音');
  }

  void stop() {
    _request++;
    position.value = null;
    unawaited(_channel?.stop());
  }

  void clear() {
    _request++;
    _round++;
    position.value = null;
    final old = _channel;
    _channel = null;
    if (old != null) {
      unawaited(
        old.dispose().catchError(
          (Object e) => debugPrint('Replay release failed: $e'),
        ),
      );
    }
    _audio.clear();
    _marks.clear();
    _length = 0;
    _cut = false;
  }
}
