import 'dart:io';
import 'dart:typed_data';
import 'package:cello_practice/core/audio/piano_bank.dart';
import 'package:cello_practice/core/audio/tone_audio_service.dart';
import 'package:cello_practice/core/score/piano_arrangement.dart';
import 'package:cello_practice/core/score/piano_part.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/piano_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MusicalScore _score() => MusicalScore(
  id: 'edits',
  title: '和声',
  composer: '',
  pianoSources: const PianoSources([
    PianoPart('k', 'Piano', [PianoNote(48, 0, 8)], keyboard: true),
  ]),
  measures: [
    for (final (i, number) in [0, 1, 2, 3].indexed)
      ScoreMeasure(
        number: number,
        isPickup: i == 0,
        notes: [
          ScoreNote(
            id: i,
            midi: i == 1 ? 0 : 60,
            noteName: 'C',
            octave: 4,
            durationBeats: i == 0 ? 1 : 4,
            startBeat: i == 0 ? 0 : (i - 1) * 4.0 + 1,
            measureNumber: number,
            isRest: i == 1,
          ),
        ],
      ),
  ],
);

List<(double, double, int)> _events(List<PianoNote> notes) => [
  for (final n in notes) (n.startBeat, n.durationBeats, n.midi),
];

Future<void> _tap(WidgetTester t, Finder target) async {
  if (target.evaluate().isEmpty) {
    await t.scrollUntilVisible(target, 100);
  }
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
  expect(t.takeException(), isNull);
}

void main() {
  test(
    'every manual triad wraps by pitch class and keys are immutable value objects',
    () {
      expect(const PianoChord(11, PianoQuality.major).tones, [11, 3, 6]);
      expect(const PianoChord(10, PianoQuality.minor).tones, [10, 1, 5]);
      expect(const PianoChord(9, PianoQuality.diminished).tones, [9, 0, 3]);
      expect(const PianoChord(8, PianoQuality.augmented).tones, [8, 0, 4]);
      expect(const PianoChord(0, PianoQuality.silent).tones, isEmpty);
      expect(
        PianoChord(7, PianoQuality.minor),
        const PianoChord(7, PianoQuality.minor),
      );
    },
  );

  for (final style in [PianoStyle.chords, PianoStyle.broken]) {
    test('manual edits only replace the selected sounding bar with $style', () {
      final score = _score();
      final arrangement = PianoArrangement(score);
      expect(arrangement.automatic.keys, [0, 2, 3]);
      final original = arrangement.notes(PianoStyle.original);
      final generated = arrangement.notes(style);
      expect(
        _events(arrangement.notes(style, null, arrangement.automatic)),
        _events(generated),
      );
      final changes = {
        1: const PianoChord(5, PianoQuality.major),
        2: const PianoChord(10, PianoQuality.minor),
      };
      final altered = arrangement.notes(style, null, changes);
      expect(arrangement.notes(style, null, changes), same(altered));
      expect(_events(altered), isNot(_events(generated)));
      expect(
        altered.where((n) => n.startBeat >= 1 && n.startBeat < 5),
        isEmpty,
      );
      expect(
        altered
            .where((n) => n.startBeat >= 5 && n.startBeat < 9)
            .map((n) => n.midi % 12)
            .toSet(),
        {10, 1, 5},
      );
      bool outside(PianoNote n) => n.startBeat < 5 || n.startBeat >= 9;
      expect(
        _events(altered.where(outside).toList()),
        _events(generated.where(outside).toList()),
      );
      changes[2] = const PianoChord(10, PianoQuality.silent);
      final muted = arrangement.notes(style, null, changes);
      expect(_events(muted), _events(generated.where(outside).toList()));
      expect(
        arrangement.notes(PianoStyle.original, null, changes),
        same(original),
      );
      expect(arrangement.notes(PianoStyle.off, null, changes), isEmpty);
      expect(arrangement.notes(style), same(generated));
      expect(_events(PianoArrangement(score).notes(style)), _events(generated));
    });
  }

  test(
    'edited chord modifies the rendered piano PCM without altering the duration or other bars',
    () {
      final score = _score(),
          bank = PianoBank.decode(File(PianoBank.asset).readAsBytesSync());
      final arrangement = PianoArrangement(score);
      Uint8List render(Map<int, PianoChord> values) =>
          ToneAudioService.generateScoreWav(
            score: score,
            pianoBank: bank,
            includeMelody: false,
            tempoBpm: 60,
            piano: arrangement.notes(PianoStyle.chords, null, values),
          );
      final a = render({}),
          b = render({2: const PianoChord(6, PianoQuality.augmented)});
      expect(a.length, b.length);
      const start = 44 + 2 * 22050 * 5, end = 44 + 2 * 22050 * 9;
      expect(
        Uint8List.sublistView(a, 0, start),
        Uint8List.sublistView(b, 0, start),
      );
      expect(
        Uint8List.sublistView(a, start, end),
        isNot(equals(Uint8List.sublistView(b, start, end))),
      );
      expect(Uint8List.sublistView(a, end), Uint8List.sublistView(b, end));
    },
  );

  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets(
      'select, cancel, apply and reset harmony without changing original at $size',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = size;
        t.platformDispatcher.textScaleFactorTestValue = 1.35;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
        var mix = const PianoMix(style: PianoStyle.chords);
        final parts = PianoArrangement(_score());
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, update) => ListView(
                  children: [
                    PianoControls(
                      parts: parts,
                      mix: mix,
                      currentMeasure: 2,
                      bpm: 80,
                      onChanged: (choice) => update(() => mix = choice),
                      practice: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await _tap(t, find.text('按小节调整和弦'));
        expect(find.text('第 2 小节 · 跳转'), findsOneWidget);
        await _tap(t, find.byKey(const ValueKey('chord-root-7')));
        await _tap(t, find.text('减三'));
        await t.pageBack();
        await t.pumpAndSettle();
        expect(mix.changes, isEmpty);
        await _tap(t, find.text('按小节调整和弦'));
        await _tap(t, find.byKey(const ValueKey('chord-root-7')));
        await _tap(t, find.text('减三'));
        await _tap(t, find.text('确认和弦 · 已改 1 节'));
        expect(mix.changes, {2: const PianoChord(7, PianoQuality.diminished)});
        await _tap(t, find.text('MIDI 原轨'));
        expect(find.textContaining('调整和弦'), findsNothing);
        await _tap(t, find.text('分解和弦'));
        await _tap(t, find.text('调整和弦 · 已改 1 节'));
        await _tap(t, find.byTooltip('上一小节'));
        expect(find.text('第 0 小节 · 跳转'), findsOneWidget);
        await _tap(t, find.text('静音'));
        await _tap(t, find.text('全部还原'));
        await _tap(t, find.text('确认和弦 · 已改 0 节'));
        expect(mix.changes, isEmpty);
        expect(mix.style, PianoStyle.broken);
      },
    );
  }
}
