import 'dart:typed_data';

import 'package:cello_practice/core/audio/audio_recorder_service.dart';
import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/note_converter.dart';
import 'package:cello_practice/core/audio/practice_take.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/score/piano_arrangement.dart';
import 'package:cello_practice/core/score/pitch_trace.dart';
import 'package:cello_practice/core/score/score_import.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late MusicalScore score;
  setUpAll(() async {
    final file = await rootBundle.load('examples/Dusk.musicxml');
    final source = await ScoreImport.read(
      Uint8List.sublistView(file),
      'Dusk.musicxml',
    );
    score = source.parts.first.score!;
  });

  test(
    'Dusk keeps both breathing spaces and its piano part in triple metre',
    () {
      expect(score.title, '暮歌');
      expect(score.measures, hasLength(12));
      expect(score.totalNotesCount, 27);
      expect(
        score.allNotes.where((n) => n.isRest).map((n) => n.measureNumber),
        [4, 8],
      );
      expect(score.tempoBpm, 68);
      expect(score.tempoChanges.map((e) => (e.beat, e.bpm)), [
        (12, 72),
        (24, 66),
        (30, 60),
        (33, 56),
      ]);
      for (final bar in score.measures) {
        expect(bar.timeSignatureNumerator, 3);
        expect(bar.timeSignatureDenominator, 4);
        expect(bar.actualDurationBeats, 3);
      }
      expect(PianoArrangement(score).notes(PianoStyle.original), hasLength(48));
    },
  );

  test(
    'rendered cello passes through the PCM processor and bar extraction at full and reduced tempo',
    () async {
      final cello = CelloBank.decode(
        Uint8List.sublistView(await rootBundle.load(CelloBank.asset)),
      );
      final start = score.allNotes.indexWhere((n) => n.measureNumber == 5);
      for (final factor in [1.0, .75]) {
        final tempo = score.tempoBpm * factor;
        final wave = ScoreWave(
          score: score,
          tempoBpm: tempo,
          startIndex: start,
          endIndex: start + 2,
          includeMelody: true,
          includeMetronome: false,
          cello: cello,
          expressive: true,
          sampleRate: 44100,
          loop: true,
        );
        final bytes = BytesBuilder();
        for (final chunk in wave.chunks().skip(1)) {
          bytes.add(chunk);
        }
        final data = bytes.takeBytes();
        final take = PracticeTake(), trace = PitchTraceBuilder();
        final processor = PcmPitchProcessor();
        for (int i = 0; i < 3; i++) {
          final index = start + i;
          final note = score.allNotes[index];
          int sample(int beat) =>
              (44100 * score.timeline.secondsBetween(12, 12.0 + beat, tempo))
                  .round();
          final buffer = Uint8List.sublistView(
            data,
            2 * sample(i),
            2 * sample(i + 1),
          );
          take.add(buffer, noteIndex: index);
          processor.add(buffer, (pitch) {
            trace.add(
              index,
              pitch == null
                  ? null
                  : NoteConverter.evaluateAgainstTarget(
                      pitch.frequency,
                      note.midi,
                    ).cents,
            );
          });
        }
        final clip = take.clip(start, start + 2)!;
        expect(clip.duration.inMicroseconds, closeTo(2500000 / factor, 15));
        expect(take.wav(clip).length, data.length + 44);
        final readings = trace.snapshot();
        for (int i = start; i <= start + 2; i++) {
          final values = readings[i]!.whereType<double>().toList()..sort();
          expect(values.length, greaterThan(15));
          expect(values[values.length ~/ 2], closeTo(0, 18));
        }
      }
    },
  );
}
