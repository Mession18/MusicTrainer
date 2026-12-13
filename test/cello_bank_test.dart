import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/note_converter.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/audio/tone_audio_service.dart';
import 'package:cello_practice/core/cello/bowing_techniques.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

const _rate = 22050;

Int16List _pcm(Uint8List wav, [int rate = _rate]) {
  final header = ByteData.sublistView(wav);
  expect(header.getUint16(22, Endian.little), 1);
  expect(header.getUint32(24, Endian.little), rate);
  expect(header.getUint16(34, Endian.little), 16);
  expect(header.getUint32(40, Endian.little), wav.length - 44);
  return Int16List.sublistView(wav, 44);
}

double _rms(Int16List x, int start, int count) {
  double power = 0;
  for (var i = start; i < start + count; i++) {
    power += x[i] * x[i];
  }
  return math.sqrt(power / count);
}

// Direct projection checks that the fundamental itself is audible. A signal
// an octave too high could also correlate at the expected period.
double _amplitude(Int16List x, int rate, int start, double hz) {
  final step = 2 * math.pi * hz / rate;
  final count = rate ~/ 2;
  double a = 0, b = 0;
  for (var i = 0; i < count; i++) {
    a += x[start + i] * math.cos(i * step);
    b += x[start + i] * math.sin(i * step);
  }
  return 2 * math.sqrt(a * a + b * b) / count;
}

// Ignore gain differences when comparing two strokes or finding a period.
double _correlation(Int16List x, int start, int shift, int count) {
  double aa = 0, bb = 0, ab = 0;
  for (int i = start; i < start + count; i++) {
    final a = x[i], b = x[i + shift];
    aa += a * a;
    bb += b * b;
    ab += a * b;
  }
  return ab / math.sqrt(aa * bb);
}

// Measure the rendered PCM independently of the app's live pitch tracker.
// Use several periods for high notes to reduce sample quantization error.
double _cents(Int16List x, int rate, double time, double hz) {
  final start = (time * rate).round();
  final lag = rate / hz * (hz / 100).round().clamp(1, 8);
  final radius = (lag * .025).ceil();
  final count = rate ~/ 10 - lag.round() - radius;
  final center = lag.round();
  final values = [
    for (int i = -radius; i <= radius; i++)
      _correlation(x, start, center + i, count),
  ];
  final peak = values.reduce(math.max);
  final index = values.indexOf(peak);
  if (index <= 0 || index >= values.length - 1 || peak < .70) {
    fail('No stable period near $hz Hz at ${time}s ($rate Hz, peak $peak)');
  }
  final left = values[index - 1], right = values[index + 1];
  final offset = .5 * (left - right) / (left - 2 * peak + right);
  return 1200 * math.log(lag / (center - radius + index + offset)) / math.ln2;
}

