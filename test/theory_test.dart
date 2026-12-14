import 'dart:io';
import 'dart:typed_data';
import 'package:cello_practice/core/audio/piano_bank.dart';
import 'package:cello_practice/theory/theory_audio.dart';
import 'package:cello_practice/theory/theory_content.dart';
import 'package:cello_practice/theory/theory_progress.dart';
import 'package:cello_practice/theory/theory_rhythm.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every lesson is reachable with unique stable question keys', () {
    expect(theoryStages.map((s) => s.number), List.generate(10, (i) => i + 1));
    expect(theoryLessons.length, 36);
    expect(theoryQuestions, hasLength(204));
    expect(theoryLessons.map((l) => l.id).toSet(), hasLength(36));
    final all = theoryStages.expand((s) => s.questions).toList();
    expect(theoryQuestions, hasLength(all.length));
    expect(all.map((q) => q.kind).toSet(), TheoryKind.values.toSet());
    for (final q in all) {
      expect(q.why, isNotEmpty);
      expect(q.choices.toSet(), hasLength(q.choices.length), reason: q.id);
      if (q.kind == TheoryKind.rhythm) {
        final r = q.rhythm!;
        expect(r.cells.length, r.beats * 4);
        expect(r.evaluate(r.attacks).correct, isTrue);
      } else if (q.kind == TheoryKind.dictation) {
        expect(q.pitches, hasLength(8));
        expect(
          q.pitches.every([60, 62, 64, 65, 67, 69, 71, 72].contains),
          isTrue,
        );
      } else {
        expect(q.choices.length, greaterThanOrEqualTo(3));
      }
      if (q.kind == TheoryKind.staff) {
        expect(q.choices.first, q.label(q.pitches.single));
      }
      if (q.kind == TheoryKind.scale) {
        expect(q.choices.first, q.label(q.pitches[q.gap!]));
        expect(
          [
            for (int i = 1; i < q.pitches.length; i++)
              q.pitches[i] - q.pitches[i - 1],
          ],
          [2, 2, 1, 2, 2, 2, 1],
        );
      }
      if (q.kind == TheoryKind.chord || q.kind == TheoryKind.harmony) {
        expect(q.pitches.length % 3, 0);
      }
    }
  });

  test(
    'clef anchors, ledger lines, flats and sharps follow written letters',
    () {
      expect(staffStep(67) - ReadingClef.treble.middle, -2);
      expect(staffStep(53) - ReadingClef.bass.middle, 2);
      expect(staffStep(60) - ReadingClef.alto.middle, 0);
      expect(staffStep(60) - ReadingClef.treble.middle, -6);
      expect(staffStep(60) - ReadingClef.bass.middle, 6);
      expect(staffStep(70, flat: true), staffStep(71));
      expect(staffStep(66), staffStep(65));
      expect(pitchLabel(70, flat: true), 'B♭4');
    },
  );

  test(
    'tap matching keeps early and late tolerance symmetric, excludes rest taps and detects duplicates',
    () {
      const pattern = RhythmPattern(3, 'x-..x-x-..x-');
      final score = pattern.evaluate([-125, 1500 + 145, 2280]);
      expect(score.hits.map((h) => h.status), [
        TapStatus.early,
        TapStatus.late,
        TapStatus.onTime,
        TapStatus.missed,
      ]);
      expect(score.correct, isFalse);
      expect(score.extras, 0);
      final clean = pattern.evaluate([-100, 1600, 2150, 3750]);
      expect(clean.correct, isTrue);
      final over = pattern.evaluate([-120, 4, 750, 1500, 2250, 3750]);
      expect(over.extras, 2);
      expect(over.hits.first.deltaMs, 4);
      expect(over.correct, isFalse);
      expect(pattern.evaluate([]).count(TapStatus.missed), 4);
    },
  );

  test(
    'chords, short dictation, clicks and response taps use a single playable PCM timeline',
    () {
      final bank = PianoBank.decode(File(PianoBank.asset).readAsBytesSync());
      final triad = theoryQuestions['a-chord']!;
      final chord = TheoryClip.example(triad);
      final split = TheoryClip.example(triad, separated: true);
      expect(chord.keys.map((k) => k.startBeat).toSet(), {0.0});
      expect(split.keys.map((k) => k.startBeat).toSet(), hasLength(3));
      final dictation = TheoryClip.example(theoryQuestions['phrase3']!);
      expect(dictation.clicks.map((c) => c.at), [0, 2500]);
      final pattern = theoryQuestions['pulse']!.rhythm!;
      final backing = TheoryClip.taps(pattern, []);
      final replay = TheoryClip.taps(pattern, [-132, 850]);
      expect(backing.keys, isEmpty);
      expect(replay.keys.map((k) => k.startBeat), [2868, 3850]);
      expect(replay.clicks.where((c) => c.strong).map((c) => c.at), [
        0,
        3000,
        6000,
      ]);
      for (final clip in [chord, split, dictation, backing, replay]) {
        final wav = clip.render(bank);
        expect(String.fromCharCodes(wav.take(4)), 'RIFF');
        final data = ByteData.sublistView(wav);
        final rate = data.getUint32(24, Endian.little);
        expect(wav.length, 44 + 2 * (rate * clip.ms / 1000).round());
        expect(wav.skip(44).any((b) => b != 0), isTrue);
        expect(wav.last, 0);
      }
      expect(backing.render(bank), isNot(equals(replay.render(bank))));
    },
  );

  test(
    'daily queue, wrong answers, last lesson and counts restore independently across days',
    () async {
      final dir = await Directory.systemTemp.createTemp('theory-progress-');
      addTearDown(() => dir.delete(recursive: true));
      final cello = File('${dir.path}/practice-history.json');
      await cello.writeAsString('unchanged');
      DateTime now = DateTime(2026, 12, 14);
      final first = TheoryProgress(directory: dir, now: () => now);
      await first.initialize();
      final plan = first.remainingToday;
      expect(plan, hasLength(5));
      for (final q in plan) {
        first.answer(q, q != plan[2]);
      }
      first.answer(theoryQuestions['phrase4']!, false);
      await first.saved;
      expect(first.dailyDone, 4);
      final restored = TheoryProgress(directory: dir, now: () => now);
      await restored.initialize();
      expect(restored.remainingToday, [plan[2]]);
      expect(restored.lastLesson?.id, 'write');
      expect(
        restored.mistakes,
        containsAll([theoryQuestions['phrase4'], plan[2]]),
      );
      expect(restored.attempts, 6);
      expect(restored.hits, 4);
      restored.answer(plan[2], true);
      expect(restored.dailyDone, 5);
      expect(restored.mistakes.single.id, 'phrase4');
      now = DateTime(2026, 12, 15);
      restored.refreshDay();
      expect(restored.dailyDone, 0);
      expect(restored.remainingToday.first.id, 'phrase4');
      restored.answer(theoryQuestions['phrase4']!, true);
      await restored.saved;
      final again = TheoryProgress(directory: dir, now: () => now);
      await again.initialize();
      expect(again.mistakes, isEmpty);
      expect(again.mastered, 6);
      expect(again.dailyDone, 1);
      expect(await cello.readAsString(), 'unchanged');
    },
  );

  test(
    'a corrupt notebook still allows drills without overwriting the original',
    () async {
      final dir = await Directory.systemTemp.createTemp('theory-corrupt-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/theory-v1.json');
      await file.writeAsString('partial...');
      final progress = TheoryProgress(directory: dir);
      await progress.initialize();
      expect(progress.ready, isTrue);
      expect(progress.temporary, isTrue);
      progress.answer(theoryQuestions.values.first, true);
      await progress.saved;
      expect(progress.mastered, 1);
      expect(await file.readAsString(), 'partial...');
    },
  );
}
