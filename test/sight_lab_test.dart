import 'dart:math';
import 'dart:io';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/piano_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart' show scoreSampleRate;
import 'package:cello_practice/theory/sight_cards.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('anchor notes, octave shifts, sign, ledger positions', () {
    expect(SightClef.values.map((c) => SightNote(c.center).name), [
      'B4',
      'D3',
      'C4',
      'A3',
    ]);
    expect(const SightNote(32).position(SightClef.treble), '第2线');
    expect(const SightNote(24).position(SightClef.bass), '第4线');
    expect(const SightNote(28).position(SightClef.tenor), '第4线');
    for (final clef in SightClef.values) {
      expect(SightNote(clef.center - 5).position(clef), '下加1间');
      expect(SightNote(clef.center - 6).position(clef), '下加1线');
      expect(SightNote(clef.center + 9).position(clef), '上加3间');
      expect(SightNote(clef.center + 10).position(clef), '上加3线');
    }
    expect(natural(28), 60);
    expect(natural(27), 59);
    expect(natural(21), 48);
    expect(const SightNote(27, change: -1).name, 'B♭3');
    expect(const SightNote(27, change: -1).midi, 58);
  });

  for (final s in SightSkill.values) {
    test(
      '${s.label} covers every clef and level with playable randomized material',
      () {
        final seen = <String>{};
        for (final c in [...SightClef.values, null]) {
          for (int level = 1; level <= 3; level++) {
            final generator = SightDeck(
              s,
              level,
              c,
              random: Random(415 + level),
            );
            for (int i = 0; i < 12; i++) {
              final deck = generator.draw();
              if (c == null) {
                for (final group in SightClef.values) {
                  expect(deck.where((q) => q.clef == group), hasLength(2));
                }
              } else {
                expect(deck.every((q) => q.clef == c), isTrue);
              }
              for (final q in deck) {
                seen.add(q.signature);
                expect(q.description, isNot(matches(RegExp(r'[A-G]'))));
                expect(q.pitches.every((p) => p >= 21 && p <= 108), isTrue);
                if (s.keyboard) {
                  final (lo, hi) = q.clef.range(level);
                  expect(q.pitches.every((p) => p >= lo && p <= hi), isTrue);
                  expect(q.options, isEmpty);
                } else {
                  expect(q.options.toSet().length, q.options.length);
                  expect(q.options.length, inInclusiveRange(2, 4));
                  expect(q.options, contains(q.answer));
                }
                if (s == SightSkill.ledger) {
                  expect(
                    (q.notes.single.step - q.clef.center).abs(),
                    inInclusiveRange(5, 10),
                  );
                }
                if (s == SightSkill.phrase || s == SightSkill.accidentals) {
                  final staff = <int, int>{};
                  int offset = 0;
                  for (final n in q.notes) {
                    if (n.at % 8 == 0) staff.clear();
                    expect(n.at, offset);
                    if (n.sign != null) staff[n.step] = n.sign!;
                    expect(n.change, staff[n.step] ?? 0);
                    offset += n.ticks;
                  }
                  if (s == SightSkill.phrase) {
                    expect(offset, (level == 1 ? 8 : 16));
                  }
                }
                if (q.together) {
                  expect(q.pitches, [...q.pitches]..sort());
                  expect(
                    q.playback().keys.every((n) => n.startBeat == 0),
                    isTrue,
                  );
                  expect(
                    q.playback(split: true).keys.last.startBeat,
                    greaterThan(0),
                  );
                }
                if (s == SightSkill.chord) {
                  final gap1 = q.notes[1].step - q.notes[0].step;
                  final gap2 = q.notes[2].step - q.notes[1].step;
                  final inv = gap1 == 3
                      ? 2
                      : gap2 == 3
                      ? 1
                      : 0;
                  if (level == 3) expect(q.answer, ['原位', '第一转位', '第二转位'][inv]);
                  final pitches = [
                    ...q.pitches.skip(3 - inv).map((p) => p - 12),
                    ...q.pitches.take(3 - inv),
                  ];
                  final type = const {
                    (4, 7): '大三和弦',
                    (3, 7): '小三和弦',
                    (3, 6): '减三和弦',
                    (4, 8): '增三和弦',
                  }[(pitches[1] - pitches[0], pitches[2] - pitches[0])];
                  expect(type, isNotNull);
                  if (level < 3) expect(q.answer, type);
                }
                if (s == SightSkill.interval) {
                  final d = q.notes.last.step - q.notes.first.step;
                  final semis = q.pitches.last - q.pitches.first;
                  final name = const {
                    (1, 1): '小二度',
                    (1, 2): '大二度',
                    (2, 3): '小三度',
                    (2, 4): '大三度',
                    (3, 5): '纯四度',
                    (3, 6): '增四度',
                    (4, 6): '减五度',
                    (4, 7): '纯五度',
                    (5, 8): '小六度',
                    (5, 9): '大六度',
                    (6, 10): '小七度',
                    (6, 11): '大七度',
                    (7, 12): '纯八度',
                  }[(d, semis)];
                  expect(name, isNotNull);
                  expect(q.answer, level == 1 ? name!.substring(1) : name);
                }
              }
            }
          }
        }
        expect(seen.length, greaterThan(35));
      },
    );
  }

  test(
    'phrase windows isolate eighths, extra, wrong, missing and duplicate attacks',
    () {
      for (final bpm in [60, 75, 90]) {
        final beat = (60000 / bpm).round();
        final q = SightDeck(
          SightSkill.phrase,
          3,
          SightClef.tenor,
          random: Random(1),
        ).draw().first;
        final input = [
          for (final n in q.notes) ((n.at * beat / 2).round(), n.midi),
        ];
        final expected = q.metronome(beat);
        expect(expected.clicks, hasLength(12));
        expect(expected.keys, isEmpty);
        expect(expected.clicks.where((c) => c.strong).map((c) => c.at), [
          0,
          4 * beat,
          8 * beat,
        ]);
        expect(SightTake.match(q, beat, input).passed(q), isTrue);
        final edge = min(180, (beat * .24).floor());
        for (final sign in [-1, 1]) {
          expect(
            SightTake.match(q, beat, [
              (sign * edge, input.first.$2),
              ...input.skip(1),
            ]).passed(q),
            isTrue,
          );
          final outside = SightTake.match(q, beat, [
            (sign * (edge + 1), input.first.$2),
            ...input.skip(1),
          ]);
          expect(outside.played.first, isNull);
          expect(outside.extras, 1);
        }
        final duplicate = SightTake.match(q, beat, [(-140, 62), ...input]);
        expect(duplicate.offset.first, 0);
        expect(duplicate.extras, 1);
        expect(duplicate.passed(q), isFalse);
        expect(SightTake.match(q, beat, input.sublist(1)).passed(q), isFalse);
        expect(
          SightTake.match(q, beat, [
            (0, input.first.$2 + 1),
            ...input.skip(1),
          ]).passed(q),
          isFalse,
        );
      }
    },
  );

  test(
    'piano example and count-in render offline with correct duration and no digital clipping',
    () {
      final keys = PianoBank.decode(File(PianoBank.asset).readAsBytesSync());
      for (final skill in SightSkill.values) {
        final q = SightDeck(skill, 3, null, random: Random(8)).draw().first;
        for (final clip in [
          q.playback(),
          if (skill == SightSkill.phrase) q.metronome(667),
        ]) {
          final bytes = clip.render(keys);
          final samples = Int16List.sublistView(bytes, 44);
          expect(samples.length, (clip.ms * scoreSampleRate / 1000).round());
          expect(samples.any((v) => v.abs() > 100), isTrue);
          expect(samples.every((v) => v.abs() <= 30500), isTrue);
        }
      }
    },
  );
}
