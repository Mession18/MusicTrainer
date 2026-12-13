import 'dart:io';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/score/companion_scores.dart';
import 'package:cello_practice/core/score/sample_scores.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/core/score/study_scores.dart';
import 'package:flutter_test/flutter_test.dart';

String _title(MusicalScore score) =>
    score.title.toLowerCase().replaceAll(RegExp(r'[\s·，、（）()]+'), '');

String _music(MusicalScore score) => score.allNotes
    .map((n) => '${n.isRest ? 'R' : n.midi}:${n.durationBeats}')
    .join('|');

void main() {
  final studies = StudyScores.all;

  test(
    'study IDs, titles and musical content are unique across collections',
    () {
      final other = [
        ...SampleScores.allCurriculumScores,
        ...CompanionScores.all,
      ];
      final ids = {for (final s in other) s.id};
      final titles = {for (final s in other) _title(s)};
      final music = {for (final s in other) _music(s)};
      final books = <String>{};
      final reloaded = StudyScores.all;
      expect(reloaded.length, studies.length);
      for (final (i, score) in studies.indexed) {
        expect(score.id, startsWith('study_'));
        expect(ids.add(score.id), isTrue, reason: score.id);
        expect(_title(score), isNotEmpty);
        expect(titles.add(_title(score)), isTrue, reason: score.title);
        expect(music.add(_music(score)), isTrue, reason: score.id);
        expect(reloaded[i].id, score.id);
        expect(_music(reloaded[i]), _music(score));
        expect(reloaded[i].allNotes.first, isNot(same(score.allNotes.first)));
        expect(score.composer, isNotEmpty);
        expect(score.teachingFocus.trim(), isNotEmpty);
        expect(score.difficultyStars, inInclusiveRange(1, 5));
        expect(score.tempoBpm, inInclusiveRange(30, 200));
        expect(score.tags, contains('铃木伴学'));
        books.add(score.tags.singleWhere((tag) => tag.endsWith('册')));
      }
      expect(books, {for (int book = 1; book <= 10; book++) '第 $book 册'});
    },
  );

  test(
    'the seven adapted dances retain their phrases, meter and anacrusis',
    () {
      const sizes = {
        '116': 8,
        '114': 32,
        '115': 32,
        '1007a': 24,
        '1007b': 24,
        '1009a': 29,
        '1009b': 25,
      };
      for (final entry in sizes.entries) {
        final score = studies.singleWhere((s) => s.id == 'study_${entry.key}');
        final cut = entry.key.startsWith('1009');
        expect(score.measures, hasLength(entry.value), reason: score.id);
        expect(score.tags, contains('独立改编'));
        for (final bar in score.measures) {
          expect(bar.timeSignatureNumerator, cut ? 2 : 3);
          expect(bar.timeSignatureDenominator, cut ? 2 : 4);
        }
        if (cut) {
          // Two eighths fill half a half-note beat in 2/2. The next
          // downbeat is one quarter from the start, with no click at 0.
          final pickup = score.measures.first;
          expect(pickup.isPickup, isTrue);
          expect(pickup.notes.map((n) => n.durationBeats), [.5, .5]);
          expect(pickup.beatNumberAt(0), 2);
          expect(pickup.clickBeats, isEmpty);
          expect(score.measures[1].clickBeats, [1, 3]);
          expect(score.measures.last.actualDurationBeats, 3);
        }
      }
    },
  );

  test(
    'notes are playable, correctly spelled and fill a continuous timeline',
    () {
      const offsets = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11};
      for (final score in studies) {
        final ids = <int>{};
        double beat = 0;
        final first = score.measures.first;
        for (final (i, bar) in score.measures.indexed) {
          final context = '${score.id} bar ${bar.number}';
          expect(bar.number, i + 1, reason: context);
          expect(bar.notes, isNotEmpty, reason: context);
          expect(bar.startBeat, beat, reason: context);
          if (bar.isPickup) {
            expect(i, 0, reason: context);
            expect(bar.actualDurationBeats, lessThan(bar.durationBeats));
          } else if (i == score.measures.length - 1 && first.isPickup) {
            expect(
              bar.actualDurationBeats,
              first.pickupOffset,
              reason: context,
            );
          } else {
            expect(bar.actualDurationBeats, bar.durationBeats, reason: context);
            expect(
              bar.clickBeats.length,
              bar.timeSignatureNumerator,
              reason: context,
            );
          }
          for (final click in bar.clickBeats) {
            expect(click, greaterThanOrEqualTo(beat));
            expect(click, lessThan(beat + bar.actualDurationBeats));
          }
          for (final note in bar.notes) {
            expect(ids.add(note.id), isTrue, reason: context);
            expect(note.startBeat, beat, reason: context);
            expect(note.measureNumber, bar.number, reason: context);
            expect(note.durationBeats, greaterThan(0), reason: context);
            beat += note.durationBeats;
            if (note.isRest) continue;
            expect(note.midi, inInclusiveRange(36, 84), reason: context);
            final name = note.noteName;
            final accidental = name.length == 1 ? null : name.substring(1);
            expect(note.accidental, accidental, reason: context);
            final alteration = switch (accidental) {
              'b' => -1,
              '#' => 1,
              null => 0,
              _ => fail('Unknown pitch $name'),
            };
            expect(
              note.midi,
              12 * (note.octave + 1) + offsets[name[0]]! + alteration,
              reason: '$context ${note.displayName}',
            );
            final position = note.recommendedFingering;
            expect(position, isNotNull, reason: context);
            expect(
              position!.string.openMidi + position.semitonesFromNut,
              note.midi,
            );
          }
        }
        expect(ids.length, score.allNotes.length);
      }
    },
  );

  test(
    'each study note sounds in the real bank at normal and 75% speed',
    () {
      final bank = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());
      for (final score in studies) {
        for (final demo in [true, false]) {
          final bpm = score.tempoBpm * (demo ? 1 : .75);
          final render = ScoreWave(
            score: score,
            cello: bank,
            tempoBpm: bpm,
            includeMelody: true,
            includeMetronome: false,
            expressive: demo,
            loop: !demo,
          );
          final buffer = BytesBuilder(copy: false);
          render.chunks().forEach(buffer.add);
          final bytes = buffer.takeBytes();
          final data = ByteData.sublistView(bytes);
          final last = score.allNotes.last;
          final frameRate = data.getUint32(24, Endian.little);
          final framesPerBeat = frameRate * 60 / bpm;
          final frames = ((last.startBeat + last.durationBeats) * framesPerBeat)
              .round();
          final tail = demo ? (frameRate * .125).round() : 0;
          expect(frameRate, scoreSampleRate);
          expect(data.getUint32(40, Endian.little), bytes.length - 44);
          expect(bytes.length, 44 + 2 * (frames + tail), reason: score.id);
          for (final n in score.allNotes) {
            // Check a 20 ms window at the center of every note. Leaving the
            // metronome off prevents clicks from concealing a missing voice.
            final mid = ((n.startBeat + n.durationBeats / 2) * framesPerBeat)
                .round();
            final half = frameRate ~/ 100;
            int energy = 0;
            for (int i = mid - half; i < mid + half; i++) {
              final sample = data.getInt16(44 + 2 * i, Endian.little);
              energy += sample * sample;
            }
            expect(
              energy / (2 * half),
              n.isRest ? isZero : greaterThan(100 * 100),
              reason:
                  '${score.id} at $bpm BPM, note ${n.id} (${n.displayName})',
            );
          }
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
