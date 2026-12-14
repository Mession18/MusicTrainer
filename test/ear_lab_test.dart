import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:cello_practice/core/audio/piano_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/theory/ear_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'all 30 ear tracks have varied playable recordings and stable score keys',
    () {
      expect(earSkills.toSet(), hasLength(10));
      final engine = EarGenerator(Random(81));
      for (final topic in EarTopic.values) {
        expect(EarTopic.named(topic.title), topic);
        expect(topic.goals, hasLength(3));
        for (int level = 1; level <= 3; level++) {
          final solutions = <String>{};
          for (int i = 0; i < 12; i++) {
            final round = engine.round(topic, level);
            expect(round, hasLength(5));
            expect(
              round.map((item) => item.target.fingerprint).toSet(),
              hasLength(5),
              reason: '${topic.title} / $level',
            );
            for (final q in round) {
              solutions.add(q.solution);
              expect(q.target.notes.every((n) => n >= 36 && n <= 84), isTrue);
              expect(q.target.cue, isNotEmpty);
              if (q.keyboard) {
                expect(q.options, isEmpty);
                expect(
                  q.answer.every(
                    (n) => n >= q.keyboardBase! && n <= q.keyboardBase! + 12,
                  ),
                  isTrue,
                );
                expect(q.matches(q.answer), isTrue);
                expect(q.replay(q.answer).fingerprint, q.target.fingerprint);
                final bad = [...q.answer];
                bad.last--;
                expect(q.matches(bad), isFalse);
                expect(q.correction(bad), contains('低 1 个半音'));
                expect(q.matches(q.answer.skip(1).toList()), isFalse);
              } else {
                expect(q.options, contains(q.target));
                expect(q.options.length, greaterThan(1));
                expect(
                  q.options.map((v) => v.name).toSet(),
                  hasLength(q.options.length),
                );
                expect(
                  q.options.map((v) => v.fingerprint).toSet(),
                  hasLength(q.options.length),
                );
              }
            }
          }
          expect(solutions.length, greaterThan(1));
        }
      }
    },
  );

  test(
    'generated interval names, directions and harmonic attacks agree with notes',
    () {
      final g = EarGenerator(Random(2));
      for (final topic in [EarTopic.melodic, EarTopic.harmonic]) {
        final found = <int>{};
        final directions = <int>{};
        for (int i = 0; i < 20; i++) {
          for (final q in g.round(topic, 3)) {
            final notes = q.target.notes;
            final delta = notes.last - notes.first;
            directions.add(delta.sign);
            found.add(delta.abs());
            expect(q.target.cue, startsWith('相距 ${delta.abs()} 个半音'));
            expect(
              q.target.groups,
              hasLength(topic == EarTopic.harmonic ? 1 : 2),
            );
          }
        }
        expect(found, containsAll(List.generate(12, (i) => i + 1)));
        if (topic == EarTopic.melodic) expect(directions, {-1, 1});
      }
    },
  );

  test(
    'all chord shapes are simultaneous, complete and correctly separated',
    () {
      final g = EarGenerator(Random(53));
      final sizes = {
        EarTopic.triad: 3,
        EarTopic.inversion: 3,
        EarTopic.seventh: 4,
        EarTopic.cadence: 3,
      };
      for (final entry in sizes.entries) {
        for (final item in g.round(entry.key, 3)) {
          for (final alt in item.options) {
            final together = alt.clip().keys;
            final split = alt.clip(separated: true).keys;
            expect(split.map((n) => n.midi), alt.notes);
            expect(
              split.map((n) => n.startBeat).toSet(),
              hasLength(split.length),
            );
            expect(
              together.map((n) => n.startBeat).toSet(),
              hasLength(alt.groups.length),
            );
            expect(
              alt.groups.every((group) => group.length == entry.value),
              isTrue,
            );
            if (entry.key == EarTopic.seventh) {
              const expected = {
                '大七和弦': [0, 4, 7, 11],
                '属七和弦': [0, 4, 7, 10],
                '小七和弦': [0, 3, 7, 10],
                '半减七和弦': [0, 3, 6, 10],
                '减七和弦': [0, 3, 6, 9],
              };
              expect(
                alt.notes.map((n) => n - alt.notes.first),
                expected[alt.name],
              );
            }
            if (entry.key == EarTopic.cadence) {
              final root = alt.notes.first;
              final bass = alt.groups.map((g) => g.first - root).toList();
              expect(
                bass.sublist(bass.length - 2),
                const {
                  '正格终止': [7, 0],
                  '变格终止': [5, 0],
                  '半终止': [2, 7],
                  '阻碍终止': [7, 9],
                }[alt.name],
              );
            }
          }
        }
      }
    },
  );

  test(
    'all topics render the bundled grand piano with sound on each onset',
    () {
      final bank = PianoBank.decode(File(PianoBank.asset).readAsBytesSync());
      final g = EarGenerator(Random(74));
      for (final topic in EarTopic.values) {
        final sound = g.example(topic, 3).target;
        final clip = sound.clip();
        expect(sound.clip(slow: true).ms, greaterThan(clip.ms));
        final audio = clip.render(bank);
        expect(
          audio.length,
          44 + 2 * (scoreSampleRate * clip.ms / 1000).round(),
        );
        final pcm = ByteData.sublistView(audio, 44);
        for (final at in clip.keys.map((n) => n.startBeat).toSet()) {
          final frame = (at * scoreSampleRate / 1000).round();
          int peak = 0;
          for (int i = frame; i < frame + scoreSampleRate ~/ 4; i++) {
            peak = max(peak, pcm.getInt16(2 * i, Endian.little).abs());
          }
          expect(peak, greaterThan(250), reason: '${topic.title} $at');
          expect(peak, lessThan(31000));
        }
      }
    },
  );
}
