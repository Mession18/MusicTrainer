import 'dart:io';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/cello/cello_constants.dart';
import 'package:cello_practice/core/score/companion_scores.dart';
import 'package:cello_practice/core/score/sample_scores.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final scores = CompanionScores.all
      .where((s) => s.id.startsWith('cp_'))
      .toList();
  test(
    'All ten books offer fresh, identifiable studies with teaching cues',
    () {
      expect(scores, hasLength(37));
      final ids = {...SampleScores.allCurriculumScores.map((s) => s.id)};
      final next = CompanionScores.all;
      for (final s in scores) {
        expect(ids.add(s.id), isTrue, reason: s.id);
        expect(s.teachingFocus, isNotEmpty);
        expect(s.measures.length, greaterThanOrEqualTo(8));
        expect(s.tags, contains('铃木伴学'));
        expect(
          s.tags,
          contains(s.composer.startsWith('MusicTrainer') ? '自编练习' : '独立改编'),
        );
        expect(
          next.singleWhere((f) => f.id == s.id).allNotes.first,
          isNot(s.allNotes.first),
        );
      }
      for (int i = 1; i <= 10; i++) {
        expect(
          scores.where((s) => s.tags.contains('第 $i 册')).length,
          greaterThanOrEqualTo(2),
        );
      }
    },
  );
  test(
    'The studies count pickups, rests and dotted rhythms in quarter beats',
    () {
      for (final s in scores) {
        var beat = 0.0;
        int id = 1;
        for (final m in s.measures) {
          final bar = '${s.id} bar ${m.number}';
          expect(m.startBeat, beat, reason: bar);
          if (m.isPickup) {
            expect(m.number, 1);
            expect(m.actualDurationBeats, lessThan(m.durationBeats));
          } else {
            expect(m.actualDurationBeats, m.durationBeats, reason: bar);
          }
          for (final n in m.notes) {
            expect(n.startBeat, beat);
            expect(n.measureNumber, m.number);
            expect(n.id, id++);
            beat += n.durationBeats;
            if (n.isRest) {
              expect(n.recommendedFingering, isNull);
              continue;
            }
            final f = n.recommendedFingering!;
            expect(n.midi, inInclusiveRange(36, 84));
            expect(f.string.openMidi + f.semitonesFromNut, n.midi, reason: bar);
            if (s.tags.contains('第 1 册')) {
              expect(
                f.position,
                anyOf(CelloPosition.first, CelloPosition.open),
                reason: bar,
              );
            }
          }
        }
      }
      final children = scores.singleWhere((s) => s.id == 'cp_children');
      expect(children.measures.first.beatNumberAt(0), 2);
      final may = scores.singleWhere((s) => s.id == 'cp_may');
      expect(may.measures.first.notes.map((n) => n.durationBeats), [
        1.5,
        .5,
        1,
        1,
      ]);
      final six = scores.singleWhere((s) => s.id == 'cp_six');
      expect(six.measures.first.clickBeats, [0, .5, 1, 1.5, 2, 2.5]);
      final shift = scores.singleWhere((s) => s.id == 'cp_shift');
      for (final n in shift.allNotes) {
        expect(
          n.recommendedFingering!.finger,
          anyOf(CelloFinger.first, CelloFinger.open),
        );
      }
    },
  );
  test(
    'Every companion excerpt plays each pitch and leaves written rests silent',
    () {
      final bank = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());
      for (final s in scores) {
        final bytes = BytesBuilder(copy: false);
        final wave = ScoreWave(
          score: s,
          cello: bank,
          tempoBpm: s.tempoBpm,
          includeMelody: true,
          includeMetronome: false,
          expressive: true,
        );
        wave.chunks().forEach(bytes.add);
        final pcm = Int16List.sublistView(bytes.takeBytes(), 44);
        for (final n in s.allNotes) {
          final center =
              ((n.startBeat + n.durationBeats / 2) *
                      60 /
                      s.tempoBpm *
                      scoreSampleRate)
                  .round();
          final audible = pcm
              .getRange(center - 150, center + 150)
              .any((v) => v.abs() > 100);
          expect(
            audible,
            !n.isRest,
            reason: '${s.id} #${n.id} ${n.displayName}',
          );
        }
      }
    },
  );
}
