import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/instruments/lessons.dart';
import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter_test/flutter_test.dart';

// One whole note per bar makes the cut between two notes unambiguous.
MusicalScore _bars(List<String> names, {int? slurFrom, int? tieFrom}) {
  const keys = {'C': (60, 1), 'D': (62, 2), 'E': (64, 3)};
  return MusicalScore(
    id: 'studio-piano-fixture',
    instrument: Instrument.piano,
    title: '小节边界',
    composer: 'test',
    measures: [
      for (final (i, name) in names.indexed)
        ScoreMeasure(
          number: i + 1,
          clef: ScoreClef.treble,
          notes: [
            ScoreNote(
              id: i,
              measureNumber: i + 1,
              startBeat: i * 4.0,
              durationBeats: 4,
              midi: keys[name]?.$1 ?? 0,
              pianoFinger: keys[name]?.$2,
              isRest: name == 'R',
              noteName: name,
              octave: 4,
              clef: ScoreClef.treble,
              celloFingering: false,
              tiedFromPrevious: i == tieFrom,
              expression: NoteExpression(
                slurFromPrevious: i == slurFrom,
                slurToNext: i + 1 == slurFrom,
              ),
            ),
          ],
        ),
    ],
  );
}

void main() {
  for (final kind in [Instrument.violin, Instrument.viola, Instrument.piano]) {
    final lessons = studioLessons(kind);
    MusicalScore score(int lesson) => lessons[lesson - 1].score;
    List<PracticePhrase> phrases(int lesson) =>
        PhrasePlan.forStudio(score(lesson)).phrases;

    test('${kind.label} 36 课逐句覆盖全部谱面，连接点指向相邻起音', () {
      expect(lessons, hasLength(36));
      var count = 0;
      for (final lesson in lessons) {
        final s = lesson.score, notes = s.allNotes;
        final plan = PhrasePlan.forStudio(s);
        expect(plan.marks, isEmpty);
        int next = 0;
        for (final (i, p) in plan.phrases.indexed) {
          final reason = '${s.id} · 第 ${i + 1} 句';
          expect(p.number, i + 1, reason: reason);
          expect(p.start, next, reason: reason);
          expect(
            p.end,
            inInclusiveRange(p.start, notes.length - 1),
            reason: reason,
          );
          expect(
            s.measures[p.firstBar - 1].notes.first,
            same(notes[p.start]),
            reason: reason,
          );
          expect(
            s.measures[p.lastBar - 1].notes.last,
            same(notes[p.end]),
            reason: reason,
          );
          expect(
            notes[p.start].expression.slurFromPrevious,
            isFalse,
            reason: reason,
          );
          expect(notes[p.start].tiedFromPrevious, isFalse, reason: reason);
          expect(notes[p.end].expression.slurToNext, isFalse, reason: reason);
          final (a, b) = p.connection!;
          expect(a, inInclusiveRange(p.start, p.end), reason: reason);
          expect(b, inInclusiveRange(a + 1, p.end), reason: reason);
          expect(
            notes.getRange(a + 1, b).every((n) => n.isRest),
            isTrue,
            reason: reason,
          );
          for (final note in [notes[a], notes[b]]) {
            expect(
              note.isRest || note.tiedFromPrevious,
              isFalse,
              reason: reason,
            );
            expect(p.cue, contains(note.displayName), reason: reason);
          }
          if (notes[a].measureNumber != notes[b].measureNumber) {
            expect(
              p.cue,
              contains('${notes[a].measureNumber}–${notes[b].measureNumber}'),
              reason: reason,
            );
          }
          if (!kind.isKeyboard) {
            // Open strings default to position 1 in the file. That alone
            // does not mean the player has moved their left hand.
            final from = notes[a], to = notes[b];
            final changed =
                from.studioPosition != to.studioPosition &&
                from.isStoppedOn(kind) &&
                to.isStoppedOn(kind);
            expect(
              p.cue.contains('向琴身') || p.cue.contains('向弦枕'),
              changed,
              reason: reason,
            );
          }
          next = p.end + 1;
          count++;
        }
        expect(next, notes.length, reason: s.id);
      }
      expect(count, kind.isKeyboard ? 86 : 84);
    });

    test('${kind.label} 六八拍长短音按三个八分音符分组', () {
      final n = kind.isKeyboard ? 22 : 16;
      for (final p in phrases(n)) {
        final notes = score(n).allNotes;
        final (a, b) = p.connection!;
        final bar = score(n).measures[notes[b].measureNumber - 1];
        expect([notes[a].durationBeats, notes[b].durationBeats], [1.5, .5]);
        expect(notes[b].startBeat - bar.startBeat, anyOf(0, 1.5));
        expect(p.cue, contains('大拍'));
        expect(p.cue, isNot(contains('四小格')));
      }
    });

    if (!kind.isKeyboard) {
      int stringOf(ScoreNote n) => kind
          .placement(
            n.midi,
            preferredString: n.studioString,
            position: n.studioPosition,
          )!
          .string;

      test('${kind.label} 同音换把保留休止与换把方向，空弦校音不提示换把', () {
        for (final (i, p) in phrases(25).indexed) {
          final notes = score(25).allNotes;
          final (a, b) = p.connection!;
          expect(notes[a].midi, notes[b].midi);
          expect(stringOf(notes[a]), stringOf(notes[b]));
          expect(notes[b].studioPosition, i == 0 ? 3 : 1);
          expect(notes[a + 1].isRest, isTrue);
          expect(p.cue, contains('休止'));
          expect(p.cue, contains(i == 0 ? '向琴身' : '向弦枕'));
        }
        for (final (n, finger) in [(9, '四指'), (26, '二指')]) {
          final p = phrases(n).first;
          final notes = score(n).allNotes;
          final (a, b) = p.connection!;
          expect(notes[a].midi, notes[b].midi);
          expect(notes[a].isStoppedOn(kind), isTrue);
          expect(notes[b].isStoppedOn(kind), isFalse);
          expect(p.cue, contains('空弦'));
          expect(p.cue, contains(finger));
          expect(p.cue, isNot(contains('换把')));
        }
        // Reverse direction in bar four: the hand stays in third
        // position while the open string sounds on the adjacent string.
        final bar = score(26).measures[3];
        final reverse = PhrasePlan.forStudio(
          MusicalScore(
            id: 'open-to-stopped',
            instrument: kind,
            title: '空弦接三把位二指',
            composer: 'test',
            measures: [
              ScoreMeasure(
                number: 1,
                timeSignatureNumerator: 3,
                clef: bar.clef,
                notes: [
                  for (final n in bar.notes)
                    n.copyForScore(
                      measureNumber: 1,
                      startBeat: n.startBeat - bar.startBeat,
                      celloFingering: false,
                    ),
                ],
              ),
            ],
          ),
        ).phrases.single;
        expect(reverse.cue, contains('二指'));
        expect(reverse.cue, contains('空弦'));
        expect(reverse.cue, isNot(contains('换把')));
        expect(reverse.cue, isNot(contains('向琴身')));
      });
      test('${kind.label} 同指半音移动和回到空弦不提示换指', () {
        final chromatic = phrases(5).last;
        expect(chromatic.cue, contains('同一根手指'));
        expect(chromatic.cue, isNot(contains('换指')));
        final open = phrases(10).last;
        expect(open.cue, contains('松开一指'));
        expect(open.cue, contains('空弦'));
        final detached = phrases(24).last;
        expect(detached.cue, contains('断奏'));
        expect(detached.cue, contains('空弦'));
      });
      test('${kind.label} 换弦连弓用同一弓，断奏不提示连弓', () {
        final legato = phrases(14).first;
        final (a, b) = legato.connection!;
        expect(
          stringOf(score(14).allNotes[a]),
          isNot(stringOf(score(14).allNotes[b])),
        );
        expect(legato.cue, contains('同一弓'));
        final short = phrases(15).first;
        expect(
          score(15).allNotes[short.connection!.$1].expression.staccato,
          isTrue,
        );
        expect(short.cue, isNot(contains('同一弓')));
      });
    } else {
      test('左右手上行与下行的穿指、跨指方向对应谱面', () {
        for (final (n, i, pitch1, pitch2, f1, f2) in [
          (9, 0, 64, 65, 3, 1),
          (9, 1, 65, 64, 1, 3),
          (10, 0, 55, 57, 1, 3),
          (10, 1, 57, 55, 3, 1),
        ]) {
          final p = phrases(n)[i];
          final notes = score(n).allNotes;
          final (a, b) = p.connection!;
          expect([notes[a].midi, notes[b].midi], [pitch1, pitch2]);
          expect([notes[a].pianoFinger, notes[b].pianoFinger], [f1, f2]);
          expect(p.cue, contains(n == 9 ? '右手' : '左手'));
          expect(p.cue, contains(f2 == 1 ? '掌下' : '上方'));
        }
      });
      test('两拍及半拍休止包含在练习中，切分开头不被丢弃', () {
        for (final (n, duration) in [(17, 2.0), (27, .5)]) {
          final p = phrases(n).first;
          final notes = score(n).allNotes;
          final (a, b) = p.connection!;
          expect(b, a + 2);
          expect(notes[a + 1].isRest, isTrue);
          expect(notes[a + 1].durationBeats, duration);
          expect(p.cue, contains('休止'));
        }
        expect(score(27).allNotes[phrases(27).first.start].isRest, isTrue);
      });
    }
  }

  test('跨小节连奏后还有延音线，两者结束后才分句', () {
    final s = _bars(['C', 'D', 'E', 'E', 'D', 'C'], slurFrom: 2, tieFrom: 3);
    final spans = PhrasePlan.forStudio(s).phrases;
    expect(spans.map((p) => (p.firstBar, p.lastBar)), [(1, 4), (5, 6)]);
  });

  test('首尾整小节休止留在谱中，单音句不产生空练习', () {
    final s = _bars(['R', 'R', 'C', 'D', 'R', 'R']);
    final spans = PhrasePlan.forStudio(s).phrases;
    expect(spans.map((p) => (p.start, p.end, p.connection)), [
      (0, 2, (2, 2)),
      (3, 5, (3, 3)),
    ]);
  });
}
