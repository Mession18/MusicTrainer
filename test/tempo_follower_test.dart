import 'dart:io';

import 'package:cello_practice/core/audio/audio_recorder_service.dart';
import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/audio/note_converter.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/core/score/tempo_follower.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:flutter_test/flutter_test.dart';

ScoreNote _note(int i, {bool rest = false, bool tie = false, int? midi}) =>
    ScoreNote(
      id: i + 1,
      midi: midi ?? [50, 52, 54, 55, 57, 55, 54, 52][i % 8],
      noteName: 'D',
      octave: 3,
      startBeat: i.toDouble(),
      durationBeats: 1,
      measureNumber: i ~/ 4 + 1,
      isRest: rest,
      tiedFromPrevious: tie,
    );

NoteInfo _pitch(int midi, {double confidence = 1}) =>
    NoteConverter.frequencyToNote(
      NoteConverter.midiToFrequency(midi),
      confidence: confidence,
    );

void main() {
  final notes = List.generate(40, _note);
  test(
    'tracking status survives exact playing but expires after missed attacks',
    () {
      final f = TempoFollower(notes, 0, 39, 80);
      for (final i in [0, 1, 2, 5, 6, 7]) {
        for (int k = 0; k < 3; k++) {
          f.observe(
            pitch: _pitch(notes[i].midi),
            index: i,
            beat: i + .1,
            elapsedMs: i * 750.0 + k * 23,
            rate: 1,
          );
        }
        expect(f.tracking(i), i == 2 || i == 7);
        if (i == 2) expect(f.tracking(4), isFalse);
      }
      f.reset();
      expect(f.tracking(7), isFalse);
    },
  );
  for (final speed in [.92, 1.08]) {
    test(
      'rendered cello through YIN tracks $speed x with a 44.1 kHz microphone clock',
      () {
        final cello = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());
        final score = MusicalScore(
          id: 'test',
          title: 'test',
          composer: '',
          measures: [
            for (var i = 0; i < 5; i++)
              ScoreMeasure(
                number: i + 1,
                notes: notes.sublist(i * 4, i * 4 + 4),
              ),
          ],
        );
        final wave = ScoreWave(
          score: score,
          tempoBpm: 80 * speed,
          cello: cello,
          includeMelody: true,
          includeMetronome: false,
          sampleRate: 44100,
        );
        final f = TempoFollower(score.allNotes, 0, 19, 80);
        final detector = PcmPitchProcessor();
        const msPerFrame = 1024 * 1000 / 44100;
        double beat = 0, elapsed = msPerFrame, rate = 1;
        int changes = 0;
        for (final chunk in wave.chunks().skip(1)) {
          detector.add(chunk, (pitch) {
            elapsed += msPerFrame;
            beat += msPerFrame * 80 * rate / 60000;
            final next = f.observe(
              pitch: pitch,
              index: beat.floor(),
              beat: beat,
              elapsedMs: elapsed,
              rate: rate,
            );
            if (next != null) {
              rate = next;
              changes++;
            }
          });
        }
        expect(changes, greaterThan(0));
        expect(rate, closeTo(speed, .045));
        expect(beat, closeTo(20, .55));
      },
    );
  }
  for (final speed in [.89, 1.0, 1.10]) {
    test('closed loop follows ${speed}x without jumping between notes', () {
      const bpm = 80.0;
      final f = TempoFollower(notes, 0, 39, bpm);
      double rate = 1, beat = 0;
      final rates = <double>[];
      for (double ms = 0; ms < 22000; ms += 1024 * 1000 / 44100) {
        final played = ((ms - 72) * bpm * speed / 60000).floor();
        final current = beat.floor();
        final next = f.observe(
          pitch: played < 0 ? null : _pitch(notes[played].midi),
          index: current,
          beat: beat,
          elapsedMs: ms,
          rate: rate,
        );
        if (next != null) {
          expect((next - rate).abs(), lessThanOrEqualTo(.046));
          expect(next, inInclusiveRange(.85, 1.15));
          rates.add(next);
          rate = next;
        }
        beat += 1024 * 1000 / 44100 * bpm * rate / 60000;
      }
      if (speed == 1) expect(rates, isEmpty);
      expect(rate, closeTo(speed, .047));
      expect(beat, closeTo(22000 * bpm * speed / 60000, .43));
    });
  }
  test(
    'silence, weak or incorrect notes and single-frame glitches cannot pull the tempo',
    () {
      for (final kind in ['weak', 'noise', 'silence', 'wrong', 'held']) {
        final f = TempoFollower(notes, 0, 39, 80);
        for (var i = 0; i < 7; i++) {
          for (var k = 0; k < 10; k++) {
            final pitch = switch (kind) {
              'weak' => _pitch(notes[i].midi, confidence: .2),
              'noise' => k == 1 ? _pitch(notes[i].midi) : null,
              'silence' => null,
              'held' => _pitch(50),
              _ => _pitch(61),
            };
            expect(
              f.observe(
                pitch: pitch,
                index: i,
                beat: i + .12,
                elapsedMs: i * 820.0 + 23 * k,
                rate: 1,
              ),
              isNull,
            );
          }
        }
      }
    },
  );
  test('reset, rest, ties and repeated notes break a run of attacks', () {
    for (final mode in ['rest', 'tie', 'same', 'seek']) {
      final seq = [...notes];
      if (mode == 'rest') seq[2] = _note(2, rest: true);
      if (mode == 'tie') seq[2] = _note(2, tie: true, midi: 52);
      if (mode == 'same') seq[2] = _note(2, midi: 52);
      final f = TempoFollower(seq, 0, 39, 80);
      for (int i = 0; i < 4; i++) {
        if (i == 2 && mode == 'seek') f.reset();
        for (int k = 0; k < 5; k++) {
          expect(
            f.observe(
              pitch: _pitch(seq[i].midi),
              index: i,
              beat: i + .15,
              elapsedMs: 850.0 * i + 23 * k,
              rate: 1,
            ),
            isNull,
          );
        }
      }
    }
  });
  test('old practice history is fixed-tempo unless explicitly marked', () {
    final json = PracticeRecord(
      id: '1',
      scoreId: 'a',
      scoreTitle: 'A',
      timestamp: DateTime(2026),
      durationSeconds: 10,
      totalNotes: 4,
      inTuneNotes: 3,
      accuracy: 75,
      stageLevel: '入门',
      adaptive: true,
      tempoBpm: 72,
    ).toJson();
    expect(PracticeRecord.fromJson(json).adaptive, isTrue);
    json.remove('adaptive');
    expect(PracticeRecord.fromJson(json).adaptive, isFalse);
  });
}
