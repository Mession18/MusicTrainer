import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/piano_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/audio/tone_audio_service.dart';
import 'package:cello_practice/core/score/piano_part.dart';
import 'package:cello_practice/core/score/sample_scores.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

final _score = SampleScores.openStringsWarmup;
final _bytes = File(PianoBank.asset).readAsBytesSync();
final _piano = PianoBank.decode(_bytes);
final _cello = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());
const _rate = scoreSampleRate;

Int16List _render(
  List<PianoNote> notes, {
  int start = 0,
  int end = 0,
  bool cello = false,
  bool click = false,
  double bpm = 60,
  double volume = .55,
  int buffer = 0,
}) {
  final wave = ScoreWave(
    score: _score,
    tempoBpm: bpm,
    startIndex: start,
    endIndex: end,
    loop: true,
    loopBufferSeconds: buffer,
    expressive: true,
    includeMelody: cello,
    includeMetronome: click,
    cello: cello ? _cello : null,
    piano: notes,
    pianoBank: volume > 0 ? _piano : null,
    pianoVolume: volume,
  );
  final bytes = BytesBuilder(copy: false);
  wave.chunks().forEach(bytes.add);
  final data = bytes.takeBytes();
  expect(
    ByteData.sublistView(data).getUint32(40, Endian.little),
    data.length - 44,
  );
  return Int16List.sublistView(data, 44);
}

double _rms(Int16List pcm, double start, double stop) {
  final a = (_rate * start).round(), b = (_rate * stop).round();
  double sum = 0;
  for (int i = a; i < b; i++) {
    sum += pcm[i] * pcm[i];
  }
  return math.sqrt(sum / (b - a));
}

