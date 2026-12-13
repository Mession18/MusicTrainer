import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../cello/bowing_techniques.dart';
import '../score/score_model.dart';
import 'audio_playback.dart';
import 'note_converter.dart';
import 'score_wave.dart';

/// Shared playback, with independent transports for a score, a reference
/// tone/phrase and standalone click cues. Nothing opens at app startup.
class ToneAudioService {
  static final ToneAudioService _instance = ToneAudioService._internal();
  factory ToneAudioService() => _instance;
  ToneAudioService._internal();

  final _errors = StreamController<String>.broadcast();
  final _positions = StreamController<Duration>.broadcast();
  final _completions = StreamController<void>.broadcast();
  String? _lastError;
  String? get lastError => _lastError;
  Stream<String> get onPlaybackError => _errors.stream;
  Stream<Duration> get onScorePositionChanged => _positions.stream;
  Stream<void> get onScorePlayerComplete => _completions.stream;
  PlayerState get scorePlayerState => _score.state;
  bool get scorePlaying => _score.playing;

  bool isAudioEnabled = true;
  late final _score = PlaybackChannel(
    createPlayer: _createPlayer,
    onError: _reportFailure,
    onPosition: _positions.add,
    onComplete: () => _completions.add(null),
  );
  late final _preview = PlaybackChannel(
    createPlayer: _createPlayer,
    onError: _reportFailure,
  );
  late final _click = PlaybackChannel(
    createPlayer: _createPlayer,
    onError: _reportFailure,
  );

  final _scores = WaveCache('score', 4);
  final _tones = WaveCache('tone', 16);
  final _clicks = WaveCache('click', 2);

  Future<void>? _initializing;

