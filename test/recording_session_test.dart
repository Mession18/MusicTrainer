import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cello_practice/core/audio/audio_recorder_service.dart';
import 'package:cello_practice/core/audio/note_converter.dart';
import 'package:cello_practice/core/audio/practice_take.dart';
import 'package:cello_practice/core/score/note_evidence.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';

/// Only the platform recorder is fake. The service starts its normal worker
/// isolate and uses its production PCM assembly and pitch detector.
class _Recorder implements AudioRecorder {
  final states = StreamController<RecordState>.broadcast(sync: true);
  final pcm = StreamController<Uint8List>.broadcast(sync: true);
  final promptShown = Completer<void>();
  final opening = Completer<void>();
  Completer<bool>? permission;
  Completer<void>? waitForNative;
  bool granted = true;
  int prompts = 0;
  int starts = 0;
  int stops = 0;
  bool running = false;
  RecordConfig? config;

  @override
  Future<bool> hasPermission({bool request = true}) async {
    prompts++;
    if (!promptShown.isCompleted) promptShown.complete();
    final pending = permission;
    return pending == null ? granted : await pending.future;
  }

  @override
  Future<Stream<Uint8List>> startStream(RecordConfig config) async {
    if (running) throw StateError('recorder was already running');
    starts++;
    this.config = config;
    if (!opening.isCompleted) opening.complete();
    await waitForNative?.future;
    running = true;
    return pcm.stream;
  }

  @override
  Stream<RecordState> onStateChanged() => states.stream;

  @override
  Future<String?> stop() async {
    stops++;
    running = false;
    // A native stop may also generate a final state change.
    if (!states.isClosed) states.add(RecordState.stop);
    return null;
  }