double _amplitude(Int16List pcm, double hz) {
  double x = 0, y = 0;
  final step = 2 * math.pi * hz / _rate;
  for (int i = 1000; i < 1000 + _rate ~/ 2; i++) {
    x += pcm[i] * math.cos(i * step);
    y += pcm[i] * math.sin(i * step);
  }
  return 4 * math.sqrt(x * x + y * y) / _rate;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'The offline asset decodes and rejects truncated or invalid sustain data',
    () async {
      final asset = await rootBundle.load(PianoBank.asset);
      expect(listEquals(Uint8List.sublistView(asset), _bytes), isTrue);
      expect(() => PianoBank.decode(Uint8List(0)), throwsFormatException);
      expect(
        () => PianoBank.decode(
          Uint8List.sublistView(_bytes, 0, _bytes.length - 1),
        ),
        throwsFormatException,
      );
      final bad = Uint8List.fromList(_bytes);
      ByteData.sublistView(bad).setFloat32(20, double.nan, Endian.little);
      expect(() => PianoBank.decode(bad), throwsFormatException);
    },
  );

  test(
    'Both dynamics of all 88 keys attack and decay without hard clipping',
    () {
      for (int key = 21; key <= 108; key++) {
        for (final velocity in [.50, .90]) {
          final track = _piano.sequence(
            notes: [PianoNote(key, 0, .10, velocity: velocity)],
            sample: (b) => (b * _rate).round(),
            rate: _rate,
            end: 5000,
            volume: 1,
          );
          final pcm = Float32List(5000);
          track.mix(pcm, 0);
          expect(pcm.first, 0);
          expect(pcm.last, 0);
          final peak = pcm.fold<double>(0, (p, v) => math.max(p, v.abs()));
          expect(peak, inInclusiveRange(.01, .95), reason: '$key $velocity');
        }
      }
    },
  );

  test(
    'Piano alone plays at concert pitch, with audible dynamics and timed releases',
    () {
      final a = _render(const [PianoNote(69, 0, 3, velocity: .52)]);
      final b = _render(const [PianoNote(69, 0, 3, velocity: .96)]);
      for (final pcm in [a, b]) {
        expect(_amplitude(pcm, 440), greaterThan(300));
        expect(_amplitude(pcm, 440), greaterThan(3 * _amplitude(pcm, 432)));
        expect(_amplitude(pcm, 440), greaterThan(3 * _amplitude(pcm, 448)));
      }
      expect(_rms(b, 0, .2), greaterThan(_rms(a, 0, .2) * 1.3));
      final shifted = _render(const [PianoNote(60, 1, 1)]);
      expect(_rms(shifted, 0, 1), 0);
      expect(_rms(shifted, 1, 1.15), greaterThan(500));
      expect(_rms(shifted, 2, 2.04), greaterThan(30));
      expect(_rms(shifted, 2.25, 4), 0);
    },
  );

  test(
    'A cut into a held key preserves elapsed audio and never replays the attack',
    () {
      const held = PianoNote(60, 0, 12);
      final full = _render(const [held], end: 1);
      final section = _render(
        const [held, PianoNote(81, 3, 1), PianoNote(50, 8, 2)],
        start: 1,
        end: 1,
      );
      expect(section.length, _rate * 4);
      expect(section.first, 0);
      expect(section.last, 0);
      expect(_rms(section, .05, .35), greaterThan(1));
      expect(_rms(section, .05, .35), lessThan(_rms(full, .05, .35)));
      expect(
        listEquals(
          Int16List.sublistView(full, 4 * _rate + 500),
          Int16List.sublistView(section, 500),
        ),
        isTrue,
      );
    },
  );

  test(
    'Fractional tempo repeats are sample-exact with both instruments and a click',
    () {
      const chord = [
        PianoNote(45, 0, 8),
        PianoNote(52, 0, 8),
        PianoNote(61, 0, 8),
      ];
      const bpm = 79.5;
      final size = (4 * _rate * 60 / bpm).round();
      final pcm = _render(
        chord,
        bpm: bpm,
        buffer: 12,
        cello: true,
        click: true,
      );
      expect(pcm.length, size * 3);
      final first = Int16List.sublistView(pcm, 0, size);
      for (var i = 0; i < 3; i++) {
        final pass = Int16List.sublistView(pcm, i * size, (i + 1) * size);
        expect(pass.first, 0);
        expect(pass.last, 0);
        expect(listEquals(pass, first), isTrue);
      }
      final solo = _render([], cello: true, click: true);
      expect(
        listEquals(solo, _render(chord, cello: true, click: true, volume: 0)),
        isTrue,
      );
      expect(
        listEquals(solo, _render(chord, cello: true, click: true)),
        isFalse,
      );
      expect(listEquals(_render(chord), _render(chord, volume: .15)), isFalse);
    },
  );

  test('A dense chord is voice-limited independently of the melody', () {
    final loud = [
      for (var i = 0; i < PianoBank.polyphony; i++)
        PianoNote(42 + i, 0, 5, velocity: .98),
    ];
    final all = [
      for (var i = 0; i < 128; i++) PianoNote(60 + i % 24, 0, 5, velocity: .15),
      ...loud,
    ];
    final expected = _render(loud, cello: true);
    final mixed = _render(all, cello: true);
    expect(listEquals(mixed, expected), isTrue);
    expect(listEquals(mixed, _render(all)), isFalse);
    expect(mixed.every((s) => s.abs() < 32000), isTrue);
    final stealing = _render([
      ...all,
      const PianoNote(70, 1.2, .2),
    ], cello: true);
    expect(listEquals(stealing, mixed), isFalse);
    expect(stealing.last, 0);
  });

  test(
    'Long pieces begin rendering in bounded blocks with a sustained bass',
    () {
      const beats = 6000;
      final score = MusicalScore(
        id: 'long',
        title: 'long',
        composer: '',
        measures: [
          ScoreMeasure(
            number: 1,
            notes: [
              ScoreNote(
                id: 0,
                midi: 50,
                noteName: 'D',
                octave: 3,
                startBeat: 0,
                durationBeats: beats.toDouble(),
                measureNumber: 1,
              ),
            ],
          ),
        ],
      );
      final wave = ScoreWave(
        score: score,
        loop: true,
        includeMelody: false,
        includeMetronome: false,
        tempoBpm: 60,
        pianoBank: _piano,
        piano: [
          PianoNote(36, 0, beats.toDouble()),
          for (int i = 0; i < beats; i++)
            PianoNote(60 + i % 8, i.toDouble(), .5),
        ],
      );
      final start = wave.chunks().take(4).toList();
      expect(
        ByteData.sublistView(start.first).getUint32(40, Endian.little),
        beats * _rate * 2,
      );
      for (final chunk in start.skip(1)) {
        expect(chunk.length, lessThanOrEqualTo(32768));
        expect(chunk.any((b) => b != 0), isTrue);
      }
    },
  );

  test(
    'Prepared audio is keyed by exact range, note content and piano level',
    () async {
      final dir = await Directory.systemTemp.createTemp('piano-test-');
      addTearDown(() => dir.delete(recursive: true));
      await IOOverrides.runZoned(() async {
        final service = ToneAudioService();
        final notes = [const PianoNote(60, 0, 6)];
        Future<void> prepare({double volume = .55, int end = 0}) =>
            service.prepareScore(
              _score,
              tempoBpm: 60,
              includeMelody: false,
              includeMetronome: false,
              piano: List.of(notes),
              pianoVolume: volume,
              endIndex: end,
            );
        await prepare();
        await prepare();
        expect(dir.listSync(), hasLength(1));
        notes[0] = const PianoNote(60, 0, 6, velocity: .91);
        await prepare();
        expect(dir.listSync(), hasLength(2));
        await prepare(volume: .33);
        expect(dir.listSync(), hasLength(3));
        await prepare(end: 1);
        expect(dir.listSync(), hasLength(4));
        expect(service.scorePlaying, isFalse);
      }, getSystemTempDirectory: () => dir);
    },
  );
}
