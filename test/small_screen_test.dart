import 'package:cello_practice/core/audio/note_converter.dart';
import 'package:cello_practice/core/cello/position_exercises.dart';
import 'package:cello_practice/core/cello/warmup_routine.dart';
import 'package:cello_practice/core/score/sample_scores.dart';
import 'package:cello_practice/main.dart';
import 'package:cello_practice/ui/audio_page.dart';
import 'package:cello_practice/ui/bowing_screen.dart';
import 'package:cello_practice/ui/fingerboard_widget.dart';
import 'package:cello_practice/ui/position_screen.dart';
import 'package:cello_practice/ui/practice_screen.dart';
import 'package:cello_practice/ui/tuner_view.dart';
import 'package:cello_practice/ui/warmup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void _screen(WidgetTester tester, Size size, double scale) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  for (final size in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(568, 320),
  ]) {
    testWidgets('practice controls and settings fit $size', (tester) async {
      _screen(tester, size, 1.35);
      final score = SampleScores.twinkleLittleStar;
      await tester.pumpWidget(
        MaterialApp(home: PracticeScreen(initialScore: score)),
      );
      await tester.pumpAndSettle();
      expect(find.text('开始').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('速度、伴音与 A–B 循环'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('0.75×'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('0.75×'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('应用设置'));
      await tester.pumpAndSettle();
      expect(
        find.text('${(score.tempoBpm * .75).round()} BPM'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final (size, scale) in [
    (const Size(320, 568), 1.35),
    (const Size(390, 844), 1.0),
  ]) {
    testWidgets('home destinations and library search fit $size', (
      tester,
    ) async {
      _screen(tester, size, scale);
      await tester.pumpWidget(const CelloPracticeApp());
      await tester.pumpAndSettle();
      expect(find.text('今日练琴'), findsOneWidget);
      for (final tab in ['课程', '工具', '成长', '曲谱']) {
        await tester.tap(find.text(tab));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: tab);
      }
      await tester.enterText(find.byType(TextField), '小星星');
      await tester.pumpAndSettle();
      expect(find.textContaining('小星星').evaluate().length, greaterThan(1));
      await tester.enterText(find.byType(TextField), 'no-such-study');
      await tester.pumpAndSettle();
      expect(find.text('没有找到匹配的乐谱'), findsOneWidget);
    });

    testWidgets('position targets and end dialog fit $size', (tester) async {
      _screen(tester, size, scale);
      await tester.pumpWidget(
        const MaterialApp(home: PositionScreen(initialGroupIndex: 4)),
      );
      final groups = CelloPositionExercises.allGroups;
      final state =
          tester.state(find.byType(PositionScreen))
              as AudioPage<PositionScreen>;
      final board = find.byType(CelloFingerboardWidget);
      for (final item in groups[4].items) {
        final target = tester.widget<CelloFingerboardWidget>(board);
        expect(target.targetMidi, item.midi);
        expect(target.targetFingering?.finger, item.finger);
        expect(target.targetFingering?.string, item.string);
        final pitch = NoteConverter.frequencyToNote(
          NoteConverter.midiToFrequency(item.midi),
        );
        for (int i = 0; i < 8; i++) {
          state.onPitch(pitch);
        }
        await tester.pumpAndSettle();
      }
      expect(find.text('本组音高全部达标'), findsOneWidget);
      await tester.tap(find.text('下一组'));
      await tester.pumpAndSettle();
      expect(find.text(groups[5].chipLabel), findsOneWidget);
      expect(
        tester.widget<CelloFingerboardWidget>(board).targetMidi,
        groups[5].items.first.midi,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('manual skipping cannot award a full group at $size', (
      tester,
    ) async {
      _screen(tester, size, scale);
      await tester.pumpWidget(const MaterialApp(home: PositionScreen()));
      final group = CelloPositionExercises.allGroups.first;
      for (var i = 1; i < group.items.length; i++) {
        await tester.tap(find.byTooltip('下一个音'));
        await tester.pumpAndSettle();
      }
      final state =
          tester.state(find.byType(PositionScreen))
              as AudioPage<PositionScreen>;
      final pitch = NoteConverter.frequencyToNote(
        NoteConverter.midiToFrequency(group.items.last.midi),
      );
      for (var i = 0; i < 8; i++) {
        state.onPitch(pitch);
      }
      await tester.pumpAndSettle();
      expect(find.text('本组音高全部达标'), findsNothing);
      await tester.tap(find.text('补练跳过的音'));
      await tester.pumpAndSettle();
      expect(find.text('B♭3'), findsOneWidget);
    });

    testWidgets('warmup steps and tuner fit $size', (tester) async {
      _screen(tester, size, scale);
      await tester.pumpWidget(const MaterialApp(home: WarmupScreen()));
      final steps = DailyWarmupRoutine.phases.expand((p) => p.steps).toList();
      for (var i = 0; i < steps.length; i++) {
        if (i > 0) {
          await tester.tap(find.byTooltip('下一个音'));
          await tester.pumpAndSettle();
        }
        expect(find.text(steps[i].title), findsOneWidget);
        expect(find.text('剩余 ${steps[i].targetHoldSeconds} 秒'), findsOneWidget);
      }
      await tester.pumpWidget(
        MaterialApp(
          home: CelloTunerView(
            currentNote: NoteConverter.frequencyToNote(185.0),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('F#3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('bowing workshop tabs fit $size', (tester) async {
      _screen(tester, size, scale);
      await tester.pumpWidget(const MaterialApp(home: BowingScreen()));
      final tabs = tester.widget<TabBar>(find.byType(TabBar)).controller!;
      for (int i = 0; i < tabs.length; i++) {
        tabs.animateTo(i);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'tab $i');
        final lists = find.byType(ListView).hitTestable();
        for (int j = 0; j < 3; j++) {
          await tester.drag(lists.first, const Offset(0, -380));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: 'tab $i page $j');
        }
      }
    });
  }
}
