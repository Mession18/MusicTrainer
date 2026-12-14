import 'package:cello_practice/core/audio/tone_audio_service.dart';
import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/theory/sight_cards.dart';
import 'package:cello_practice/theory/sight_lab.dart';
import 'package:cello_practice/theory/theory_progress.dart';
import 'package:cello_practice/ui/instrument_map.dart';
import 'package:cello_practice/ui/keyboard_practice_screen.dart';
import 'package:cello_practice/ui/practice_screen.dart';
import 'package:cello_practice/ui/studio_screen.dart';
import 'package:cello_practice/ui/studio_workshop.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _show(WidgetTester t, Widget page) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(335, 688);
  t.platformDispatcher.textScaleFactorTestValue = 1.2;
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  final audio = ToneAudioService();
  final before = audio.isAudioEnabled;
  audio.isAudioEnabled = false;
  addTearDown(() => audio.isAudioEnabled = before);
  await t.pumpWidget(MaterialApp(home: page));
  await t.pumpAndSettle();
}

Future<void> _tap(WidgetTester t, Finder item, {double step = 205}) async {
  await t.scrollUntilVisible(
    item,
    step,
    scrollable: find.byType(Scrollable).first,
  );
  await t.pumpAndSettle();
  await t.tap(item);
  await t.pumpAndSettle();
}

void main() {
  for (final kind in [Instrument.violin, Instrument.viola, Instrument.piano]) {
    final h = PracticeHistoryManager.forInstrument(kind);
    final lesson = h.lessons.last;
    final plan = PhrasePlan.forStudio(lesson.score);
    testWidgets(
      '${kind.name} phrase choice, connection and practice stay in sync',
      (t) async {
        await _show(t, StudioWorkshop(lesson: lesson, plan: plan));
        final p = plan.phrases[1];
        await _tap(t, find.text('第 2 句'));
        expect(h.selectedPhrase(lesson.score.id, plan), same(p));
        expect(find.text(p.cue), findsOneWidget);
        await _tap(t, find.text('只练这两音'));
        final pair = t.widget<PracticeScreen>(find.byType(PracticeScreen));
        expect((pair.initialRangeStart, pair.initialRangeEnd), p.connection);
        expect(pair.initialMode, PracticeMode.waitForPitch);
        await t.pageBack();
        await t.pumpAndSettle();
        await _tap(t, find.text('65%'));
        await _tap(t, find.text('跟拍循环'));
        final player = t.widget<PracticeScreen>(find.byType(PracticeScreen));
        expect(
          (player.initialRangeStart, player.initialRangeEnd),
          (p.start, p.end),
        );
        expect(player.initialTempo, lesson.score.tempoBpm * .65);
        expect(player.initialLoop, isTrue);
        await _tap(t, find.text('第 2 句 · ${p.bars}'));
        expect(find.text('分句练习'), findsOneWidget);
        expect(find.text('显示建议弓法'), findsNothing);
        expect(find.textContaining('方拱表示下弓'), findsNothing);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await t.pageBack();
        await t.pumpAndSettle();
        if (kind.isKeyboard) {
          await _tap(t, find.text('双手键盘'));
          final keys = t.widget<KeyboardPracticeScreen>(
            find.byType(KeyboardPracticeScreen),
          );
          expect(keys.excerpt!.bars, (p.firstBar, p.lastBar));
          expect(keys.study.hands.length, 2);
          expect(keys.speed, .65);
          await t.pageBack();
          await t.pumpAndSettle();
        }
        await _tap(t, find.text('我能独立完成这句'));
        expect(h.completePass(lesson.score.id, p), isNull);
        expect(h.reviewed(p.reviewKey(lesson.score.id)), isTrue);
        await _tap(t, find.textContaining('下一句 ·'));
        expect(h.selectedPhrase(lesson.score.id, plan), same(plan.phrases[2]));
        expect(find.textContaining('自查完成 1 /'), findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
    testWidgets('${kind.name} lesson launches matching sight lab', (t) async {
      await _show(
        t,
        Scaffold(
          body: ListView(
            children: [
              LessonLabs(lesson: lesson, progress: TheoryProgress.memory()),
            ],
          ),
        ),
      );
      await _tap(t, find.text('短句视奏'));
      final lab = t.widget<SightLab>(find.byType(SightLab));
      expect(
        lab.initialClef,
        kind == Instrument.viola
            ? SightClef.alto
            : kind.isKeyboard
            ? SightClef.bass
            : SightClef.treble,
      );
      expect(lab.initialLevel, 3);
      expect(lab.initialSkill, '短句视奏');
      await t.pumpWidget(const SizedBox.shrink());
    });
    testWidgets(
      '${kind.name} primer requires the requested open string or key',
      (t) async {
        await _show(t, StudioScreen(kind: kind, onSwitch: () {}));
        await t.tap(find.text('课程').last);
        await t.pumpAndSettle();
        await _tap(t, find.textContaining('课前准备'));
        await _tap(t, find.byType(Checkbox).first);
        expect(h.reviewed('primer/0'), isTrue);
        await t.scrollUntilVisible(
          find.byType(InstrumentMap),
          220,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pumpAndSettle();
        final map = t.widget<InstrumentMap>(find.byType(InstrumentMap));
        if (kind.isKeyboard) {
          for (final note in [60, 62, 64, 62, 60]) {
            map.onPlay!(note);
          }
        } else {
          map.onStringPlay!(kind.openStrings[0], 0);
          map.onStringPlay!(kind.openStrings[1], 0);
          await t.pumpAndSettle();
          expect(find.textContaining('音高相同'), findsOneWidget);
          for (final i in [1, 2, 3, 2, 1, 0]) {
            map.onStringPlay!(kind.openStrings[i], i);
          }
        }
        await t.pumpAndSettle();
        expect(find.textContaining('找音完成'), findsOneWidget);
        await _tap(t, find.text('进入第 1 课'));
        expect(find.text(h.lessons.first.score.title), findsOneWidget);
        await _tap(t, find.textContaining('分句精练'));
        expect(find.byType(StudioWorkshop), findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
    if (!kind.isKeyboard) {
      testWidgets(
        '${kind.name} same pitch changes fingering in third position',
        (t) async {
          await _show(t, StudioScreen(kind: kind, onSwitch: () {}));
          await t.tap(find.text('工具').last);
          await t.pumpAndSettle();
          await _tap(t, find.text('空弦调音与指距'));
          final root = midiLabel(kind.openStrings[1])[0];
          final pitch = find.byKey(const ValueKey('string-1-5'));
          await t.tap(pitch);
          await t.pumpAndSettle();
          expect(find.text('$root 弦 · 三指'), findsOneWidget);
          await t.tap(find.text('三把位'));
          await t.pumpAndSettle();
          expect(find.text('$root 弦 · 三把位 · 一指'), findsOneWidget);
          expect(t.widget<Semantics>(pitch).properties.selected, isTrue);
          await t.tap(find.byKey(const ValueKey('string-1-7')));
          await t.pumpAndSettle();
          expect(find.text('$root 弦 · 三把位 · 二指'), findsOneWidget);
          expect(t.widget<Semantics>(pitch).properties.selected, isFalse);
          await t.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }
}
