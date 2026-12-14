import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:cello_practice/core/audio/audio_recorder_service.dart';
import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/note_converter.dart';
import 'package:cello_practice/core/audio/piano_bank.dart';
import 'package:cello_practice/core/audio/pitch_detector.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/instruments/lessons.dart';
import 'package:cello_practice/core/score/note_evidence.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter_test/flutter_test.dart';

const _rate = 44100;

class _Signal {
  _Signal(this.kind);
  final Instrument kind;
  late final strings = kind.isKeyboard
      ? null
      : CelloBank.decode(
          File('assets/audio/${kind.name}.bank').readAsBytesSync(),
          first: kind == Instrument.viola ? 48 : 54,
          last: kind == Instrument.viola ? 87 : 90,
        );
  late final piano = kind.isKeyboard
      ? PianoBank.decode(File(PianoBank.asset).readAsBytesSync())
      : null;
  Uint8List render(
    MusicalScore score,
    double bpm,
    int start,
    int end, {
    bool expressive = true,
  }) {
    final wav = ScoreWave(
      score: score,
      tempoBpm: bpm,
      cello: strings,
      pianoBank: piano,
      includeMelody: true,
      includeMetronome: false,
      expressive: expressive,
      startIndex: start,
      endIndex: end,
    );
    final output = BytesBuilder(copy: false);
    for (final chunk in wav.chunks().skip(1)) {
      output.add(chunk);
    }
    // Linear 22.05 -> 44.1 kHz conversion models a digital loopback only.
    final raw = Int16List.sublistView(output.takeBytes());
    final pcm = Int16List(raw.length * 2);
    for (int i = 0; i < raw.length; i++) {
      pcm[i * 2] = raw[i];
      pcm[i * 2 + 1] = (raw[i] + (i + 1 < raw.length ? raw[i + 1] : 0)) ~/ 2;
    }
    return Uint8List.view(pcm.buffer);
  }
}

// Keep the detector running continuously across note boundaries. Never
// provide the target pitch to YIN, only to the scoring step afterwards.
void _feed(
  PcmPitchProcessor mic,
  Uint8List pcm,
  ScoreNote n,
  NoteEvidence evidence, {
  bool wait = false,
  int? target,
  void Function(double)? onCents,
}) {
  final midi = target ?? n.midi;
  void add(NoteInfo? p) {
    if (n.isRest) return;
    final cents = p == null
        ? null
        : NoteConverter.evaluateAgainstTarget(p.frequency, midi).cents;
    if (cents != null) onCents?.call(cents);
    if (!wait || !evidence.waitingForRelease) {
      evidence.add(midi, cents, wait: wait);
    }
  }

  // Deliberately split samples between recorder packets.
  for (int offset = 0; offset < pcm.length; offset += 4095) {
    mic.add(
      Uint8List.sublistView(pcm, offset, math.min(offset + 4095, pcm.length)),
      add,
    );
  }
}

