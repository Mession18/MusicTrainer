import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import '../cello/bowing_techniques.dart';
import 'note_converter.dart';

/// Synthesizes and plays musical notes, authentic multi-note bowing phrases,
/// and smooth acoustic metronome cues in real-time.
/// Uses a dual-voice round-robin player architecture to guarantee seamless playback
/// of consecutive identical notes (e.g. D3 -> D3) without Android MediaPlayer collisions.
class ToneAudioService {
  static final ToneAudioService _instance = ToneAudioService._internal();
  factory ToneAudioService() => _instance;

  ToneAudioService._internal() {
    _initPlayer();
  }

  // 4-voice polyphonic round-robin low-latency pool for cello notes
  static const int _numToneVoices = 4;
  final List<AudioPlayer> _tonePlayers = List.generate(_numToneVoices, (_) => AudioPlayer());
  int _voiceIndex = 0;

  // Dedicated low-latency player for metronome click
  final AudioPlayer _clickPlayer = AudioPlayer();

  /// Global toggle for audio playback during practice
  bool isAudioEnabled = true;

  /// Cache for synthesized WAV files on disk to guarantee zero-latency
  /// and 100% Android/iOS compatibility via DeviceFileSource
  final Map<String, File> _fileCache = {};

  /// Soft saturation limiter (Tanh curve) guaranteeing rich, loud acoustic resonance
  /// without ANY digital clipping, harsh corners, or DC pops.
  static double _softSaturate(double x) {
    if (x.isNaN || x.isInfinite) return 0.0;
    if (x > 3.0) return 0.995;
    if (x < -3.0) return -0.995;
    final e2 = math.exp(2.0 * x);
    return (e2 - 1.0) / (e2 + 1.0);
  }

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

      // 2. 4-voice low-latency SoundPool players for Cello tone notes
      for (final player in _tonePlayers) {
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setPlayerMode(PlayerMode.lowLatency);
        await player.setVolume(1.0);
      }

