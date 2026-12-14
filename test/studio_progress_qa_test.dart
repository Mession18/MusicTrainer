import 'dart:convert';
import 'dart:io';

import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/score/daily_plan.dart';
import 'package:cello_practice/core/score/daily_plan_store.dart';
import 'package:cello_practice/core/score/note_evidence.dart';
import 'package:cello_practice/core/score/phrase_plan.dart';
import 'package:cello_practice/core/score/practice_bookmark.dart';
import 'package:cello_practice/core/score/practice_diagnostic_engine.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/score_model.dart';
import 'package:flutter_test/flutter_test.dart';

const _kinds = [Instrument.violin, Instrument.viola, Instrument.piano];
final _day = DateTime(2026, 12, 14, 10);

// Inject synthetic 1,024-sample frames into the real per-note evidence and
// report path. Durations, pitches, rests and scores come from the lessons.
PracticeRecord _take(
  MusicalScore s,
  String id, {
  int start = 0,
  int? end,
  DateTime? at,
  bool guided = false,
  int? missed,
  int? paused,
  int? wrong,
  bool silent = false,
}) {
  s.resetAllEvaluations();
  final notes = s.allNotes;
  final last = end ?? notes.length - 1;
  final ev = NoteEvidence();
  for (int i = start; i <= last; i++) {
    final n = notes[i];
    if (n.isRest) continue;
    final ms = n.durationBeats * 60000 / s.tempoBpm;
    for (int j = 0; j < (ms * 44.1 / 1024).round(); j++) {
      if (ev.add(
        n.midi,
        silent || i == missed
            ? null
            : i == wrong
            ? 31
            : 0,
        wait: guided,
      )) {
        break;
      }
    }
    ev.finish(
      n,
      ms,
      wait: guided,
      complete: i != paused,
      keyboard: s.instrument.isKeyboard,
    );
    ev.reset();
  }
  final r = PracticeDiagnosticEngine.analyze(
    s,
    inTuneCount: 0,
    sharpCount: 0,
    flatCount: 0,
    missedCount: 0,
    startIndex: start,
    endIndex: last,
    tempoBpm: s.tempoBpm,
    waitForPitch: guided,
  );
  return PracticeRecord(
    id: id,
    scoreId: s.id,
    scoreTitle: s.title,
    stageLevel: s.stageLevel,
    timestamp: at ?? _day,
    durationSeconds: 8,
    waitForPitch: guided,
    totalNotes: r.totalNotes,
    inTuneNotes: r.inTuneCount,
    recognizedNotes: r.recognizedCount,
    accuracy: r.overallScore,
    rhythmScore: r.rhythmScore,
    stabilityScore: r.stabilityScore,
    rangeStart: start,
    rangeEnd: last,
    tempoBpm: s.tempoBpm,
    rangeFinished: notes
        .getRange(start, last + 1)
        .every((n) => n.isRest || n.isEvaluated),
    reviewStart: r.suggestedStartIndex,
    reviewEnd: r.suggestedEndIndex,
    primaryWeakness: r.focusText,
    noteReview: NoteReviewSummary.fromReport(r),
  );
}

Future<Directory> _scratch() async {
  final d = await Directory.systemTemp.createTemp('studio-progress-');
  addTearDown(() => d.delete(recursive: true));
  return d;
}