void main() {
  const full = bool.fromEnvironment('STUDIO_SIGNAL_SWEEP');
  for (final kind in [Instrument.violin, Instrument.viola, Instrument.piano]) {
    final signal = _Signal(kind);
    final lessons = studioLessons(kind);
    test(
      '${kind.name} PCM detects a stable note, a wrong target, a delayed entry and silence',
      () {
        final s = lessons.first.score;
        final n = s.allNotes.first;
        final pcm = signal.render(s, 60, 0, 0, expressive: false);
        final length = (n.durationBeats * _rate * 2).round();
        void assess(Uint8List bytes, {bool wait = false, int? target}) {
          final mic = PcmPitchProcessor(keyboard: kind.isKeyboard);
          final e = NoteEvidence();
          _feed(mic, bytes, n, e, wait: wait, target: target);
          if (wait) {
            expect(e.waitingForRelease, target == null);
          }
          e.finish(
            n,
            n.durationBeats * 1000,
            keyboard: kind.isKeyboard,
            wait: wait,
          );
        }

        final tone = Uint8List.sublistView(pcm, 0, length);
        assess(tone, wait: true);
        expect(n.evaluationStatus, PitchStatus.inTune);
        assess(tone, wait: true, target: n.midi + 1);
        expect(n.evaluationStatus, PitchStatus.flat);
        assess(tone, target: n.midi + 1);
        expect(n.evaluationStatus, PitchStatus.flat);
        expect(n.detectedCents, closeTo(-100, 10));
        assess(tone);
        expect(n.timing?.late, isFalse);
        final delayed = Uint8List(length)
          ..setRange(length ~/ 3 ~/ 2 * 2, length, tone);
        assess(delayed);
        expect(n.timing?.late, isTrue);
        assess(Uint8List(length));
        expect(n.evaluationStatus, isNull);
        expect(n.timing, isNull);
      },
    );
    for (final (expressive, speed) in [(false, 100), (true, 100), (true, 75)]) {
      test(
        '${kind.name} native sample bank to scored notes, expressive=$expressive $speed%',
        () {
          int total = 0,
              correct = 0,
              nearest = 0,
              timed = 0,
              late = 0,
              absent = 0;
          final misses = <String>[];
          for (final (j, lesson) in lessons.indexed) {
            // Cover high violin E5/D5, G3 and viola C3, fast bow changes,
            // shifts, staccato, and both hands played separately.
            if (!full && ![1, 4, 16, 25, 35, 36].contains(j + 1)) continue;
            final s = lesson.score;
            final start = full
                ? 0
                : j == 0 && !kind.isKeyboard
                ? 6
                : lesson.focusRange.$1;
            final end = full
                ? s.allNotes.length - 1
                : j == 0 && !kind.isKeyboard
                ? 7
                : math.min(start + 6, lesson.focusRange.$2);
            final bpm = s.tempoBpm * speed / 100;
            final mic = PcmPitchProcessor(keyboard: kind.isKeyboard);
            final e = NoteEvidence();
            final pcm = signal.render(
              s,
              bpm,
              start,
              end,
              expressive: expressive,
            );
            final origin = s.allNotes[start].startBeat;
            int prev = 0;
            for (int i = start; i <= end; i++) {
              final n = s.allNotes[i];
              final stop =
                  (s.timeline.secondsBetween(
                            origin,
                            n.startBeat + n.durationBeats,
                            bpm,
                          ) *
                          scoreSampleRate)
                      .round() *
                  4;
              int voiced = 0, matching = 0;
              _feed(
                mic,
                Uint8List.sublistView(pcm, prev, stop),
                n,
                e,
                onCents: (cents) {
                  voiced++;
                  if (cents.abs() < 50) matching++;
                },
              );
              e.finish(
                n,
                (stop - prev) * 500 / _rate,
                keyboard: kind.isKeyboard,
              );
              e.reset();
              prev = stop;
              if (n.isRest) continue;
              total++;
              if (matching >= voiced * .5 && matching >= 2) nearest++;
              if (n.evaluationStatus == PitchStatus.inTune) {
                correct++;
              } else {
                misses.add(
                  'Lesson ${j + 1} bar ${n.measureNumber} ${n.displayName} ${n.detectedCents} cents',
                );
                // Only the two quick C5 bow changes and a sustained
                // vibrato B3 are known to fall outside ±10 cents.
                expect(
                  expressive && kind == Instrument.violin,
                  isTrue,
                  reason: misses.last,
                );
                expect(
                  (speed, j + 1, i),
                  isIn([(100, 35, 8), (100, 35, 16), (75, 14, 22)]),
                  reason: misses.last,
                );
              }
              if (n.evaluationStatus == null) absent++;
              if (n.timing != null) timed++;
              if (n.timing?.late == true) late++;
            }
            // The player drains 125 ms of silence beyond the last note.
            expect(prev + 4 * (scoreSampleRate * .125).round(), pcm.length);
          }
          if (full) {
            // ignore: avoid_print
            print(
              '${kind.name} speed $speed expressive $expressive in tune $correct/$total ungraded $absent nearest $nearest late $late/$timed, exceptions $misses',
            );
          }
          expect(total, greaterThan(20));
          expect(nearest, total, reason: misses.toString());
          // Natural playback includes vibrato and short bow changes. Keep
          // reporting its raw 10-cent score separately from pitch identity.
          if (!expressive || kind.isKeyboard) {
            expect(misses, isEmpty);
            expect(late, 0);
          }
        },
        timeout: const Timeout(Duration(minutes: 3)),
      );
    }
  }

  test('strong second or third partial must not replace the fundamental', () {
    for (final (midi, harmonic) in [(48, 2), (55, 3)]) {
      final hz = NoteConverter.midiToFrequency(midi);
      final pcm = Int16List.fromList(
        List.generate(2048, (i) {
          final phase = 2 * math.pi * hz * i / _rate;
          return (20500 * math.sin(phase * harmonic) + 4400 * math.sin(phase))
              .round();
        }),
      );
      final pitch = YinPitchDetector().getPitch(pcm)!;
      expect(NoteConverter.calculateCents(pitch.pitch, hz).abs(), lessThan(2));
    }
  });

  test(
    'both detectors preserve a real high note and an actual pitch error',
    () {
      for (final keyboard in [false, true]) {
        final detector = YinPitchDetector(keyboard: keyboard);
        for (int midi = 36; midi <= 90; midi++) {
          final hz = NoteConverter.midiToFrequency(midi);
          final shift = midi.isEven ? 22 : -22;
          final f = hz * math.pow(2, shift / 1200);
          final pcm = Int16List.fromList(
            List.generate(2048, (i) {
              final phase = 2 * math.pi * f * i / _rate;
              return (14000 * math.sin(phase) +
                      5000 * math.sin(phase * 2) +
                      4000 * math.sin(phase * 3))
                  .round();
            }),
          );
          final pitch = detector.getPitch(pcm)!;
          expect(
            NoteConverter.calculateCents(pitch.pitch, hz),
            closeTo(shift, 3),
            reason: '$midi',
          );
        }
      }
    },
  );
}
