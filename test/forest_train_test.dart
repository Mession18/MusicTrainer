import 'dart:io';
import 'dart:typed_data';

import 'package:cello_practice/core/instruments/instrument.dart';
import 'package:cello_practice/core/instruments/keyboard_study.dart';
import 'package:cello_practice/core/instruments/lessons.dart';
import 'package:cello_practice/core/score/score_import.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final lessons = studioLessons(Instrument.piano);
  final original = KeyboardStudy.lesson(lessons[22], lessons[23]);
  const name = 'ForestTrain.mid';
  late ScoreImport source;
  setUpAll(() async {
    source = await ScoreImport.read(
      await File('examples/$name').readAsBytes(),
      name,
      instrument: Instrument.piano,
    );
  });

  test('Forest Train is a format 0 piano track with two melody choices', () {
    final header = ByteData.sublistView(source.bytes);
    expect(header.getUint16(8), 0);
    expect(header.getUint16(10), 1);
    expect(source.parts.map((p) => p.key), ['midi-0-0-high', 'midi-0-0-low']);
    for (final part in source.parts) {
      final score = source.select(part.key).score!;
      expect(score.instrument, Instrument.piano);
      expect(score.tags, contains('Forest Train'));
      expect(score.tempoBpm, 80);
      expect(score.measures, hasLength(16));
      for (final bar in score.measures) {
        expect(
          (bar.timeSignatureNumerator, bar.timeSignatureDenominator),
          (4, 4),
        );
      }
      final track = score.pianoSources.original!;
      expect(track.key, '0-0');
      expect(track.keyboard, isTrue);
      expect(score.pianoSources.available, isEmpty);
    }
  });

  for (final voice in ['high', 'low']) {
    test(
      'choosing $voice preserves the full piano performance from lessons 23 and 24',
      () {
        final score = source.select('midi-0-0-$voice').score!;
        final options = KeyboardStudy.imported(score);
        expect(options, hasLength(2));
        final melody = options.singleWhere((s) => s.id.startsWith('melody/'));
        expect(melody.attacks.first.keys, {voice == 'high' ? 64 : 48});
        final piano = options.singleWhere((s) => s.id.endsWith('/0-0'));
        expect(piano.attacks, hasLength(62));
        expect(piano.attacks.length, original.attacks.length);
        expect(piano.until, original.until);
        for (final (index, expected) in original.attacks.indexed) {
          final actual = piano.attacks[index];
          expect(actual.bar, expected.bar, reason: 'group $index');
          expect(actual.beat, expected.beat, reason: 'group $index');
          expect(actual.keys, expected.keys, reason: 'group $index');
        }
        expect(
          KeyboardRun(piano, timed: true).times,
          KeyboardRun(original, timed: true).times,
        );

        // Compare by onset and pitch so simultaneous notes can arrive in
        // either order. This also checks the short releases in bars 9–12.
        final notes = {for (final n in piano.track) (n.startBeat, n.midi): n};
        expect(piano.track, hasLength(98));
        expect(notes.length, original.track.length);
        for (final n in original.track) {
          final imported = notes[(n.startBeat, n.midi)]!;
          expect(imported.durationBeats, closeTo(n.durationBeats, 1e-9));
          expect(imported.velocity, closeTo(n.velocity, 1e-9));
        }
      },
    );
  }
}