void main() {
  test('199 of 200 never rounds up to perfect coverage or intonation', () {
    final score = MusicalScore(
      id: 'import_long',
      title: 'Long exercise',
      composer: '',
      instrument: Instrument.violin,
      measures: List.generate(
        50,
        (m) => ScoreMeasure(
          number: m + 1,
          notes: List.generate(
            4,
            (i) => ScoreNote(
              id: m * 4 + i,
              midi: 62,
              noteName: 'D',
              octave: 4,
              startBeat: 4.0 * m + i,
              durationBeats: 1,
              measureNumber: m + 1,
              celloFingering: false,
            ),
          ),
        ),
      ),
    );
    PracticeDiagnosticReport report() => PracticeDiagnosticEngine.analyze(
      score,
      inTuneCount: 0,
      sharpCount: 0,
      flatCount: 0,
      missedCount: 0,
    );
    _take(score, 'miss', missed: 199);
    expect(report().completionScore, 99);
    expect(report().overallScore, 100);
    _take(score, 'high', wrong: 199);
    expect(report().completionScore, 100);
    expect(report().overallScore, 99);
    _take(score, 'clean');
    expect(report().overallScore, 100);
    expect(report().completionScore, 100);
  });
  for (final kind in _kinds) {
    final h = PracticeHistoryManager.forInstrument(kind);
    final scores = h.lessons.map((l) => l.score).toList();
    DailyPlan plan(List<PracticeRecord> records, {DateTime? now}) =>
        DailyPlan.generate(
          now: now ?? _day,
          records: records,
          findScore: h.findScore,
          studio: scores,
        );
    test(
      '${kind.name}: full passages, exact phrases and a missing note in all nine stages',
      () {
        int total = 0;
        for (final s in scores) {
          final n = s.allNotes.indexWhere((n) => !n.isRest);
          final end = s.allNotes.length - 1;
          final pass = _take(s, 'whole');
          expect(pass.covers(s, 0, end), isTrue, reason: s.title);
          expect(pass.accuracy, 100, reason: s.title);
          final lost = _take(s, 'lost', missed: n);
          expect(lost.recognizedNotes, pass.totalNotes - 1, reason: s.title);
          expect(lost.covers(s, 0, end), isFalse);
          for (final p in PhrasePlan.forStudio(s).phrases) {
            final part = _take(
              s,
              'phrase-${total++}',
              start: p.start,
              end: p.end,
            );
            expect(part.covers(s, p.start, p.end), isTrue);
            expect(part.covers(s, 0, end), isFalse);
            h.addRecord(part);
            expect(h.completePass(s.id, p), same(part));
          }
        }
        expect(total, kind.isKeyboard ? 86 : 84);
      },
    );

    test(
      '${kind.name}: silent, partial, guided and mismatched takes cannot earn a daily pass',
      () async {
        final m = PracticeHistoryManager.inDirectory(
          await _scratch(),
          instrument: kind,
        );
        await m.initialize();
        final s = scores.first;
        final silent = _take(s, 'silent', silent: true);
        expect(silent.noteReview, isNull);
        m.addRecord(silent);
        expect(m.records, isEmpty);
        final pass = _take(s, 'pass');
        final stale = PracticeRecord.fromJson(
          pass.toJson()
            ..addAll({'totalNotes': 1, 'recognizedNotes': 1, 'inTuneNotes': 1}),
        );
        final unknown = PracticeRecord.fromJson(
          pass.toJson()..remove('recognizedNotes'),
        );
        final pause = _take(s, 'pause', paused: 1);
        expect(pause.complete, isTrue);
        expect(pause.rangeFinished, isFalse);
        m.addRecord(pause);
        expect(
          m.allBadges.singleWhere((b) => b.id == 'badge_mastery_90').isUnlocked,
          isFalse,
        );
        final rejected = [
          silent,
          stale,
          unknown,
          pause,
          _take(s, 'lost', missed: 1),
          _take(s, 'guided', guided: true),
          _take(s, 'middle', start: 1),
        ];
        for (final r in rejected) {
          expect(plan([r]).completed, isEmpty, reason: r.id);
        }
        expect(plan([...rejected, pass, pass]).completed, {0});
        await m.pendingWrites;
      },
    );

    test(
      '${kind.name}: a recurring review cannot displace the next required lesson',
      () {
        final yesterday = _day.subtract(const Duration(days: 1));
        final records = <PracticeRecord>[];
        for (int i = 0; i < scores.length; i++) {
          final s = scores[i];
          final assigned = plan(records);
          expect(
            assigned.tasks.map((t) => t.score.id),
            contains(s.id),
            reason: s.stageLevel,
          );
          final first = s.allNotes.indexWhere((n) => !n.isRest);
          records.insert(
            0,
            _take(
              s,
              'take-$i',
              at: yesterday.add(Duration(minutes: i)),
              wrong: first,
            ),
          );
          expect(assigned.completed, isEmpty);
        }
        expect(plan(records).tasks, hasLength(3));
      },
    );

    test(
      '${kind.name}: midnight review requires a measured retake and survives restart',
      () async {
        final dir = await _scratch();
        PracticeHistoryManager open() =>
            PracticeHistoryManager.inDirectory(dir, instrument: kind);
        final m = open();
        await m.initialize();
        final s = m.lessons.last.score;
        final index = s.allNotes.indexWhere((n) => !n.isRest);
        for (int days = 2; days >= 1; days--) {
          m.addRecord(
            _take(
              s,
              'old-$days',
              at: _day.subtract(Duration(days: days)).toUtc(),
              wrong: index,
            ),
          );
        }
        final task = plan(m.records).tasks[1];
        expect(task.review?.days, 2);
        expect(task.review?.index, index);
        for (final r in [
          _take(s, 'guided', start: task.start, end: task.end, guided: true),
          _take(s, 'missing', start: task.start, end: task.end, missed: index),
          _take(
            s,
            'unfinished',
            start: task.start,
            end: task.end,
            paused: index,
          ),
        ]) {
          m.addRecord(r);
          expect(plan(m.records).completed, isEmpty);
          expect(m.noteReviews.pending.single.index, index);
        }
        m.addRecord(
          _take(
            s,
            'retest',
            start: task.start,
            end: task.end,
            at: _day.add(const Duration(minutes: 2)),
          ),
        );
        await m.pendingWrites;
        final reloaded = open();
        await reloaded.initialize();
        expect(reloaded.noteReviews.improved.single.index, index);
        expect(plan(reloaded.records).completed, {1});
        final tomorrow = plan(
          reloaded.records,
          now: _day.add(const Duration(days: 1)),
        );
        expect(tomorrow.tasks[1].review, isNull);
        expect(tomorrow.completed, isEmpty);
      },
    );
  }

  test(
    'the same imported part starts after its silent intro in the library and daily plan',
    () async {
      final root = await _scratch();
      final file = utf8.encode('''<score-partwise version="3.1">
    <part-list><score-part id="P1"><part-name>Solo</part-name></score-part></part-list>
    <part id="P1"><measure number="1"><attributes><divisions>1</divisions>
    <time><beats>4</beats><beat-type>4</beat-type></time></attributes>
    <note><rest/><duration>4</duration></note></measure>
    <measure number="2"><note><pitch><step>D</step><octave>4</octave></pitch><duration>4</duration></note></measure>
    </part></score-partwise>''');
      final ids = <String>{};
      for (final kind in _kinds) {
        final profile = Directory('${root.path}/${kind.profile}');
        PracticeHistoryManager open() =>
            PracticeHistoryManager.inDirectory(profile, instrument: kind);
        final m = open();
        final s = await m.importScore(file, 'start.musicxml');
        ids.add(s.id);
        expect(s.importStart, 1);
        final store = DailyPlanStore(m, now: () => _day);
        await store.initialize(directory: root);
        expect(store.plan.custom, isFalse);
        await store.choose(s.id);
        expect(store.plan.tasks.last.start, s.importStart);
        m.addRecord(_take(s, 'own-${kind.name}', start: s.importStart!));
        expect(store.plan.completed, {2});
        await m.pendingWrites;
        store.dispose();
        final loaded = open();
        await loaded.initialize();
        final today = DailyPlanStore(loaded, now: () => _day);
        addTearDown(today.dispose);
        await today.initialize(directory: root);
        expect(today.plan.completed, {2});
        expect(loaded.records.single.id, 'own-${kind.name}');
        await loaded.removeImport(s.id);
        expect(today.plan.custom, isFalse);
        expect(today.plan.completed, isEmpty);
        await loaded.importScore(file, 'same.musicxml');
        expect(today.plan.completed, {2});
      }
      expect(ids, hasLength(1));
    },
  );

  test(
    'rapid bookmark writes followed by profile restore keep each final range',
    () async {
      final dir = await _scratch();
      final expected = <Instrument, PracticeBookmark>{};
      for (final kind in _kinds) {
        await PracticeBookmark.initialize(instrument: kind, directory: dir);
        final s = PracticeHistoryManager.forInstrument(kind).lessons.last.score;
        for (int i = 0; i < 12; i++) {
          final mark = PracticeBookmark(
            s.id,
            i + 2,
            s.tempoBpm * .65,
            start: 2,
            end: 15,
            loop: kind == Instrument.viola,
            waitForPitch: kind == Instrument.piano,
          );
          mark.save(instrument: kind);
          expected[kind] = mark;
        }
      }
      await Future.wait([
        for (final kind in _kinds)
          PracticeBookmark.initialize(instrument: kind, directory: dir),
      ]);
      for (final kind in _kinds) {
        expect(
          PracticeBookmark.forInstrument(kind).value?.toJson(),
          expected[kind]!.toJson(),
        );
      }
    },
  );

  test(
    'a damaged history row preserves the original and all other passes across two launches',
    () async {
      final dir = await _scratch();
      final history = File('${dir.path}/history.json');
      final m = PracticeHistoryManager.inDirectory(
        dir,
        instrument: Instrument.violin,
      );
      final s = m.lessons.first.score;
      final content = jsonEncode([
        _take(s, 'latest'),
        {'bad': 'row'},
        _take(s, 'no-audio', silent: true),
        _take(s, 'older'),
      ]);
      await history.writeAsString(content);
      await m.initialize();
      expect(m.storageWarning, contains('备份'));
      expect(m.records.map((r) => r.id), ['latest', 'older']);
      final backup =
          dir.listSync().singleWhere((f) => f.path.endsWith('.bak')) as File;
      expect(await backup.readAsString(), content);
      final loaded = PracticeHistoryManager.inDirectory(
        dir,
        instrument: Instrument.violin,
      );
      await loaded.initialize();
      expect(loaded.storageWarning, isNull);
      expect(loaded.records.map((r) => r.id), ['latest', 'older']);
    },
  );
}