MusicalScore _score(List<(int, double)> sequence) {
  double beat = 0;
  final notes = <ScoreNote>[];
  for (final (midi, beats) in sequence) {
    notes.add(
      ScoreNote(
        id: notes.length,
        midi: midi,
        noteName: midi == 0 ? 'rest' : NoteConverter.noteNames[midi % 12],
        octave: midi ~/ 12 - 1,
        startBeat: beat,
        durationBeats: beats,
        measureNumber: 1,
        isRest: midi == 0,
      ),
    );
    beat += beats;
  }
  return MusicalScore(
    id: 'cello',
    title: 'Cello',
    composer: 'Test',
    measures: [ScoreMeasure(number: 1, notes: notes)],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Uint8List bytes;
  late CelloBank bank;
  setUpAll(() {
    bytes = File(CelloBank.asset).readAsBytesSync();
    bank = CelloBank.decode(bytes);
  });

  test(
    'the Flutter bundle contains the complete local recording bank',
    () async {
      final data = await rootBundle.load(CelloBank.asset);
      final asset = Uint8List.sublistView(data);
      expect(listEquals(asset, bytes), isTrue);
      final clip = ScoreWave(
        cello: CelloBank.decode(asset),
        score: _score([(50, 1)]),
        tempoBpm: 60,
        includeMelody: true,
        includeMetronome: false,
      );
      // Real playback sends the loaded sample views to a render isolate.
      final wav = await Isolate.run(() {
        final bytes = BytesBuilder(copy: false);
        clip.chunks().forEach(bytes.add);
        return bytes.takeBytes();
      });
      expect(_rms(_pcm(wav), _rate ~/ 4, _rate ~/ 2), greaterThan(1000));
    },
  );

  test(
    'invalid signatures, truncated takes and invalid loops fail at load',
    () {
      final copy = Uint8List.fromList(bytes)..[0] = 0;
      expect(() => CelloBank.decode(copy), throwsFormatException);
      expect(
        () =>
            CelloBank.decode(Uint8List.sublistView(bytes, 0, bytes.length - 2)),
        throwsFormatException,
      );
      copy[0] = bytes[0];
      ByteData.sublistView(copy).setUint32(12, 0, Endian.little);
      expect(() => CelloBank.decode(copy), throwsFormatException);
    },
  );

  Int16List reference(double hz, {int rate = _rate, double brightness = .6}) =>
      _pcm(
        ToneAudioService.generateToneWav(
          cello: bank,
          frequency: hz,
          durationSeconds: 1.2,
          sampleRate: rate,
          brightness: brightness,
        ),
        rate,
      );

  for (final rate in [_rate, 44100]) {
    test('all 49 references C2–C6 stay in tune at $rate Hz', () {
      for (int midi = 36; midi <= 84; midi++) {
        final hz = 440.0 * math.pow(2, (midi - 69) / 12);
        final pcm = reference(hz, rate: rate);
        final errors = [
          for (final t in [.20, .37, .54, .71, .88])
            _cents(pcm, rate, t, hz).abs(),
        ]..sort();
        final reason = 'MIDI $midi, absolute errors in cents $errors';
        expect(errors[2], lessThan(1), reason: reason);
        expect(errors.last, lessThan(3), reason: reason);
        expect(
          _amplitude(pcm, rate, rate ~/ 2, hz),
          greaterThan(150),
          reason: reason,
        );
      }
    });
  }

  test('all 49 repeated notes alternate recordings without changing pitch', () {
    for (int midi = 36; midi <= 84; midi++) {
      final hz = 440.0 * math.pow(2, (midi - 69) / 12);
      final pcm = _pcm(
        ToneAudioService.generateScoreWav(
          cello: bank,
          score: _score([(midi, 2), (midi, 2)]),
          tempoBpm: 120,
          expressive: false,
        ),
      );
      final reason = 'MIDI $midi';
      expect(
        _correlation(pcm, _rate ~/ 5, _rate, _rate ~/ 5).abs(),
        lessThan(.95),
        reason: reason,
      );
      for (final time in [.2, .6, 1.2, 1.6]) {
        expect(_cents(pcm, _rate, time, hz).abs(), lessThan(3), reason: reason);
      }
    }
  });

  test('both short bows speak promptly and stay in tune across C2–C6', () {
    for (int midi = 36; midi <= 84; midi++) {
      final hz = 440.0 * math.pow(2, (midi - 69) / 12);
      final pcm = _pcm(
        ToneAudioService.generateScoreWav(
          cello: bank,
          score: _score([(midi, .5), (midi, .5)]),
          tempoBpm: 150,
        ),
      );
      for (final start in [0.0, .20]) {
        final reason = 'MIDI $midi at ${start}s';
        expect(
          _rms(pcm, ((start + .02) * _rate).round(), _rate ~/ 50),
          greaterThan(1200),
          reason: reason,
        );
        for (final t in [.018, .05, .075]) {
          expect(
            _cents(pcm, _rate, start + t, hz).abs(),
            lessThan(3),
            reason: '$reason, offset $t',
          );
        }
      }
    }
  });

  test('long bows survive sample loops and streaming blocks until release', () {
    final clip = ScoreWave(
      cello: bank,
      score: _score([(37, 2), (83, 2)]),
      tempoBpm: 10,
      includeMelody: true,
      includeMetronome: false,
    );
    final wav = BytesBuilder(copy: false);
    clip.chunks().forEach(wav.add);
    final pcm = _pcm(wav.takeBytes());
    const end = 24 * _rate;
    for (int i = _rate ~/ 5; i < end - _rate ~/ 5; i += 1000) {
      expect(_rms(pcm, i, 1000), greaterThan(500), reason: 'frame $i');
    }
    expect(pcm.first, 0);
    expect(pcm[end - 1], 0);
    expect(_rms(pcm, end, pcm.length - end), 0);
  });

  test(
    'demonstration adds vibrato only to stopped notes and preserves timing',
    () {
      final score = _score([(55, 1.5), (0, .5), (57, 1.5), (0, .5)]);
      Int16List render(bool expressive) => _pcm(
        ToneAudioService.generateScoreWav(
          cello: bank,
          score: score,
          tempoBpm: 60,
          expressive: expressive,
        ),
      );
      final steady = render(false), demo = render(true);
      expect(demo.length, steady.length);
      for (final pcm in [steady, demo]) {
        for (final start in [0, 2 * _rate]) {
          expect(_rms(pcm, start + _rate ~/ 10, _rate ~/ 10), greaterThan(500));
          expect(_rms(pcm, start + 3 * _rate ~/ 2, _rate ~/ 2), 0);
        }
      }
      double excursion(Int16List pcm, int second, double hz) => [
        for (int i = 0; i < 14; i++)
          _cents(pcm, _rate, second + .55 + i * .05, hz).abs(),
      ].reduce(math.max);
      expect(excursion(steady, 0, 196), lessThan(3));
      expect(excursion(demo, 0, 196), inInclusiveRange(6, 15));
      expect(excursion(demo, 2, 220), lessThan(3));
    },
  );

  test('each bow contact zone changes high-frequency energy in order', () {
    double treble(Int16List pcm) {
      double power = 0, difference = 0;
      for (int i = _rate ~/ 4; i < _rate; i++) {
        final delta = pcm[i] - pcm[i - 1];
        power += pcm[i] * pcm[i];
        difference += delta * delta;
      }
      return difference / power;
    }

    final values = [
      for (final zone in CelloBowingPedagogy.contactZones)
        treble(reference(146.83, brightness: zone.harmonicBrightness)),
    ];
    for (int i = 1; i < values.length; i++) {
      expect(values[i], lessThan(values[i - 1]), reason: '$values');
    }
    expect(values.first, greaterThan(values.last * 1.5));
  });

  test('stroke dynamics apply to both strings without changing duration', () {
    final pcm = _pcm(
      ToneAudioService.generatePhraseWav(
        cello: bank,
        articulationType: 'doubleStop',
        notes: [
          for (final volume in [1.0, 0.0, .25])
            BowingPhraseNote(
              frequency: 98,
              secondFrequency: 146.83,
              durationSeconds: 1,
              noteName: 'G2+D3',
              volume: volume,
            ),
        ],
      ),
    );
    expect(_rms(pcm, _rate, _rate), 0);
    final loud = _rms(pcm, _rate ~/ 4, _rate ~/ 2);
    final soft = _rms(pcm, 2 * _rate + _rate ~/ 4, _rate ~/ 2);
    expect(soft / loud, inInclusiveRange(.23, .30));
  });

  for (final technique in CelloBowingPedagogy.techniques) {
    final type = technique.articulationType;
    test('bowing lesson $type renders every stroke on its written beat', () {
      final pcm = _pcm(
        ToneAudioService.generatePhraseWav(
          cello: bank,
          notes: technique.phraseNotes,
          articulationType: type,
        ),
      );
      double time = 0;
      int start = 0;
      int? previous;
      for (final note in technique.phraseNotes) {
        time += note.durationSeconds;
        final end = (time * _rate).round();
        final step = end - start;
        final reason = '${note.noteName} from frame $start';
        expect(
          _rms(pcm, start + step ~/ 3, step ~/ 5),
          greaterThan(400),
          reason: reason,
        );
        if (type == 'legato' && start > 0) {
          expect(_rms(pcm, start - 110, 220), greaterThan(500), reason: reason);
        }
        if (const {'spiccato', 'sautille', 'martele'}.contains(type)) {
          expect(_rms(pcm, end - step ~/ 8, step ~/ 8), 0, reason: reason);
        }
        if (type == 'tremolo') {
          expect(pcm[start], 0, reason: reason);
          expect(pcm[end - 1], 0, reason: reason);
          if (previous != null) {
            expect(
              _correlation(pcm, previous, start - previous, _rate ~/ 30).abs(),
              lessThan(.95),
              reason: 'Repeated bows need alternate takes at frame $start',
            );
          }
          previous = start;
        }
        if (type == 'doubleStop') {
          for (final hz in [note.frequency, note.secondFrequency!]) {
            expect(
              _amplitude(pcm, _rate, start + _rate ~/ 2, hz),
              greaterThan(500),
              reason: '$reason, $hz Hz',
            );
          }
        }
        start = end;
      }
      expect(pcm.first, 0);
      expect(_rms(pcm, start, pcm.length - start), 0);
    });
  }
}
