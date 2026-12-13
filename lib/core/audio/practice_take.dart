import 'dart:async';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'score_wave.dart';

/// Opt-in comparison recording. Keep at most 3 minutes in memory on Android.
/// Close the player and drop the buffer on leaving the report.
class PracticeTake {
  static const maxBytes = 44100 * 2 * 180;
  final _pcm = BytesBuilder();
  AudioPlayer? _player;
  int _request = 0;
  bool get available => _pcm.length >= 4410;
  void add(Uint8List chunk) {
    final capacity = maxBytes - _pcm.length;
    if (capacity <= 0) return;
    _pcm.add(
      chunk.length <= capacity
          ? chunk
          : Uint8List.sublistView(chunk, 0, capacity),
    );
  }

  Uint8List wav() {
    final samples = _pcm.length ~/ 2;
    final bytes = Uint8List(44 + samples * 2);
    bytes.setAll(0, waveHeader(samples, 44100));
    bytes.setRange(44, bytes.length, _pcm.toBytes());
    final pcm = ByteData.sublistView(bytes, 44);
    for (int i = 0; i < 220 && i < samples ~/ 2; i++) {
      for (final offset in [2 * i, 2 * (samples - i - 1)]) {
        pcm.setInt16(
          offset,
          (pcm.getInt16(offset, Endian.little) * i / 220).round(),
          Endian.little,
        );
      }
    }
    return bytes;
  }

  Future<void> replay() async {
    if (!available) return;
    final request = ++_request;
    final previous = _player;
    _player = null;
    await previous?.dispose();
    if (request != _request) return;
    final player = _player = AudioPlayer();
    await player.setSource(BytesSource(wav(), mimeType: 'audio/wav'));
    if (request == _request) await player.resume();
  }

  void stop() {
    _request++;
    final player = _player;
    _player = null;
    unawaited(player?.dispose());
  }

  void clear() {
    stop();
    _pcm.clear();
  }
}
