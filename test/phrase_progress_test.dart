import 'dart:convert';
import 'dart:io';

import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:cello_practice/ui/phrase_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _lesson = '1-twinkle_little_star';
const _theme = 'twinkle_little_star';
const _variation = 'cp_star';

Future<MusicalScore> _import(PracticeHistoryManager h) => h.importScore(
  utf8.encode('''<score-partwise version="3.1">
  <work><work-title>我的练习谱</work-title></work>
  <part-list><score-part id="P1"><part-name>Cello</part-name></score-part></part-list>
  <part id="P1"><measure number="1"><attributes><divisions>1</divisions>
  <time><beats>4</beats><beat-type>4</beat-type></time></attributes>
  <note><pitch><step>D</step><octave>3</octave></pitch><duration>4</duration></note>
  </measure></part></score-partwise>'''),
  'cello.musicxml',
);

PracticeRecord _pass(
  String id,
  MusicalScore score,
  PracticePhrase phrase, {
  bool guided = false,
  bool finished = true,
  int missed = 0,
  int offPitch = 0,
  PracticePhrase? review,
}) {
  final total = score.allNotes
      .getRange(phrase.start, phrase.end + 1)
      .where((n) => !n.isRest)
      .length;
  final heard = total - missed, good = heard - offPitch;
  return PracticeRecord(
    id: id,
    scoreId: score.id,
    scoreTitle: score.title,
    stageLevel: score.stageLevel,
    timestamp: DateTime.utc(2026, 1, 1),
    durationSeconds: 8,
    totalNotes: total,
    recognizedNotes: heard,
    inTuneNotes: good,
    accuracy: (100 * good / heard).round(),
    waitForPitch: guided,
    rangeStart: phrase.start,
    rangeEnd: phrase.end,
    rangeFinished: finished,
    reviewStart: review?.start,
    reviewEnd: review?.end,
  );
}

