import 'package:flutter_test/flutter_test.dart';
import 'package:cello_practice/core/audio/note_converter.dart';
import 'package:cello_practice/core/cello/cello_constants.dart';
import 'package:cello_practice/core/cello/fingerboard_mapper.dart';
import 'package:cello_practice/core/cello/position_exercises.dart';
import 'package:cello_practice/core/cello/warmup_routine.dart';
import 'package:cello_practice/core/score/cello_curriculum.dart';
import 'package:cello_practice/core/score/practice_diagnostic_engine.dart';
import 'package:cello_practice/core/score/practice_history_manager.dart';
import 'package:cello_practice/core/score/sample_scores.dart';

void main() {
  group('NoteConverter & Cello Pitch Accuracy Tests', () {
    test('Cello open strings standard frequency conversion', () {
      // C2 (lowest string): ~65.41 Hz
      final c2 = NoteConverter.frequencyToNote(65.41);
      expect(c2.noteName, 'C');
      expect(c2.octave, 2);
      expect(c2.midiNote, 36);
      expect(c2.status, PitchStatus.inTune);

      // G2: ~98.00 Hz
      final g2 = NoteConverter.frequencyToNote(98.00);
      expect(g2.noteName, 'G');
      expect(g2.octave, 2);
      expect(g2.midiNote, 43);
      expect(g2.status, PitchStatus.inTune);

      // D3: ~146.83 Hz
      final d3 = NoteConverter.frequencyToNote(146.83);
      expect(d3.noteName, 'D');
      expect(d3.octave, 3);
      expect(d3.midiNote, 50);
      expect(d3.status, PitchStatus.inTune);

      // A3: ~220.00 Hz
      final a3 = NoteConverter.frequencyToNote(220.00);
      expect(a3.noteName, 'A');
      expect(a3.octave, 3);
      expect(a3.midiNote, 57);
      expect(a3.status, PitchStatus.inTune);
    });

    test('Detects sharp (偏高) and flat (偏低) correctly', () {
      // Target: A3 = 220Hz. If user plays 223Hz (+23 cents) -> Sharp
      final sharpNote = NoteConverter.evaluateAgainstTarget(223.0, 57);
      expect(sharpNote.status, PitchStatus.sharp);
      expect(sharpNote.cents > 10.0, true);

      // Target: A3 = 220Hz. If user plays 216Hz (-31 cents) -> Flat
      final flatNote = NoteConverter.evaluateAgainstTarget(216.0, 57);
      expect(flatNote.status, PitchStatus.flat);
      expect(flatNote.cents < -10.0, true);
    });
  });

  group('Cello Fingerboard & Position Mapping Tests', () {
    test('Open string fingering resolution', () {
      final c2Fingering = FingerboardMapper.getRecommendedFingering(36);
      expect(c2Fingering != null, true);
      expect(c2Fingering!.string, CelloString.stringIV);
      expect(c2Fingering.finger, CelloFinger.open);

      final a3Fingering = FingerboardMapper.getRecommendedFingering(57);
      expect(a3Fingering != null, true);
      expect(a3Fingering!.string, CelloString.stringI);
      expect(a3Fingering.finger, CelloFinger.open);
    });

    test('4th position landmark note resolution', () {
      // E4 (MIDI 64) is 1st finger in 4th position on A string
      final fingerings = FingerboardMapper.getFingeringsForMidi(64);
      final fourthPosFingering = fingerings.firstWhere(
        (f) => f.position == CelloPosition.fourth && f.string == CelloString.stringI,
      );
      expect(fourthPosFingering.finger, CelloFinger.first);
    });
  });

  group('Sample Scores Integrity Tests', () {
    test('Bach Prelude score loads with valid notes and measures', () {
      final score = SampleScores.bachSuiteNo1Prelude;
      expect(score.measures.length, 4);
      expect(score.allNotes.length, 64);
      expect(score.allNotes.first.noteName, 'G');
      expect(score.allNotes.first.octave, 2);
    });
  });

  group('Position Exercises Curriculum Tests', () {
    test('All core cello position groups are populated with unique chip labels', () {
      final groups = CelloPositionExercises.allGroups;
      expect(groups.length, greaterThanOrEqualTo(7));

      final chipLabels = groups.map((g) => g.chipLabel).toSet();
      // Ensure all tabs have distinct, readable names
      expect(chipLabels.length, groups.length);
      expect(chipLabels.contains('半把位'), true);
      expect(chipLabels.contains('第 1 把位'), true);
      expect(chipLabels.contains('第 2 把位'), true);
      expect(chipLabels.contains('第 3 把位'), true);
      expect(chipLabels.contains('第 4 把位'), true);
      expect(chipLabels.contains('1→4 换把'), true);
      expect(chipLabels.contains('拇指把位'), true);

      // Verify every group has valid exercise items
      for (final g in groups) {
        expect(g.items.isNotEmpty, true);
        for (final item in g.items) {
          expect(item.midi, greaterThan(0));
          expect(item.title.isNotEmpty, true);
        }
      }
    });
  });

  group('Cello Pedagogical Curriculum & Stage Scores Tests', () {
    test('Curriculum has 6 well-structured stages with 24 steps, methodology and scores', () {
      final stages = CelloCurriculumManager.stages;
      expect(stages.length, 6);
      expect(CelloCurriculumManager.allSteps.length, 24);

      for (final stage in stages) {
        expect(stage.name.isNotEmpty, true);
        expect(stage.subtitle.isNotEmpty, true);
        expect(stage.targetAudience.isNotEmpty, true);
        expect(stage.bowingTechniques.isNotEmpty, true);
        expect(stage.leftHandTechniques.isNotEmpty, true);
        expect(stage.recommendedBooks.isNotEmpty, true);
        expect(stage.practiceGoals.isNotEmpty, true);
        expect(stage.steps.length, 4);
        expect(stage.scores.isNotEmpty, true);

        for (final step in stage.steps) {
          expect(step.title.isNotEmpty, true);
          expect(step.school.isNotEmpty, true);
          expect(step.objective.isNotEmpty, true);
          expect(step.biomechanicsTips.isNotEmpty, true);
          expect(step.commonPitfalls.isNotEmpty, true);
          expect(step.passingCriteria.isNotEmpty, true);
          expect(step.score.allNotes.isNotEmpty, true);
        }

        for (final score in stage.scores) {
          expect(score.allNotes.isNotEmpty, true);
          expect(score.stageLevel.isNotEmpty, true);
          expect(score.difficultyStars, inInclusiveRange(1, 5));
          expect(score.teachingFocus.isNotEmpty, true);
        }
      }

      // Total curriculum scores count
      expect(SampleScores.allCurriculumScores.length, 24);
    });
  });

  group('PracticeDiagnosticEngine Tests', () {
    test('Correctly computes metrics and identifies finger weaknesses', () {
      final score = SampleScores.twinkleLittleStar;

      // Simulate a practice session where 4th finger (G3) was flat
      for (final note in score.allNotes) {
        note.isEvaluated = true;
        if (note.recommendedFingering?.finger == CelloFinger.fourth) {
          note.evaluationStatus = PitchStatus.flat;
          note.detectedCents = -25.0;
        } else {
          note.evaluationStatus = PitchStatus.inTune;
          note.detectedCents = 2.0;
        }
      }

      final report = PracticeDiagnosticEngine.analyze(
        score,
        inTuneCount: score.allNotes.length - 4,
        sharpCount: 0,
        flatCount: 4,
        missedCount: 0,
      );

      expect(report.overallScore, greaterThan(70));
      expect(report.fingerStats[CelloFinger.fourth]!.flatNotes, greaterThanOrEqualTo(2));
      // Weakness diagnosis for 4th finger should be triggered
      final has4thFingerDiagnosis = report.diagnostics.any(
        (d) => d.skillTitle.contains('小指') || d.skillTitle.contains('4指'),
      );
      expect(has4thFingerDiagnosis, true);
    });
  });

  group('PracticeHistoryManager & Badges Tests', () {
    test('Records history, calculates streak and updates badges', () {
      final manager = PracticeHistoryManager();
      expect(manager.records, isEmpty);

      final initialCount = manager.records.length;
      final initialSec = manager.totalPracticeSeconds;

      // Add a high-accuracy Bach practice record
      final newRecord = PracticeRecord(
        id: 'test_rec_bach_1',
        scoreId: 'bach_suite_1_prelude',
        scoreTitle: '巴赫第 1 号无伴奏大提琴组曲：前奏曲',
        timestamp: DateTime.now(),
        durationSeconds: 300,
        totalNotes: 50,
        inTuneNotes: 48,
        accuracy: 96,
        stageLevel: '大师名作',
      );
      manager.addRecord(newRecord);

      expect(manager.records.length, initialCount + 1);
      expect(manager.totalPracticeSeconds, initialSec + 300);
      expect(manager.records.first.id, 'test_rec_bach_1');
      expect(manager.currentStreakDays, greaterThanOrEqualTo(1));

      // Badges check
      final badges = manager.allBadges;
      final bachBadge = badges.firstWhere((b) => b.id == 'badge_bach_challenger');
      expect(bachBadge.isUnlocked, true);

      final masteryBadge = badges.firstWhere((b) => b.id == 'badge_mastery_90');
      expect(masteryBadge.isUnlocked, true);
    });
  });

  group('DailyWarmupRoutine Structure Tests', () {
    test('Warmup routine has 3 balanced phases with valid instructions and notes', () {
      final phases = DailyWarmupRoutine.phases;
      expect(phases.length, 3);

      // Phase 1: 60s open strings
      expect(phases[0].totalSeconds, 60);
      expect(phases[0].steps.length, 4); // C, G, D, A
      expect(phases[0].steps[0].noteName, 'C2');
      expect(phases[0].steps[3].noteName, 'A3');

      // Phase 2: 120s 1st position scale
      expect(phases[1].totalSeconds, 120);
      expect(phases[1].steps.isNotEmpty, true);

      // Phase 3: 120s 1-to-4 position shift
      expect(phases[2].totalSeconds, 120);
      expect(phases[2].steps.isNotEmpty, true);

      // Total seconds: 300s (5 minutes)
      final totalRoutineSec = phases.fold(0, (acc, p) => acc + p.totalSeconds);
      expect(totalRoutineSec, 300);

      // Verify every step has non-empty technique guidance
      for (final p in phases) {
        expect(p.instruction.isNotEmpty, true);
        for (final s in p.steps) {
          expect(s.techniqueFocus.isNotEmpty, true);
          expect(s.midi, greaterThanOrEqualTo(36));
        }
      }
    });
  });
}
