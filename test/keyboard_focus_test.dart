import 'dart:io';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/piano_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/instruments/keyboard_progress.dart';
import 'package:cello_practice/core/instruments/keyboard_study.dart';
import 'package:cello_practice/core/instruments/lessons.dart';
import 'package:cello_practice/core/score/piano_part.dart';
import 'package:flutter_test/flutter_test.dart';

KeyboardRun _complete(KeyboardStudy study, bool timed) {
  final run = KeyboardRun(
    study,
    timed: timed,
    speed: study.score.tempoBpm * .75,
  );
  for (final (index, group) in study.attacks.indexed) {
    for (final pitch in group.keys) {
      run.press(pitch, pitch, run.times[index]);
    }
    group.keys.forEach(run.release);
  }
  expect(run.done, isTrue);
  expect(run.accuracy, 100);
  return run;
}

void main() {
  final lessons = studioLessons(Instrument.piano);

  test('每课的单手和合手重点段都按谱面起止，支持逐组和 75% 速度跟拍', () {
    for (final lesson in lessons) {
      final partner = lessons.singleWhere(
        (p) => p.score.id == lesson.partnerId,
      );
      for (final full in [
        KeyboardStudy.lesson(lesson),
        KeyboardStudy.lesson(lesson, partner),
      ]) {
        expect(
          KeyboardStudy.lessonId(lesson, both: full.hands.length == 2),
          full.id,
        );
        expect(
          full.id,
          full.hands.length == 2
              ? 'pair/${full.hands.first.score.id}'
              : 'solo/${lesson.score.id}',
        );
        final focus = full.focus!;
        final (first, last) = lesson.focus;
        expect(focus.id, full.id);
        expect(focus.bars, lesson.focus);
        expect(focus.range, full.hands.first.focusRange);
        expect(focus.from, lesson.score.measures[first - 1].startBeat);
        final end = lesson.score.measures[last - 1];
        expect(focus.until, end.startBeat + end.actualDurationBeats);
        expect(
          focus.attacks,
          full.attacks.where(
            (a) => a.beat >= focus.from && a.beat < focus.until,
          ),
        );
        _complete(focus, false);
        _complete(focus, true);
      }
    }
  });

  test('右手从休止开始，合手保留左手起音，分听时声音和游标对应同一只手', () {
    final both = KeyboardStudy.lesson(lessons[17], lessons[16]).onlyBars(5, 6);
    final right = both.handDemo(leftHand: false)!;
    final left = both.handDemo(leftHand: true)!;
    expect(both.score.allNotes[both.range.$1].isRest, isTrue);
    expect(both.attacks.first.keys, left.attacks.first.keys);
    expect(left.attacks.first.fingers, {55: '左2'});
    expect(right.attacks.first.fingers, {60: '右1'});
    final bank = PianoBank.decode(File(PianoBank.asset).readAsBytesSync());
    Int16List render(KeyboardStudy study) {
      final track = ScoreWave(
        score: study.score,
        startIndex: study.range.$1,
        endIndex: study.range.$2,
        tempoBpm: 60,
        includeMelody: false,
        includeMetronome: false,
        piano: study.track,
        pianoBank: bank,
      );
      final bytes = BytesBuilder(copy: false);
      track.chunks().forEach(bytes.add);
      return Int16List.sublistView(bytes.takeBytes(), 44);
    }

    for (final study in [left, right, both]) {
      final soloRight = study == right;
      final clock = KeyboardRun(study, timed: true, speed: 60);
      expect(clock.times.first, soloRight ? 2000 : 0);
      final pcm = render(study);
      expect(pcm.length, (8.125 * scoreSampleRate).round());
      expect(pcm.take(scoreSampleRate).any((s) => s != 0), !soloRight);
      expect(
        pcm.skip(scoreSampleRate * 3).take(scoreSampleRate).any((s) => s != 0),
        study != left,
      );
    }
  });

  test('空白可在选段两端保留，但不能只选休止小节或越界', () {
    final score = KeyboardStudy.chords().first.score;
    final study = KeyboardStudy.fromNotes('sparse', '留白', '', score, const [
      PianoNote(60, 6, 1),
    ]);
    final section = study.onlyBars(1, 3);
    expect(section.from, 0);
    expect(section.until, 12);
    expect(section.range, (0, 2));
    expect(KeyboardRun(section, timed: true).times, [6000]);
    expect(study.focus, isNull);
    expect(study.handDemo(leftHand: false), isNull);
    for (final (first, last) in [(1, 1), (3, 4), (2, 1), (0, 3), (1, 5)]) {
      expect(() => study.onlyBars(first, last), throwsArgumentError);
    }
  });

  test('重点段和自选范围均不改写全曲成绩，包括自选首尾覆盖全曲', () async {
    final directory = await Directory.systemTemp.createTemp('keyboard-focus-');
    final progress = KeyboardProgress(directory: directory);
    addTearDown(() => directory.delete(recursive: true));
    final full = KeyboardStudy.lesson(lessons[10], lessons[11]);
    for (final timed in [false, true]) {
      await progress.finish(_complete(full.focus!, timed));
      expect(progress.result(full.id, timed: timed), isNull);
      await progress.finish(_complete(full, timed));
      final before = progress.result(full.id, timed: timed);
      expect(before!.attempts, 1);
      for (final excerpt in [
        full.focus!,
        full.onlyBars(2, 5),
        full.onlyBars(1, full.score.measures.length),
      ]) {
        await progress.finish(_complete(excerpt, timed));
      }
      final reopened = KeyboardProgress(directory: directory);
      await reopened.initialize();
      expect(reopened.result(full.id, timed: timed), before);
    }
  });
}
