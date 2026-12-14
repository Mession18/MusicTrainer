import 'dart:io';
import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/instruments/string_scales.dart';
import 'package:cello_practice/core/score/daily_plan_store.dart';
import 'package:cello_practice/core/score/practice_bookmark.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/practice_screen.dart';
import 'package:cello_practice/ui/sheet_music_painter.dart';
import 'package:cello_practice/ui/string_scales_screen.dart';
import 'package:cello_practice/ui/studio_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _Routes extends NavigatorObserver {
  late Route<dynamic> latest;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    latest = route;
  }
}

void main() {
  test(
    'scale choice, position and score stay in their own studio on restart',
    () async {
      final root = await Directory.systemTemp.createTemp('scale-history-');
      addTearDown(() => root.delete(recursive: true));
      const kinds = [Instrument.violin, Instrument.viola];
      final now = DateTime(2026, 12, 14, 12);
      PracticeHistoryManager open(Instrument kind) =>
          PracticeHistoryManager.inDirectory(
            Directory('${root.path}/${kind.profile}'),
            instrument: kind,
          );
      final ids = <Instrument, String>{};
      for (final kind in kinds) {
        final history = open(kind);
        await history.initialize();
        expect(history.scales.length, 48);
        final tune = history.scales.singleWhere(
          (s) => s.title == 'D 和声小调 · 琶音',
        );
        ids[kind] = tune.id;
        final daily = DailyPlanStore(history, now: () => now);
        await daily.initialize(directory: root);
        await daily.choose(tune.id);
        await PracticeBookmark.initialize(directory: root, instrument: kind);
        PracticeBookmark(
          tune.id,
          kind.index,
          64,
          end: tune.allNotes.length - 1,
        ).save(instrument: kind);
        history.addRecord(
          PracticeRecord(
            id: 'one',
            scoreId: tune.id,
            scoreTitle: tune.title,
            timestamp: now,
            durationSeconds: 20 + kind.index,
            totalNotes: tune.allNotes.length,
            inTuneNotes: tune.allNotes.length,
            accuracy: 100,
            stageLevel: tune.stageLevel,
            rangeStart: 0,
            rangeEnd: tune.allNotes.length - 1,
          ),
        );
        await history.pendingWrites;
        daily.dispose();
        PracticeBookmark.forInstrument(kind).value = null;
      }
      await PracticeBookmark.pendingWrites;
      for (final kind in kinds) {
        final history = open(kind);
        await history.initialize();
        final daily = DailyPlanStore(history, now: () => now);
        await daily.initialize(directory: root);
        expect(daily.plan.tasks.last.score.id, ids[kind]);
        expect(daily.plan.completed, contains(2));
        expect(history.records.single.scoreId, ids[kind]);
        expect(history.totalPracticeSeconds, 20 + kind.index);
        expect(
          history.findScore(ids[kinds.firstWhere((other) => other != kind)]!),
          isNull,
        );
        await PracticeBookmark.initialize(directory: root, instrument: kind);
        final position = PracticeBookmark.forInstrument(kind);
        expect(
          history.findScore(position.value!.scoreId),
          same(daily.plan.tasks.last.score),
        );
        expect(position.value!.index, kind.index);
        position.value = null;
        daily.dispose();
      }
    },
  );
  test(
    'scales are independent, stable and confined to upper-string studios',
    () {
      expect(stringScales(Instrument.piano), isEmpty);
      expect(stringScales(Instrument.cello), isEmpty);
      final ids = <String>{};
      for (final kind in [Instrument.violin, Instrument.viola]) {
        final list = stringScales(kind).toList();
        final copy = stringScales(kind).toList();
        expect(list.length, 48);
        for (final (i, scale) in list.indexed) {
          final s = scale.score;
          final next = copy[i].score;
          expect(next.id, s.id);
          expect(next.allNotes.first, isNot(same(s.allNotes.first)));
          expect(ids.add(s.id), isTrue);
          expect(s.instrument, kind);
          expect(
            s.allNotes.map((n) => n.displayName),
            next.allNotes.map((n) => n.displayName),
          );
          for (final bar in s.measures) {
            expect(bar.actualDurationBeats, 4);
            expect(bar.startBeat, (bar.number - 1) * 4);
            expect(
              bar.clef,
              kind == Instrument.violin ? ScoreClef.treble : ScoreClef.alto,
            );
            for (final n in bar.notes) {
              expect(n.recommendedFingering, isNull);
              expect(kind.placement(n.midi), isNotNull);
            }
          }
        }
      }
    },
  );
  for (final kind in [Instrument.violin, Instrument.viola]) {
    final list = stringScales(kind).toList();
    testWidgets(
      '$kind: tools open scale practice and route the chosen melody',
      (tester) async {
        final routes = _Routes();
        await tester.pumpWidget(
          MaterialApp(
            navigatorObservers: [routes],
            home: StudioScreen(kind: kind, onSwitch: () {}),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('工具').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('音阶与琶音'));
        await tester.pumpAndSettle();
        expect(find.byType(StringScalesScreen), findsOneWidget);
        await tester.tap(find.text('下行'));
        await tester.pumpAndSettle();
        final button = find.text('跟节拍');
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        final context = tester.element(button);
        await tester.tap(button);
        final route = routes.latest as MaterialPageRoute<void>;
        final practice = route.builder(context) as PracticeScreen;
        final expected = list
            .firstWhere((s) => s.pattern == StringPattern.down)
            .score;
        expect(practice.initialScore.id, expected.id);
        expect(practice.initialScore.instrument, kind);
        expect(practice.initialMode, PracticeMode.tempoFollow);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
    test(
      '$kind scale order, spelling, modal intervals and harmonic resolution',
      () {
        final keys = list.map((s) => s.key).toSet();
        expect(keys, hasLength(12));
        for (final key in keys) {
          final set = list.where((s) => s.key == key);
          List<int> pitches(StringPattern shape) => set
              .singleWhere((s) => s.pattern == shape)
              .score
              .allNotes
              .map((n) => n.midi)
              .toList();
          final up = pitches(StringPattern.up);
          final degrees = set.first.degrees;
          expect(degrees.take(7).map((s) => s[0]).toSet(), hasLength(7));
          expect(degrees.first, degrees.last);
          expect(
            up.map((n) => n - up.first),
            key.contains('自然小调')
                ? [0, 2, 3, 5, 7, 8, 10, 12]
                : key.contains('和声小调')
                ? [0, 2, 3, 5, 7, 8, 11, 12]
                : [0, 2, 4, 5, 7, 9, 11, 12],
          );
          expect(pitches(StringPattern.down), up.reversed);
          expect(pitches(StringPattern.roundTrip), [
            ...up,
            ...up.reversed.skip(1),
          ]);
          final arp = pitches(StringPattern.arpeggio);
          expect(arp.take(4), [up[0], up[2], up[4], up[7]]);
          expect(arp.skip(7).take(4), [up[1], up[4], up[6], up[4]]);
          expect(arp.last, up.first);
        }
        expect(list.firstWhere((s) => s.key == 'Bb 大调').degrees, [
          'Bb',
          'C',
          'D',
          'Eb',
          'F',
          'G',
          'A',
          'Bb',
        ]);
        expect(list.firstWhere((s) => s.key == 'D 和声小调').degrees, [
          'D',
          'E',
          'F',
          'G',
          'A',
          'Bb',
          'C#',
          'D',
        ]);
      },
    );

    for (final mode in PracticeMode.values) {
      testWidgets(
        '$kind: scale, direction and speed reach ${mode.name} on a narrow screen',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(320, 630);
          tester.platformDispatcher.textScaleFactorTestValue = 1.3;
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final routes = _Routes();
          await tester.pumpWidget(
            MaterialApp(
              home: StringScalesScreen(kind: kind),
              navigatorObservers: [routes],
            ),
          );
          await tester.pumpAndSettle();
          final choice = list[4].key;
          await tester.tap(find.text(list.first.key));
          await tester.pumpAndSettle();
          await tester.tap(find.text(choice));
          await tester.pumpAndSettle();
          await tester.tap(find.text('琶音'));
          await tester.pumpAndSettle();
          final sheet = tester.widget<SheetMusicWidget>(
            find.byType(SheetMusicWidget),
          );
          expect(sheet.score.title, '$choice · 琶音');
          final plus = find.byTooltip('加快 4 BPM');
          await tester.ensureVisible(plus);
          await tester.pumpAndSettle();
          await tester.tap(plus);
          await tester.pumpAndSettle();
          expect(find.text('68 BPM'), findsOneWidget);
          final button = find.text(mode.label);
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          final context = tester.element(button);
          await tester.tap(button);
          // Inspect the route immediately, before frame callbacks open audio.
          final route = routes.latest as MaterialPageRoute<void>;
          final practice = route.builder(context) as PracticeScreen;
          expect(practice.initialScore.id, sheet.score.id);
          expect(practice.initialTempo, 68);
          expect(practice.initialMode, mode);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }
}
