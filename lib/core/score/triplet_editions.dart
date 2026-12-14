import 'score_model.dart';

/// Alternative rhythms for the same two Book 2 arrangements. The study
/// catalogue counts the underlying works once. Saved takes, phrase choices
/// and bookmarks retain the edition ID even after the learner switches back.
enum TripletEdition {
  witch(
    'rep_witch',
    '女巫之舞 · 三连音版',
    '第 7 小节每拍分成三等份。先唱低音 A、升 C、E，再从高音 A 反向回来。两个 A 都对齐拍点。',
    {(7, 1), (7, 2)},
  ),
  gren(
    'rep_gren',
    '两个掷弹兵 · 三连音版',
    '把弱起算作第 1 小节。第 2 小节第 3 拍均分三音，下一拍拉出附点的长短。第 6 小节后两拍连续均分。',
    {(2, 3), (6, 3), (6, 4)},
  );

  const TripletEdition(this.baseId, this.title, this.focus, this.beats);
  final String baseId, title, focus;
  // One-based printed bar and beat, counting the pickup as bar one.
  final Set<(int, int)> beats;
  String get id => '${baseId}_triplets';

  static Iterable<String> choices(Iterable<String> ids) sync* {
    for (final base in ids) {
      yield base;
      for (final edition in values) {
        if (edition.baseId == base) yield edition.id;
      }
    }
  }

  MusicalScore build(MusicalScore source) {
    if (source.id != baseId) throw ArgumentError.value(source.id);
    final remaining = {...beats};
    final bars = <ScoreMeasure>[];
    for (final bar in source.measures) {
      final notes = <ScoreNote>[];
      for (int i = 0; i < bar.notes.length; i++) {
        final n = bar.notes[i];
        final local = n.startBeat - bar.startBeat;
        if (local != local.floor() ||
            !remaining.remove((bar.number, local.toInt() + 1))) {
          notes.add(n.copyForScore());
          continue;
        }
        // Each target beat was simplified to an eighth and two sixteenths.
        // Never retime an adjacent beat if the base arrangement changes.
        for (int j = 0; j < 3; j++) {
          final old = bar.notes[i + j];
          if (old.isRest || old.durationBeats != (j == 0 ? .5 : .25)) {
            throw StateError(
              'Unexpected ${source.id} rhythm in bar ${bar.number}',
            );
          }
          notes.add(
            ScoreNote(
              id: old.id,
              midi: old.midi,
              noteName: old.noteName,
              octave: old.octave,
              measureNumber: old.measureNumber,
              startBeat: n.startBeat + j / 3,
              durationBeats: 1 / 3,
              tripletIndex: j,
              clef: old.clef,
              accidental: old.accidental,
              fingering: old.recommendedFingering,
              expression: old.expression,
            ),
          );
        }
        i += 2;
      }
      bars.add(
        ScoreMeasure(
          number: bar.number,
          timeSignatureNumerator: bar.timeSignatureNumerator,
          timeSignatureDenominator: bar.timeSignatureDenominator,
          isPickup: bar.isPickup,
          clef: bar.clef,
          notes: notes,
        ),
      );
    }
    if (remaining.isNotEmpty) {
      throw StateError('Missing ${source.id} beats $remaining');
    }
    return MusicalScore(
      id: id,
      title: title,
      composer: source.composer,
      keySignature: source.keySignature,
      tempoBpm: source.tempoBpm,
      stageLevel: source.stageLevel,
      difficultyStars: source.difficultyStars,
      tags: [...source.tags, '三连音版'],
      teachingFocus: focus,
      measures: bars,
    );
  }
}
