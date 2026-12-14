import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show rootBundle;
import 'cello_bank.dart';
import '../instruments/instrument.dart';
import 'piano_bank.dart';

import '../cello/bowing_techniques.dart';
import '../score/piano_part.dart';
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
    _lastError = switch (error) {
      TimeoutException() => '播放设备没有响应，请检查耳机或扬声器后重试。',
      ArgumentError() => '音频参数或乐谱时值无效，请检查曲谱。',
      _ => '无法播放音频，请检查音频输出和可用存储空间后重试。',
    };
    if (!_errors.isClosed) _errors.add(_lastError!);
  }

  static ByteData _wave(int samples, int rate) {
    final bytes = Uint8List(44 + 2 * samples);
    bytes.setAll(0, waveHeader(samples, rate));
    return ByteData.sublistView(bytes);
  }

  final _loading = <Instrument, Future<CelloBank>>{};
  Future<PianoBank>? _pianoLoading;
  Future<CelloBank> _instrument([Instrument kind = Instrument.cello]) =>
      _loading[kind] ??= _loadBank(kind);

  Future<CelloBank> _loadBank(Instrument kind) async {
    final (first, last) = switch (kind) {
      Instrument.violin => (54, 90),
      Instrument.viola => (48, 87),
      Instrument.cello => (36, 84),
      Instrument.piano => throw ArgumentError('钢琴需使用钢琴音源'),
    };
    try {
      final asset = await rootBundle.load('assets/audio/${kind.name}.bank');
      return CelloBank.decode(
        Uint8List.sublistView(asset),
        first: first,
        last: last,
      );
    } catch (_) {
      _loading.remove(kind);
      rethrow;
    }
  }

  Future<PianoBank> _loadPiano() async {
    try {
      final asset = await rootBundle.load(PianoBank.asset);
      return PianoBank.decode(Uint8List.sublistView(asset));
    } catch (_) {
      _pianoLoading = null;
      rethrow;
    }
  }

  static Uint8List _finish(Float32List mix, int rate, int guard) {
    final wave = _wave(mix.length + guard, rate);
    for (var i = 0; i < mix.length; i++) {
      final x = mix[i];
      final value = x / math.sqrt(1 + x * x);
      wave.setInt16(44 + 2 * i, (value * 32000).round(), Endian.little);
    }
    return wave.buffer.asUint8List();
  }

  /// Keep the recorded attack and a steady pitch for reference notes.
  static Uint8List generateToneWav({
    required CelloBank cello,
    required double frequency,
    required double durationSeconds,
    int sampleRate = scoreSampleRate,
    double volume = .90,
    double brightness = .6,
  }) {
    if (!durationSeconds.isFinite || durationSeconds <= 0 || sampleRate <= 0) {
      throw ArgumentError('采样率和时长必须为正数');
    }
    final frames = math.max(1, (durationSeconds * sampleRate).round());
    final mix = Float32List(frames);
    cello
        .stroke(
          frequency: frequency,
          rate: sampleRate,
          frames: frames,
          variant: 0,
          gain: volume,
          brightness: brightness,
          attack: math.min((sampleRate * .012).round(), frames ~/ 4),
          release: math.min((sampleRate * .110).round(), frames ~/ 3),
        )
        .mix(mix, 0);
    return _finish(mix, sampleRate, 250);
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

  /// A small articulated phrase, using alternate takes of the same instrument.
  /// Its timing comes from cumulative durations so the last stroke never drifts.
  static Uint8List generatePhraseWav({
    required CelloBank cello,
    required List<BowingPhraseNote> notes,
    required String articulationType,
    int sampleRate = scoreSampleRate,
  }) {
    if (notes.isEmpty || sampleRate <= 0) throw ArgumentError('无效的乐句');
    final seconds = notes.fold<double>(0, (s, n) => s + n.durationSeconds);
    final mix = Float32List((seconds * sampleRate).round());
    final connected = articulationType == 'legato';
    final bounced =
        articulationType == 'sautille' || articulationType == 'spiccato';
    final accent = articulationType == 'martele';
    final tremolo = articulationType == 'tremolo';
    double time = 0;
    int start = 0, previousTail = 0;
    for (int i = 0; i < notes.length; i++) {
      final note = notes[i];
      time += note.durationSeconds;
      final stop = (time * sampleRate).round();
      final step = stop - start;
      if (step < 1) throw ArgumentError('无效的乐句时值');
      final last = i == notes.length - 1;
      final tail = connected && !last
          ? math.min(
              (.078 * sampleRate).round(),
              (notes[i + 1].durationSeconds * sampleRate / 3).round(),
            )
          : 0;
      final fraction = switch (articulationType) {
        'martele' => .67,
        'spiccato' => .73,
        'sautille' => .82,
        'detache' => .96,
        'crossing' => .98,
        _ => 1.0,
      };
      final count = math.max(1, (step * fraction).round()) + tail;
      final short = bounced || accent || tremolo;
      final attack = previousTail > 0
          ? previousTail
          : math.min(count ~/ 4, (sampleRate * (short ? .003 : .014)).round());
      final release = tail > 0
          ? tail
          : math.min(
              count ~/ 3,
              (sampleRate *
                      (tremolo
                          ? .004
                          : bounced
                          ? .019
                          : accent
                          ? .038
                          : .075))
                  .round(),
            );
      void add(double hz, double gain, int take) {
        cello
            .stroke(
              frequency: hz,
              rate: sampleRate,
              frames: count,
              variant: take,
              gain: gain * (note.volume / .85).clamp(0, 1.2),
              attack: attack,
              release: release,
              legato: previousTail > 0,
              short: short,
              swell: connected,
              vibrato: connected && hz > 221,
            )
            .mix(mix, start);
      }

      if (note.secondFrequency case final double second) {
        add(note.frequency, .64, i);
        add(second, .64, i + 1);
      } else {
        add(
          note.frequency,
          accent
              ? 1.10
              : tremolo
              ? .80 + .20 * i / notes.length
              : .94,
          i,
        );
      }
      previousTail = tail;
      start = stop;
    }
    return _finish(mix, sampleRate, 300);
  }

  /// Public synchronous synthesis for inspection/export. Playback uses the
  /// same renderer with bounded, streamed writes on a background isolate.
  static Uint8List generateScoreWav({
    CelloBank? cello,
    PianoBank? pianoBank,
    List<PianoNote> piano = const [],
    double pianoVolume = .55,
    bool expressive = false,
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
      cello: cello,
      pianoBank: pianoBank,
      piano: piano,
      pianoVolume: pianoVolume,
      expressive: expressive,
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
    bool expressive,
    List<PianoNote> piano,
    double pianoVolume,
  ) async {
    if (score.allNotes.isEmpty) throw ArgumentError('无法播放空谱');
    final keyboard = includeMelody && score.instrument.isKeyboard;
    final backing = piano.isEmpty || !pianoVolume.isFinite || pianoVolume <= 0
        ? null
        : _PianoKey(piano, pianoVolume.clamp(0.0, 1.0));
    // Do not touch the sample asset for silent or click-only practice.
    final cello = includeMelody && !keyboard
        ? await _instrument(score.instrument)
        : null;
    final keys = backing == null && !keyboard
        ? null
        : await (_pianoLoading ??= _loadPiano());
    final wave = ScoreWave(
      cello: cello,
      pianoBank: keys,
      piano: backing?.notes ?? const [],
      pianoVolume: backing?.volume ?? 0,
      expressive: expressive,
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
      expressive,
      backing,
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
    bool expressive = false,
    List<PianoNote> piano = const [],
    double pianoVolume = .55,
  }) async {
    await _scoreFile(
      score,
      tempoBpm,
      includeMelody,
      includeMetronome,
      startIndex,
      endIndex,
      loop,
      expressive,
      piano,
      pianoVolume,
    );
  }

  Future<bool> playScore(
    MusicalScore score, {
    double tempoBpm = 60.0,
    int startPositionMs = 0,
    int startIndex = 0,
    int? endIndex,
    bool loop = false,
    bool expressive = false,
    List<PianoNote> piano = const [],
    double pianoVolume = .55,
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
        expressive,
        piano,
        pianoVolume,
      ),
      volume: volume,
      startMs: startPositionMs,
      loop: loop,
    );
  }

  Future<void> pauseScore() => _score.pause();
  Future<void> resumeScore() => _score.resume();
  Future<void> seekScore(Duration position) => _score.seek(position);
  Future<bool> setScoreRate(double rate) => _score.changeRate(rate);

  Future<void> playMidiNote(
    int midi, {
    Instrument instrument = Instrument.cello,
    double durationSeconds = 0.6,
    double volume = 0.90,
  }) async {
    if (midi <= 0 || !isAudioEnabled) return;
    if (instrument != Instrument.cello) {
      _lastError = null;
      await _preview.play(() async {
        final data = MusicalScore(
          id: 'reference',
          title: '参考音',
          composer: '',
          tempoBpm: 60,
          instrument: instrument,
          measures: [
            ScoreMeasure(
              number: 1,
              notes: [
                ScoreNote(
                  id: 0,
                  midi: midi,
                  noteName: NoteConverter.noteNames[midi % 12],
                  octave: midi ~/ 12 - 1,
                  durationBeats: durationSeconds,
                  startBeat: 0,
                  measureNumber: 1,
                  celloFingering: false,
                ),
              ],
            ),
          ],
        );
        final key = (instrument, midi, durationSeconds);
        return _tones.get(
          key,
          ScoreWave(
            score: data,
            tempoBpm: 60,
            includeMelody: true,
            includeMetronome: false,
            cello: instrument.isKeyboard ? null : await _instrument(instrument),
            pianoBank: instrument.isKeyboard
                ? await (_pianoLoading ??= _loadPiano())
                : null,
          ).chunks,
        );
      }, volume: volume);
      return;
    }
    await playCustomTone(
      frequency: NoteConverter.midiToFrequency(midi),
      durationSeconds: durationSeconds,
      volume: volume,
    );
  }

  // Static factories keep callbacks sent to the isolate free of platform
  // channels, plugin objects and the service's stream controllers.
  static Iterable<Uint8List> Function() _toneRenderer(
    CelloBank cello,
    double frequency,
    double duration,
    double brightness,
  ) =>
      () => [
        generateToneWav(
          cello: cello,
          frequency: frequency,
          durationSeconds: duration,
          brightness: brightness,
        ),
      ];

  Future<void> preloadScoreNotes(MusicalScore score) async {
    if (!isAudioEnabled || score.instrument != Instrument.cello) return;
    // Whole-score playback never uses these files. Warm just the first
    // audition so preloading cannot flood the worker while the score starts.
    for (final note in score.allNotes) {
      if (note.isRest || note.midi <= 0) continue;
      final hz = NoteConverter.midiToFrequency(note.midi);
      try {
        await _tones.get((
          hz,
          0.8,
          0.6,
        ), _toneRenderer(await _instrument(), hz, 0.8, 0.6));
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
    await _preview.play(
      () async => _tones.get(
        (frequency, durationSeconds, brightness),
        _toneRenderer(
          await _instrument(),
          frequency,
          durationSeconds,
          brightness,
        ),
      ),
      volume: volume,
    );
  }

  static Iterable<Uint8List> Function() _phraseRenderer(
    CelloBank cello,
    BowingTechnique technique,
  ) =>
      () => [
        generatePhraseWav(
          cello: cello,
          notes: technique.phraseNotes,
          articulationType: technique.articulationType,
        ),
      ];

  Future<void> playBowingPhrase(BowingTechnique technique) async {
    if (!isAudioEnabled) return;
    _lastError = null;
    await _preview.play(
      () async => _tones.get(
        technique,
        _phraseRenderer(await _instrument(), technique),
      ),
      volume: 0.92,
    );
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

/// A new arrangement can be assembled for each count-in. Match by content,
/// including dynamics, and snapshot mutable lists before any asynchronous I/O.
class _PianoKey {
  final List<PianoNote> notes;
  final double volume;
  _PianoKey(List<PianoNote> source, this.volume)
    : notes = List.unmodifiable(source);

  @override
  late final int hashCode = Object.hash(
    volume,
    Object.hashAll(
      notes.map(
        (n) => Object.hash(n.midi, n.startBeat, n.durationBeats, n.velocity),
      ),
    ),
  );

  @override
  bool operator ==(Object other) {
    if (other is! _PianoKey ||
        other.volume != volume ||
        other.notes.length != notes.length) {
      return false;
    }
    for (var i = 0; i < notes.length; i++) {
      final a = notes[i], b = other.notes[i];
      if (a.midi != b.midi ||
          a.startBeat != b.startBeat ||
          a.durationBeats != b.durationBeats ||
          a.velocity != b.velocity) {
        return false;
      }
    }
    return true;
  }
}
