import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'note_converter.dart';

/// Synthesizes and plays musical notes and metronome cues in real-time.
/// Designed for play-along practice and pitch reference.
class ToneAudioService {
  static final ToneAudioService _instance = ToneAudioService._internal();
  factory ToneAudioService() => _instance;

  ToneAudioService._internal() {
    _initPlayer();
  }

  final AudioPlayer _player = AudioPlayer();

  /// Global toggle for audio playback during practice
  bool isAudioEnabled = true;

  /// Cache for synthesized note WAV bytes: key = '$midi-$durationMs'
  final Map<String, Uint8List> _wavCache = {};

  void _initPlayer() async {
    try {
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.setPlayerMode(PlayerMode.lowLatency);
    } catch (_) {
      // AudioPlayer might throw in headless test environments
    }
  }

  /// Synthesizes a 16-bit PCM Mono WAV buffer in memory with warm string harmonics.
  static Uint8List generateToneWav({
    required double frequency,
    required double durationSeconds,
    int sampleRate = 22050,
    double volume = 0.65,
  }) {
    final int numSamples = math.max(1, (sampleRate * durationSeconds).round());
    final int dataSize = numSamples * 2;
    final int fileSize = 36 + dataSize;

    final ByteData byteData = ByteData(44 + dataSize);

    // RIFF chunk
    byteData.setUint8(0, 0x52); // 'R'
    byteData.setUint8(1, 0x49); // 'I'
    byteData.setUint8(2, 0x46); // 'F'
    byteData.setUint8(3, 0x46); // 'F'
    byteData.setUint32(4, fileSize, Endian.little);
    byteData.setUint8(8, 0x57);  // 'W'
    byteData.setUint8(9, 0x41);  // 'A'
    byteData.setUint8(10, 0x56); // 'V'
    byteData.setUint8(11, 0x45); // 'E'

    // fmt chunk
    byteData.setUint8(12, 0x66); // 'f'
    byteData.setUint8(13, 0x6D); // 'm'
    byteData.setUint8(14, 0x74); // 't'
    byteData.setUint8(15, 0x20); // ' '
    byteData.setUint32(16, 16, Endian.little); // PCM
    byteData.setUint16(20, 1, Endian.little);  // Format = 1
    byteData.setUint16(22, 1, Endian.little);  // Channels = 1 (Mono)
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little); // Byte rate
    byteData.setUint16(32, 2, Endian.little);  // Block align
    byteData.setUint16(34, 16, Endian.little); // Bits per sample

    // data chunk
    byteData.setUint8(36, 0x64); // 'd'
    byteData.setUint8(37, 0x61); // 'a'
    byteData.setUint8(38, 0x74); // 't'
    byteData.setUint8(39, 0x61); // 'a'
    byteData.setUint32(40, dataSize, Endian.little);

    final double attackDuration = math.min(0.035, durationSeconds * 0.15);
    final double releaseDuration = math.min(0.06, durationSeconds * 0.25);
    final int attackSamples = (sampleRate * attackDuration).round();
    final int releaseSamples = (sampleRate * releaseDuration).round();
    final int releaseStart = numSamples - releaseSamples;

    for (int i = 0; i < numSamples; i++) {
      final double t = i / sampleRate;

      // ADSR Envelope
      double env = 1.0;
      if (i < attackSamples && attackSamples > 0) {
        env = i / attackSamples;
      } else if (i >= releaseStart && releaseSamples > 0) {
        env = (numSamples - i) / releaseSamples;
      } else {
        final progress = (i - attackSamples) / math.max(1, (numSamples - attackSamples));
        env = 1.0 - 0.2 * progress;
      }

      // Cello acoustic harmonic overtone profile (fundamental + octaves + fifths)
      final double s1 = math.sin(2 * math.pi * frequency * t);
      final double s2 = 0.50 * math.sin(4 * math.pi * frequency * t);
      final double s3 = 0.28 * math.sin(6 * math.pi * frequency * t);
      final double s4 = 0.14 * math.sin(8 * math.pi * frequency * t);
      final double s5 = 0.07 * math.sin(10 * math.pi * frequency * t);
      final double wave = (s1 + s2 + s3 + s4 + s5) / 1.99 * env * volume;

      final int sampleInt16 = (wave.clamp(-1.0, 1.0) * 32767).round();
      byteData.setInt16(44 + i * 2, sampleInt16, Endian.little);
    }

