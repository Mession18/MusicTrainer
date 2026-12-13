import 'dart:io';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/cello/cello_constants.dart';
import 'package:cello_practice/core/score/repertoire_scores.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final all = RepertoireScores.all;
  final byId = {for (final s in all) s.id: s};
  test(
    'The two books use independent arrangements with stable ids and fresh note state',
    () {
      expect(byId.length, all.length);
      final reloaded = RepertoireScores.all;
      for (final (i, s) in all.indexed) {
        expect(s.id, startsWith('rep_'));
        expect(s.composer, isNotEmpty);
        expect(s.composer, isNot(contains('MusicTrainer')));
        expect(s.tags, contains('独立改编'));
        expect(s.tags, contains('铃木伴学'));
        expect(s.tags, anyOf(contains('第 1 册'), contains('第 2 册')));
        expect(s.id, reloaded[i].id);
        expect(s.allNotes.first, isNot(same(reloaded[i].allNotes.first)));
      }
    },
  );
  test(
    'Opening pitches, meters and pickups match the documented transpositions',
    () {
      const excerpts = [
        ('rep_rig', 'C3 C3 B2 A2', 16, 4, 4, 0.0),
        ('rep_841', 'G3 G3 G3 G3 C4', 8, 3, 4, 0.0),
        ('rep_822', 'D3 D3 D3 B2 A2', 24, 3, 4, 0.0),
        ('rep_hunt', 'A2 D3 D3 E3 F#3 G3', 9, 2, 4, 0.5),
        ('rep_808', 'D3 E3 C3 D3 G3', 17, 2, 2, 2.0),
        ('rep_march', 'B3 A3 G3 F#3 E3', 16, 2, 2, 0.0),
        ('rep_witch', 'F#3 E3 D3 C#3', 8, 2, 4, 0.0),
        ('rep_gren', 'E3 A3 A3 B3', 9, 4, 4, 1.0),
        ('rep_gav', 'A3 B3 A3 F#3', 8, 4, 4, 0.0),
        ('rep_bour', 'D3 D3 B2 C3 B2', 9, 4, 4, 1.0),
      ];
      expect(byId.keys, unorderedEquals(excerpts.map((row) => row.$1)));
      for (final (id, contour, bars, top, bottom, pickup) in excerpts) {
        final s = byId[id]!;
        final expected = contour.split(' ');
        expect(
          s.allNotes
              .where((n) => !n.isRest)
              .take(expected.length)
              .map((n) => n.displayName),
          expected,
          reason: id,
        );
        expect(s.measures.length, bars, reason: id);
        expect(s.measures.first.timeSignatureNumerator, top);
        expect(s.measures.first.timeSignatureDenominator, bottom);
        expect(s.measures.first.isPickup, pickup != 0);
        if (pickup != 0) expect(s.measures.first.actualDurationBeats, pickup);
      }
    },
  );
  test(
    'No missing beats, invalid fingering or gaps across short pickup boundaries',
    () {
      for (final s in all) {
        var beat = 0.0;
        var serial = 0;
        for (final m in s.measures) {
          final bar = '${s.id} bar ${m.number}';
          expect(m.startBeat, beat, reason: bar);
          final pickup = s.measures.first.isPickup
              ? s.measures.first.actualDurationBeats
              : 0.0;
          final expected = m.isPickup
              ? pickup
              : m.durationBeats - (m == s.measures.last ? pickup : 0.0);
          expect(m.actualDurationBeats, expected, reason: bar);
          for (final n in m.notes) {
            expect(n.id, ++serial);
            expect(n.startBeat, beat, reason: bar);
            expect(n.measureNumber, m.number, reason: bar);
            beat += n.durationBeats;
            if (n.isRest) {
              expect(n.recommendedFingering, isNull);
              continue;
            }
            expect(n.midi, inInclusiveRange(36, 64), reason: bar);
            final fingering = n.recommendedFingering!;
            expect(
              fingering.string.openMidi + fingering.semitonesFromNut,
              n.midi,
              reason: bar,
            );
            if (s.tags.contains('第 1 册')) {
              expect(
                fingering.position,
                anyOf(CelloPosition.first, CelloPosition.open),
                reason: bar,
              );
            }
          }
        }
      }
    },
  );
  test('All repertoire note centers sound in both modes with silent rests', () {
    final bank = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());
    for (final s in all) {
      for (final expressive in [false, true]) {
        final out = BytesBuilder(copy: false);
        ScoreWave(
          score: s,
          cello: bank,
          tempoBpm: s.tempoBpm,
          includeMelody: true,
          includeMetronome: false,
          expressive: expressive,
        ).chunks().forEach(out.add);
        final pcm = Int16List.sublistView(out.takeBytes(), 44);
        for (final n in s.allNotes) {
          final center =
              ((n.startBeat + n.durationBeats * .5) *
                      60 /
                      s.tempoBpm *
                      scoreSampleRate)
                  .round();
          final present = pcm
              .getRange(center - 160, center + 160)
              .any((v) => v.abs() > 150);
          expect(
            present,
            !n.isRest,
            reason: '${s.id} #${n.id} ${n.displayName} expressive=$expressive',
          );
        }
      }
    }
  });
}
