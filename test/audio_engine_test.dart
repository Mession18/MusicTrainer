import 'package:cello_practice/core/audio/cello_bank.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:cello_practice/core/audio/audio_playback.dart';
import 'package:cello_practice/core/audio/note_converter.dart';
import 'package:cello_practice/core/audio/pitch_detector.dart';
import 'package:cello_practice/core/audio/practice_take.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/audio/tone_audio_service.dart';
import 'package:cello_practice/core/cello/bowing_techniques.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter_test/flutter_test.dart';

ScoreNote _note(
  int id,
  double start,
  double length, {
  int midi = 57,
  bool rest = false,
}) => ScoreNote(
  id: id,
  midi: midi,
  noteName: 'A',
  octave: 3,
  durationBeats: length,
  startBeat: start,
  measureNumber: 1,
  isRest: rest,
);

MusicalScore _score(List<ScoreMeasure> measures) => MusicalScore(
  id: 'test',
  title: 'test',
  composer: 'test',
  measures: measures,
);

Int16List _pcm(Uint8List wave) {
  final header = ByteData.sublistView(wave);
  expect(header.getUint32(40, Endian.little), wave.length - 44);
  expect(header.getUint32(4, Endian.little), wave.length - 8);
  return Int16List.sublistView(wave, 44);
}

double _rms(Int16List samples, int start, int duration) {
  double energy = 0;
  for (var i = start; i < start + duration; i++) {
    energy += samples[i] * samples[i];
  }
  return math.sqrt(energy / duration);
}

