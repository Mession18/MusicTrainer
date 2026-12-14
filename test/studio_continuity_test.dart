import 'package:cello_practice/core/audio/tone_audio_service.dart';
import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/score/practice_bookmark.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/instrument_map.dart';
import 'package:cello_practice/ui/practice_screen.dart';
import 'package:cello_practice/ui/studio_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PracticeRecord _pass(MusicalScore score, {bool finished = true}) {
  final count = score.allNotes.where((n) => !n.isRest).length;
  return PracticeRecord(
    id: '${score.id}-$finished',
    scoreId: score.id,
    scoreTitle: score.title,
    timestamp: DateTime.now(),
    durationSeconds: 10,
    totalNotes: count,
    inTuneNotes: count,
    stageLevel: score.stageLevel,
    accuracy: 100,
    rangeStart: 0,
    rangeEnd: score.allNotes.length - 1,
    rangeFinished: finished,
  );
}

Future<void> _open(WidgetTester tester, Instrument kind) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 650);
  tester.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final tones = ToneAudioService();
  final enabled = tones.isAudioEnabled;
  tones.isAudioEnabled = false;
  addTearDown(() => tones.isAudioEnabled = enabled);
  await tester.pumpWidget(
    MaterialApp(
      home: StudioScreen(kind: kind, onSwitch: () {}),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final kind in [Instrument.violin, Instrument.viola, Instrument.piano]) {
    for (final number in [24, 36]) {
      testWidgets(
        '${kind.name} opens lesson $number at the marked slow excerpt',
        (tester) async {
          final h = PracticeHistoryManager.forInstrument(kind);
          final lesson = h.lessons[number - 1];
          final saved = PracticeBookmark.forInstrument(kind);
          addTearDown(() => saved.value = null);
          await _open(tester, kind);
          await tester.tap(find.text('课程').last);
          await tester.pumpAndSettle();
          final last = find.byType(ChoiceChip).at(number ~/ 4 - 1);
          await tester.ensureVisible(last);
          await tester.pumpAndSettle();
          await tester.tap(last);
          await tester.pumpAndSettle();
          Future<void> open(String text) async {
            final item = find.text(text);
            await tester.scrollUntilVisible(
              item,
              250,
              scrollable: find.byType(Scrollable).first,
            );
            await tester.pumpAndSettle();
            await tester.tap(item);
            await tester.pumpAndSettle();
          }

          await open(lesson.score.title);
          await open('听慢速示范');
          final exercise = tester.widget<PracticeScreen>(
            find.byType(PracticeScreen),
          );
          expect(exercise.initialScore, same(lesson.score));
          expect(exercise.initialMode, PracticeMode.demo);
          expect(exercise.initialTempo, lesson.score.tempoBpm * .75);
          expect((
            exercise.initialRangeStart,
            exercise.initialRangeEnd,
          ), lesson.focusRange);
          expect(exercise.initialIndex, lesson.focusRange.$1);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
    testWidgets(
      '${kind.name} promotes an unfinished lesson only after a complete pass',
      (tester) async {
        final history = PracticeHistoryManager.forInstrument(kind);
        final first = history.lessons.first.score;
        final second = history.lessons[1].score;
        final last = first.allNotes.length - 1;
        final saved = PracticeBookmark.forInstrument(kind);
        addTearDown(() => saved.value = null);
        final whole = PracticeBookmark(first.id, 0, 51, end: last);
        saved.value = whole;
        history.addRecord(_pass(first, finished: false));
        await _open(tester, kind);
        expect(find.text('继续练习'), findsOneWidget);

        history.addRecord(_pass(first));
        await tester.pumpAndSettle();
        final review = find.text('复习上次课程 · ${first.title}');
        final start = find.text('学习第 2 课');
        expect(review, findsOneWidget);
        expect(start, findsOneWidget);
        expect(saved.value, same(whole));
        await tester.tap(start);
        await tester.pumpAndSettle();
        expect(find.text(second.title), findsOneWidget);
        expect(find.text('听示范'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.ensureVisible(review);
        await tester.tap(review);
        await tester.pumpAndSettle();
        final repeat = tester.widget<PracticeScreen>(
          find.byType(PracticeScreen),
        );
        expect(repeat.initialScore, same(first));
        expect(repeat.initialTempo, 51);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView).first, const Offset(0, 500));
        await tester.pumpAndSettle();

        for (final active in [
          PracticeBookmark(first.id, 2, 51, end: last),
          PracticeBookmark(first.id, 0, 51, end: last, loop: true),
          PracticeBookmark(first.id, 0, 51, end: last, waitForPitch: true),
          PracticeBookmark(first.id, 0, 51, end: last - 1),
        ]) {
          saved.value = active;
          await tester.pumpAndSettle();
          expect(find.text('继续练习'), findsOneWidget);
          expect(start, findsNothing);
        }
        for (final l in history.lessons.skip(1)) {
          history.addRecord(_pass(l.score));
        }
        final end = history.lessons.last.score;
        saved.value = PracticeBookmark(
          end.id,
          0,
          50,
          end: end.allNotes.length - 1,
        );
        await tester.pumpAndSettle();
        expect(find.text('复习课程'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final kind in [Instrument.violin, Instrument.viola]) {
    testWidgets(
      '${kind.name} preserves a tapped fourth finger and the unison open string separately',
      (tester) async {
        await _open(tester, kind);
        await tester.tap(find.text('工具').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('空弦调音与指距'));
        await tester.pumpAndSettle();
        for (int i = 0; i < 3; i++) {
          final note = kind.openStrings[i + 1];
          final finger = find.byKey(ValueKey('string-$i-7'));
          final open = find.byKey(ValueKey('string-${i + 1}-0'));
          final root = midiLabel(kind.openStrings[i])[0];
          final hand = find.text('$root 弦 · 四指');
          expect(kind.placement(note)?.offset, 0);
          expect(kind.placement(note, preferredString: i)?.offset, 7);
          await tester.tap(finger);
          await tester.pumpAndSettle();
          expect(hand, findsOneWidget);
          expect(tester.widget<Semantics>(finger).properties.selected, isTrue);
          expect(tester.widget<Semantics>(open).properties.selected, isFalse);
          await tester.tap(find.text('再听参考音'));
          await tester.pumpAndSettle();
          expect(hand, findsOneWidget);
          await tester.tap(open);
          await tester.pumpAndSettle();
          expect(hand, findsNothing);
          expect(find.text('${midiLabel(note)[0]} 弦 · 空弦'), findsOneWidget);
          expect(tester.widget<Semantics>(finger).properties.selected, isFalse);
          expect(tester.widget<Semantics>(open).properties.selected, isTrue);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