  @override
  Future<void> dispose() async {
    await states.close();
    await pcm.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Uint8List _sine(double hz, int samples) {
  final pcm = ByteData(samples * 2);
  for (int i = 0; i < samples; i++) {
    final sample = 20000 * math.sin(2 * math.pi * i * hz / 44100);
    pcm.setInt16(i * 2, sample.round(), Endian.little);
  }
  return pcm.buffer.asUint8List();
}

ScoreNote _note({bool rest = false}) => ScoreNote(
  id: 1,
  midi: 57,
  noteName: 'A',
  octave: 3,
  durationBeats: 1,
  startBeat: 0,
  measureNumber: 1,
  isRest: rest,
);

void main() {
  group('Recording ownership', () {
    late _Recorder input;
    late AudioRecorderService service;
    late Object a, b;

    setUp(() {
      input = _Recorder();
      service = AudioRecorderService.testing(input);
      a = Object();
      b = Object();
    });
    tearDown(() async {
      final permission = input.permission;
      if (permission != null && !permission.isCompleted) {
        permission.complete(false);
      }
      final native = input.waitForNative;
      if (native != null && !native.isCompleted) native.complete();
      await service.stop(a);
      await service.stop(b);
      await input.dispose();
    });

    test(
      'stop while permission is pending cancels the microphone request',
      () async {
        final gate = input.permission = Completer<bool>();
        final result = service.start(a);
        await input.promptShown.future;
        final stopped = service.stop(a);
        gate.complete(true);
        expect(await result, isFalse);
        await stopped;
        expect(service.state, AudioServiceState.stopped);
        expect(input.prompts, 1);
        expect(input.starts, 0);
        expect(input.stops, 0);
      },
    );

    test(
      'owner change while prompting prevents stale microphone startup',
      () async {
        final gate = input.permission = Completer<bool>();
        final first = service.start(a);
        await input.promptShown.future;
        final second = service.start(b);
        await service.stop(a);
        gate.complete(true);
        expect(await first, isFalse);
        expect(await second, isTrue);
        expect(input.starts, 1);
        await service.stop(a);
        expect(input.running, isTrue);
        expect(await service.start(b), isTrue);
        expect(input.starts, 1);
        await service.stop(b);
        expect(input.stops, 1);
      },
    );

    test(
      'duplicate requests cannot inherit an earlier owner’s recording state',
      () async {
        expect(await service.start(a), isTrue);
        input.granted = false;
        final first = service.start(b);
        final second = service.start(b);
        expect(await Future.wait([first, second]), [false, false]);
        expect(input.stops, 1);
        expect(input.starts, 1);
        expect(service.state, AudioServiceState.error);
        expect(service.lastError, isNotEmpty);
        input.granted = true;
        expect(await service.start(b), isTrue);
        expect(service.lastError, isNull);
      },
    );

    test(
      'native start finishing after stop is released before a new owner opens',
      () async {
        final gate = input.waitForNative = Completer<void>();
        final first = service.start(a);
        await input.opening.future;
        final stop = service.stop(a);
        final second = service.start(b);
        gate.complete();
        expect(await first, isFalse);
        await stop;
        expect(await second, isTrue);
        expect(input.starts, 2);
        expect(input.stops, 1);
        expect(input.running, isTrue);
        expect(service.state, AudioServiceState.recording);
      },
    );

    test(
      'worker detects G4 from odd chunks and PCM callbacks follow the owner',
      () async {
        final old = BytesBuilder();
        final current = BytesBuilder();
        expect(await service.start(a, onPcm: old.add), isTrue);
        input.pcm.add(Uint8List(7));
        final next = service.start(b, onPcm: current.add);
        input.pcm.add(
          Uint8List(11),
        ); // already released, even before native stop
        expect(await next, isTrue);
        expect(input.config!.encoder, AudioEncoder.pcm16bits);
        expect(input.config!.sampleRate, 44100);
        expect(input.config!.numChannels, 1);
        final stream = service.pitchStream
            .take(3)
            .toList()
            .timeout(const Duration(seconds: 5));
        final bytes = _sine(NoteConverter.midiToFrequency(67), 4096);
        input.pcm.add(Uint8List.sublistView(bytes, 0, 1));
        input.pcm.add(Uint8List.sublistView(bytes, 1, 4095));
        input.pcm.add(Uint8List.sublistView(bytes, 4095));
        final notes = await stream;
        expect(notes, hasLength(3));
        for (final note in notes) {
          expect(note?.midiNote, 67);
          expect(note!.cents.abs(), lessThan(1));
        }
        expect(old.length, 7);
        expect(current.takeBytes(), orderedEquals(bytes));
        await service.stop(b);
        expect(input.pcm.hasListener, isFalse);
        expect(input.states.hasListener, isFalse);
      },
    );

    test(
      'silent packets stay live, a stalled microphone releases and retries',
      () async {
        service = AudioRecorderService.testing(
          input,
          packetTimeout: const Duration(milliseconds: 240),
        );
        expect(await service.start(a), isTrue);
        for (int i = 0; i < 8; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 45));
          input.pcm.add(Uint8List(2048));
        }
        expect(service.state, AudioServiceState.recording);
        final stopped = service.stateStream.take(2).toList();
        input.pcm.add(Uint8List(0));
        expect(await stopped.timeout(const Duration(seconds: 4)), [
          AudioServiceState.error,
          AudioServiceState.stopped,
        ]);
        expect(input.stops, 1);
        expect(input.running, isFalse);
        expect(await service.start(b), isTrue);
        await service.stop(a);
        expect(input.running, isTrue);
        await service.stop(b);
        expect(input.stops, 2);
        expect(service.lastError, isNull);
      },
    );

    for (final interruption in [
      'state stream done',
      'pause',
      'stop',
      'stream error',
      'stream done',
    ]) {
      test(
        'unexpected $interruption reports the interruption and closes once',
        () async {
          expect(await service.start(a), isTrue);
          final states = service.stateStream
              .take(2)
              .toList()
              .timeout(const Duration(seconds: 5));
          switch (interruption) {
            case 'state stream done':
              await input.states.close();
            case 'pause':
              input.states.add(RecordState.pause);
            case 'stop':
              input.states.add(RecordState.stop);
            case 'stream error':
              input.pcm.addError(StateError('microphone disconnected'));
            case 'stream done':
              await input.pcm.close();
          }
          expect(await states, [
            AudioServiceState.error,
            AudioServiceState.stopped,
          ]);
          expect(service.lastError, isNotEmpty);
          expect(input.stops, 1);
          expect(input.running, isFalse);
          expect(input.pcm.hasListener, isFalse);
          await service.stop(a);
          expect(input.stops, 1);
        },
      );
    }
  });