void main() {
  test(
    'in-memory clip uses the same transport and progress resets on completion',
    () async {
      final player = _FakePlayer();
      final take = PracticeTake(createPlayer: () async => player)
        ..add(Uint8List(8820), noteIndex: 1)
        ..add(Uint8List(22050), noteIndex: 2);
      final clip = take.clip(1, 1)!;
      await take.replay(clip);
      expect((player.source as BytesSource).bytes.length, 8820 + 44);
      expect(take.position.value?.clip, clip);
      player.positions.add(const Duration(milliseconds: 50));
      expect(take.position.value?.elapsed.inMilliseconds, 50);
      player.complete.add(null);
      expect(take.position.value, isNull);
      await take.replay();
      expect((player.source as BytesSource).bytes.length, 8820 + 22050 + 44);
      final pending = take.replay(clip);
      take.stop();
      await pending;
      expect(take.position.value, isNull);
      expect(player.played, ['bytes', 'bytes']);
      take.clear();
    },
  );
  test(
    'rate changes target the playing file only, restore base speed after stop and completion',
    () async {
      final player = _FakePlayer();
      final channel = PlaybackChannel(
        createPlayer: () async => player,
        onError: (e, s) => fail(e.toString()),
      );
      addTearDown(channel.dispose);
      expect(await channel.changeRate(1.05), isFalse);
      await channel.play(() async => File('a'), volume: 0, loop: true);
      expect(await channel.changeRate(.83), isFalse);
      expect(await channel.changeRate(.96), isTrue);
      expect(player.rates, [.96]);
      final pending = channel.changeRate(1.04);
      await channel.stop();
      expect(await pending, isFalse);
      expect(player.rates, [.96, 1]);
      await channel.play(() async => File('b'), volume: 0);
      expect(await channel.changeRate(1.08), isTrue);
      player.state = PlayerState.completed;
      player.complete.add(null);
      await channel.play(() async => File('c'), volume: 0);
      expect(player.rates, [.96, 1, 1.08, 1]);
      player.noRate = true;
      expect(await channel.changeRate(1.02), isFalse);
      expect(player.rates.last, 1);
      expect(channel.playing, isTrue);
    },
  );
  test(
    'frozen positions fail once, retry, seek, pause and completion remain independent',
    () async {
      final player = _FakePlayer();
      final errors = <Object>[];
      final lost = Completer<void>();
      final channel = PlaybackChannel(
        createPlayer: () async => player,
        onPosition: (_) {},
        onError: (e, _) {
          errors.add(e);
          if (!lost.isCompleted) lost.complete();
        },
        progressTimeout: const Duration(milliseconds: 200),
      );
      addTearDown(channel.dispose);
      expect(
        await channel.play(() async => File('stalled'), volume: .75),
        isTrue,
      );
      const frozen = Duration(milliseconds: 350);
      player.positions.add(frozen);
      final duplicates = Timer.periodic(const Duration(milliseconds: 30), (_) {
        player.positions.add(frozen);
      });
      addTearDown(duplicates.cancel);
      await lost.future.timeout(const Duration(seconds: 4));
      duplicates.cancel();
      await channel.stop();
      expect(channel.playing, isFalse);
      expect(errors.single, isA<TimeoutException>());
      expect(await channel.play(() async => File('retry'), volume: .5), isTrue);
      for (int i = 1; i <= 6; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 42));
        player.positions.add(Duration(milliseconds: i * 42));
      }
      expect(channel.playing, isTrue);
      await channel.seek(const Duration(milliseconds: 500));
      await channel.pause();
      await Future<void>.delayed(const Duration(milliseconds: 260));
      expect(player.state, PlayerState.paused);
      await channel.resume();
      expect(player.volume, closeTo(.5, 1e-6));
      expect(channel.playing, isTrue);
      player.state = PlayerState.completed;
      player.complete.add(null);
      await Future<void>.delayed(const Duration(milliseconds: 260));
      expect(errors, hasLength(1));
    },
  );

  final bank = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());
  test('A–B cycles share continuous PCM and map back to the written beat', () {
    final score = _score([
      ScoreMeasure(number: 1, notes: [_note(0, 0, 4)]),
    ]);
    final clip = ScoreWave(
      cello: bank,
      score: score,
      tempoBpm: 60,
      includeMelody: true,
      includeMetronome: true,
      loop: true,
      loopBufferSeconds: 12,
    );
    final bytes = BytesBuilder(copy: false);
    clip.chunks().forEach(bytes.add);
    final pcm = _pcm(bytes.takeBytes());
    const n = scoreSampleRate * 4;
    expect(pcm.length, n * 3);
    for (int pass = 1; pass < 3; pass++) {
      expect(pcm[pass * n - 1], 0);
      expect(pcm[pass * n], 0);
      expect(
        pcm.sublist(n * pass, n * pass + 800),
        orderedEquals(pcm.take(800)),
      );
    }
    expect(scoreBeatAt(const Duration(seconds: 8), 60, 4, loop: true), 0);
    expect(
      scoreBeatAt(const Duration(milliseconds: 8500), 60, 4, loop: true),
      .5,
    );
    expect(scoreBeatAt(const Duration(seconds: 8), 60, 4, loop: false), 8);
  });

  test('native loops contain an exact number of beats with no guard gap', () {
    final score = _score([
      ScoreMeasure(
        number: 1,
        notes: [_note(0, 0, .5), _note(1, .5, 1.5), _note(2, 2, 2)],
      ),
    ]);
    final clip = ScoreWave(
      cello: bank,
      score: score,
      tempoBpm: 90,
      sampleRate: 24000,
      includeMelody: true,
      includeMetronome: true,
      startIndex: 1,
      endIndex: 1,
      loop: true,
    );
    final bytes = BytesBuilder(copy: false);
    clip.chunks().forEach(bytes.add);
    final pcm = _pcm(bytes.takeBytes());
    expect(pcm.length, 24000);
    expect(pcm.first, 0);
    expect(pcm.last.abs(), lessThan(2));
    expect(_rms(pcm, 22000, 1000), greaterThan(1000));
  });

  test(
    'leaving a native loop restores release before replacing the track',
    () async {
      final player = _FakePlayer();
      final channel = PlaybackChannel(
        createPlayer: () async => player,
        onError: (e, _) => fail('$e'),
      );
      addTearDown(channel.dispose);
      expect(
        await channel.play(() async => File('loop'), volume: .7, loop: true),
        isTrue,
      );
      expect(player.releaseMode, ReleaseMode.loop);
      expect(await channel.play(() async => File('demo'), volume: .7), isTrue);
      expect(player.stoppedWith, ReleaseMode.release);
      expect(player.releaseMode, ReleaseMode.release);
      expect(player.played, ['loop', 'demo']);
    },
  );

  test('the A–B file contains only the selected beat and silent tail', () {
    final score = _score([
      ScoreMeasure(
        number: 1,
        notes: [
          _note(0, 0, 1, midi: 36),
          _note(1, 1, 1),
          _note(2, 2, 1, midi: 60),
        ],
      ),
    ]);
    final clip = ScoreWave(
      cello: bank,
      score: score,
      tempoBpm: 60,
      sampleRate: 24000,
      includeMelody: true,
      includeMetronome: true,
      startIndex: 1,
      endIndex: 1,
    );
    final bytes = BytesBuilder(copy: false);
    clip.chunks().forEach(bytes.add);
    final pcm = _pcm(bytes.takeBytes());
    expect(pcm.length, 27000);
    expect(pcm.first, 0);
    expect(_rms(pcm, 700, 2000), greaterThan(1000));
    expect(pcm[23999].abs(), lessThan(2));
    expect(pcm.skip(24000), everyElement(0));
  });

  test(
    'YIN resolves C2 through C6 within one cent, including G4, B4 and C5',
    () {
      final detector = YinPitchDetector();
      for (int midi = 36; midi <= 84; midi++) {
        final hz = NoteConverter.midiToFrequency(midi);
        final wave = Int16List.fromList(
          List.generate(
            2048,
            (i) => (20000 * math.sin(2 * math.pi * i * hz / 44100)).round(),
          ),
        );
        final result = detector.getPitch(wave);
        expect(result, isNotNull, reason: 'MIDI $midi');
        expect(
          NoteConverter.calculateCents(result!.pitch, hz).abs(),
          lessThan(1),
          reason: 'MIDI $midi',
        );
      }
      expect(detector.getPitch(Int16List(2048)), isNull);
    },
  );

  test('a long tone sustains until release and fades to digital silence', () {
    final pcm = _pcm(
      ToneAudioService.generateToneWav(
        cello: bank,
        frequency: 220,
        durationSeconds: 5,
        sampleRate: 22050,
      ),
    );
    expect(pcm.first, 0);
    expect(_rms(pcm, 22050 * 5 - 5000, 2000), greaterThan(1000));
    expect(pcm.skip(22050 * 5), everyElement(0));
    expect(pcm[22050 * 5 - 2].abs(), lessThan(2));
  });

  test(
    'fast notes survive block boundaries and stop before a written rest',
    () {
      final notes = <ScoreNote>[
        _note(0, 0, 4),
        for (var i = 0; i < 16; i++)
          _note(i + 1, 4 + i * 0.25, 0.25, midi: i.isEven ? 50 : 57),
        _note(17, 8, 1, rest: true),
      ];
      final score = _score([ScoreMeasure(number: 1, notes: notes)]);
      const rate = 24000;
      const beat = rate ~/ 2;
      final pcm = _pcm(
        ToneAudioService.generateScoreWav(
          cello: bank,
          score: score,
          tempoBpm: 120,
          sampleRate: rate,
        ),
      );
      for (var i = 0; i < 16; i++) {
        final start = 4 * beat + i * beat ~/ 4;
        expect(
          _rms(pcm, start + 400, 1800),
          greaterThan(1000),
          reason: 'note $i',
        );
      }
      expect(_rms(pcm, 8 * beat, beat), 0);
      expect(pcm.length, 9 * beat + rate ~/ 8);
      expect(_rms(pcm, 9 * beat, rate ~/ 8), 0);
      for (var i = 1; i < 8 * beat; i++) {
        final jump = (pcm[i] - pcm[i - 1]).abs();
        if (jump > 5000) fail('sample discontinuity at $i ($jump)');
      }
      expect(pcm.take(beat), isNot(everyElement(0)));
    },
  );

  test('repeated notes have a small attack dip without a silent gap', () {
    final score = _score([
      ScoreMeasure(number: 1, notes: [_note(1, 0, 1), _note(2, 1, 1)]),
    ]);
    final pcm = _pcm(
      ToneAudioService.generateScoreWav(cello: bank, score: score),
    );
    final sustain = _rms(pcm, 16000, 1000);
    final change = _rms(pcm, 22050 + 65, 100);
    expect(change, inExclusiveRange(sustain * 0.15, sustain * 0.8));
    expect(_rms(pcm, 23000, 1000), greaterThan(sustain * 0.9));
  });

  test('pickup, 6/8 downbeat and eighth clicks use the measure timeline', () {
    final score = _score([
      ScoreMeasure(
        number: 1,
        timeSignatureNumerator: 6,
        timeSignatureDenominator: 8,
        isPickup: true,
        notes: [_note(1, 0, 0.5)],
      ),
      ScoreMeasure(
        number: 2,
        timeSignatureNumerator: 6,
        timeSignatureDenominator: 8,
        notes: [_note(2, 0.5, 3)],
      ),
    ]);
    final pcm = _pcm(
      ToneAudioService.generateScoreWav(
        cello: bank,
        score: score,
        tempoBpm: 60,
        sampleRate: 22050,
        includeMetronome: true,
        includeMelody: false,
      ),
    );
    const eighth = 11025;
    expect(_rms(pcm, eighth, 500), greaterThan(_rms(pcm, 0, 500) * 1.2));
    for (int i = 0; i <= 6; i++) {
      expect(_rms(pcm, i * eighth, 500), greaterThan(300));
      expect(_rms(pcm, i * eighth + 1000, 500), 0);
    }
  });

  test(
    'all bowing demonstrations keep their written length and last stroke',
    () {
      const rate = 22050;
      for (final technique in CelloBowingPedagogy.techniques) {
        final pcm = _pcm(
          ToneAudioService.generatePhraseWav(
            cello: bank,
            notes: technique.phraseNotes,
            articulationType: technique.articulationType,
          ),
        );
        expect(pcm.first, 0);
        double time = 0;
        for (final n in technique.phraseNotes) {
          final at = (time * rate).round();
          expect(_rms(pcm, at, 1200), greaterThan(100), reason: technique.id);
          time += n.durationSeconds;
        }
        expect(pcm.length, (rate * time).round() + 300);
        expect(pcm.skip(pcm.length - 300), everyElement(0));
      }
    },
  );

  test(
    'count-in preparation surfaces render errors without opening a player',
    () async {
      final service = ToneAudioService();
      await expectLater(
        service.prepareScore(
          _score([]),
          tempoBpm: 80,
          includeMelody: true,
          includeMetronome: true,
        ),
        throwsArgumentError,
      );
      expect(service.scorePlayerState, PlayerState.stopped);
    },
  );

  test(
    'background cache publishes a complete WAV and coalesces duplicate renders',
    () async {
      final score = _score([
        ScoreMeasure(number: 1, notes: [_note(1, 0, 2)]),
      ]);
      final track = ScoreWave(
        cello: bank,
        score: score,
        tempoBpm: 79.5,
        includeMetronome: true,
        includeMelody: true,
      );
      final cache = WaveCache(
        'test_${DateTime.now().microsecondsSinceEpoch}',
        1,
      );
      final files = await Future.wait([
        cache.get('same', track.chunks),
        cache.get('same', () => throw StateError('duplicate render')),
      ]);
      addTearDown(() async {
        await files.first.delete();
      });
      expect(files.first.path, files.last.path);
      final fromDisk = await files.first.readAsBytes();
      final reference = ToneAudioService.generateScoreWav(
        cello: bank,
        score: score,
        tempoBpm: 79.5,
        includeMetronome: true,
      );
      expect(fromDisk, orderedEquals(reference));
    },
  );

  test(
    'stopping during initialization cannot start a delayed preview',
    () async {
      final created = Completer<AudioPlayer>();
      final started = Completer<void>();
      final player = _FakePlayer();
      final channel = PlaybackChannel(
        createPlayer: () {
          started.complete();
          return created.future;
        },
        onError: (e, _) => fail('$e'),
      );
      addTearDown(channel.dispose);
      final playing = channel.play(() async => File('early'), volume: 1);
      await started.future;
      final stopped = channel.stop();
      created.complete(player);
      expect(await playing, isFalse);
      await stopped;
      expect(player.played, isEmpty);
    },
  );

  test(
    'a replacement wins over an in-flight render and seek events stay local',
    () async {
      final player = _FakePlayer();
      final positions = <Duration>[];
      final channel = PlaybackChannel(
        createPlayer: () async => player,
        onPosition: positions.add,
        onError: (e, _) => fail('$e'),
      );
      addTearDown(channel.dispose);
      final rendering = Completer<void>();
      final oldFile = Completer<File>();
      final first = channel.play(() {
        rendering.complete();
        return oldFile.future;
      }, volume: 1);
      await rendering.future;
      final second = channel.play(
        () async => File('new'),
        volume: 0.7,
        startMs: 200,
      );
      oldFile.complete(File('old'));
      expect(await first, isFalse);
      expect(await second, isTrue);
      expect(player.played, ['new']);
      expect(player.mode, PlayerMode.mediaPlayer);
      expect(player.volume, closeTo(0.7, 1e-6));
      player.positions.add(const Duration(milliseconds: 300));
      await channel.seek(const Duration(milliseconds: 100));
      await channel.stop();
      expect(positions, [const Duration(milliseconds: 300)]);
      expect(player.state, PlayerState.stopped);
      expect(player.volume, 0);
    },
  );

  test(
    'a failed request reports failure once and the next request works',
    () async {
      final errors = <Object>[];
      final channel = PlaybackChannel(
        createPlayer: () async => _FakePlayer(),
        onError: (e, _) => errors.add(e),
      );
      addTearDown(channel.dispose);
      expect(
        await channel.play(() async => throw StateError('IO'), volume: 1),
        isFalse,
      );
      expect(errors, hasLength(1));
      expect(await channel.play(() async => File('ok'), volume: 1), isTrue);
      expect(channel.state, PlayerState.playing);
    },
  );
}

