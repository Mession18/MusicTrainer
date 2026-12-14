import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/piano_bank.dart';
import 'package:cello_practice/theory/lesson_examples.dart';
import 'package:cello_practice/theory/pulse_pattern.dart';
import 'package:cello_practice/theory/theory_content.dart';
import 'package:cello_practice/theory/theory_path.dart';
import 'package:cello_practice/theory/theory_progress.dart';
import 'package:cello_practice/theory/theory_rhythm.dart';
import 'package:cello_practice/theory/workshops.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all 36 lessons have a playable example and a real follow-up skill', () {
    expect(
      lessonExamples.keys,
      unorderedEquals(theoryLessons.map((l) => l.id)),
    );
    final bank = PianoBank.decode(File(PianoBank.asset).readAsBytesSync());
    expect(labSkills.values.expand((a) => a), hasLength(20));
    for (final ex in lessonExamples.values) {
      expect(labSkills[ex.track], contains(ex.skill));
      expect(ex.level, inInclusiveRange(1, 3));
      expect(ex.tryIt, isNotEmpty);
      final real = ex.clip();
      final slow = ex.clip(slow: true);
      expect(
        slow.ms - 240,
        closeTo((real.ms - 240) * 4 / 3, ex.cells.length / 2 + 1),
      );
      expect(slow.keys.map((k) => k.midi), real.keys.map((k) => k.midi));
      for (final k in real.keys) {
        expect(k.startBeat + k.durationBeats, lessThan(real.ms));
        expect(k.midi, inInclusiveRange(21, 108));
      }
      final audio = ByteData.sublistView(real.render(bank));
      for (final n in real.keys) {
        final rate = audio.getUint32(24, Endian.little);
        final start = 44 + 2 * (n.startBeat * rate / 1000).round();
        final end =
            start + 2 * (min(n.durationBeats, 160) * rate / 1000).round();
        var peak = 0;
        for (int i = start; i < end; i += 2) {
          peak = max(peak, audio.getInt16(i, Endian.little).abs());
        }
        expect(peak, greaterThan(100), reason: ex.listen);
      }
    }
  });

  test(
    'every unit check rotates through all lessons, placement samples all units',
    () {
      final placement = theoryPaper(0, 0);
      expect(placement, hasLength(10));
      for (final unit in theoryStages) {
        expect(unit.questions, contains(placement[unit.number - 1]));
        final seen = <String>{};
        for (int i = 0; i < 8; i++) {
          final sheet = theoryPaper(unit.number, i);
          expect(sheet.toSet(), hasLength(unit.lessons.length * 2));
          expect(sheet, orderedEquals(theoryPaper(unit.number, i)));
          for (final lesson in unit.lessons) {
            expect(sheet.where(lesson.questions.contains), hasLength(2));
          }
          seen.addAll(sheet.map((q) => q.id));
        }
        expect(seen, unorderedEquals(unit.questions.map((q) => q.id)));
      }
    },
  );

  test(
    'upgrade preserves a five-question plan, latest results, checks and spaced review',
    () async {
      final dir = await Directory.systemTemp.createTemp('theory-schema-');
      addTearDown(() => dir.delete(recursive: true));
      final ids = theoryQuestions.keys.take(5).toList();
      await File('${dir.path}/theory-v1.json').writeAsString(
        jsonEncode({
          'schema': 1,
          'total': 2,
          'hits': 1,
          'attempts': {ids.first: 1, ids[1]: 1},
          'correct': [ids.first],
          'day': '2026-12-14',
          'plan': ids,
          'done': [ids.first],
          'last': 'anchors',
        }),
      );
      var now = DateTime(2026, 12, 14, 21);
      Future<TheoryProgress> open() async {
        final progress = TheoryProgress(directory: dir, now: () => now);
        await progress.initialize();
        return progress;
      }

      final a = await open();
      expect(a.attempts, 2);
      expect(a.lastLesson?.id, 'anchors');
      expect(a.mistakes.single.id, ids[1]);
      expect(a.remainingToday.map((e) => e.id), ids.skip(1));
      final review = theoryQuestions[ids[1]]!;
      a.answer(review, true);
      a.answer(review, true);
      a.recordWorkout(LabTrack.ear, '七和弦', 2, 2, 5);
      a.recordWorkout(LabTrack.sight, '快速认音', 1, 5, 5);
      final paper = a.paper(8);
      a.finishCheck(8, paper, [paper.last]);
      await a.saved;
      now = DateTime(2026, 12, 15);
      final b = await open();
      expect(b.check(8)?.passed, true);
      expect(b.check(8)?.recommendation, lessonByQuestion[paper.last.id]!.id);
      expect(b.paper(8), isNot(orderedEquals(paper)));
      expect(b.workouts.first.track, LabTrack.sight);
      expect(labSuggestion(b, LabTrack.ear), (
        track: LabTrack.ear,
        skill: '七和弦',
        level: 2,
      ));
      expect(labSuggestion(b, LabTrack.sight).skill, '加线认读');
      expect(b.due, [review]);
      expect(b.remainingToday.first, review);
      b.answer(review, true);
      now = DateTime(2026, 12, 17);
      expect(b.due, isEmpty);
      now = DateTime(2026, 12, 18);
      expect(b.due, [review]);
      b.answer(review, false);
      expect(b.due, isEmpty);
      expect(b.mistakes, contains(review));
      b.finishCheck(8, b.paper(8), b.paper(8).take(4).toList());
      await b.saved;
      final c = await open();
      expect(c.check(8)?.passed, false);
      expect(c.check(8)?.best, 7);
      expect(c.check(8)?.attempts, 2);
      expect(c.mistakes, contains(review));
    },
  );

  test(
    '120-round window and malformed workshop rows never change course answers',
    () {
      final p = TheoryProgress.memory();
      p.recordWorkout(LabTrack.sight, '', 1, 2, 2);
      p.recordWorkout(LabTrack.ear, 'test', 1, 5, 3);
      expect(p.workouts, isEmpty);
      for (int i = 0; i < 130; i++) {
        p.recordWorkout(LabTrack.rhythm, '看谱点拍', 2, i % 5, 5);
      }
      expect(p.workouts.length, 120);
      expect(p.attempts, 0);
      expect(p.mastered, 0);
      expect(LabResult.read(['ear', 'test', 2147483648, 1, 1, 1]), isNull);
    },
  );

  test(
    'all simple and compound grids have a full count-in, no drift or duplicate credit',
    () {
      final rng = Random(2026);
      final meters = <String>{};
      for (int level = 1; level <= 3; level++) {
        for (int i = 0; i < 100; i++) {
          final p = PulsePattern.make(rng, level, 48 + (i % 9) * 6);
          meters.add(p.meter);
          final clip = p.clip(p.onsets);
          expect(clip.clicks.length, p.pulses * 3);
          expect(clip.clicks.where((c) => c.strong).map((c) => c.at), [
            0,
            p.intro,
            p.intro * 2,
          ]);
          expect(clip.keys.first.startBeat, p.intro);
          expect(clip.keys.last.startBeat, lessThan(p.intro + p.end));
          expect(p.evaluate(p.onsets).passed, isTrue);
          expect(p.evaluate([...p.onsets, 0]).extras, 1);
          expect(
            p.evaluate(p.onsets.skip(1).toList()).count(TapStatus.missed),
            1,
          );
          expect(
            p
                .evaluate([-p.tolerance - 1, ...p.onsets.skip(1)])
                .count(TapStatus.early),
            1,
          );
          expect(
            p
                .evaluate([p.tolerance + 1, ...p.onsets.skip(1)])
                .count(TapStatus.late),
            1,
          );
          expect(
            p.evaluate(p.onsets.map((e) => e + p.tolerance).toList()).passed,
            isTrue,
          );
        }
      }
      expect(meters, {'2/4', '3/4', '4/4', '6/8', '9/8', '12/8'});
    },
  );
}
