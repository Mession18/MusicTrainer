import 'dart:async';
import 'dart:typed_data';

import 'package:cello_practice/core/audio/audio_recorder_service.dart';
import 'package:cello_practice/core/audio/note_converter.dart';
import 'package:cello_practice/core/audio/tone_audio_service.dart';
import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/practice_bookmark.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/practice_report_dialog.dart';
import 'package:cello_practice/ui/practice_screen.dart';
import 'package:cello_practice/ui/sheet_music_painter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Drive the unmodified practice UI with a deterministic input stream and
/// media clock. The separate signal tests exercise PCM and the pitch detector.
class _Input implements AudioRecorderService {
  final pitches = StreamController<NoteInfo?>.broadcast(sync: true);
  final states = StreamController<AudioServiceState>.broadcast(sync: true);
  int starts = 0, stops = 0;
  bool keyboard = false;
  Object? lease;
  @override
  String? lastError;
  @override
  Stream<NoteInfo?> get pitchStream => pitches.stream;
  @override
  Stream<AudioServiceState> get stateStream => states.stream;
  @override
  Future<bool> start(
    Object owner, {
    void Function(Uint8List)? onPcm,
    bool keyboard = false,
  }) async {
    expect(lease, isNull);
    lease = owner;
    this.keyboard = keyboard;
    starts++;
    return true;
  }

  @override
  Future<void> stop(Object owner) async {
    if (owner == lease) {
      lease = null;
      stops++;
    }
  }

  void play(int? midi, [int count = 9]) {
    final tone = midi == null
        ? null
        : NoteConverter.frequencyToNote(NoteConverter.midiToFrequency(midi));
    for (int i = 0; i < count; i++) {
      pitches.add(tone);
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Backing implements ToneAudioService {
  final clock = StreamController<Duration>.broadcast(sync: true);
  final finish = StreamController<void>.broadcast(sync: true);
  final errors = StreamController<String>.broadcast(sync: true);
  int starts = 0, clicks = 0;
  Invocation? playback;
  @override
  bool scorePlaying = false;
  @override
  Stream<Duration> get onScorePositionChanged => clock.stream;
  @override
  Stream<void> get onScorePlayerComplete => finish.stream;
  @override
  Stream<String> get onPlaybackError => errors.stream;
  @override
  Future<void> stop() async {
    scorePlaying = false;
  }

  @override
  Future<void> playClick({bool isDownbeat = false}) async {
    clicks++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #prepareScore) return Future<void>.value();
    if (invocation.memberName == #playScore) {
      starts++;
      scorePlaying = true;
      playback = invocation;
      return Future<bool>.value(true);
    }
    return super.noSuchMethod(invocation);
  }

  void at(int ms) => clock.add(Duration(milliseconds: ms));
}

class _Run {
  final WidgetTester t;
  final Instrument kind;
  final input = _Input();
  final audio = _Backing();
  late final history = PracticeHistoryManager.forInstrument(kind);
  late MusicalScore score = history.lessons[kind.isKeyboard ? 0 : 1].score;
  ValueNotifier<PracticeBookmark?> get saved =>
      PracticeBookmark.forInstrument(kind);
  int get index =>
      t.widget<SheetMusicWidget>(find.byType(SheetMusicWidget)).activeNoteIndex;
  _Run(this.t, this.kind);
  Future<void> open(
    PracticeMode mode, {
    int start = 0,
    int end = 1,
    bool loop = false,
    bool partner = false,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(405, 875);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(() {
      saved.value = null;
      input.pitches.close();
      input.states.close();
      audio.finish.close();
      audio.clock.close();
      audio.errors.close();
    });
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => Navigator.push(
                ctx,
                MaterialPageRoute<void>(
                  builder: (_) => PracticeScreen(
                    initialScore: score,
                    initialRangeStart: start,
                    initialRangeEnd: end,
                    initialIndex: start,
                    initialMode: mode,
                    initialLoop: loop,
                    initialTempo: 60,
                    initialPiano: partner,
                    recorder: input,
                    audio: audio,
                  ),
                ),
              ),
              child: const Text('进入课程'),
            ),
          ),
        ),
      ),
    );
    await tap('进入课程');
  }

  Future<void> tap(String label) async {
    await t.tap(find.text(label).first);
    await t.pumpAndSettle();
  }

  Future<void> counted() async {
    for (int i = 0; i < 4; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    await t.pumpAndSettle();
    expect(audio.clicks, 4);
    expect(audio.starts, 1);
  }

  Future<void> exitPage() async {
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(input.lease, isNull);
    expect(input.pitches.hasListener, isFalse);
    expect(audio.clock.hasListener, isFalse);
    expect(audio.scorePlaying, isFalse);
  }
}