  Future<AudioPlayer> _createPlayer() async {
    // Share a single startup barrier across concurrent score/preview requests.
    final ready = _initializing ??= AudioPlayer.global.setAudioContext(
      AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: false,
          // Playback is foreground-only. Android's optional partial wake
          // lock requires a separate permission and does not keep a score
          // visible on-screen.
          stayAwake: false,
          contentType: AndroidContentType.music,
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.none,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playAndRecord,
          options: const {
            AVAudioSessionOptions.mixWithOthers,
            AVAudioSessionOptions.defaultToSpeaker,
            AVAudioSessionOptions.allowBluetoothA2DP,
          },
        ),
      ),
    );
    try {
      await ready;
    } catch (_) {
      if (identical(ready, _initializing)) _initializing = null;
      rethrow;
    }
    return AudioPlayer();
  }

  void _reportFailure(Object error, StackTrace stack) {
    debugPrint('Audio playback failed: $error\n$stack');
    _lastError = error is ArgumentError
        ? '音频参数或乐谱时值无效，请检查曲谱。'
        : '无法播放音频，请检查音频输出和可用存储空间后重试。';
    if (!_errors.isClosed) _errors.add(_lastError!);
  }

  static ByteData _wave(int samples, int rate) {
    final bytes = Uint8List(44 + 2 * samples);
    bytes.setAll(0, waveHeader(samples, rate));
    return ByteData.sublistView(bytes);
  }

  static double _softSaturate(double x) {
    if (x.isNaN || x.isInfinite) return 0.0;
    if (x > 3.0) return 0.995;
    if (x < -3.0) return -0.995;
    final e2 = math.exp(2.0 * x);
    return (e2 - 1.0) / (e2 + 1.0);
  }

  /// Synthesizes a 16-bit PCM Mono WAV buffer in memory with warm cello string harmonics.
  static Uint8List generateToneWav({
    required double frequency,
    required double durationSeconds,
    int sampleRate = 22050,
    double volume = 0.85,
    double brightness = 0.6,
  }) {
    if (sampleRate <= 0 ||
        !durationSeconds.isFinite ||
        durationSeconds <= 0 ||
        !frequency.isFinite ||
        frequency <= 0) {
      throw ArgumentError('音高、采样率和时长必须为正数');
    }
    final int numSamples = math.max(1, (sampleRate * durationSeconds).round());
    // 250 samples (~11.3ms) of pure zero-padding silence at the tail
    const int padSamples = 250;
    final int totalSamples = numSamples + padSamples;
    final byteData = _wave(totalSamples, sampleRate);
    final double attackDuration = math.min(0.025, durationSeconds * 0.12);
    final double releaseDuration = math.min(0.065, durationSeconds * 0.22);
    final int attackSamples = math.max(
      1,
      (sampleRate * attackDuration).round(),
    );
    final int releaseSamples = math.max(
      1,
      (sampleRate * releaseDuration).round(),
    );
    final int releaseStart = numSamples - releaseSamples;

    final double b = brightness.clamp(0.05, 1.2);
    final double w2 = 0.35 + 0.35 * b;
    final double w3 = 0.18 + 0.30 * b;
    final double w4 = 0.08 + 0.22 * b;
    final double w5 = 0.03 + 0.12 * b;
    final double totalNorm = 1.0 + w2 + w3 + w4 + w5;

    for (int i = 0; i < numSamples; i++) {
      if (i == 0 || i >= numSamples - 1) {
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
        final progress = (relIdx / releaseSamples).clamp(0.0, 1.0);
        env = 0.92 * 0.5 * (1.0 + math.cos(math.pi * progress));
      } else {
        final progress =
            (i - attackSamples) / math.max(1, (releaseStart - attackSamples));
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
  static Uint8List generateClickWav({bool isDownbeat = false}) {
    final double freq1 = isDownbeat ? 600.0 : 460.0;
    final double freq2 = freq1 * 2.15; // wood overtone
    const double durationSeconds = 0.026;
    const int sampleRate = 22050;
    final int numSamples = (sampleRate * durationSeconds).round();
    const int padSamples = 200;
    final int totalSamples = numSamples + padSamples;
    final byteData = _wave(totalSamples, sampleRate);
    final int attackSamples = (sampleRate * 0.003).round(); // 3ms smooth attack

    for (int i = 0; i < numSamples; i++) {
      if (i == 0 || i >= numSamples - 1) {
        byteData.setInt16(44 + i * 2, 0, Endian.little);
        continue;
      }

      final double t = i / sampleRate;
      final double decay = math.exp(-t * 130.0);

      // Hann attack ramp to completely eliminate digital click/pop
      double env = decay;
      if (i < attackSamples) {
        env *= 0.5 * (1.0 - math.cos(math.pi * i / attackSamples));
      }
      if (i >= numSamples - 20) {
        final progress = (numSamples - 1 - i) / 20.0;
        env *= progress.clamp(0.0, 1.0);
      }

      final double tone =
          (math.sin(2 * math.pi * freq1 * t) * 0.80 +
          math.sin(2 * math.pi * freq2 * t) * 0.20);
      // Gentle, pleasant, woodblock volume (calibrated to 0.36)
      final double wave = tone * env * 0.36;

      final int sampleInt16 = (wave.clamp(-1.0, 1.0) * 32767).round();
      byteData.setInt16(44 + i * 2, sampleInt16, Endian.little);
    }

    return byteData.buffer.asUint8List();
  }

  /// Bowing demonstrations use per-stroke envelopes and a continuous phase
  /// on slurred passages.
  static Uint8List generatePhraseWav({
    required List<BowingPhraseNote> notes,
    required String articulationType,
    int sampleRate = 22050,
  }) {
    if (notes.isEmpty) {
      throw ArgumentError('空乐句');
    }

    double totalDuration = 0.0;
    for (final n in notes) {
      totalDuration += n.durationSeconds;
    }

    final int numSamples = math.max(1, (sampleRate * totalDuration).round());
    const int padSamples = 300;
    final int totalSamples = numSamples + padSamples;
    final byteData = _wave(totalSamples, sampleRate);
    final Float64List buffer = Float64List(totalSamples);

    if (articulationType == 'legato') {
      // LEGATO: continuous line with portamento transitions
      double phase = 0.0;
      final double totalPhraseDuration = notes.fold(
        0.0,
        (sum, n) => sum + n.durationSeconds,
      );
      final int totalPhraseSamples = (sampleRate * totalPhraseDuration).round();

      for (int i = 0; i < totalPhraseSamples && i < numSamples; i++) {
        final double t = i / sampleRate;

        double accumulated = 0.0;
        int noteIdx = 0;
        double noteLocalTime = 0.0;

        for (int k = 0; k < notes.length; k++) {
          if (t < accumulated + notes[k].durationSeconds ||
              k == notes.length - 1) {
            noteIdx = k;
            noteLocalTime = t - accumulated;
            break;
          }
          accumulated += notes[k].durationSeconds;
        }

        final currentNote = notes[noteIdx];
        double currentFreq = currentNote.frequency;

        const double transTime = 0.045;
        if (noteIdx < notes.length - 1 &&
            noteLocalTime > currentNote.durationSeconds - transTime) {
          final nextNote = notes[noteIdx + 1];
          final progress =
              (noteLocalTime - (currentNote.durationSeconds - transTime)) /
              transTime;
          final blend = 0.5 * (1.0 - math.cos(math.pi * progress));
          currentFreq =
              currentNote.frequency +
              (nextNote.frequency - currentNote.frequency) * blend;
        }

        final double vib = 1.0 + 0.014 * math.sin(2 * math.pi * 5.2 * t);
        final double effectiveFreq = currentFreq * vib;

        phase += 2 * math.pi * effectiveFreq / sampleRate;

        double env = 1.0;
        const double attackS = 0.07;
        const double releaseS = 0.12;
        if (t < attackS) {
          env = 0.5 * (1.0 - math.cos(math.pi * t / attackS));
        } else if (t > totalPhraseDuration - releaseS) {
          final rel = (totalPhraseDuration - t) / releaseS;
          env = 0.5 * (1.0 - math.cos(math.pi * rel.clamp(0.0, 1.0)));
        }

        final double s1 = math.sin(phase);
        final double s2 = 0.50 * math.sin(2 * phase);
        final double s3 = 0.28 * math.sin(3 * phase);
        final double s4 = 0.12 * math.sin(4 * phase);
        final double raw = (s1 + s2 + s3 + s4) / 1.90 * env * 0.95;
        buffer[i] = _softSaturate(raw);
      }
    } else if (articulationType == 'martele') {
      int currentSampleOffset = 0;
      for (final note in notes) {
        final double playDuration = note.durationSeconds * 0.58;
        final double restDuration = note.durationSeconds * 0.42;
        final int playSamples = (sampleRate * playDuration).round();
        final int restSamples = (sampleRate * restDuration).round();

        for (
          int i = 0;
          i < playSamples && (currentSampleOffset + i) < numSamples;
          i++
        ) {
          final double t = i / sampleRate;
          double env = 1.0;
          if (t < 0.012) {
            env = 1.35 * (t / 0.012);
          } else {
            env = 1.35 * math.exp(-(t - 0.012) * 8.5);
          }
          if (i >= playSamples - 150) {
            env *= (playSamples - 1 - i) / 150.0;
          }

          final double s1 = math.sin(2 * math.pi * note.frequency * t);
          final double s2 = 0.65 * math.sin(4 * math.pi * note.frequency * t);
          final double s3 = 0.35 * math.sin(6 * math.pi * note.frequency * t);
          final double raw = (s1 + s2 + s3) / 2.0 * env * 0.92;
          buffer[currentSampleOffset + i] = _softSaturate(raw);
        }
        currentSampleOffset += playSamples + restSamples;
      }
    } else if (articulationType == 'spiccato' ||
        articulationType == 'sautille') {
      int currentSampleOffset = 0;
      for (final note in notes) {
        // Fit the attack and release inside the written note; adding a
        // fixed air gap to each short stroke drifts against the beat.
        final stepSamples = (sampleRate * note.durationSeconds).round();
        final bounceSamples = math.min(
          (sampleRate * 0.095).round(),
          (stepSamples * 0.8).round(),
        );
        final ramp = math.max(
          1,
          math.min(bounceSamples ~/ 3, (sampleRate * 0.005).round()),
        );
        for (
          int i = 0;
          i < bounceSamples && (currentSampleOffset + i) < numSamples;
          i++
        ) {
          final double t = i / sampleRate;
          final double x = (t - 0.025) / 0.035;
          final edge = math.min(i, bounceSamples - 1 - i);
          final env =
              math.exp(-x * x) *
              (edge >= ramp
                  ? 1.0
                  : 0.5 - 0.5 * math.cos(math.pi * edge / ramp));

          final double s1 = math.sin(2 * math.pi * note.frequency * t);
          final double s2 = 0.45 * math.sin(4 * math.pi * note.frequency * t);
          final double s3 = 0.20 * math.sin(6 * math.pi * note.frequency * t);
          final double raw = (s1 + s2 + s3) / 1.65 * env * 0.90;
          buffer[currentSampleOffset + i] = _softSaturate(raw);
        }
        currentSampleOffset += stepSamples;
      }
    } else if (articulationType == 'doubleStop') {
      int currentSampleOffset = 0;
      double phase1 = 0.0;
      double phase2 = 0.0;

      for (final note in notes) {
        final int noteSamples = (sampleRate * note.durationSeconds).round();
        final double freq1 = note.frequency;
        final double freq2 = note.secondFrequency ?? note.frequency;
        final fadeSamples = math.min(
          noteSamples ~/ 2,
          (sampleRate * 0.045).round(),
        );

        for (
          int i = 0;
          i < noteSamples && (currentSampleOffset + i) < numSamples;
          i++
        ) {
          double env = 1.0;
          if (i < fadeSamples) {
            env = 0.5 * (1.0 - math.cos(math.pi * i / fadeSamples));
          } else if (i >= noteSamples - fadeSamples) {
            final relIdx = (noteSamples - 1 - i).clamp(0, fadeSamples);
            env = 0.5 * (1.0 - math.cos(math.pi * relIdx / fadeSamples));
          }

          phase1 += 2 * math.pi * freq1 / sampleRate;
          phase2 += 2 * math.pi * freq2 / sampleRate;

          final double tone1 = (math.sin(phase1) + 0.45 * math.sin(2 * phase1));
          final double tone2 = (math.sin(phase2) + 0.45 * math.sin(2 * phase2));
          // Full acoustic presence: both strings saturated without digital clipping
          final double mixed = (tone1 * 0.72 + tone2 * 0.72) / 1.45 * env;
          buffer[currentSampleOffset + i] = _softSaturate(mixed * 1.15);
        }
        currentSampleOffset += noteSamples;
      }
    } else if (articulationType == 'tremolo') {
      // TREMOLO: Continuous phase accumulator across all strokes eliminates phase clicks and buzz!
      int currentSampleOffset = 0;
      double phase = 0.0;

      for (int stroke = 0; stroke < notes.length; stroke++) {
        final note = notes[stroke];
        final int strokeSamples = (sampleRate * note.durationSeconds).round();
        final strokeFade = math.min(
          strokeSamples ~/ 2,
          (sampleRate * 0.007).round(),
        );
        final bool isDownStroke = stroke % 2 == 0;
        final double dynamicFactor = 0.90 + 0.10 * (stroke / notes.length);

        for (
          int i = 0;
          i < strokeSamples && (currentSampleOffset + i) < numSamples;
          i++
        ) {
          double env = dynamicFactor;
          if (i < strokeFade) {
            env *= 0.5 * (1.0 - math.cos(math.pi * i / strokeFade));
          } else if (i >= strokeSamples - strokeFade) {
            final relIdx = strokeSamples - 1 - i;
            env *= 0.5 * (1.0 - math.cos(math.pi * relIdx / strokeFade));
          }

          phase += 2 * math.pi * note.frequency / sampleRate;
          if (phase > 2000 * math.pi) phase -= 2000 * math.pi;

          final double strokeAccent = isDownStroke ? 1.08 : 0.94;
          final double s1 = math.sin(phase);
          final double s2 = 0.48 * math.sin(2 * phase);
          final double s3 = 0.22 * math.sin(3 * phase);
          final double rawStroke = (s1 + s2 + s3) / 1.70 * env * strokeAccent;
          buffer[currentSampleOffset + i] = _softSaturate(rawStroke * 1.15);
        }
        currentSampleOffset += strokeSamples;
      }
    } else {
      // DÉTACHÉ / STRING CROSSING / SAUTILLÉ
      int currentSampleOffset = 0;
      double phase = 0.0;
      for (final note in notes) {
        final int noteSamples = (sampleRate * note.durationSeconds).round();
        final double freq = note.frequency;
        final int attSamples = math.max(
          1,
          (sampleRate * math.min(0.035, note.durationSeconds * 0.12)).round(),
        );
        final int relSamples = math.max(
          1,
          (sampleRate * math.min(0.050, note.durationSeconds * 0.18)).round(),
        );
        final int relStart = noteSamples - relSamples;

        for (
          int i = 0;
          i < noteSamples && (currentSampleOffset + i) < numSamples;
          i++
        ) {
          double env = 1.0;
          if (i < attSamples) {
            env = 0.5 * (1.0 - math.cos(math.pi * i / attSamples));
          } else if (i >= relStart) {
            final relIdx = noteSamples - 1 - i;
            env = 0.5 * (1.0 - math.cos(math.pi * relIdx / relSamples));
          }

          phase += 2 * math.pi * freq / sampleRate;
          final double s1 = math.sin(phase);
          final double s2 = 0.50 * math.sin(2 * phase);
          final double s3 = 0.25 * math.sin(3 * phase);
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

  /// Public synchronous synthesis for inspection/export. Playback uses the
  /// same renderer with bounded, streamed writes on a background isolate.
  static Uint8List generateScoreWav({
    required MusicalScore score,
    double tempoBpm = 60.0,
    int sampleRate = 22050,
    double volume = 0.92,
    bool includeMelody = true,
    bool includeMetronome = false,
  }) {
    final output = BytesBuilder(copy: false);
    final wave = ScoreWave(
      score: score,
      tempoBpm: tempoBpm,
      sampleRate: sampleRate,
      volume: volume,
      includeMelody: includeMelody,
      includeMetronome: includeMetronome,
    );
    for (final chunk in wave.chunks()) {
      output.add(chunk);
    }
    return output.takeBytes();
  }

  Future<File> _scoreFile(
    MusicalScore score,
    double tempoBpm,
    bool includeMelody,
    bool includeMetronome,
    int startIndex,
    int? endIndex,
    bool loop,
  ) {
    final wave = ScoreWave(
      score: score,
      tempoBpm: tempoBpm,
      startIndex: startIndex,
      endIndex: endIndex,
      loop: loop,
      loopBufferSeconds: 120,
      includeMelody: includeMelody,
      includeMetronome: includeMetronome,
    );
    // Keep the score object and exact BPM as the cache key. Imported scores
    // can have the same filename/id, and fractional tempi must not collide.
    final key = (
      score,
      tempoBpm,
      includeMelody,
      includeMetronome,
      startIndex,
      endIndex,
      loop,
    );
    return _scores.get(key, wave.chunks);
  }

  /// Pre-render during the count-in. Does not start, stop or initialize a
  /// player. The caller can cancel its countdown on a render or I/O error.
  Future<void> prepareScore(
    MusicalScore score, {
    required double tempoBpm,
    required bool includeMelody,
    required bool includeMetronome,
    int startIndex = 0,
    int? endIndex,
    bool loop = false,
  }) async {
    await _scoreFile(
      score,
      tempoBpm,
      includeMelody,
      includeMetronome,
      startIndex,
      endIndex,
      loop,
    );
  }

  Future<bool> playScore(
    MusicalScore score, {
    double tempoBpm = 60.0,
    int startPositionMs = 0,
    int startIndex = 0,
    int? endIndex,
    bool loop = false,
    bool includeMelody = true,
    bool includeMetronome = false,
    double volume = 0.95,
  }) async {
    _lastError = null;
    if (!isAudioEnabled) return false;
    return _score.play(
      () => _scoreFile(
        score,
        tempoBpm,
        includeMelody,
        includeMetronome,
        startIndex,
        endIndex,
        loop,
      ),
      volume: volume,
      startMs: startPositionMs,
      loop: loop,
    );
  }

  Future<void> pauseScore() => _score.pause();
  Future<void> resumeScore() => _score.resume();
  Future<void> seekScore(Duration position) => _score.seek(position);

  Future<void> playMidiNote(
    int midi, {
    double durationSeconds = 0.6,
    double volume = 0.90,
  }) async {
    if (midi <= 0) return;
    await playCustomTone(
      frequency: NoteConverter.midiToFrequency(midi),
      durationSeconds: durationSeconds,
      volume: volume,
    );
  }

  // Static factories keep callbacks sent to the isolate free of platform
  // channels, plugin objects and the service's stream controllers.
  static Iterable<Uint8List> Function() _toneRenderer(
    double frequency,
    double duration,
    double brightness,
  ) =>
      () => [
        generateToneWav(
          frequency: frequency,
          durationSeconds: duration,
          brightness: brightness,
        ),
      ];

  Future<void> preloadScoreNotes(MusicalScore score) async {
    if (!isAudioEnabled) return;
    // Whole-score playback never uses these files. Warm just the first
    // audition so preloading cannot flood the worker while the score starts.
    for (final note in score.allNotes) {
      if (note.isRest || note.midi <= 0) continue;
      final hz = NoteConverter.midiToFrequency(note.midi);
      try {
        await _tones.get((hz, 0.8, 0.6), _toneRenderer(hz, 0.8, 0.6));
      } catch (error) {
        // Optional optimization. A real playback request will retry.
        debugPrint('Reference tone preloading failed: $error');
      }
      break;
    }
  }

  Future<void> playCustomTone({
    required double frequency,
    double durationSeconds = 0.8,
    double volume = 0.90,
    double brightness = 0.6,
  }) async {
    if (!isAudioEnabled || frequency <= 0 || durationSeconds <= 0) return;
    _lastError = null;
    final render = _toneRenderer(frequency, durationSeconds, brightness);
    await _preview.play(
      () => _tones.get((frequency, durationSeconds, brightness), render),
      volume: volume,
    );
  }

  static Iterable<Uint8List> Function() _phraseRenderer(
    BowingTechnique technique,
  ) =>
      () => [
        generatePhraseWav(
          notes: technique.phraseNotes,
          articulationType: technique.articulationType,
        ),
      ];

  Future<void> playBowingPhrase(BowingTechnique technique) async {
    if (!isAudioEnabled) return;
    _lastError = null;
    final render = _phraseRenderer(technique);
    await _preview.play(() => _tones.get(technique, render), volume: 0.92);
  }

  static Iterable<Uint8List> Function() _clickRenderer(bool strong) =>
      () => [generateClickWav(isDownbeat: strong)];

  Future<void> playClick({bool isDownbeat = false}) async {
    if (!isAudioEnabled) return;
    _lastError = null;
    final render = _clickRenderer(isDownbeat);
    await _click.play(() => _clicks.get(isDownbeat, render), volume: 0.38);
  }

  Future<void> stop() async {
    await Future.wait([_score.stop(), _preview.stop(), _click.stop()]);
  }

  Future<void> dispose() async {
    await Future.wait([_score.dispose(), _preview.dispose(), _click.dispose()]);
    await Future.wait([
      _positions.close(),
      _completions.close(),
      _errors.close(),
    ]);
  }
}
