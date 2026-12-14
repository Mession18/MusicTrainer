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

/// Progress is relative to the recorded visit to this score note. The
/// current pitch trace only represents the last, untruncated visit.
typedef TakeCursor = ({int index, double progress, bool syncTrace});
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
  final _latest = <int, int>{};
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
    if (chunk.isEmpty) return;
    if (atLimit) {
      // Pitch tracking can continue after the PCM buffer fills. A later
      // attempt must never play the earlier attempt as its own recording.
      if (_marks.last.note != noteIndex) _cut = true;
      if (_cut) _latest.remove(noteIndex);
      return;
    }
    if (_marks.isEmpty || _cut || _marks.last.note != noteIndex) {
      final offset = _length & ~1;
      if (_marks.isNotEmpty && _marks.last.offset == offset) {
        final previous = _marks.removeLast();
        _latest.remove(previous.note);
        _cut |= previous.cut;
      }
      _latest[noteIndex] = _marks.length;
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

  /// Map playback time in a selection back to the original PCM buffer.
  /// Binary search also handles backward jumps and repeated score indices.
  TakeCursor? cursorAt(TakePosition? position) {
    if (position == null || !available || position.elapsed.isNegative) {
      return null;
    }
    final clip = position.clip;
    final from = clip?.from ?? 0, to = clip?.to ?? (_length & ~1);
    if ((clip != null && clip.round != _round) ||
        from < 0 ||
        from.isOdd ||
        to.isOdd ||
        to > _length ||
        to <= from) {
      return null;
    }
    final samples = (position.elapsed.inMicroseconds * 44100 / 1e6).round();
    // Android may report the rounded clip end before the completion event.
    // Never light the following note for a clip that ended just before it.
    final offset = math.min(from + 2 * samples, to - 2);
    int low = 0, high = _marks.length;
    while (low + 1 < high) {
      final mid = (low + high) ~/ 2;
      if (_marks[mid].offset <= offset) {
        low = mid;
      } else {
        high = mid;
      }
    }
    final mark = _marks[low];
    if (mark.note < 0) return null;
    final next = low + 1 < _marks.length ? _marks[low + 1] : null;
    final end = next?.offset ?? (_length & ~1);
    return (
      index: mark.note,
      progress:
          (math.min(from + 2 * samples, to) - mark.offset) /
          (end - mark.offset),
      syncTrace: _latest[mark.note] == low && !(next?.cut ?? (_cut || atLimit)),
    );
  }

  /// Use the latest contiguous visit. Never fill in skipped material with
  /// unrelated audio, even if it is adjacent in the microphone buffer.
  TakeClip? clip(int start, int end) {
    if (!available || start < 0 || end < start) return null;
    // A pause can leave a later, shorter pass through this bar. A single
    // note is O(1) and a typical bar is independent of the take's length.
    int last = _latest[end] ?? -1;
    if (end - start < _latest.length) {
      for (int i = start; i < end; i++) {
        last = math.max(last, _latest[i] ?? -1);
      }
    } else {
      for (final entry in _latest.entries) {
        if (entry.key >= start && entry.key <= end) {
          last = math.max(last, entry.value);
        }
      }
    }
    if (last < 0) return null;
    int first = last;
    while (first > 0 &&
        !_marks[first].cut &&
        _marks[first - 1].note >= start &&
        _latest[_marks[first - 1].note] == first - 1 &&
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
    _latest.clear();
    _length = 0;
    _cut = false;
  }
}
