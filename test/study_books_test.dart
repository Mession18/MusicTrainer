import 'dart:convert';
import 'dart:io';
import 'package:cello_practice/core/score/practice_bookmark.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/study_books.dart';
import 'package:cello_practice/ui/practice_screen.dart';
import 'package:cello_practice/ui/suzuki_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Every item opens real music and every study is accessible from the ten volumes',
    () {
      final ids = <String>{};
      final keys = <String>{};
      final history = PracticeHistoryManager();
      expect(studyBooks.map((b) => b.pieces.length), [
        18,
        13,
        12,
        5,
        4,
        5,
        4,
        4,
        3,
        3,
      ]);
      for (final book in studyBooks) {
        for (final (i, p) in book.pieces.indexed) {
          expect(p.book, book);
          expect(p.number, i + 1);
          expect(studyFor(p.key), same(p));
          expect(keys.add(p.key), isTrue);
          expect(p.listen, isNotEmpty);
          expect(p.play, isNotEmpty);
          expect(p.scores, isNotEmpty);
          for (final id in p.scores) {
            expect(
              history.findScore(id)?.totalNotesCount,
              greaterThan(0),
              reason: p.key,
            );
            ids.add(id);
          }
        }
      }
      expect(keys.length, 71);
      final added = history.builtIns.where((s) => s.tags.contains('铃木伴学'));
      expect(added.length, 78);
      expect(added.where((s) => s.tags.contains('独立改编')).length, 30);
      expect(ids, containsAll(added.map((s) => s.id)));
      expect(history.builtIns.length, 102);
      expect(studyFor('missing'), isNull);
    },
  );
  test(
    'Checklists and score links survive a restart and unlinking keeps the score',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'musictrainer-studies-',
      );
      addTearDown(() => dir.delete(recursive: true));
      final history = PracticeHistoryManager.inDirectory(dir);
      await history.initialize();
      final score = await history.importScore(
        utf8.encode(
          '''<score-partwise version="3.1">
   <work><work-title>我的长弓</work-title></work><part-list><score-part id="P1"><part-name>Cello</part-name></score-part></part-list>
   <part id="P1"><measure number="1"><attributes><divisions>1</divisions><time><beats>4</beats><beat-type>4</beat-type></time></attributes>
   <note><pitch><step>D</step><octave>3</octave></pitch><duration>4</duration><type>whole</type></note></measure></part></score-partwise>''',
        ),
        'my.musicxml',
      );
      final a = studyBooks[1].pieces[9].key, b = studyBooks[2].pieces[1].key;
      history.selectStudy(a);
      history.linkStudy(a, score.id);
      history.markReviewed(a, true);
      history.markReviewed(b, true);
      history.markReviewed(b, false);
      expect(() => history.linkStudy(b, 'bogus'), throwsArgumentError);
      await history.pendingWrites;
      final again = PracticeHistoryManager.inDirectory(dir);
      await again.initialize();
      expect(again.lastStudy, a);
      expect(again.linkedScore(a)?.title, '我的长弓');
      expect(again.linkedScore(b), isNull);
      expect(again.reviewed(a), isTrue);
      expect(again.reviewed(b), isFalse);
      expect(again.records, isEmpty);
      again.linkStudy(a, null);
      await again.pendingWrites;
      final third = PracticeHistoryManager.inDirectory(dir);
      await third.initialize();
      expect(third.linkedScore(a), isNull);
      expect(third.importedScores.single.id, score.id);
    },
  );
  test(
    'Old bookmark defaults to whole score, new one preserves practice range and mode',
    () {
      final old = PracticeBookmark.fromJson({
        'id': 'cp_star',
        'index': 3,
        'tempo': 60,
      });
      expect(old.start, 0);
      expect(old.end, isNull);
      expect(old.loop, isFalse);
      final b = PracticeBookmark.fromJson(
        const PracticeBookmark(
          'cp_star',
          8,
          64.5,
          start: 6,
          end: 12,
          loop: true,
          waitForPitch: true,
        ).toJson(),
      );
      expect(
        (b.start, b.end, b.index, b.tempo, b.loop, b.waitForPitch),
        (6, 12, 8, 64.5, true, true),
      );
    },
  );
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('Study, search, attach and review at $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final history = PracticeHistoryManager();
      history.selectStudy(studyBooks.first.pieces.first.key);
      await tester.pumpWidget(const MaterialApp(home: SuzukiScreen()));
      await tester.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await tap(find.text('切换册次'));
      await tester.dragUntilVisible(
        find.text('第 10 册'),
        find.byType(ListView).last,
        const Offset(0, -150),
      );
      await tap(find.text('第 10 册'));
      expect(find.text('第 10 册  /  10'), findsOneWidget);
      await tap(find.byTooltip('搜索十册'));
      await tester.enterText(find.byType(TextField), '轻舟荡漾');
      await tester.pumpAndSettle();
      await tap(find.widgetWithText(Card, '轻舟荡漾'));
      await tester.dragUntilVisible(
        find.text('轻舟荡漾 · 问答句'),
        find.byType(ListView).last,
        const Offset(0, -110),
      );
      expect(find.text('轻舟荡漾 · 问答句'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('听示范'),
        find.byType(ListView).last,
        const Offset(0, -100),
      );
      expect(find.text('听示范'), findsOneWidget);
      expect(find.text('逐音练'), findsOneWidget);
      expect(find.text('跟节拍'), findsOneWidget);
      expect(find.byType(PracticeScreen), findsNothing);
      await tap(find.text('关联自己的谱'));
      expect(find.text('从文件导入'), findsOneWidget);
      Navigator.of(tester.element(find.text('从文件导入'))).pop();
      await tester.pumpAndSettle();
      final current = history.lastStudy!;
      final before = history.reviewed(current);
      await tester.dragUntilVisible(
        find.text('已复习这首曲目'),
        find.byType(ListView).last,
        const Offset(0, -100),
      );
      await tap(find.text('已复习这首曲目'));
      expect(history.reviewed(current), !before);
      await tap(find.text('下一项 · 风之歌'));
      expect(studyFor(history.lastStudy)?.title, '风之歌');
      history.markReviewed(current, before);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
