import 'dart:io';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/piano_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/instruments/lessons.dart';
import 'package:cello_practice/core/score/piano_arrangement.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final lessons = studioLessons(Instrument.piano);
  StudioLesson course(int n) => lessons[n - 1];
  List<ScoreNote> notes(int n) => course(n).score.allNotes;
  final pairs = [
    for (int n = 1; n <= 4; n++) (n, n + 4),
    for (int n = 9; n <= 35; n += 2) (n, n + 1),
  ];

  test(
    'nine stages keep the original IDs and pair eighteen two-hand studies',
    () {
      expect(lessons, hasLength(36));
      for (final (a, b) in pairs) {
        final upper = course(a), lower = course(b);
        expect(upper.leftHand, isFalse);
        expect(lower.leftHand, isTrue);
        expect(upper.partnerId, 'piano_lesson_$b');
        expect(lower.partnerId, 'piano_lesson_$a');
        expect(upper.score.title.replaceFirst('右手', '左手'), lower.score.title);
        expect(upper.focus, lower.focus);
        expect(upper.score.keySignature, lower.score.keySignature);
        expect(upper.score.tempoBpm, lower.score.tempoBpm);
        expect(upper.score.measures.length, lower.score.measures.length);
        final pitches = [
          ...notes(a),
          ...notes(b),
        ].where((n) => !n.isRest).map((n) => n.midi).toList()..sort();
        expect(
          pitches.last - pitches.first,
          lessThanOrEqualTo(24),
          reason: 'pair $a/$b',
        );

        for (final (j, measure) in upper.score.measures.indexed) {
          final other = lower.score.measures[j];
          expect(other.startBeat, measure.startBeat);
          expect(other.timeSignatureNumerator, measure.timeSignatureNumerator);
          expect(
            other.timeSignatureDenominator,
            measure.timeSignatureDenominator,
          );
          expect(other.actualDurationBeats, measure.durationBeats);
          expect(measure.actualDurationBeats, measure.durationBeats);
          for (final r in measure.notes.where((n) => !n.isRest)) {
            for (final l in other.notes.where((n) => !n.isRest)) {
              if (r.startBeat < l.startBeat + l.durationBeats &&
                  l.startBeat < r.startBeat + r.durationBeats) {
                expect(
                  r.midi,
                  greaterThan(l.midi),
                  reason: 'pair $a/$b, bar ${measure.number}',
                );
              }
            }
          }
        }
      }
    },
  );

  test('finger numbers, expression and focus refer to actual notes', () {
    for (final lesson in lessons) {
      final s = lesson.score;
      final (begin, end) = lesson.focusRange;
      expect(begin, inInclusiveRange(0, s.allNotes.length - 1));
      expect(end, inInclusiveRange(begin, s.allNotes.length - 1));
      expect(s.allNotes.sublist(begin, end + 1).any((n) => !n.isRest), isTrue);
      for (final (i, n) in s.allNotes.indexed) {
        final e = n.expression;
        if (n.isRest) {
          expect(n.pianoFinger, isNull);
          expect(e.slurFromPrevious || e.slurToNext || e.staccato, isFalse);
          expect(e.dynamicMark, isNull);
        } else {
          expect(n.pianoFinger, inInclusiveRange(1, 5));
          expect(
            lesson.fingering(n),
            startsWith(lesson.leftHand ? '左手' : '右手'),
          );
        }
        expect(
          e.slurFromPrevious,
          i > 0 && s.allNotes[i - 1].expression.slurToNext,
        );
        if (e.staccato) expect(e.slurToNext, isFalse);
      }
      expect(s.allNotes.last.expression.slurToNext, isFalse);
    }
  });

  test('C and G scale finger crossings, semitones and flat notation', () {
    for (final number in [9, 10, 11, 12]) {
      final first = notes(number).take(15);
      final root = first.first.midi;
      expect(first.map((n) => n.midi - root), [
        0,
        2,
        4,
        5,
        7,
        9,
        11,
        12,
        11,
        9,
        7,
        5,
        4,
        2,
        0,
      ]);
      expect(
        first.map((n) => n.pianoFinger).join(),
        number.isOdd ? '123123454321321' : '543213212312345',
      );
      if (number >= 11) expect(first.elementAt(6).noteName, 'F#');
    }
    expect(
      notes(15).where((n) => n.noteName == 'Bb').map((n) => n.pianoFinger),
      [4, 4, 4],
    );
    expect(notes(16).where((n) => n.expression.staccato), hasLength(14));
    expect(course(16).score.measures.first.timeSignatureNumerator, 3);
  });

  test(
    'the valley changes leader after bar four, with two silent beats for the answer',
    () {
      for (final bar in [1, 2, 3, 5, 6, 7]) {
        final leader = course(bar < 4 ? 17 : 18).score.measures[bar - 1];
        final answer = course(bar < 4 ? 18 : 17).score.measures[bar - 1];
        expect(leader.notes.last.isRest, isTrue);
        expect(leader.notes.last.durationBeats, 2);
        expect(answer.notes.first.isRest, isTrue);
        expect(answer.notes[1].startBeat, leader.startBeat + 2);
      }
    },
  );

  test(
    'compound meter and the four-phrase recital preserve the change of roles',
    () {
      for (final n in [21, 22]) {
        for (final m in course(n).score.measures) {
          expect(m.timeSignatureNumerator, 6);
          expect(m.timeSignatureDenominator, 8);
          expect(m.actualDurationBeats, 3);
          expect(m.clickBeats, hasLength(6));
        }
      }
      double velocity(int n, int bar) {
        final first = course(
          n,
        ).score.measures[bar - 1].notes.firstWhere((note) => !note.isRest);
        return first.expression.attackVelocity(first.startBeat);
      }

      expect(velocity(23, 1), greaterThan(velocity(24, 1)));
      expect(velocity(23, 9), lessThan(velocity(24, 9)));
      expect(velocity(23, 13), greaterThan(velocity(24, 13)));
      for (final n in [23, 24]) {
        expect(course(n).score.measures, hasLength(16));
        expect(notes(n).last.durationBeats, 4);
        expect(notes(n).last.noteName, 'C');
      }
    },
  );

  test('opposite scales cross fingers together and stay on separate keys', () {
    final high = notes(25), low = notes(26);
    for (int i = 0; i < 12; i++) {
      expect(high[i].startBeat, low[i].startBeat);
      expect(high[i].pianoFinger, low[i].pianoFinger);
      if (i == 0) continue;
      expect(
        (high[i].midi - high[i - 1].midi).sign,
        -(low[i].midi - low[i - 1].midi).sign,
      );
    }
    expect(high[6].midi - low[6].midi, 24);
    expect(high.skip(9).take(3).map((n) => (n.noteName, n.pianoFinger)), [
      ('G', 2),
      ('F', 1),
      ('E', 3),
    ]);
    expect(low.skip(9).take(3).map((n) => (n.noteName, n.pianoFinger)), [
      ('F', 2),
      ('G', 1),
      ('A', 3),
    ]);
    expect(high.last.midi - low.last.midi, 12);
  });

  test('syncopations trade hands while the other keeps four short beats', () {
    for (final bar in [1, 2, 5, 6]) {
      final lead = course(bar < 5 ? 27 : 28).score.measures[bar - 1];
      final pulse = course(bar < 5 ? 28 : 27).score.measures[bar - 1];
      expect(lead.notes.first.isRest, isTrue);
      expect(lead.notes.map((n) => n.durationBeats), [.5, 1, .5, 2]);
      expect(pulse.notes, hasLength(4));
      for (final n in pulse.notes) {
        expect(n.expression.staccato, isTrue);
        expect(n.durationBeats, 1);
      }
    }
  });

  test(
    'Alberti bass and broken C major inversions match the listening guide',
    () {
      for (final m in course(30).score.measures.take(11)) {
        final pitches = m.notes.map((n) => n.midi).toList();
        expect(pitches[0], lessThan(pitches[2]));
        expect(pitches[2], lessThan(pitches[1]));
        expect(pitches[1], pitches[3]);
        expect(m.notes.map((n) => n.durationBeats), everyElement(.5));
      }
      expect(notes(32).take(9).map((n) => n.midi), [
        48,
        52,
        55,
        52,
        55,
        60,
        55,
        60,
        64,
      ]);
      expect(notes(32).take(9).map((n) => n.pianoFinger).join(), '531531521');
    },
  );

  test('three-bar imitation follows a bar later, then the leader switches', () {
    final upper = course(33).score.measures, lower = course(34).score.measures;
    for (final (first, second) in [(0, 1), (5, 4)]) {
      for (int i = 0; i < 3; i++) {
        final r = upper[first + i], l = lower[second + i];
        expect(
          r.notes.map((n) => (n.midi, n.durationBeats)),
          l.notes.map((n) => (n.midi + 12, n.durationBeats)),
        );
      }
    }
  });

  test('the rondo writes out ABACA and restores the lead at bar 17', () {
    for (final n in [35, 36]) {
      final bars = course(n).score.measures;
      expect(bars, hasLength(20));
      expect(course(n).focus, (13, 17));
      List<(int, int?, double)> section(int start) => bars
          .skip(start - 1)
          .take(4)
          .expand((m) => m.notes)
          .map((note) => (note.midi, note.pianoFinger, note.durationBeats))
          .toList();
      expect(section(9), section(1));
      expect(section(17), section(1));
      expect(section(5), isNot(section(1)));
      expect(section(13), isNot(section(1)));
      expect(section(13), isNot(section(5)));
      expect(bars[12].notes.first.expression.dynamicMark, n == 35 ? 'p' : 'mf');
      expect(bars[16].notes.first.expression.dynamicMark, n == 35 ? 'mf' : 'p');
    }
  });

  test(
    'every piano part sounds identical as solo or as the other lesson’s full-volume companion',
    () {
      final bank = PianoBank.decode(File(PianoBank.asset).readAsBytesSync());
      Uint8List render(StudioLesson l, {required bool solo}) {
        final s = l.score;
        final wave = ScoreWave(
          score: s,
          pianoBank: bank,
          tempoBpm: s.tempoBpm,
          piano: solo
              ? const []
              : PianoArrangement(s).notes(PianoStyle.original),
          pianoVolume: 1,
          includeMelody: solo,
          includeMetronome: false,
          expressive: true,
          loop: true,
        );
        final pcm = BytesBuilder(copy: false);
        for (final block in wave.chunks().skip(1)) {
          pcm.add(block);
        }
        return pcm.takeBytes();
      }

      for (final l in lessons) {
        final other = lessons.singleWhere((p) => p.score.id == l.partnerId);
        final primary = render(l, solo: true);
        final secondary = render(other, solo: false);
        final end = l.score.allNotes.last;
        final frames =
            ((end.startBeat + end.durationBeats) *
                    60 /
                    l.score.tempoBpm *
                    scoreSampleRate)
                .round();
        expect(primary.length, frames * 2, reason: l.score.title);
        expect(primary.any((v) => v != 0), isTrue);
        expect(listEquals(primary, secondary), isTrue, reason: l.score.title);
      }
    },
  );
}
