import 'dart:io';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/audio_recorder_service.dart';
import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:cello_practice/core/audio/note_converter.dart';
import 'package:cello_practice/core/audio/piano_bank.dart';
import 'package:cello_practice/core/audio/score_wave.dart';
import 'package:cello_practice/core/audio/tone_audio_service.dart';
import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/instruments/lessons.dart';
import 'package:cello_practice/core/instruments/learning_direction.dart';
import 'package:cello_practice/core/score/daily_plan_store.dart';
import 'package:cello_practice/core/score/practice_bookmark.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_import.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/sheet_music_painter.dart';
import 'package:cello_practice/ui/studio_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'piano melody remains audible with accompaniment muted and on a mid-tie start',
    () {
      final keys = PianoBank.decode(File(PianoBank.asset).readAsBytesSync());
      final score = MusicalScore(
        id: 'tie',
        title: '同音延音',
        composer: '',
        instrument: Instrument.piano,
        measures: [
          ScoreMeasure(
            number: 1,
            notes: [
              for (int i = 0; i < 2; i++)
                ScoreNote(
                  id: i,
                  midi: 60,
                  noteName: 'C',
                  octave: 4,
                  startBeat: i.toDouble(),
                  measureNumber: 1,
                  durationBeats: 1,
                  tiedFromPrevious: i == 1,
                  celloFingering: false,
                ),
            ],
          ),
        ],
      );
      Uint8List render(int start, bool melody) {
        final data = BytesBuilder();
        final wav = ScoreWave(
          score: score,
          pianoBank: keys,
          pianoVolume: 0,
          tempoBpm: 60,
          startIndex: start,
          includeMelody: melody,
          includeMetronome: false,
          sampleRate: 44100,
        );
        for (final chunk in wav.chunks().skip(1)) {
          data.add(chunk);
        }
        return data.toBytes();
      }

      expect(render(0, false).every((x) => x == 0), isTrue);
      final first = render(0, true), second = render(1, true);
      expect(first.length - second.length, 88200);
      expect(first.take(8000), orderedEquals(second.take(8000)));
      final heard = <int>[];
      PcmPitchProcessor().add(second, (p) {
        if (p != null) heard.add(p.midiNote);
      });
      expect(heard.where((i) => i == 60).length, greaterThan(20));
    },
  );
  test('Dawn uses one continuous hairpin across the first bar line', () async {
    final source = await ScoreImport.read(
      File('examples/Dawn.musicxml').readAsBytesSync(),
      'Dawn.musicxml',
      instrument: Instrument.viola,
    );
    final score = source.parts.first.score!;
    final canvas = TestRecordingCanvas();
    ScoreCanvasPainter(
      score: score,
      activeNoteIndex: 1,
      rangeStart: 1,
      rangeEnd: 3,
    ).paint(canvas, const Size(2100, 210));
    final lines = <(Offset, Offset)>[];
    for (final call in canvas.invocations) {
      final args = call.invocation.positionalArguments;
      if (call.invocation.memberName != #drawLine ||
          ((args.last as Paint).strokeWidth - 1.6).abs() > .01) {
        continue;
      }
      final a = args.first as Offset, b = args[1] as Offset;
      if (b.dx > a.dx && b.dy > a.dy) lines.add((a, b));
    }
    expect(lines.length, greaterThanOrEqualTo(5));
    for (int i = 1; i < 5; i++) {
      expect((lines[i - 1].$2 - lines[i].$1).distance, lessThan(.01));
    }
  });
  const studios = [Instrument.violin, Instrument.viola, Instrument.piano];
  for (final kind in studios) {
    test(
      '${kind.name}: all 36 lessons have usable pitch, clef, rhythm and positions',
      () {
        final lessons = studioLessons(kind);
        expect(lessons.length, 36);
        expect(lessons.map((l) => l.score.id).toSet(), hasLength(36));
        for (final l in lessons) {
          final s = l.score;
          expect(s.instrument, kind);
          expect(l.theory, inInclusiveRange(1, 10));
          double beat = 0;
          for (final m in s.measures) {
            final start = beat;
            for (final n in m.notes) {
              expect(
                n.clef,
                kind == Instrument.viola
                    ? ScoreClef.alto
                    : l.leftHand
                    ? ScoreClef.bass
                    : ScoreClef.treble,
              );
              expect(n.startBeat, beat);
              beat += n.durationBeats;
              if (n.isRest) continue;
              expect(n.midi, inInclusiveRange(kind.minMidi, kind.maxMidi));
              expect(n.recommendedFingering, isNull);
              if (kind.isKeyboard) {
                expect(l.fingering(n), isNotNull);
              } else {
                expect(
                  kind.placement(
                    n.midi,
                    preferredString: n.studioString,
                    position: n.studioPosition,
                  ),
                  isNotNull,
                );
              }
            }
            expect(beat - start, m.durationBeats);
          }
        }
      },
    );
    testWidgets(
      '${kind.name} lessons, score library and progress on a narrow screen',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(320, 650);
        t.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        await t.pumpWidget(
          MaterialApp(
            home: StudioScreen(kind: kind, onSwitch: () {}),
          ),
        );
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('switch-direction')), findsOneWidget);
        await t.tap(find.text('课程').last);
        await t.pumpAndSettle();
        final lesson = find.text(studioLessons(kind).first.score.title).first;
        await t.scrollUntilVisible(
          lesson,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pumpAndSettle();
        await t.tap(lesson);
        await t.pumpAndSettle();
        expect(find.text('听示范'), findsOneWidget);
        t.view.physicalSize = const Size(640, 320);
        await t.pumpAndSettle();
        await t.pageBack();
        await t.pumpAndSettle();
        t.view.physicalSize = const Size(320, 650);
        await t.pumpAndSettle();
        await t.tap(find.text('曲谱').last);
        await t.pumpAndSettle();
        expect(find.text('试试《晨风》'), findsOneWidget);
        await t.tap(find.text('成长').last);
        await t.pumpAndSettle();
        expect(find.text('最近练习'), findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
  for (final (kind, lo, hi) in [
    (Instrument.violin, 54, 90),
    (Instrument.viola, 48, 87),
  ]) {
    test(
      '${kind.name} offline recordings produce the expected pitches through YIN',
      () {
        final bytes = File('assets/audio/${kind.name}.bank').readAsBytesSync();
        final bank = CelloBank.decode(bytes, first: lo, last: hi);
        for (final midi in [...kind.openStrings, kind.maxMidi]) {
          final wav = ToneAudioService.generateToneWav(
            cello: bank,
            frequency: NoteConverter.midiToFrequency(midi),
            durationSeconds: 1,
            sampleRate: 44100,
          );
          final matches = <int>[];
          PcmPitchProcessor().add(Uint8List.sublistView(wav, 44), (p) {
            if (p != null) matches.add(p.midiNote);
          });
          expect(
            matches.where((p) => p == midi).length,
            greaterThan(20),
            reason: '$midi → $matches',
          );
        }
      },
    );
  }
  test(
    'same source file across instruments survives restart and independent removal',
    () async {
      final root = await Directory.systemTemp.createTemp('studios-');
      addTearDown(() => root.delete(recursive: true));
      final bytes = File('examples/Dawn.musicxml').readAsBytesSync();
      final now = DateTime(2026, 12, 14, 12);
      PracticeHistoryManager open(Instrument i) =>
          PracticeHistoryManager.inDirectory(
            Directory('${root.path}/${i.profile}'),
            instrument: i,
          );
      final ids = <String>{};
      for (final i in Instrument.values) {
        final src = await ScoreImport.read(
          bytes,
          'Dawn.musicxml',
          instrument: i,
        );
        final h = open(i);
        await h.initialize();
        final daily = DailyPlanStore(h, now: () => now);
        await daily.initialize(directory: root);
        if (i != Instrument.cello) {
          expect(daily.plan.tasks.map((t) => t.score.id).toSet(), hasLength(3));
        }
        final s = await h.addImport(src, src.parts.first);
        ids.add(s.id);
        expect(s.instrument, i);
        expect(s.measures, hasLength(12));
        expect(s.pianoSources.keyboard, isNotEmpty);
        final marks = s.allNotes.map((n) => n.expression);
        expect(marks.where((m) => m.staccato), hasLength(5));
        expect(marks.where((m) => m.slurToNext), hasLength(10));
        expect(marks.any((m) => m.hairpin < 0), isTrue);
        expect(marks.any((m) => m.hairpin > 0), isTrue);
        if (i != Instrument.viola) await daily.choose(s.id);
        h.addRecord(
          PracticeRecord(
            id: 'take',
            scoreId: s.id,
            scoreTitle: s.title,
            timestamp: now,
            durationSeconds: 12 + i.index,
            totalNotes: 4,
            inTuneNotes: 3,
            accuracy: 75,
            stageLevel: '入门',
          ),
        );
        await h.pendingWrites;
        await PracticeBookmark.initialize(instrument: i, directory: root);
        PracticeBookmark(s.id, i.index, 65.0 + i.index).save(instrument: i);
        daily.dispose();
      }
      await PracticeBookmark.pendingWrites;
      expect(ids, hasLength(1));
      expect(Instrument.cello.profile, 'practice-v1');
      for (final i in [
        Instrument.violin,
        Instrument.cello,
        Instrument.piano,
        Instrument.viola,
      ]) {
        final h = open(i);
        await h.initialize();
        final daily = DailyPlanStore(h, now: () => now);
        await daily.initialize(directory: root);
        expect(h.importedScores.single.instrument, i);
        expect(h.totalPracticeSeconds, 12 + i.index);
        expect(
          daily.plan.tasks.last.score.id == ids.single,
          i != Instrument.viola,
        );
        PracticeBookmark.forInstrument(i).value = null;
        await PracticeBookmark.initialize(instrument: i, directory: root);
        expect(PracticeBookmark.forInstrument(i).value!.index, i.index);
        await h.removeImport(ids.single);
        expect(h.importedScores, isEmpty);
        expect(h.records, hasLength(1));
        daily.dispose();
      }
      await LearningDirection.restore(directory: root);
      expect(await LearningDirection.select(null), isTrue);
      LearningDirection.current.value = Instrument.cello;
      await LearningDirection.restore(directory: root);
      expect(LearningDirection.current.value, isNull);
      await LearningDirection.select(Instrument.cello);
    },
  );
}
