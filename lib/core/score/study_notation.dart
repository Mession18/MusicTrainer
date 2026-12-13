import '../cello/cello_constants.dart';
import '../cello/fingerboard_mapper.dart';
import 'score_model.dart';

abstract final class StudyNotation {
  // Scientific pitch names, with an optional duration suffix. The default
  // is one quarter, e = eighth, s = sixteenth, h = half, w = whole; a dot
  // lengthens any value by half. R denotes a rest. A short first bar is
  // a pickup and is counted from the end of the notated measure.
  static final _token = RegExp(r'^(?:([A-G])([#b]?)([2-5])|R)([sehw]?)(\.?)$');
  static const _pitch = {
    'C': 0,
    'D': 2,
    'E': 4,
    'F': 5,
    'G': 7,
    'A': 9,
    'B': 11,
  };
  static const _length = {'s': .25, 'e': .5, '': 1.0, 'h': 2.0, 'w': 4.0};

  static MusicalScore score(
    int book,
    String id,
    String title,
    String key,
    double bpm,
    String focus,
    String bars, {
    String? composer,
    String? alias,
    String prefix = 'cp',
    bool cutTime = false,
    int meter = 4,
    Map<int, CelloPosition> positions = const {},
    // One-based (bar, note) including rests. A local fingering takes
    // precedence over the same pitch's usual position in this study.
    Map<(int, int), CelloPosition> notePositions = const {},
  }) {
    final denominator = cutTime
        ? 2
        : meter == 6
        ? 8
        : 4;
    final length = meter * 4 / denominator;
    final measures = <ScoreMeasure>[];
    final remaining = Map.of(notePositions);
    var beat = 0.0;
    int serial = 1;
    final phrases = bars.split('|');
    for (final bar in phrases) {
      final start = beat;
      final number = measures.length + 1;
      final notes = <ScoreNote>[];
      for (final token in bar.trim().split(RegExp(r'\s+'))) {
        final parts = _token.firstMatch(token);
        if (parts == null) {
          throw FormatException('Invalid token in $id, bar $number', token);
        }
        final rest = parts[1] == null;
        final accidental = parts[2];
        final octave = rest ? 0 : int.parse(parts[3]!);
        final midi = rest
            ? 0
            : 12 * (octave + 1) +
                  _pitch[parts[1]]! +
                  switch (accidental) {
                    '#' => 1,
                    'b' => -1,
                    _ => 0,
                  };
        final duration = _length[parts[4]]! * (parts[5] == '.' ? 1.5 : 1.0);
        final address = (number, notes.length + 1);
        final preferred = remaining.remove(address) ?? positions[midi];
        final fingering = preferred == null
            ? null
            : FingerboardMapper.getRecommendedFingering(
                midi,
                preferredPosition: preferred,
              );
        // The general mapper falls back to another position when the
        // requested one is unreachable. Never silently change a lesson.
        if (preferred != null && fingering?.position != preferred) {
          throw FormatException('Unplayable position in $id at $address');
        }
        notes.add(
          ScoreNote(
            id: serial++,
            midi: midi,
            noteName: rest ? 'R' : '${parts[1]}$accidental',
            isRest: rest,
            octave: octave,
            durationBeats: duration,
            startBeat: beat,
            measureNumber: number,
            fingering: fingering,
          ),
        );
        beat += duration;
      }
      final pickup = number == 1 && beat - start < length;
      final closesPickup =
          number == phrases.length &&
          measures.isNotEmpty &&
          measures.first.isPickup &&
          beat - start + measures.first.actualDurationBeats == length;
      if (!pickup && !closesPickup && beat - start != length) {
        throw FormatException('Wrong duration in $id, bar $number', bar);
      }
      measures.add(
        ScoreMeasure(
          number: number,
          notes: notes,
          timeSignatureNumerator: meter,
          timeSignatureDenominator: denominator,
          isPickup: pickup,
        ),
      );
    }
    if (remaining.isNotEmpty) {
      throw FormatException('No note in $id at ${remaining.keys.first}');
    }
    final (stage, stars) = switch (book) {
      1 => ('入门启蒙', 1),
      2 => ('初级进阶', 2),
      3 => ('把位拓展', 3),
      4 || 5 => ('中级跨越', 3),
      6 || 7 => ('换把穿梭', 4),
      _ => ('大师名作', 5),
    };
    return MusicalScore(
      id: '${prefix}_$id',
      title: title,
      composer: composer ?? 'MusicTrainer',
      keySignature: key,
      tempoBpm: bpm,
      stageLevel: stage,
      difficultyStars: stars,
      tags: ['铃木伴学', '第 $book 册', composer == null ? '自编练习' : '独立改编', ?alias],
      teachingFocus: focus,
      measures: measures,
    );
  }
}