  test(
    'odd PCM chunks retain the carry byte and reset discards partial frames',
    () {
      final processor = PcmPitchProcessor();
      final results = <NoteInfo?>[];
      final tone = _sine(220, 3072);
      for (int at = 0; at < tone.length; at += 113) {
        processor.add(
          Uint8List.sublistView(tone, at, math.min(at + 113, tone.length)),
          results.add,
        );
      }
      expect(results.map((e) => e?.midiNote), [57, 57]);
      processor.add(Uint8List(1), results.add);
      processor.reset();
      processor.add(Uint8List(4095), results.add);
      expect(results, hasLength(2));
      processor.add(Uint8List(1), results.add);
      expect(results.last, isNull);
      expect(results, hasLength(3));
    },
  );

  group('Opt-in practice replay', () {
    test(
      'short recordings do not play and dangling bytes are omitted from WAV',
      () async {
        final take = PracticeTake();
        take.add(Uint8List(4409));
        expect(take.available, isFalse);
        await take.replay();
        expect(take.wav().length, 44 + 4408);
        take.add(Uint8List(1));
        expect(take.available, isTrue);
        final pending = take.replay();
        take.stop(); // invalidate before opening the platform player
        await pending;
        expect(take.available, isTrue);
        take.clear();
        expect(take.available, isFalse);
        expect(take.wav().length, 44);
      },
    );

    test(
      'replay exports mono signed PCM with faded endpoints without changing the source',
      () {
        final take = PracticeTake();
        final raw = ByteData(6000);
        for (int i = 0; i < 3000; i++) {
          raw.setInt16(i * 2, -12000, Endian.little);
        }
        take.add(Uint8List.sublistView(raw, 0, 1));
        take.add(Uint8List.sublistView(raw, 1));
        final wave = take.wav();
        final data = ByteData.sublistView(wave);
        expect(String.fromCharCodes(wave.take(4)), 'RIFF');
        expect(data.getUint32(4, Endian.little), wave.length - 8);
        expect(data.getUint16(22, Endian.little), 1);
        expect(data.getUint32(24, Endian.little), 44100);
        expect(data.getUint16(34, Endian.little), 16);
        expect(data.getUint32(40, Endian.little), 6000);
        expect(data.getInt16(44, Endian.little), 0);
        expect(data.getInt16(44 + 2 * 110, Endian.little), -6000);
        expect(data.getInt16(44 + 2 * 220, Endian.little), -12000);
        expect(data.getInt16(wave.length - 2, Endian.little), 0);
        expect(raw.getInt16(0, Endian.little), -12000);
        expect(take.wav(), orderedEquals(wave));
      },
    );

    test('replay stops retaining audio at three minutes, even mid-chunk', () {
      final take = PracticeTake();
      expect(PracticeTake.maxBytes, 44100 * 2 * 180);
      final chunk = Uint8List(65536);
      for (
        int i = 0;
        i < PracticeTake.maxBytes + chunk.length;
        i += chunk.length
      ) {
        take.add(chunk);
      }
      final wave = take.wav();
      expect(wave.length, 44 + PracticeTake.maxBytes);
      expect(
        ByteData.sublistView(wave).getUint32(40, Endian.little),
        PracticeTake.maxBytes,
      );
      take.clear();
      expect(take.available, isFalse);
    });
  });