class _FakePlayer implements AudioPlayer {
  final positions = StreamController<Duration>.broadcast(sync: true);
  final complete = StreamController<void>.broadcast(sync: true);
  final played = <String>[];
  final rates = <double>[];
  bool noRate = false;
  @override
  Future<void> setPlaybackRate(double value) async {
    if (noRate && value != 1) throw UnsupportedError('rate');
    rates.add(value);
  }

  @override
  set positionUpdater(dynamic updater) {}
  @override
  Stream<Duration> get onPositionChanged => positions.stream;
  @override
  Stream<void> get onPlayerComplete => complete.stream;
  @override
  PlayerMode mode = PlayerMode.lowLatency;
  @override
  Source? source;
  @override
  PlayerState state = PlayerState.stopped;
  @override
  double volume = 1;

  @override
  ReleaseMode releaseMode = ReleaseMode.release;
  ReleaseMode? stoppedWith;
  @override
  Future<void> setReleaseMode(ReleaseMode mode) async {
    releaseMode = mode;
  }

  @override
  Future<void> setPlayerMode(PlayerMode mode) async {
    this.mode = mode;
  }

  @override
  Future<void> setVolume(double v) async {
    volume = v;
  }

  @override
  Future<void> setSource(Source source) async {
    this.source = source;
    positions.add(Duration.zero);
  }

  @override
  Future<void> seek(Duration position) async {
    positions.add(position);
  }

  @override
  Future<void> pause() async {
    state = PlayerState.paused;
  }

  @override
  Future<void> resume() async {
    state = PlayerState.playing;
    played.add(
      source is BytesSource ? 'bytes' : (source as DeviceFileSource).path,
    );
  }

  @override
  Future<void> stop() async {
    stoppedWith = releaseMode;
    state = PlayerState.stopped;
    source = null;
    positions.add(Duration.zero);
  }

  @override
  Future<void> dispose() async {
    await complete.close();
    await positions.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