    return byteData.buffer.asUint8List();
  }

  /// Synthesizes a crisp metronome click sound
  static Uint8List generateClickWav({bool isDownbeat = false}) {
    final double frequency = isDownbeat ? 1200.0 : 800.0;
    const double durationSeconds = 0.03;
    const int sampleRate = 22050;
    final int numSamples = (sampleRate * durationSeconds).round();
    final int dataSize = numSamples * 2;
    final int fileSize = 36 + dataSize;

    final ByteData byteData = ByteData(44 + dataSize);

    // RIFF chunk
    byteData.setUint8(0, 0x52); byteData.setUint8(1, 0x49); byteData.setUint8(2, 0x46); byteData.setUint8(3, 0x46);
    byteData.setUint32(4, fileSize, Endian.little);
    byteData.setUint8(8, 0x57); byteData.setUint8(9, 0x41); byteData.setUint8(10, 0x56); byteData.setUint8(11, 0x45);

    // fmt chunk
    byteData.setUint8(12, 0x66); byteData.setUint8(13, 0x6D); byteData.setUint8(14, 0x74); byteData.setUint8(15, 0x20);
    byteData.setUint32(16, 16, Endian.little);
    byteData.setUint16(20, 1, Endian.little);
    byteData.setUint16(22, 1, Endian.little);
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little);
    byteData.setUint16(32, 2, Endian.little);
    byteData.setUint16(34, 16, Endian.little);

    // data chunk
    byteData.setUint8(36, 0x64); byteData.setUint8(37, 0x61); byteData.setUint8(38, 0x74); byteData.setUint8(39, 0x61);
    byteData.setUint32(40, dataSize, Endian.little);

    for (int i = 0; i < numSamples; i++) {
      final double t = i / sampleRate;
      final double decay = math.exp(-i / (sampleRate * 0.008));
      final double wave = math.sin(2 * math.pi * frequency * t) * decay * 0.7;
      final int sampleInt16 = (wave.clamp(-1.0, 1.0) * 32767).round();
      byteData.setInt16(44 + i * 2, sampleInt16, Endian.little);
    }

    return byteData.buffer.asUint8List();
  }

  /// Plays a musical note by its MIDI number.
  Future<void> playMidiNote(
    int midi, {
    double durationSeconds = 0.6,
    double volume = 0.65,
  }) async {
    if (!isAudioEnabled) return;
    if (midi <= 0) return;

    try {
      final double freq = NoteConverter.midiToFrequency(midi);
      final int durationKey = (durationSeconds * 10).round();
      final String cacheKey = '$midi-$durationKey';

      Uint8List? bytes = _wavCache[cacheKey];
      if (bytes == null) {
        bytes = generateToneWav(
          frequency: freq,
          durationSeconds: durationSeconds,
          volume: volume,
        );
        _wavCache[cacheKey] = bytes;
      }

      await _player.stop();
      await _player.play(BytesSource(bytes));
    } catch (_) {
      // Gracefully handle playback issues
    }
  }

  /// Plays a metronome click cue
  Future<void> playClick({bool isDownbeat = false}) async {
    if (!isAudioEnabled) return;
    try {
      final bytes = generateClickWav(isDownbeat: isDownbeat);
      await _player.stop();
      await _player.play(BytesSource(bytes));
    } catch (_) {}
  }

  /// Stop current playback
  Future<void> stop() async {
    try {
      await _player.stop();
    } catch (_) {}
  }

  void dispose() {
    _player.dispose();
  }
}
