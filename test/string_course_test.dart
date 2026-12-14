import 'dart:io';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/instruments/lessons.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final kind in [Instrument.violin, Instrument.viola]) {
    final violin = kind == Instrument.violin;
    final course = studioLessons(kind);
    final second = kind.openStrings[1];
    MusicalScore score(int n) => course[n - 1].score;
    int stringOf(ScoreNote n) => kind
        .placement(
          n.midi,
          preferredString: n.studioString,
          position: n.studioPosition,
        )!
        .string;

    test(
      '$kind: new score excerpts have playable hand frames and complete bows',
      () {
        expect(course.length, 36);
        final titles = <String>{};
        for (int number = 9; number <= course.length; number++) {
          final lesson = course[number - 1];
          final s = lesson.score;
          expect(s.id, '${kind.name}_lesson_$number');
          expect(titles.add(s.title), isTrue);
          expect(lesson.focus.$1, lessThanOrEqualTo(lesson.focus.$2));
          final (start, end) = lesson.focusRange;
          final notes = s.allNotes;
          expect(
            notes[start].startBeat,
            s.measures[lesson.focus.$1 - 1].startBeat,
          );
          expect(notes[end], same(s.measures[lesson.focus.$2 - 1].notes.last));
          for (final m in s.measures) {
            expect(m.actualDurationBeats, m.durationBeats, reason: s.title);
            expect(m.clef, violin ? ScoreClef.treble : ScoreClef.alto);
            expect(m.clickBeats.length, m.timeSignatureNumerator);
          }
          for (final (i, n) in notes.indexed) {
            expect(n.id, i);
            expect(n.recommendedFingering, isNull);
            final mark = n.expression;
            if (n.isRest) {
              expect(
                mark.slurFromPrevious || mark.slurToNext || mark.staccato,
                isFalse,
              );
              continue;
            }
            if (number <= 24) expect(n.studioPosition, 1);
            expect(
              kind.placement(n.midi, position: n.studioPosition),
              isNotNull,
            );
            if (n.studioString != null) expect(stringOf(n), n.studioString);
            expect(
              mark.slurFromPrevious,
              i > 0 && notes[i - 1].expression.slurToNext,
            );
            if (mark.slurToNext) {
              expect(i + 1, lessThan(notes.length));
              final next = notes[i + 1];
              expect(next.midi, isNot(n.midi));
              expect(
                mark.staccato || next.expression.staccato || next.isRest,
                isFalse,
              );
              expect(
                (stringOf(n) - stringOf(next)).abs(),
                lessThanOrEqualTo(1),
                reason: '${s.title} · ${n.displayName}→${next.displayName}',
              );
            }
          }
        }
      },
    );

    test('$kind: unisons and semitones use the indicated fingers', () {
      final pair = score(9).measures.skip(2).take(2).expand((m) => m.notes);
      expect(pair.map((n) => n.midi), everyElement(second + 7));
      expect(pair.map(stringOf), [1, 2, 2, 1]);
      expect(score(10).allNotes[1].midi, second + 1);
      expect(score(11).allNotes[2].midi, second + 6);
      expect(score(11).allNotes.take(5).map(stringOf), [1, 1, 1, 1, 2]);
      final chromatic = score(20).measures[6].notes;
      expect(chromatic.map((n) => n.midi), [
        second + 7,
        second + 8,
        second + 9,
        second + 10,
      ]);
      expect(chromatic[1].accidental, 'b');
      expect(chromatic[2].accidental, isNull);
      expect(chromatic[1].noteName[0], chromatic[2].noteName[0]);
    });

    test(
      '$kind: major scale and raised minor seventh match their exercises',
      () {
        final major = score(17).allNotes.map((n) => n.midi - kind.minMidi);
        final degrees = [0, 2, 4, 5, 7, 9, 11, 12, 14, 16, 17, 19, 21, 23, 24];
        expect(major, [...degrees, ...degrees.reversed]);
        final minor = score(18).allNotes;
        for (int i = 0; i < 16; i++) {
          expect(
            minor[i + 16].midi - minor[i].midi,
            [6, 9].contains(i) ? 1 : 0,
          );
        }
        final arpeggios = score(19).measures;
        expect(
          arpeggios.skip(4).take(3).map((m) => m.notes.last.midi - second),
          [0, 5, 7],
        );
      },
    );

    test(
      '$kind: original pieces use a full return to the tonic and contrasting dynamics',
      () {
        for (int i = 21; i <= 24; i++) {
          final s = score(i);
          expect(s.measures.length, i == 24 ? 16 : 12);
          expect(s.allNotes.last.noteName, s.keySignature.split(' ').first);
          expect(
            s.allNotes
                .map((n) => n.expression.dynamicMark)
                .whereType<String>()
                .toSet()
                .length,
            greaterThanOrEqualTo(3),
          );
          expect(s.hasWrittenSlurs, isTrue);
        }
        final close = score(24).measures[14].notes.skip(2);
        expect(close.map(stringOf), violin ? [1, 2] : [0, 1]);
      },
    );

    test(
      '$kind: every new lesson renders real sound at each note and the written duration',
      () {
        final bank = CelloBank.decode(
          File('assets/audio/${kind.name}.bank').readAsBytesSync(),
          first: violin ? 54 : 48,
          last: violin ? 90 : 87,
        );
        for (final l in course.skip(8)) {
          final s = l.score;
          final wav = ScoreWave(
            score: s,
            tempoBpm: s.tempoBpm,
            cello: bank,
            includeMelody: true,
            includeMetronome: false,
            expressive: true,
            loop: true,
          );
          final bytes = BytesBuilder(copy: false);
          for (final b in wav.chunks().skip(1)) {
            bytes.add(b);
          }
          final data = Int16List.view(bytes.takeBytes().buffer);
          int sample(double beat) =>
              (beat * 60 * wav.sampleRate / s.tempoBpm).round();
          final last = s.allNotes.last;
          expect(
            data.length,
            sample(last.startBeat + last.durationBeats),
            reason: s.title,
          );
          for (final n in s.allNotes.where((n) => !n.isRest)) {
            final start = sample(n.startBeat + .05 * n.durationBeats);
            final stop = sample(n.startBeat + .45 * n.durationBeats);
            expect(
              data.getRange(start, stop).any((v) => v.abs() > 200),
              isTrue,
              reason: '${s.title} #${n.id} ${n.displayName}',
            );
          }
        }
      },
    );
  }
}
