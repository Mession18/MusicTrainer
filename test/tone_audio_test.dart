import 'dart:io';
import 'package:cello_practice/core/audio/cello_bank.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cello_practice/core/audio/tone_audio_service.dart';
import 'package:cello_practice/core/cello/bowing_techniques.dart';
import 'package:cello_practice/core/score/sample_scores.dart';

void main() {
  final bank = CelloBank.decode(File(CelloBank.asset).readAsBytesSync());
  group('ToneAudioService & Sound Synthesis Tests', () {
    test(
      'ToneAudioService.generateToneWav generates valid WAV with brightness',
      () {
        final bytesBright = ToneAudioService.generateToneWav(
          cello: bank,
          frequency: 220.0, // A3
          durationSeconds: 0.5,
          brightness: 1.0, // Sul Ponticello bright
        );
        expect(bytesBright.length, greaterThan(44));
        expect(String.fromCharCodes(bytesBright.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(bytesBright.sublist(8, 12)), 'WAVE');
        expect(String.fromCharCodes(bytesBright.sublist(12, 16)), 'fmt ');
        expect(String.fromCharCodes(bytesBright.sublist(36, 40)), 'data');

        final bytesMellow = ToneAudioService.generateToneWav(
          cello: bank,
          frequency: 220.0,
          durationSeconds: 0.5,
          brightness: 0.15, // Sul Tasto mellow
        );
        expect(bytesMellow.length, equals(bytesBright.length));
      },
    );

    test(
      'ToneAudioService.generateClickWav generates gentle woody metronome click without pop',
      () {
        final downClick = ToneAudioService.generateClickWav(isDownbeat: true);
        final upClick = ToneAudioService.generateClickWav(isDownbeat: false);
        expect(downClick.length, greaterThan(44));
        expect(upClick.length, greaterThan(44));
        expect(String.fromCharCodes(downClick.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(upClick.sublist(0, 4)), 'RIFF');

        // First sample should be zero (guaranteed by zero clamp to prevent DC step pop)
        final byteData = downClick.buffer.asByteData();
        final firstSample = byteData.getInt16(44);
        expect(firstSample, 0);
      },
    );

    test(
      'ToneAudioService.generatePhraseWav synthesizes multi-note Legato, Martelé, Spiccato phrases',
      () {
        final legatoTech = CelloBowingPedagogy.techniques.firstWhere(
          (t) => t.id == 'legato',
        );
        final legatoWav = ToneAudioService.generatePhraseWav(
          cello: bank,
          notes: legatoTech.phraseNotes,
          articulationType: legatoTech.articulationType,
        );
        expect(legatoWav.length, greaterThan(1000));
        expect(String.fromCharCodes(legatoWav.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(legatoWav.sublist(8, 12)), 'WAVE');

        final spiccatoTech = CelloBowingPedagogy.techniques.firstWhere(
          (t) => t.id == 'spiccato',
        );
        final spiccatoWav = ToneAudioService.generatePhraseWav(
          cello: bank,
          notes: spiccatoTech.phraseNotes,
          articulationType: spiccatoTech.articulationType,
        );
        expect(spiccatoWav.length, greaterThan(1000));
      },
    );

    test(
      'ToneAudioService.generateScoreWav renders entire musical score into continuous flawless WAV',
      () {
        final scoreWav = ToneAudioService.generateScoreWav(
          cello: bank,
          score: SampleScores.twinkleLittleStar,
          tempoBpm: 120.0,
        );
        expect(scoreWav.length, greaterThan(10000));
        expect(String.fromCharCodes(scoreWav.sublist(0, 4)), 'RIFF');
        expect(String.fromCharCodes(scoreWav.sublist(8, 12)), 'WAVE');

        // Verify the last 100 samples are zero padding for pop elimination
        final byteData = scoreWav.buffer.asByteData();
        final totalSamples = (scoreWav.length - 44) ~/ 2;
        for (int i = totalSamples - 100; i < totalSamples; i++) {
          expect(byteData.getInt16(44 + i * 2), 0);
        }

        // Also verify metronome-only and melody+metronome stream generation
        final metronomeScoreWav = ToneAudioService.generateScoreWav(
          cello: bank,
          score: SampleScores.twinkleLittleStar,
          tempoBpm: 120.0,
          includeMelody: false,
          includeMetronome: true,
        );
        expect(metronomeScoreWav.length, greaterThan(10000));
        expect(String.fromCharCodes(metronomeScoreWav.sublist(0, 4)), 'RIFF');

        final fullScoreWav = ToneAudioService.generateScoreWav(
          cello: bank,
          score: SampleScores.twinkleLittleStar,
          tempoBpm: 120.0,
          includeMelody: true,
          includeMetronome: true,
        );
        expect(fullScoreWav.length, greaterThan(10000));
      },
    );
  });

  group('Cello Bowing Pedagogy Masterclass Tests', () {
    test('Verifies 3 physical pillars exist with rules and practical tips', () {
      final pillars = CelloBowingPedagogy.pillars;
      expect(pillars.length, 3);
      expect(pillars.any((p) => p.title.contains('弓速')), isTrue);
      expect(pillars.any((p) => p.title.contains('重力')), isTrue);
      expect(pillars.any((p) => p.title.contains('接触点')), isTrue);
      for (final p in pillars) {
        expect(p.practicalTips.isNotEmpty, isTrue);
        expect(p.physicsRule.isNotEmpty, isTrue);
      }
    });

    test('Verifies 5 contact zones from Sul Ponticello to Sul Tasto', () {
      final zones = CelloBowingPedagogy.contactZones;
      expect(zones.length, 5);
      expect(zones[0].italianTerm, contains('Ponticello'));
      expect(zones[2].italianTerm, contains('Ordinario'));
      expect(zones[4].italianTerm, contains('Sul Tasto'));

      // Harmonic brightness descends from Zone 1 to Zone 5
      expect(
        zones[0].harmonicBrightness,
        greaterThan(zones[2].harmonicBrightness),
      );
      expect(
        zones[2].harmonicBrightness,
        greaterThan(zones[4].harmonicBrightness),
      );
    });

    test('Verifies 4 bow segments spanning 0% to 100% of bow length', () {
      final segments = CelloBowingPedagogy.bowSegments;
      expect(segments.length, 4);
      expect(segments[0].name, contains('弓根'));
      expect(segments[1].name, contains('平衡点'));
      expect(segments[2].name, contains('中弓'));
      expect(segments[3].name, contains('弓尖'));

      expect(segments[0].startPercent, 0.0);
      expect(segments.last.endPercent, 1.0);
    });

    test(
      'Verifies 8 classical bowing techniques with real musical excerpts and phrase notes',
      () {
        final techniques = CelloBowingPedagogy.techniques;
        expect(techniques.length, greaterThanOrEqualTo(8));

        for (final tech in techniques) {
          expect(tech.excerptTitle.isNotEmpty, isTrue);
          expect(tech.excerptWork.isNotEmpty, isTrue);
          expect(tech.excerptNotesDisplay.isNotEmpty, isTrue);
          expect(tech.phraseNotes, isNotEmpty);
        }

        final legato = techniques.firstWhere((t) => t.id == 'legato');
        expect(legato.excerptTitle, contains('天鹅'));
        expect(legato.phraseNotes.length, 4);

        final bachCrossing = techniques.firstWhere(
          (t) => t.id == 'string_crossing',
        );
        expect(bachCrossing.excerptTitle, contains('巴赫'));
        expect(bachCrossing.phraseNotes.length, 6);
      },
    );

    test('Verifies 4 common bowing faults and scientific remedies', () {
      final faults = CelloBowingPedagogy.commonFaults;
      expect(faults.length, greaterThanOrEqualTo(4));
      for (final fault in faults) {
        expect(fault.symptom.isNotEmpty, isTrue);
        expect(fault.rootCause.isNotEmpty, isTrue);
        expect(fault.diagnosticMethod.isNotEmpty, isTrue);
        expect(fault.solutions.length, greaterThanOrEqualTo(3));
      }
    });
  });
}
