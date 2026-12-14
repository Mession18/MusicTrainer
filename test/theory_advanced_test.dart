import 'dart:io';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/piano_bank.dart';
import 'package:cello_practice/theory/theory_advanced.dart';
import 'package:cello_practice/theory/theory_audio.dart';
import 'package:cello_practice/theory/theory_content.dart';
import 'package:cello_practice/theory/theory_path.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final stages = buildAdvancedStages();
  final lessons = stages.expand((s) => s.lessons).toList();
  final all = stages.expand((s) => s.questions).toList();
  TheoryQuestion question(String id) =>
      all.singleWhere((q) => q.id == 'adv-$id');
  List<int> notes(String id) => question(id).pitches;

  test(
    'six advanced stages contain 24 guided lessons with stable, independent exercises',
    () {
      expect(stages.map((s) => s.number), [5, 6, 7, 8, 9, 10]);
      for (final stage in stages) {
        expect(stage.lessons, hasLength(4));
        for (final lesson in stage.lessons) {
          expect(lesson.guide.split('\n'), hasLength(2), reason: lesson.id);
          expect(lesson.guide.length, greaterThan(85), reason: lesson.id);
          expect(lesson.questions, hasLength(6));
        }
      }
      expect(lessons.map((l) => l.id).toSet(), hasLength(24));
      expect(all.map((q) => q.id).toSet(), hasLength(144));
      expect(all.map((q) => q.kind).toSet(), TheoryKind.values.toSet());
      expect(
        buildAdvancedStages().expand((s) => s.questions).map((q) => q.id),
        all.map((q) => q.id),
      );
      for (final q in all) {
        expect(q.id, startsWith('adv-'));
        expect(q.prompt, isNotEmpty);
        expect(q.why.length, greaterThanOrEqualTo(16), reason: q.id);
        final options = q.choices.map(spoken).toSet();
        expect(options.length, q.choices.length, reason: q.id);
        if (q.rhythm == null && q.kind != TheoryKind.dictation) {
          expect(options.length, greaterThanOrEqualTo(3), reason: q.id);
        }
        if (q.listening) expect(q.pitches, isNotEmpty, reason: q.id);
      }
    },
  );

  test(
    'three rotating checks visit each question in every advanced stage exactly once',
    () {
      for (final stage in stages) {
        final visited = <String>[];
        for (var round = 0; round < 3; round++) {
          final batch = theoryPaper(stage.number, round);
          expect(batch, hasLength(8));
          for (final lesson in stage.lessons) {
            final fromLesson = batch.where(
              (q) => lessonByQuestion[q.id]?.id == lesson.id,
            );
            expect(fromLesson, hasLength(2));
          }
          visited.addAll(batch.map((q) => q.id));
        }
        expect(visited, unorderedEquals(stage.questions.map((q) => q.id)));
      }
    },
  );

  test('ties and cross-bar syncopation keep the downbeat silent', () {
    for (final q in all.where((q) => q.kind == TheoryKind.rhythm)) {
      final r = q.rhythm!;
      expect(r.cells, hasLength(r.beats * 4));
      expect(r.evaluate(r.attacks).correct, isTrue);
      expect(r.evaluate([...r.attacks, r.attacks.first]).correct, isFalse);
    }
    expect(question('sync-bar').rhythm!.attacks, [0, 750, 1875, 3000, 3750]);
    expect(question('compound-cross').rhythm!.attacks, [
      0,
      1125,
      2250,
      3000,
      3750,
    ]);
  });

  test(
    'three clefs agree on middle C, and ledger-line spellings survive a transposed staff',
    () {
      final anchors = [
        for (final clef in ['treble', 'bass', 'alto']) question('clef-$clef'),
      ];
      expect(anchors.map((q) => q.pitches.single), everyElement(60));
      expect(anchors.map((q) => staffStep(60) - q.clef.middle), [-6, 6, 0]);
      for (final q in all.where((q) => q.kind == TheoryKind.staff)) {
        expect(q.choices.first, q.label(q.pitches.single));
        expect(
          (staffStep(q.pitches.single, flat: q.flat) - q.clef.middle).abs(),
          lessThanOrEqualTo(6),
        );
      }
      expect(question('ledger-c-flat').choices.first, 'B♭4');
      for (final q in all.where((q) => q.kind == TheoryKind.scale)) {
        expect(q.choices.first, q.label(q.pitches[q.gap!]));
        expect(
          [for (int i = 1; i < 8; i++) q.pitches[i] - q.pitches[i - 1]],
          [2, 2, 1, 2, 2, 2, 1],
        );
        expect(q.pitches.map((n) => q.label(n)[0]).toSet(), hasLength(7));
      }
    },
  );

  test(
    'minor scales, modes, compound intervals and transpositions preserve their sounding distances',
    () {
      expect(notes('minor-a').sublist(5), [65, 68, 69]);
      expect(notes('minor-e').sublist(2), [61, 63, 64]);
      expect(notes('minor-d'), [74, 72, 70, 69]);
      expect(notes('degrees-dorian')[5], 71);
      expect(notes('degrees-mixo')[6], 65);
      for (final (id, span) in [
        ('number-ninth', 14),
        ('number-tenth', 15),
        ('number-twelfth', 19),
        ('quality-third', -3),
        ('quality-sixth', 8),
        ('quality-seventh', 11),
        ('concert-a', -3),
        ('concert-f', -7),
        ('concert-bb', -2),
      ]) {
        final pair = notes(id);
        expect(pair.last - pair.first, span, reason: id);
      }
      for (final (id, delta) in [
        ('transpose-up', 2),
        ('transpose-back', -2),
        ('transpose-hear', 5),
        ('concert-melody', -2),
        ('orch-range', -12),
        ('octave-hear', 12),
      ]) {
        final melody = notes(id);
        final half = melody.length ~/ 2;
        expect(
          [for (int i = 0; i < half; i++) melody[half + i] - melody[i]],
          everyElement(delta),
          reason: id,
        );
      }
      final wrong = notes('transpose-error');
      expect([for (int i = 0; i < 3; i++) wrong[i + 3] - wrong[i]], [2, 1, 2]);
    },
  );

  test('voicings have the intended bass, cadence and simultaneous attacks', () {
    expect(notes('bass-c').first % 12, 4);
    expect(notes('bass-am').first % 12, 4);
    expect(notes('bass-g').first % 12, 7);
    for (final (id, bass) in [
      ('cadence-auth', [7, 0]),
      ('cadence-plagal', [10, 5]),
      ('cadence-half', [0, 2]),
      ('cadence-deceptive', [7, 9]),
    ]) {
      final p = notes(id);
      expect([p.first % 12, p[3] % 12], bass);
    }
    for (final q in all.where(
      (q) => q.kind == TheoryKind.chord || q.kind == TheoryKind.harmony,
    )) {
      final playback = TheoryClip.example(q);
      final split = TheoryClip.example(q, separated: true);
      expect(
        playback.keys.map((k) => k.startBeat).toSet(),
        hasLength(q.pitches.length ~/ 3),
      );
      expect(
        split.keys.map((k) => k.startBeat).toSet(),
        hasLength(q.pitches.length),
      );
      for (int i = 0; i < q.pitches.length; i += 3) {
        expect(q.pitches[i], lessThan(q.pitches[i + 1]));
        expect(q.pitches[i + 1], lessThan(q.pitches[i + 2]));
      }
    }
    expect(
      TheoryClip.example(
        question('dom7-hear'),
      ).keys.map((k) => k.startBeat).toSet(),
      hasLength(4),
    );
  });

  test(
    'advanced music examples render as nonempty PCM with complete attacks and playable dictations',
    () {
      final bank = PianoBank.decode(File(PianoBank.asset).readAsBytesSync());
      for (final q in all.where(
        (q) => q.pitches.isNotEmpty || q.rhythm != null,
      )) {
        final clip = TheoryClip.example(q);
        if (q.rhythm == null) {
          expect(clip.keys.map((k) => k.midi), q.pitches, reason: q.id);
        }
        if (q.kind == TheoryKind.dictation) {
          expect(q.pitches, hasLength(8));
          expect(
            q.pitches.every([60, 62, 64, 65, 67, 69, 71, 72].contains),
            isTrue,
          );
          expect(clip.clicks.map((c) => c.at), [0, 2500]);
        }
        final output = clip.render(bank);
        final data = ByteData.sublistView(output);
        final rate = data.getUint32(24, Endian.little);
        expect(output.length, 44 + 2 * (clip.ms * rate / 1000).round());
        expect(
          output.skip(44).any((sample) => sample != 0),
          isTrue,
          reason: q.id,
        );
        expect(output.last, 0, reason: q.id);
      }
    },
  );
}