void main() {
  group('phrase practice on disk', () {
    late Directory dir;
    late PracticeHistoryManager h;
    Future<void> reopen() async {
      await h.pendingWrites;
      h = PracticeHistoryManager.inDirectory(dir);
      await h.initialize();
      expect(h.storageWarning, isNull);
    }

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('musictrainer-phrase-');
      h = PracticeHistoryManager.inDirectory(dir);
      await h.initialize();
    });
    tearDown(() async {
      await h.pendingWrites;
      await dir.delete(recursive: true);
    });

    PhrasePlan plan(String id) => PhrasePlan.forScore(h.findScore(id)!)!;
    int? selected(String id) => h.selectedPhrase(id, plan(id))?.number;

    test(
      'edition belongs to the lesson, phrase belongs to the score',
      () async {
        const other = '1-french_folk_song';
        expect(h.studyEdition(_lesson), isNull);
        expect(selected(_theme), isNull);
        h.chooseEdition(_lesson, _variation);
        h.chooseEdition(other, 'french_folk_song');
        h.choosePhrase(_theme, plan(_theme).phrases.first);
        h.choosePhrase(_variation, plan(_variation).phrases[2]);
        for (int i = 0; i < 2; i++) {
          if (i > 0) await reopen();
          expect(h.studyEdition(_lesson), _variation);
          expect(h.studyEdition(other), 'french_folk_song');
          expect(selected(_theme), 1); // start index zero is distinct from all.
          expect(selected(_variation), 3);
          expect(selected('french_folk_song'), isNull);
          expect(h.records, isEmpty);
          expect(h.reviewed(_lesson), isFalse);
        }

        h.chooseEdition(_lesson, _theme);
        h.choosePhrase(_theme, plan(_theme).phrases[1]);
        h.choosePhrase(_theme, null);
        await reopen();
        expect(h.studyEdition(_lesson), _theme);
        expect(selected(_theme), isNull);
        expect(selected(_variation), 3);
      },
    );

    test(
      'link selects the imported edition, unlink keeps the file and phrases',
      () async {
        final imported = await _import(h);
        h.chooseEdition(_lesson, _variation);
        h.choosePhrase(_variation, plan(_variation).phrases.last);
        h.linkStudy(_lesson, imported.id);
        for (int i = 0; i < 2; i++) {
          if (i > 0) await reopen();
          expect(h.studyEdition(_lesson), imported.id);
          expect(h.linkedScore(_lesson)?.id, imported.id);
          expect(PhrasePlan.forScore(h.linkedScore(_lesson)!), isNull);
        }
        h.chooseEdition(_lesson, _variation);
        await reopen();
        expect(h.studyEdition(_lesson), _variation);
        expect(h.linkedScore(_lesson)?.id, imported.id);
        expect(selected(_variation), plan(_variation).phrases.length);
        h.chooseEdition(_lesson, imported.id);
        h.linkStudy(_lesson, null);
        await reopen();
        expect(h.studyEdition(_lesson), isNull);
        expect(h.linkedScore(_lesson), isNull);
        expect(h.findScore(imported.id)?.title, '我的练习谱');
        expect(selected(_variation), plan(_variation).phrases.length);
      },
    );

    test(
      'unlinking a different edition preserves the selected built-in',
      () async {
        final imported = await _import(h);
        h.linkStudy(_lesson, imported.id);
        h.chooseEdition(_lesson, _variation);
        h.choosePhrase(_variation, plan(_variation).phrases[1]);
        await reopen();
        h.linkStudy(_lesson, null);
        expect(h.studyEdition(_lesson), _variation);
        await reopen();
        expect(h.studyEdition(_lesson), _variation);
        expect(h.linkedScore(_lesson), isNull);
        expect(selected(_variation), 2);
        expect(h.importedScores.single.id, imported.id);
      },
    );

    test(
      'older files preserve imports and review flags without inventing passes',
      () async {
        final imported = await _import(h);
        final score = h.findScore(_theme)!;
        final p = plan(_theme).phrases.first;
        final legacy = _pass('old', score, p, review: p).toJson()
          ..remove('rangeStart')
          ..remove('rangeEnd')
          ..remove('rangeFinished');
        final unverified = _pass('unknown-finish', score, p).toJson()
          ..remove('rangeFinished');
        await File(
          '${dir.path}/history.json',
        ).writeAsString(jsonEncode([legacy, unverified]));
        await File('${dir.path}/studies.json').writeAsString(
          jsonEncode({
            'last': _lesson,
            'done': [_lesson],
            'links': {_lesson: imported.id},
          }),
        );
        await reopen();
        expect(h.lastStudy, _lesson);
        expect(h.reviewed(_lesson), isTrue);
        expect(h.linkedScore(_lesson)?.id, imported.id);
        expect(selected(_theme), isNull);
        expect(h.records, hasLength(2));
        expect(h.records.first.reviewEnd, p.end);
        expect(h.records.first.rangeStart, isNull);
        expect(h.records.every((r) => !r.rangeFinished), isTrue);
        expect(h.completePass(_theme, p), isNull);
        h.choosePhrase(_theme, p);
        h.chooseEdition(_lesson, _theme);
        await reopen();
        expect(selected(_theme), 1);
        expect(h.reviewed(_lesson), isTrue);
        expect(h.linkedScore(_lesson)?.id, imported.id);
        expect(h.completePass(_theme, p), isNull);
      },
    );

    test(
      'stale phrase offsets and unrelated settings fall back to the full score',
      () async {
        await File('${dir.path}/studies.json').writeAsString(
          jsonEncode({
            'links': {},
            'done': [],
            'phrases': {_theme: 99999, _variation: '0', 'cp_row': 0},
            'editions': {_lesson: _theme, 'other': 123},
          }),
        );
        await reopen();
        expect(selected(_theme), isNull);
        expect(selected(_variation), isNull);
        expect(selected('cp_row'), 1);
        expect(h.studyEdition(_lesson), _theme);
        expect(h.studyEdition('other'), isNull);
      },
    );

    test(
      'coverage requires the exact performed range and a finished attempt',
      () async {
        final score = h.findScore(_theme)!;
        final a = plan(_theme).phrases[0], b = plan(_theme).phrases[1];
        final shorter = PracticePhrase(1, a.start, a.end - 1, 1, 2, '');
        final later = PracticePhrase(1, a.start + 1, a.end, 1, 2, '');
        h.addRecord(_pass('wrong-score', h.findScore(_variation)!, a));
        h.addRecord(_pass('different-end', score, shorter));
        h.addRecord(_pass('different-start', score, later));
        h.addRecord(_pass('review-only', score, b, review: a));
        h.addRecord(_pass('missing-note', score, a, missed: 1));
        h.addRecord(_pass('paused', score, a, finished: false));
        for (int i = 0; i < 2; i++) {
          if (i > 0) await reopen();
          expect(h.records.first.complete, isTrue);
          expect(h.records.first.rangeFinished, isFalse);
          expect(h.completePass(_theme, a), isNull);
          expect(h.completePass(_theme, b)?.id, 'review-only');
        }
      },
    );

    test(
      'latest full pass retains its mode and rests need no detection',
      () async {
        final score = h.findScore('cp_row')!;
        final p = plan(score.id).phrases[1];
        final timed = _pass('timed', score, p, offPitch: 4);
        expect(timed.totalNotes, lessThan(p.end - p.start + 1));
        h.addRecord(timed);
        expect(h.completePass(score.id, p)?.waitForPitch, isFalse);
        await reopen();
        expect(h.completePass(score.id, p)?.accuracy, timed.accuracy);
        h.addRecord(_pass('guided', score, p, guided: true));
        h.addRecord(_pass('partial', score, p, guided: true, finished: false));
        await reopen();
        final pass = h.completePass(score.id, p)!;
        expect(pass.id, 'guided');
        expect(pass.waitForPitch, isTrue);
        expect(pass.rangeFinished, isTrue);
        expect(h.averageAccuracy, timed.accuracy);
      },
    );
  });

  testWidgets('picker labels timed coverage and guided passes separately', (
    tester,
  ) async {
    final h = PracticeHistoryManager();
    final score = h.findScore('open_strings_warmup')!;
    final plan = PhrasePlan.forScore(score)!;
    h.addRecord(_pass('guided', score, plan.phrases.first, guided: true));
    h.addRecord(_pass('timed', score, plan.phrases.last, offPitch: 1));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => pickPhrase(
                context,
                scoreId: score.id,
                plan: plan,
                selected: null,
              ),
              child: const Text('choose'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('choose'));
    await tester.pumpAndSettle();
    expect(find.textContaining('已整句识别 2 / 2 句'), findsOneWidget);
    expect(find.text('逐音练已通过'), findsOneWidget);
    expect(find.text('跟节拍已整句识别 · 音准 80%'), findsOneWidget);
    expect(find.textContaining('100%'), findsNothing);
    await tester.tap(find.text('全谱'));
    await tester.pumpAndSettle();
  });
}