void main() {
  const studios = [Instrument.violin, Instrument.viola, Instrument.piano];
  for (final kind in studios) {
    testWidgets(
      '${kind.name} wrong pitch waits, back saves the exact next note mid-bar',
      (t) async {
        final r = _Run(t, kind);
        await r.open(PracticeMode.waitForPitch);
        expect(r.input.keyboard, kind.isKeyboard);
        final note = r.score.allNotes.first;
        r.input.play(note.midi + 1, 30);
        await t.pump();
        expect(r.index, 0);
        r.input.play(note.midi);
        await t.pump();
        expect(r.index, 1);
        final records = r.history.records.length;
        await r.exitPage();
        expect(r.saved.value!.index, 1);
        expect(r.saved.value!.waitForPitch, isTrue);
        expect(r.history.records, hasLength(records));
        expect(r.input.stops, 1);
      },
    );

    testWidgets(
      '${kind.name} count-in cancellation and demos leave an earlier bookmark intact',
      (t) async {
        final r = _Run(t, kind);
        final old = PracticeBookmark(r.score.id, 3, 42);
        r.saved.value = old;
        await r.open(PracticeMode.tempoFollow);
        expect(r.audio.clicks, 1);
        await r.tap('取消');
        expect(r.saved.value, same(old));
        expect(r.input.lease, isNull);
        await r.tap('听示范');
        await r.tap('播放');
        expect(r.audio.starts, 1);
        expect(r.input.starts, 1);
        r.audio.at(2200);
        await t.pump();
        expect(r.index, 1);
        await r.exitPage();
        expect(r.saved.value, same(old));
      },
    );

    testWidgets(
      '${kind.name} interrupted input and a partial report preserve the cursor',
      (t) async {
        final r = _Run(t, kind);
        await r.open(PracticeMode.waitForPitch);
        r.input.play(r.score.allNotes.first.midi);
        r.input.lastError = '拾音被中断';
        r.input.states.add(AudioServiceState.error);
        await t.pumpAndSettle();
        expect(find.text('拾音被中断'), findsOneWidget);
        expect(r.input.lease, isNull);
        expect(r.saved.value!.index, 1);
        await t.tap(find.byTooltip('查看本轮报告'));
        await t.pumpAndSettle();
        expect(find.byType(PracticeReportDialog), findsOneWidget);
        expect(r.history.records.first.rangeFinished, isFalse);
        expect(r.saved.value!.index, 1);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(r.index, 1);
        await r.exitPage();
      },
    );

    testWidgets(
      '${kind.name} real-time practice ignores countdown and silent input, records only the played loop',
      (t) async {
        final r = _Run(t, kind);
        final before = r.history.records.length;
        await r.open(
          PracticeMode.tempoFollow,
          loop: true,
          partner: kind.isKeyboard,
        );
        final notes = r.score.allNotes;
        r.input.play(notes.first.midi, 45);
        await r.counted();
        expect(r.audio.playback!.namedArguments[#includeMelody], false);
        expect(r.audio.playback!.namedArguments[#includeMetronome], true);
        if (kind.isKeyboard) {
          expect(r.audio.playback!.namedArguments[#piano], isNotEmpty);
        }
        for (final ms in [1000, 2000, 3100, 3900, 4000]) {
          r.audio.at(ms);
        }
        await t.pumpAndSettle();
        expect(r.history.records, hasLength(before));
        expect(r.index, 0);
        await r.tap('本轮结束后看报告');
        r.input.play(notes[0].midi, 84);
        r.audio.at(6000);
        r.input.play(notes[1].midi, 84);
        r.audio.at(7900);
        r.audio.at(8000);
        await t.pumpAndSettle();
        expect(r.input.starts, 1);
        expect(r.input.stops, 1);
        expect(r.audio.starts, 1);
        expect(r.history.records, hasLength(before + 1));
        final record = r.history.records.first;
        expect(
          (
            record.rangeStart,
            record.rangeEnd,
            record.inTuneNotes,
            record.totalNotes,
          ),
          (0, 1, 2, 2),
        );
        expect(record.waitForPitch, isFalse);
        expect(record.rangeFinished, isTrue);
        expect(find.textContaining('音准达标率  100%'), findsOneWidget);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await r.exitPage();
      },
    );
  }

  for (final kind in studios.take(2)) {
    testWidgets(
      '${kind.name} releasing during a rest permits the next unison attack',
      (t) async {
        final r = _Run(t, kind);
        r.score = r.history.lessons[24].score;
        final (a, b) = PhrasePlan.forStudio(r.score).phrases.first.connection!;
        await r.open(PracticeMode.waitForPitch, start: a, end: b);
        final midi = r.score.allNotes[a].midi;
        r.input.play(midi);
        await t.pump();
        expect(r.score.allNotes[r.index].isRest, isTrue);
        r.input.play(null, 4);
        await t.pump(const Duration(milliseconds: 1050));
        expect(r.index, b);
        r.input.play(midi, 9);
        await t.pumpAndSettle();
        expect(find.textContaining('逐音达标  2 / 2'), findsOneWidget);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await r.exitPage();
      },
    );

    testWidgets(
      '${kind.name} a held pitch cannot complete a unison shift across a rest',
      (t) async {
        final r = _Run(t, kind);
        r.score = r.history.lessons[24].score;
        final (a, b) = PhrasePlan.forStudio(r.score).phrases.first.connection!;
        await r.open(PracticeMode.waitForPitch, start: a, end: b);
        final midi = r.score.allNotes[a].midi;
        r.input.play(midi);
        await t.pump();
        expect(r.score.allNotes[r.index].isRest, isTrue);
        r.input.play(midi, 42);
        await t.pump(const Duration(milliseconds: 1050));
        r.input.play(midi, 18);
        await t.pumpAndSettle();
        expect(r.index, b);
        expect(find.byType(PracticeReportDialog), findsNothing);
        r.input.play(null, 3);
        r.input.play(midi, 9);
        await t.pumpAndSettle();
        expect(find.textContaining('逐音达标  2 / 2'), findsOneWidget);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await r.exitPage();
      },
    );
  }
}