  group('Note evidence', () {
    test('a click and a short sound on a long note do not receive a grade', () {
      final evidence = NoteEvidence();
      final note = _note()
        ..evaluationStatus = PitchStatus.inTune
        ..detectedCents = 4;
      evidence.add(57, 0, wait: false);
      evidence.finish(note, 100);
      expect(note.evaluationStatus, isNull);
      expect(note.detectedCents, isNull);
      for (int i = 0; i < 33; i++) {
        evidence.add(57, 1, wait: false);
      }
      evidence.finish(note, 4000);
      expect(note.evaluationStatus, isNull);
      evidence.add(57, 1, wait: false);
      evidence.finish(note, 4000);
      expect(note.evaluationStatus, PitchStatus.inTune);
      final rest = _note(rest: true);
      evidence.finish(rest, 4000);
      expect(rest.isEvaluated, isFalse);
    });

    test('a final transient does not reverse the measured direction', () {
      final note = _note();
      final evidence = NoteEvidence();
      for (final c in [-32.0, -19.0, -18.0, -16.0, 90.0]) {
        evidence.add(57, c, wait: false);
      }
      evidence.finish(note, 500);
      expect(note.evaluationStatus, PitchStatus.flat);
      expect(note.detectedCents, -18);
      evidence.reset();
      for (final c in [-40.0, -40.0, -40.0, 40.0, 40.0, 40.0]) {
        evidence.add(57, c, wait: false);
      }
      evidence.finish(note, 500);
      expect(note.evaluationStatus, isNull);
      expect(note.detectedCents, isNull);
    });

    test(
      'silence breaks a streak and repeated notes require a genuine release',
      () {
        final evidence = NoteEvidence();
        bool play(double? c) => evidence.add(57, c, wait: true);
        for (int i = 0; i < 6; i++) {
          expect(play(0), isFalse);
        }
        expect(play(null), isFalse);
        for (int i = 0; i < 6; i++) {
          expect(play(0), isFalse);
        }
        expect(play(0), isTrue);
        final note = _note();
        evidence.finish(note, 500, wait: true);
        expect(note.evaluationStatus, PitchStatus.inTune);
        evidence.reset(keepHeld: true);
        for (int i = 0; i < 30; i++) {
          expect(play(0), isFalse);
        }
        expect(play(null), isFalse);
        expect(play(0), isFalse);
        expect(evidence.waitingForRelease, isTrue);
        expect(play(null), isFalse);
        expect(play(null), isFalse);
        expect(evidence.waitingForRelease, isFalse);
        for (int i = 0; i < 6; i++) {
          expect(play(0), isFalse);
        }
        expect(play(0), isTrue);
      },
    );

    test('manually ending a wait cannot turn sporadic hits into a pass', () {
      final evidence = NoteEvidence();
      for (final c in [0.0, -30.0, 0.0, -30.0, 0.0, -30.0, 0.0]) {
        expect(evidence.add(57, c, wait: true), isFalse);
      }
      final note = _note();
      evidence.finish(note, 1000, wait: true);
      expect(note.evaluationStatus, isNull);
      expect(note.detectedCents, isNull);
    });

    test(
      'waiting for more than 4096 frames still grades the final stable pitch',
      () {
        final evidence = NoteEvidence();
        for (int i = 0; i < 4100; i++) {
          evidence.add(57, 35, wait: true);
        }
        var advanced = false;
        for (int i = 0; i < 7; i++) {
          advanced = evidence.add(57, -5, wait: true);
        }
        expect(advanced, isTrue);
        final note = _note();
        evidence.finish(note, 1000, wait: true);
        expect(note.evaluationStatus, PitchStatus.inTune);
        expect(note.detectedCents, -5);
      },
    );
  });
}