      // 3. Separate Low-latency player for Metronome ticks
      await _clickPlayer.setReleaseMode(ReleaseMode.stop);
      await _clickPlayer.setPlayerMode(PlayerMode.lowLatency);
      await _clickPlayer.setVolume(1.0);
    } catch (_) {
      // AudioPlayer might throw in headless test environments
    }
  }

  AudioPlayer _getNextTonePlayer() {
    final player = _tonePlayers[_voiceIndex % _numToneVoices];
    _voiceIndex++;
    return player;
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

  /// Synthesizes a 16-bit PCM Mono WAV buffer in memory with warm cello string harmonics,
  /// with smooth Hann raised-cosine attack & release envelopes to eliminate audio pops and clicks.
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

    // Smooth Hann attack & release to completely prevent DC transient pop
    final double attackDuration = math.min(0.025, durationSeconds * 0.12);
    final double releaseDuration = math.min(0.060, durationSeconds * 0.20);
    final int attackSamples = math.max(1, (sampleRate * attackDuration).round());
    final int releaseSamples = math.max(1, (sampleRate * releaseDuration).round());
    final int releaseStart = numSamples - releaseSamples;

    final double b = brightness.clamp(0.05, 1.2);
    final double w2 = 0.35 + 0.35 * b;
    final double w3 = 0.18 + 0.30 * b;
    final double w4 = 0.08 + 0.22 * b;
    final double w5 = 0.03 + 0.12 * b;
    final double totalNorm = 1.0 + w2 + w3 + w4 + w5;

    for (int i = 0; i < numSamples; i++) {
      if (i == 0 || i == numSamples - 1) {
        byteData.setInt16(44 + i * 2, 0, Endian.little);
        continue;
      }

      final double t = i / sampleRate;

      // Smooth Hann Envelope (S-curve, 0 initial derivative, zero click/pop)
      double env = 1.0;
      if (i < attackSamples) {
        env = 0.5 * (1.0 - math.cos(math.pi * i / attackSamples));
      } else if (i >= releaseStart) {
        final relIdx = i - releaseStart;
        env = 0.5 * (1.0 + math.cos(math.pi * relIdx / releaseSamples));
      } else {
        final progress = (i - attackSamples) / math.max(1, (releaseStart - attackSamples));
        env = 1.0 - 0.08 * progress;
      }

      // Cello acoustic harmonic overtone profile
      final double s1 = math.sin(2 * math.pi * frequency * t);
      final double s2 = w2 * math.sin(4 * math.pi * frequency * t);
      final double s3 = w3 * math.sin(6 * math.pi * frequency * t);
      final double s4 = w4 * math.sin(8 * math.pi * frequency * t);
      final double s5 = w5 * math.sin(10 * math.pi * frequency * t);
      final double wave = (s1 + s2 + s3 + s4 + s5) / totalNorm * env * volume;

      final double saturated = _softSaturate(wave * 1.08);
      final int sampleInt16 = (saturated * 32760).round();
      byteData.setInt16(44 + i * 2, sampleInt16, Endian.little);
    }

    return byteData.buffer.asUint8List();
  }

  /// Synthesizes a warm, gentle acoustic woodblock metronome click (温润机械木质节拍音)
  /// with a 2.5ms smooth Hann attack window to completely prevent audio popping/exploding.
  static Uint8List generateClickWav({bool isDownbeat = false}) {
    // 600Hz base resonance for downbeat, 460Hz for upbeat (resonant wooden block frequency)
    final double freq1 = isDownbeat ? 600.0 : 460.0;
    final double freq2 = freq1 * 2.15; // wood overtone
    const double durationSeconds = 0.026;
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

    final int attackSamples = (sampleRate * 0.003).round(); // 3ms smooth attack

    for (int i = 0; i < numSamples; i++) {
      if (i == 0 || i == numSamples - 1) {
        byteData.setInt16(44 + i * 2, 0, Endian.little);
        continue;
      }

      final double t = i / sampleRate;
      final double decay = math.exp(-t * 125.0);

      // Hann attack ramp to completely eliminate digital click/pop
      double env = decay;
      if (i < attackSamples) {
        env *= 0.5 * (1.0 - math.cos(math.pi * i / attackSamples));
      }
      if (i >= numSamples - 15) {
        env *= (numSamples - 1 - i) / 15.0;
      }

      final double tone = (math.sin(2 * math.pi * freq1 * t) * 0.80 +
                           math.sin(2 * math.pi * freq2 * t) * 0.20);
      // Gentle, pleasant, woodblock volume (calibrated to 0.38)
      final double wave = tone * env * 0.38;

      final int sampleInt16 = (wave.clamp(-1.0, 1.0) * 32767).round();
      byteData.setInt16(44 + i * 2, sampleInt16, Endian.little);
    }

    return byteData.buffer.asUint8List();
  }

  /// Synthesizes an authentic multi-note classical bowing excerpt WAV buffer
  /// with true bowing physics (Legato continuous slur, Martelé bite & pauses,
  /// Spiccato bouncing droplets, String Crossing multi-string resonance, Double Stops).
  static Uint8List generatePhraseWav({
    required List<BowingPhraseNote> notes,
    required String articulationType,
    int sampleRate = 22050,
  }) {
    if (notes.isEmpty) {
      return generateToneWav(frequency: 220.0, durationSeconds: 0.5);
    }

    // Calculate total duration
    double totalDuration = 0.0;
    for (final n in notes) {
      totalDuration += n.durationSeconds;
    }
    // Add safety margin
    totalDuration += 0.35;

    final int numSamples = math.max(1, (sampleRate * totalDuration).round());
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

    final Float64List buffer = Float64List(numSamples);

    if (articulationType == 'legato') {
      // ==========================================
      // LEGATO (圣桑《天鹅》：一弓到底，连续歌唱线条，无重新起奏接缝)
      // ==========================================
      double phase = 0.0;
      final double totalPhraseDuration = notes.fold(0.0, (sum, n) => sum + n.durationSeconds);
      final int totalPhraseSamples = (sampleRate * totalPhraseDuration).round();

      for (int i = 0; i < totalPhraseSamples && i < numSamples; i++) {
        final double t = i / sampleRate;

        // Find active note and check if in transition
        double accumulated = 0.0;
        int noteIdx = 0;
        double noteLocalTime = 0.0;

        for (int k = 0; k < notes.length; k++) {
          if (t < accumulated + notes[k].durationSeconds || k == notes.length - 1) {
            noteIdx = k;
            noteLocalTime = t - accumulated;
            break;
          }
          accumulated += notes[k].durationSeconds;
        }

        final currentNote = notes[noteIdx];
        double currentFreq = currentNote.frequency;

        // Smooth 45ms portamento transition between slurred notes
        const double transTime = 0.045;
        if (noteIdx < notes.length - 1 && noteLocalTime > currentNote.durationSeconds - transTime) {
          final nextNote = notes[noteIdx + 1];
          final progress = (noteLocalTime - (currentNote.durationSeconds - transTime)) / transTime;
          final blend = 0.5 * (1.0 - math.cos(math.pi * progress));
          currentFreq = currentNote.frequency + (nextNote.frequency - currentNote.frequency) * blend;
        }

        // Singing vibrato (5.2Hz, 1.4% depth)
        final double vib = 1.0 + 0.014 * math.sin(2 * math.pi * 5.2 * t);
        final double effectiveFreq = currentFreq * vib;

        phase += 2 * math.pi * effectiveFreq / sampleRate;

        // Continuous bowing envelope: 70ms soft entrance, full sustain, 120ms gentle fade
        double env = 1.0;
        final double attackS = 0.07;
        final double releaseS = 0.12;
        if (t < attackS) {
          env = 0.5 * (1.0 - math.cos(math.pi * t / attackS));
        } else if (t > totalPhraseDuration - releaseS) {
          final rel = (totalPhraseDuration - t) / releaseS;
          env = 0.5 * (1.0 - math.cos(math.pi * rel.clamp(0.0, 1.0)));
        }

        // Cello rich warm harmonic series
        final double s1 = math.sin(phase);
        final double s2 = 0.50 * math.sin(2 * phase);
        final double s3 = 0.28 * math.sin(3 * phase);
        final double s4 = 0.12 * math.sin(4 * phase);
        final double raw = (s1 + s2 + s3 + s4) / 1.90 * env * 0.95;
        buffer[i] = _softSaturate(raw);
      }
    } else if (articulationType == 'martele') {
      // ==========================================
      // MARTELÉ (多尔茨霍尔 No.1 顿弓：强咬弦爆发头音 + 快速衰减 + 音间静音休止)
      // ==========================================
      int currentSampleOffset = 0;
      for (final note in notes) {
        final double playDuration = note.durationSeconds * 0.58; // sound portion
        final double restDuration = note.durationSeconds * 0.42; // silent pause
        final int playSamples = (sampleRate * playDuration).round();
        final int restSamples = (sampleRate * restDuration).round();

        for (int i = 0; i < playSamples && (currentSampleOffset + i) < numSamples; i++) {
          final double t = i / sampleRate;

          // Martelé Bite: 12ms sharp attack, exponential decay into crisp release
          double env = 1.0;
          if (t < 0.012) {
            env = 1.35 * (t / 0.012); // Bite accent
          } else {
            env = 1.35 * math.exp(-(t - 0.012) * 8.5);
          }
          if (i > playSamples - 150) {
            env *= (playSamples - i) / 150.0;
          }

          final double s1 = math.sin(2 * math.pi * note.frequency * t);
          final double s2 = 0.65 * math.sin(4 * math.pi * note.frequency * t); // crisp bite overtone
          final double s3 = 0.35 * math.sin(6 * math.pi * note.frequency * t);
          final double raw = (s1 + s2 + s3) / 2.0 * env * 0.92;
          buffer[currentSampleOffset + i] = _softSaturate(raw);
        }
        currentSampleOffset += playSamples + restSamples;
      }
    } else if (articulationType == 'spiccato') {
      // ==========================================
      // SPICCATO (塞巴斯蒂安·李 弹跳弓：短促轻灵的抛物线反弹颗粒)
      // ==========================================
      int currentSampleOffset = 0;
      for (final note in notes) {
        final double bounceDuration = 0.095; // 95ms bounce
        final double airDuration = math.max(0.04, note.durationSeconds - bounceDuration);
        final int bounceSamples = (sampleRate * bounceDuration).round();
        final int airSamples = (sampleRate * airDuration).round();

        for (int i = 0; i < bounceSamples && (currentSampleOffset + i) < numSamples; i++) {
          final double t = i / sampleRate;
          // Bell curve bounce envelope
          final double x = (t - 0.025) / 0.035;
          final double env = math.exp(-x * x);

          final double s1 = math.sin(2 * math.pi * note.frequency * t);
          final double s2 = 0.45 * math.sin(4 * math.pi * note.frequency * t);
          final double s3 = 0.20 * math.sin(6 * math.pi * note.frequency * t);
          final double raw = (s1 + s2 + s3) / 1.65 * env * 0.90;
          buffer[currentSampleOffset + i] = _softSaturate(raw);
        }
        currentSampleOffset += bounceSamples + airSamples;
      }
    } else if (articulationType == 'doubleStop') {
      // ==========================================
      // DOUBLE STOPS (巴赫双音和声：严格平滑淡入淡出，软饱和限制器保障丰满音量且不炸音)
      // ==========================================
      int currentSampleOffset = 0;
      for (final note in notes) {
        final int noteSamples = (sampleRate * note.durationSeconds).round();
        final double freq1 = note.frequency;
        final double freq2 = note.secondFrequency ?? note.frequency;
        final int fadeSamples = (sampleRate * 0.05).round();

        for (int i = 0; i < noteSamples && (currentSampleOffset + i) < numSamples; i++) {
          final double t = i / sampleRate;
          double env = 1.0;
          if (i < fadeSamples) {
            env = 0.5 * (1.0 - math.cos(math.pi * i / fadeSamples));
          } else if (i >= noteSamples - fadeSamples) {
            // Correct cosine fade-down to EXACT 0.0!
            final relIdx = noteSamples - 1 - i;
            env = 0.5 * (1.0 - math.cos(math.pi * relIdx / fadeSamples));
          }

          final double tone1 = (math.sin(2 * math.pi * freq1 * t) + 0.45 * math.sin(4 * math.pi * freq1 * t)) / 1.45;
          final double tone2 = (math.sin(2 * math.pi * freq2 * t) + 0.45 * math.sin(4 * math.pi * freq2 * t)) / 1.45;
          // Full acoustic presence: each string at 0.72 amplitude!
          final double mixed = (tone1 * 0.72 + tone2 * 0.72) * env;
          buffer[currentSampleOffset + i] = _softSaturate(mixed);
        }
        currentSampleOffset += noteSamples + 100; // 100 sample silence separator
      }
    } else if (articulationType == 'tremolo') {
      // ==========================================
      // TREMOLO (真实管弦乐弓尖超快速往复运弓，音量饱满有力且颗粒分明)
      // ==========================================
      int currentSampleOffset = 0;
      for (int stroke = 0; stroke < notes.length; stroke++) {
        final note = notes[stroke];
        final int strokeSamples = (sampleRate * note.durationSeconds).round();
        final int strokeFade = (sampleRate * 0.006).round();
        final bool isDownStroke = stroke % 2 == 0;
        final double dynamicFactor = 0.88 + 0.12 * (stroke / notes.length);

        for (int i = 0; i < strokeSamples && (currentSampleOffset + i) < numSamples; i++) {
          final double t = i / sampleRate;
          double env = dynamicFactor;
          if (i < strokeFade) {
            env *= 0.5 * (1.0 - math.cos(math.pi * i / strokeFade));
          } else if (i >= strokeSamples - strokeFade) {
            final relIdx = strokeSamples - 1 - i;
            env *= 0.5 * (1.0 - math.cos(math.pi * relIdx / strokeFade));
          }

          final double strokeAccent = isDownStroke ? 1.06 : 0.95;
          final double s1 = math.sin(2 * math.pi * note.frequency * t);
          final double s2 = 0.48 * math.sin(4 * math.pi * note.frequency * t);
          final double s3 = 0.22 * math.sin(6 * math.pi * note.frequency * t);
          final double rawStroke = (s1 + s2 + s3) / 1.70 * env * strokeAccent;
          buffer[currentSampleOffset + i] = _softSaturate(rawStroke * 1.05);
        }
        currentSampleOffset += strokeSamples;
      }
    } else {
      // ==========================================
      // DÉTACHÉ / STRING CROSSING / SAUTILLÉ
      // ==========================================
      int currentSampleOffset = 0;
      for (final note in notes) {
        final int noteSamples = (sampleRate * note.durationSeconds).round();
        final double freq = note.frequency;
        final int attSamples = math.max(1, (sampleRate * math.min(0.035, note.durationSeconds * 0.12)).round());
        final int relSamples = math.max(1, (sampleRate * math.min(0.050, note.durationSeconds * 0.18)).round());
        final int relStart = noteSamples - relSamples;

        for (int i = 0; i < noteSamples && (currentSampleOffset + i) < numSamples; i++) {
          final double t = i / sampleRate;

          double env = 1.0;
          if (i < attSamples) {
            env = 0.5 * (1.0 - math.cos(math.pi * i / attSamples));
          } else if (i >= relStart) {
            final relIdx = noteSamples - 1 - i;
            env = 0.5 * (1.0 - math.cos(math.pi * relIdx / relSamples));
          }

          final double s1 = math.sin(2 * math.pi * freq * t);
          final double s2 = 0.50 * math.sin(4 * math.pi * freq * t);
          final double s3 = 0.25 * math.sin(6 * math.pi * freq * t);
          final double raw = (s1 + s2 + s3) / 1.75 * env * 0.92;
          buffer[currentSampleOffset + i] = _softSaturate(raw);
        }
        currentSampleOffset += noteSamples;
      }
    }

    // Convert float buffer to 16-bit PCM with boundary zero-clamps
    for (int i = 0; i < numSamples; i++) {
      if (i == 0 || i == numSamples - 1) {
        byteData.setInt16(44 + i * 2, 0, Endian.little);
        continue;
      }
      final double clamped = buffer[i].clamp(-0.999, 0.999);
      final int sampleInt16 = (clamped * 32760).round();
      byteData.setInt16(44 + i * 2, sampleInt16, Endian.little);
    }

    return byteData.buffer.asUint8List();
  }

  /// Plays a musical note by its MIDI number with 4-voice polyphonic round-robin low-latency players.
  /// Seamlessly handles fast 16th notes (e.g. Bach Prelude) with natural acoustic sustain.
  Future<void> playMidiNote(
    int midi, {
    double durationSeconds = 0.6,
    double volume = 0.90,
  }) async {
    if (!isAudioEnabled) return;
    if (midi <= 0) return;

    try {
      final double freq = NoteConverter.midiToFrequency(midi);
      // Ensure at least 0.38s of acoustic body & string resonance so fast 16th notes never sound cut off
      final double actualDuration = math.max(0.38, durationSeconds);
      final int durationKey = (actualDuration * 10).round();
      final String key = 'cello_tone_${midi}_$durationKey';

      final file = await _getOrCreateWavFile(key, () {
        return generateToneWav(
          frequency: freq,
          durationSeconds: actualDuration,
          volume: volume,
        );
      });

      // Allocate next round-robin voice; allows overlapping resonance without cutting DAC voltage
      final player = _getNextTonePlayer();
      await player.play(DeviceFileSource(file.path), volume: volume);
    } catch (_) {
      // Gracefully handle playback issues
    }
  }

  /// Plays a custom frequency with specific duration and harmonic brightness (timbre)
  Future<void> playCustomTone({
    required double frequency,
    double durationSeconds = 0.8,
    double volume = 0.90,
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

      final player = _getNextTonePlayer();
      await player.play(DeviceFileSource(file.path), volume: volume);
    } catch (_) {}
  }

  /// Plays an authentic multi-note classical bowing excerpt demonstration
  Future<void> playBowingPhrase(BowingTechnique technique) async {
    if (!isAudioEnabled) return;
    try {
      final String key = 'bowing_excerpt_${technique.id}';
      final file = await _getOrCreateWavFile(key, () {
        return generatePhraseWav(
          notes: technique.phraseNotes,
          articulationType: technique.articulationType,
        );
      });

      final player = _getNextTonePlayer();
      await player.play(DeviceFileSource(file.path), volume: 0.92);
    } catch (_) {}
  }

  /// Plays a gentle acoustic woodblock click cue without popping
  Future<void> playClick({bool isDownbeat = false}) async {
    if (!isAudioEnabled) return;
    try {
      final String key = isDownbeat ? 'cello_wood_down' : 'cello_wood_up';
      final file = await _getOrCreateWavFile(key, () {
        return generateClickWav(isDownbeat: isDownbeat);
      });

      await _clickPlayer.play(DeviceFileSource(file.path), volume: 0.42);
    } catch (_) {}
  }

  /// Stop current playback on all channels
  Future<void> stop() async {
    try {
      for (final player in _tonePlayers) {
        await player.stop();
      }
      await _clickPlayer.stop();
    } catch (_) {}
  }

  void dispose() {
    for (final player in _tonePlayers) {
      player.dispose();
    }
    _clickPlayer.dispose();
  }
}
