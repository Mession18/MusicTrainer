import 'dart:io';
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

  final AudioPlayer _tonePlayer = AudioPlayer();
  final AudioPlayer _clickPlayer = AudioPlayer();

  /// Global toggle for audio playback during practice
  bool isAudioEnabled = true;

  /// Cache for synthesized WAV files on disk to guarantee zero-latency
  /// and 100% Android/iOS compatibility via DeviceFileSource
  final Map<String, File> _fileCache = {};

  void _initPlayer() async {
    try {
      // 1. Configure AudioContext for Speaker output & Media category
      await AudioPlayer.global.setAudioContext(AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: true,
          stayAwake: true,
          contentType: AndroidContentType.music,
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
          options: const {
            AVAudioSessionOptions.mixWithOthers,
            AVAudioSessionOptions.defaultToSpeaker,
          },
        ),
      ));

      // 2. Separate MediaPlayer for Cello tone notes (plays sustained notes reliably)
      await _tonePlayer.setReleaseMode(ReleaseMode.stop);
      await _tonePlayer.setPlayerMode(PlayerMode.mediaPlayer);
      await _tonePlayer.setVolume(1.0);

      // 3. Separate Low-latency player for Metronome ticks
      await _clickPlayer.setReleaseMode(ReleaseMode.stop);
      await _clickPlayer.setPlayerMode(PlayerMode.lowLatency);
      await _clickPlayer.setVolume(1.0);
    } catch (_) {
      // AudioPlayer might throw in headless test environments
    }
  }

  Future<File> _getOrCreateWavFile(String key, Uint8List Function() generator) async {
    final existing = _fileCache[key];
    if (existing != null && await existing.exists()) {
      return existing;
    }

    final tempDir = Directory.systemTemp;
    final file = File('${tempDir.path}/$key.wav');
    if (!await file.exists()) {
      final bytes = generator();
      await file.writeAsBytes(bytes, flush: true);
    }
    _fileCache[key] = file;
    return file;
  }

  /// Synthesizes a 16-bit PCM Mono WAV buffer in memory with warm string harmonics.
  static Uint8List generateToneWav({
    required double frequency,
    required double durationSeconds,
    int sampleRate = 22050,
    double volume = 0.85,
    double brightness = 0.6,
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

    final double attackDuration = math.min(0.04, durationSeconds * 0.15);
    final double releaseDuration = math.min(0.08, durationSeconds * 0.25);
    final int attackSamples = (sampleRate * attackDuration).round();
    final int releaseSamples = (sampleRate * releaseDuration).round();
    final int releaseStart = numSamples - releaseSamples;

    final double b = brightness.clamp(0.05, 1.2);
    final double w2 = 0.30 + 0.35 * b;
    final double w3 = 0.15 + 0.30 * b;
    final double w4 = 0.05 + 0.25 * b;
    final double w5 = 0.02 + 0.15 * b;
    final double totalNorm = 1.0 + w2 + w3 + w4 + w5;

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
        env = 1.0 - 0.15 * progress;
      }

      // Cello acoustic harmonic overtone profile parameterized by brightness
      final double s1 = math.sin(2 * math.pi * frequency * t);
      final double s2 = w2 * math.sin(4 * math.pi * frequency * t);
      final double s3 = w3 * math.sin(6 * math.pi * frequency * t);
      final double s4 = w4 * math.sin(8 * math.pi * frequency * t);
      final double s5 = w5 * math.sin(10 * math.pi * frequency * t);
      final double wave = (s1 + s2 + s3 + s4 + s5) / totalNorm * env * volume;

      final int sampleInt16 = (wave.clamp(-1.0, 1.0) * 32767).round();
      byteData.setInt16(44 + i * 2, sampleInt16, Endian.little);
    }

    return byteData.buffer.asUint8List();
  }

  /// Synthesizes a crisp metronome click sound
  static Uint8List generateClickWav({bool isDownbeat = false}) {
    final double frequency = isDownbeat ? 1200.0 : 800.0;
    const double durationSeconds = 0.035;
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
      final double wave = math.sin(2 * math.pi * frequency * t) * decay * 0.85;
      final int sampleInt16 = (wave.clamp(-1.0, 1.0) * 32767).round();
      byteData.setInt16(44 + i * 2, sampleInt16, Endian.little);
    }

    return byteData.buffer.asUint8List();
  }

  /// Plays a musical note by its MIDI number.
  Future<void> playMidiNote(
    int midi, {
    double durationSeconds = 0.6,
    double volume = 0.85,
  }) async {
    if (!isAudioEnabled) return;
    if (midi <= 0) return;

    try {
      final double freq = NoteConverter.midiToFrequency(midi);
      final int durationKey = (durationSeconds * 10).round();
      final String key = 'cello_tone_${midi}_$durationKey';

      final file = await _getOrCreateWavFile(key, () {
        return generateToneWav(
          frequency: freq,
          durationSeconds: durationSeconds,
          volume: volume,
        );
      });

      await _tonePlayer.stop();
      await _tonePlayer.play(DeviceFileSource(file.path), volume: volume);
    } catch (_) {
      // Gracefully handle playback issues
    }
  }

  /// Plays a custom frequency with specific duration and harmonic brightness (timbre)
  Future<void> playCustomTone({
    required double frequency,
    double durationSeconds = 0.8,
    double volume = 0.85,
    double brightness = 0.6,
  }) async {
    if (!isAudioEnabled) return;
    if (frequency <= 0) return;

    try {
      final int freqKey = frequency.round();
      final int durKey = (durationSeconds * 10).round();
      final int brightKey = (brightness * 100).round();
      final String key = 'cello_custom_${freqKey}_${durKey}_$brightKey';

      final file = await _getOrCreateWavFile(key, () {
        return generateToneWav(
          frequency: frequency,
          durationSeconds: durationSeconds,
          volume: volume,
          brightness: brightness,
        );
      });

      await _tonePlayer.stop();
      await _tonePlayer.play(DeviceFileSource(file.path), volume: volume);
    } catch (_) {}
  }

  /// Plays a metronome click cue without interrupting musical note playback
  Future<void> playClick({bool isDownbeat = false}) async {
    if (!isAudioEnabled) return;
    try {
      final String key = isDownbeat ? 'cello_click_down' : 'cello_click_up';
      final file = await _getOrCreateWavFile(key, () {
        return generateClickWav(isDownbeat: isDownbeat);
      });

      await _clickPlayer.stop();
      await _clickPlayer.play(DeviceFileSource(file.path), volume: 1.0);
    } catch (_) {}
  }

  /// Stop current playback on both channels
  Future<void> stop() async {
    try {
      await _tonePlayer.stop();
      await _clickPlayer.stop();
    } catch (_) {}
  }

  void dispose() {
    _tonePlayer.dispose();
    _clickPlayer.dispose();
  }
}
