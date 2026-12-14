import 'score_model.dart';

part 'studio_phrases.dart';

/// A suggested stroke in this app's practice edition. Carry connects
/// this note to the preceding one without reversing the direction.
enum BowMark { down, up, carry, rest }

class PracticePhrase {
  final int number, start, end, firstBar, lastBar;
  final String cue;
  final (int, int)? connection;
  const PracticePhrase(
    this.number,
    this.start,
    this.end,
    this.firstBar,
    this.lastBar,
    this.cue, {
    this.connection,
  });
  String reviewKey(String scoreId) => 'check/$scoreId/$start/$end';
  String get bars =>
      firstBar == lastBar ? '第 $firstBar 小节' : '第 $firstBar–$lastBar 小节';
}

/// These are edition-specific exercises, not inferred bowings for user imports.
/// One plan drives both the drawing and the articulation of the demo audio.
class PhrasePlan {
  final List<PracticePhrase> phrases;
  final List<BowMark> marks;
  const PhrasePlan._(this.phrases, this.marks);

  // Only call for an identified built-in studio lesson. No inferred bow
  // marks on these scores, which carry their own written articulations.
  factory PhrasePlan.forStudio(MusicalScore score) => _studioPhrases(score);

  /// Same movement cue in both the lesson and the post-practice report.
  static String connectionTip(MusicalScore score, int first, int last) =>
      _connection(score, first, last).$3;

  static PhrasePlan? forScore(MusicalScore score) {
    final lesson = _lessons[score.id];
    if (lesson == null ||
        score.measures.isEmpty ||
        lesson.$2.last.$1 != score.measures.length) {
      return null;
    }
    final measures = score.measures, notes = score.allNotes;
    final pickup = measures.first.isPickup
        ? measures.first.actualDurationBeats
        : 0.0;
    final sections = <PracticePhrase>[];
    int start = 0, visited = 0, boundary = 0;
    for (final (bar, cue) in lesson.$2) {
      final last = measures[bar - 1];
      while (visited < bar) {
        boundary += measures[visited++].notes.length;
      }
      int end = boundary - 1;
      final leadIn = _innerPickups[(score.id, bar)] ?? pickup;
      if (bar < measures.length && leadIn > 0) {
        // Take the next anacrusis back across the printed bar line.
        final cut = last.startBeat + last.actualDurationBeats - leadIn;
        final index = last.notes.indexWhere(
          (n) => (n.startBeat - cut).abs() < 1e-7,
        );
        if (index > 0 && last.notes.skip(index).any((n) => !n.isRest)) {
          end = boundary - last.notes.length + index - 1;
        }
      }
      if (end < start || end >= notes.length) return null;
      sections.add(
        PracticePhrase(
          sections.length + 1,
          start,
          end,
          notes[start].measureNumber,
          notes[end].measureNumber,
          cue,
        ),
      );
      start = end + 1;
    }
    if (start != notes.length) return null;
    final marks = <BowMark>[];
    var direction = pickup > 0 ? BowMark.up : BowMark.down;
    final starts = sections.map((s) => s.start).toSet();
    final bowings = _barBowings[score.id];
    for (final m in measures) {
      final attacks = bowings?[m.number];
      for (final (index, n) in m.notes.indexed) {
        final i = marks.length;
        if (n.isRest) {
          marks.add(BowMark.rest);
          continue;
        }
        if (starts.contains(i) && i > 0 && notes[i - 1].isRest) {
          direction = pickup > 0 || n.startBeat > m.startBeat
              ? BowMark.up
              : BowMark.down;
        }
        final carry =
            i > 0 &&
            !starts.contains(i) &&
            _join(lesson.$1, m, notes[i - 1], n, attacks?.contains(index + 1));
        if (carry) {
          marks.add(BowMark.carry);
        } else {
          marks.add(direction);
          direction = direction == BowMark.down ? BowMark.up : BowMark.down;
        }
      }
    }
    return PhrasePlan._(List.unmodifiable(sections), List.unmodifiable(marks));
  }

  static bool _join(
    _Stroke style,
    ScoreMeasure m,
    ScoreNote a,
    ScoreNote b,
    bool? startsBow,
  ) {
    if (style == _Stroke.separate ||
        a.measureNumber != b.measureNumber ||
        a.isRest ||
        a.midi == b.midi ||
        (a.startBeat + a.durationBeats - b.startBeat).abs() > 1e-7) {
      return false;
    }
    if (startsBow != null) return !startsBow;
    final size = switch (style) {
      _Stroke.compound => 1.5,
      _Stroke.longPairs => 2.0,
      _ => 1.0,
    };
    final start = a.startBeat - m.startBeat + m.pickupOffset;
    final beatEnd = ((start / size).floor() + 1) * size;
    // Permit only complete groups inside a pulse. A held note may not
    // accidentally absorb the following beat or a repeated pitch.
    return start + a.durationBeats + b.durationBeats <= beatEnd + 1e-7;
  }

  PracticePhrase? match(int start, int end) =>
      phrases.where((p) => p.start == start && p.end == end).firstOrNull;
  PracticePhrase containing(int index) =>
      phrases.firstWhere((p) => p.start <= index && p.end >= index);

  /// When practising from the middle of a slur, restore its direction.
  List<BowMark> startingAt(int first) {
    if (marks.isEmpty || marks[first] != BowMark.carry) return marks;
    var i = first;
    while (i > 0 && marks[i] == BowMark.carry) {
      i--;
    }
    return List.unmodifiable([...marks]..[first] = marks[i]);
  }
}

enum _Stroke { separate, pairs, longPairs, compound }

// A piece can start on the beat but have a later pickup. Count back in
// quarter notes from the end of the indicated bar, just for this phrase.
const _innerPickups = {('cp_skip', 4): .5, ('study_1007a', 16): 1.5};

// In these bars only, give each new stroke's one-based note number.
// Split leaps that skip a string, or free the left hand to change position.
// Mandatory breaks at rests, repeated pitches and phrase boundaries still win.
const _barBowings = <String, Map<int, Set<int>>>{
  'cp_bounce': {
    3: {1, 2, 3, 4}, // B–D across strings; both pickups now start up-bow
    7: {1, 3}, // two bows on D leave the last C a down-bow
  },
  'cp_sonata': {
    3: {1, 3, 4, 5, 6, 7}, // C–E and D–B around the shift on A
    4: {1, 3}, // E–D together, then two beats on G before the descent
  },
  'study_1007a': {
    3: {1, 3, 5, 6},
    12: {1, 2, 3, 5}, // low A to high D
    14: {1, 3, 4, 5}, // open G to open A
    15: {1, 3, 5, 6},
    16: {1, 2}, // after low E, one up-bow for the three-note pickup
    22: {1, 3, 5, 6},
    23: {1, 2, 3, 5, 6},
  },
  'study_1007b': {
    8: {1, 2, 3}, // low D to G, then a sustained F sharp
    14: {1, 2, 3, 5, 6},
    15: {1, 2, 3, 4, 5},
    17: {1, 3, 4, 5},
    18: {1, 3, 4, 5},
    23: {1, 2, 3, 5}, // G string to A, skipping D
  },
  'cp_minor': {
    2: {1, 3}, // the slow opening changes bow every two beats
    6: {1, 3, 5, 7, 8}, // release B before moving to high E
    7: {1, 2, 3, 5, 7}, // return to B on a fresh bow
  },
  'study_rondo': {
    7: {1}, // one long stroke for the ascent
    8: {1, 2, 3}, // three separate strokes turn back to the down-bow theme
  },
  'the_swan_theme': {
    // The two-beat and one-beat notes share a three-beat up-bow.
    2: {1},
    4: {1},
    6: {1},
  },
  'study_return': {
    // Separate the four jumps; move the first finger between strokes.
    1: {1, 2, 3, 4},
    3: {1, 2, 3, 4},
  },
  'study_1009a': {
    // Leave the last pair of each four-bar group on an up-bow.
    7: {1, 2, 3, 4, 5, 7}, // separate C4 and C3, skipping D
    16: {1, 2, 3, 4, 5, 6}, // low C to high E
    20: {1, 3, 5, 6, 7, 8}, // use open D for the shift up to F
    24: {1, 3, 4, 5, 7, 8}, // low G to high C
    27: {1, 3, 4, 5, 6, 7}, // separate the octave F3–F2
  },
  'study_1009b': {
    4: {1, 2, 3, 4, 5, 7}, // change bow on the shifts to and from G
    19: {1, 3, 4, 5}, // release G before leaving third position
  },
  'study_accent': {
    // Both quarter notes of each half-bar pickup share one up-bow.
    1: {1},
    3: {1, 4},
    5: {1, 2},
  },
  'study_sonata_g': {
    // The repeated motif changes from two long strokes to eight short ones.
    5: {1, 2, 3, 4, 5, 6, 7, 8},
    6: {1, 2, 3, 4, 5, 6, 7, 8},
    7: {1, 2, 3, 4, 5, 6, 7, 8},
  },
  'cp_drive': {
    // Both statements end with E–C on A and D in fourth position.
    2: {1, 3, 5, 7},
    5: {1, 3, 5, 7},
  },
  'cp_c_concerto': {
    4: {1, 2, 3, 5}, // open G and D separately, long D up before the climb
  },
  'cp_c_cantabile': {
    7: {1, 2}, // leave the octave frame between D and C
  },
  'study_finale': {
    3: {1, 3, 5, 7}, // change between fourth and fifth on a new bow
    5: {1, 3, 5, 6, 7, 8}, // separate low F from the returning D
    6: {1, 3, 5, 7},
    7: {1, 2, 3, 4}, // four even, separate eighths in first position
  },
  'cp_bb_concerto': {
    6: {1, 2, 3, 5, 7, 8}, // separate C and E flat around the octave frame
    7: {1, 3, 5, 6, 7, 8},
  },
  'study_adagio': {
    7: {1, 2}, // return to D for the A flat–B flat slur
  },
  'cp_bb_rondo': {
    // Shift from C to E flat on D, avoiding a leap up the A string.
    2: {1, 2, 3},
    10: {1, 2, 3},
  },
};

// Each number is the last printed measure touched by the phrase. A weak
// pickup may therefore share its printed measure with the preceding phrase.
const _lessons = <String, (_Stroke, List<(int, String)>)>{
  'rep_witch': (
    _Stroke.separate,
    [(4, '升 F 轻起，短休止也要数准'), (8, '听清低音 A 到高音 A 的八度')],
  ),
  'rep_witch_triplets': (
    _Stroke.separate,
    [(4, '轻起升 F，默数每个十六分休止'), (8, '第 7 小节两拍各奏三音，低音 A 和高音 A 对齐拍点')],
  ),
  'rep_bour': (
    _Stroke.pairs,
    [(5, '弱起 D 上弓，再用下弓奏出强拍 D'), (9, '弱起 A 接 B，升 C 轻轻连到 D')],
  ),
  'rep_march': (
    _Stroke.separate,
    [
      (4, '从 B 到 A，两短一长走稳'),
      (8, '高音 C 接 A，收弓后默数休止'),
      (12, '从 B 起，两组下行长音互相呼应'),
      (16, '让最后的 D 空弦充分共鸣'),
    ],
  ),
  'rep_rig': (
    _Stroke.separate,
    [
      (4, '两次 C 分弓，长 G 留足三拍'),
      (8, '重复开头，把低音 C 拉满四拍'),
      (12, '两短一长，换到低音 G 不加重'),
      (16, '重复短弓，从 A 逐级回到 C'),
    ],
  ),
  'rep_841': (
    _Stroke.pairs,
    [(4, '三个 G 分弓，听清第三小节装饰性的短音'), (8, '三次 A 后下行，最后的 C 拉三拍')],
  ),
  'rep_822': (
    _Stroke.pairs,
    [
      (4, '三个 D 分弓，再把 A 和 B 连起来'),
      (8, '两次下行，低音 G 收稳'),
      (12, '听准升 C，保持第二拍的两音连弓'),
      (16, '两次从高音区落下，末尾 D 数三拍'),
      (20, '对照开头，第二拍加上 C 和 B'),
      (24, '听熟悉的下行，最后一弓慢慢收'),
    ],
  ),
  'rep_hunt': (
    _Stroke.separate,
    [(5, '弱起 A 轻带，四个短音拉四小弓'), (9, '再唱一遍，升 C 到 B 后落在 A')],
  ),
  'rep_808': (
    _Stroke.pairs,
    [
      (5, '半小节弱起，短音两颗一弓'),
      (9, '高八度起句，听见反复的 D'),
      (13, '从 A 起，短音均匀下行回 D'),
      (17, '接回弱起，跨弦时弓压要轻'),
    ],
  ),
  'rep_gren': (
    _Stroke.separate,
    [(5, '弱起 E 带到 A，休止时继续数拍'), (9, '同样的开头，拉出附点的长短')],
  ),
  'rep_gren_triplets': (
    _Stroke.separate,
    [(5, '第 2 小节三个 C 均分一拍，再接附点与短音'), (9, '第 6 小节三个 C、三个 B 各占一拍，两组短弓等长')],
  ),
  'rep_gav': (
    _Stroke.separate,
    [(4, '短弓均分，两个 D 相隔八度'), (8, '先回到主题，收尾听 A 的高低呼应')],
  ),
  'open_strings_warmup': (
    _Stroke.separate,
    [(4, '从 C 到 A，每弦四拍，第四拍留一点弓'), (7, '每弦两拍往回走，低音 C 换弓再拉四拍')],
  ),
  'twinkle_little_star': (
    _Stroke.separate,
    [
      (2, '两次 D、两次 A，分弓换弦'),
      (4, '四指 G 逐级回到 D'),
      (8, '同一句重复两遍，数足长音'),
      (12, '回到开头，末音拉满两拍'),
    ],
  ),
  'cp_star': (
    _Stroke.separate,
    [
      (4, '附点的长短分成三格和一格'),
      (6, '每拍两弓，再拉一拍'),
      (8, '先拉一拍，再分成两弓'),
      (12, '对照两种节奏，把主题接回去'),
    ],
  ),
  'french_folk_song': (
    _Stroke.separate,
    [(4, '空弦 A 接四指 G，第一拍落稳'), (8, '从升 F 起，下行到低音 B'), (12, '每小节第一拍带出三拍')],
  ),
  'cp_row': (
    _Stroke.separate,
    [
      (4, '听 A 到升 F、G 到 E 两个问句'),
      (8, '重复音轻换弓，在休止处换气'),
      (12, '四次 E、四次升 F，短弓等长'),
      (16, '回到前句，末音 D 拉足四拍'),
    ],
  ),
  'cp_wind': (
    _Stroke.separate,
    [
      (2, '上行后，空弦 A 分四弓'),
      (4, '两根弦的四指跳进，末尾停一拍'),
      (6, '重复跳进，长 A 后再起一弓'),
      (10, '四颗短音一组，保持均匀'),
    ],
  ),
  'cp_rhody': (
    _Stroke.separate,
    [(4, '每个长音拉满，末尾留一拍'), (8, '同音换弓，两次空弦 A 后回到 D')],
  ),
  'cp_children': (
    _Stroke.separate,
    [
      (5, '弱起 D 上弓，第一拍落下弓'),
      (9, '再唱同一句，休止半拍'),
      (13, '弱起 B 接 A，换音不赶拍'),
      (17, '弱起 E 后走向低音 G'),
    ],
  ),
  'cp_may': (
    _Stroke.separate,
    [(4, '附点后轻带升 F，第三拍落到 A'), (8, '先分弓，再保持附点的长短'), (12, '复现开头，用两个长音收尾')],
  ),
  'cp_pulse': (_Stroke.separate, [(4, '每音后停弓，休止时默数'), (8, '停顿缩到半拍，右手及时收住')]),
  'cp_run_d': (
    _Stroke.separate,
    [(4, '一拍两弓，D 弦过渡到空弦 A'), (8, '高音 D 接升 C，换指不加速')],
  ),
  'cp_run_g': (
    _Stroke.separate,
    [(4, '先从 C 回到 B，再换到 D 空弦'), (8, '高低音来回，保持八分音符等长')],
  ),
  'cp_ago': (
    _Stroke.pairs,
    [
      (4, '每拍内的两个短音连起来'),
      (8, '重复开头，末尾保留一拍安静'),
      (12, '两次低音 A 要分别起弓'),
      (16, '回到主题，长 D 余弓留足'),
    ],
  ),
  'cp_steps': (_Stroke.separate, [(4, '先重后轻，第三拍后停弓'), (8, '高八度起步，保持三拍律动')]),
  'cp_song': (_Stroke.longPairs, [(4, '前两音同弓，长音换向'), (8, '上行后回落，给长 D 留出弓段')]),
  'study_rig': (
    _Stroke.separate,
    [(4, '两短一长，第三个音拉满一拍'), (8, '从 A 向下，再回到空弦 D')],
  ),
  'cp_reach': (_Stroke.separate, [(4, 'D 弦一指与四指交替'), (8, '在 A 弦重复，再回到空弦 D')]),
  'cp_farmer': (_Stroke.pairs, [(5, '弱起 G 引向 C，附点不抢拍'), (9, '再次弱起，句尾留一拍')]),
  'study_cadence': (
    _Stroke.separate,
    [(4, '每小节第一拍有重心，低音 G 拉三拍'), (8, '唱出上行，末尾落回 C')],
  ),
  'study_116': (_Stroke.pairs, [(4, '每拍两音同弓，跳回低音 C'), (8, '同音分弓，短音结对后收句')]),
  'cp_ago_g': (
    _Stroke.pairs,
    [(4, '从低音 G 起，成对短音连弓'), (8, '把前句移高八度，保持呼吸'), (12, '重复 G 换弓，落回低音区')],
  ),
  'cp_spring': (
    _Stroke.compound,
    [(5, '弱起后每三颗八分音符为一组'), (9, '带上弱起，唱到最后一个长音 C')],
  ),
  'study_gentle': (_Stroke.pairs, [(4, '第二拍两颗短音连成一弓'), (8, '落在第一拍，向高音 G 走')]),
  'study_114': (
    _Stroke.pairs,
    [
      (4, '先跳下再逐级上行，第二拍连弓'),
      (8, '相邻小节下行，在 D 上停三拍'),
      (12, '再现开头，高低两个 C 转换'),
      (16, '对照上次的 D，这次停在 C'),
      (20, '先找高音 E，再逐组下行'),
      (24, '六颗短音分三弓，落到 G'),
      (28, '保持三拍，让第二拍轻一点'),
      (32, '从低音 G 上行，长 C 收句'),
    ],
  ),
  'cp_victory': (_Stroke.pairs, [(4, '长音沉稳，短音两颗同弓'), (8, '重复 D 换向，低音 G 拉足四拍')]),
  'study_hunt': (
    _Stroke.separate,
    [(4, '从 D 分解到 A，第二次轻答'), (8, '反向吹响号角，最后回到 D')],
  ),
  'study_drone': (_Stroke.pairs, [(4, '每小节回到低音 G，短音两颗同弓'), (8, '低音作支点，换弦时放松')]),
  'cp_march': (_Stroke.separate, [(4, '长短三比一，稳住前四小节'), (8, '从低音 A 出发，末拍留白')]),
  'study_flight': (
    _Stroke.separate,
    [(4, '小幅度换弦，先听两端的音'), (8, '先跳进，再顺阶落到低音 A')],
  ),
  'cp_moon': (
    _Stroke.longPairs,
    [
      (4, '同音换弓，短句在 E 上停住'),
      (8, '同样的开头，结尾走到 A'),
      (12, '从高音 C 起，下行时放慢弓速'),
      (16, '对照第二句，长 A 保持四拍'),
    ],
  ),
  'study_stride': (
    _Stroke.separate,
    [(4, '附点后短音轻，降 B 要听准'), (8, '大跳后缩小弓幅，升 C 回 D')],
  ),
  'study_pairs': (
    _Stroke.separate,
    [(4, '每拍两次分弓，换弓不加重'), (8, '上行再回落，最后的 G 拉两拍')],
  ),
  'cp_bounce': (
    _Stroke.pairs,
    [(5, '上弓连空弦 G、三指 B，下弓落在四指 C'), (9, '第 5 小节末上弓连 D、E，下弓落在二指 F')],
  ),
  'cp_lullaby': (
    _Stroke.pairs,
    [
      (2, 'G 弦二把，四、二、一、二指一弓拉完'),
      (4, '重复 E 分弓，四个短音连到同一弓里'),
      (6, '两个 D 分弓，F 和 E 连弓回到空弦 D'),
      (8, '短音 D、E、F、D 一弓，长 C 数两拍'),
    ],
  ),
  'study_lift': (
    _Stroke.longPairs,
    [
      (3, 'D、E 上弓连起，四指 G 落下弓'),
      (5, 'G 弦三指 B 连四指 C，再落到空弦 D'),
      (8, '借空弦 A 移到二把，下一次 A 用四指'),
    ],
  ),
  'study_trip': (
    _Stroke.pairs,
    [(4, '第 3 小节三把连 A、G，换弓回一把'), (8, '高音 C 连 B，再听第 6 小节三把的 A')],
  ),
  'cp_shift': (
    _Stroke.separate,
    [
      (2, 'D 弦一指从 E 移到升 F，再上半音到 G'),
      (4, '一拍一弓，回一把 E 后松指听空弦 D'),
      (6, '换到 A 弦，一指从 B 经升 C 到 D 再回'),
      (8, '四短弓后，一指 B 和空弦 A 各留两拍'),
    ],
  ),
  'cp_skip': (
    _Stroke.separate,
    [(4, '空弦 G、D 分弓，末尾停半拍'), (8, '上弓带出短 D，下弓落在四指 G')],
  ),
  'study_little': (
    _Stroke.pairs,
    [(4, '第 3 小节四指 C 连空弦 D，长 D 数三拍'), (8, '第 7 小节一指 G 回一指 E，末音换四指 G')],
  ),
  'study_round': (
    _Stroke.pairs,
    [(4, '半把一指降 A，换弦后三指 F 接一指降 E'), (8, '半把连降 E、F，回一把四指 G 再伸到降 A')],
  ),
  'study_115': (
    _Stroke.pairs,
    [
      (4, '二把三指降 E，二指从 D 回一把 C'),
      (8, '听降 A 与降 B 的全音，空弦 D 留三拍'),
      (12, '再用二指从 D 回到 C，两个 G 分弓'),
      (16, '先找半把一指降 B，收在低八度的降 E'),
      (20, '第 19 小节伸四指够降 E，短音两颗一弓'),
      (24, '六个上行短音分三弓，落到一指降 E'),
      (28, '低音 C 不变，比较 G 和降 A 的距离'),
      (32, '末句从空弦 G 起，第 31 小节三音一弓'),
    ],
  ),
  'study_smile': (
    _Stroke.separate,
    [(4, '长短分弓，第四格才拉一指 A'), (8, 'D 弦四、三、一指依次松开，空弦 D 轻带')],
  ),
  'study_old': (
    _Stroke.longPairs,
    [(4, '长 E 用足两拍，换到 G 弦连一指 A、四指 C'), (8, '三把 A 连 G，一指回到 E，半把升 G 引向 A')],
  ),
  'study_duet': (
    _Stroke.pairs,
    [(4, '空弦 G 问，四指 G 高八度回应，短音两颗一弓'), (8, '借空弦 A 移到二把，二、一、二指收尾')],
  ),
  'cp_sonata': (
    _Stroke.pairs,
    [
      (2, '两小节都在第二拍连弓，先连 E、G，再连 F、空弦 A'),
      (4, '高音 C 后换弓，A 弦三把用三、一指拉 E、D'),
      (6, '从高音 C 连到 G，再连 E、低音 C，听清八度'),
      (8, '四个短音分两弓，下弓拉 C 三拍后休止一拍'),
    ],
  ),
  'cp_answer': (
    _Stroke.longPairs,
    [(4, '下弓连空弦 G 和三指 B，第二小节听三指升 F'), (8, '同样的弓向，改用二指拉降 B 和 F，长 G 数三拍')],
  ),
  'study_1007a': (
    _Stroke.pairs,
    [
      (4, '空弦 G、D 下弓连起，第三拍一弓拉 A、B、C'),
      (8, '第 7 小节升 F、G、A 一弓，下一小节三根弦各一弓'),
      (12, '第 11 小节二把连升 G、A，低音 A 跳高音 D 换弓'),
      (16, '半把连升 D、升 F，第 14 小节空弦 G 和 A 分弓'),
      (20, '低音 E 后上弓连 E、D、C，下弓落在三指 B'),
      (24, '第 22 小节换弓上三把，三指 E 回一指 D，长 G 数三拍'),
    ],
  ),
  'study_1007b': (
    _Stroke.pairs,
    [
      (4, '半把一指降 B 连空弦 A，换到 D 弦用一指拉降 E'),
      (8, '再唱开头，第 8 小节低音 D 和 G 分弓，升 F 留两拍'),
      (12, '二把三指降 E 连二指 D，回半把连三指 C、一指降 B'),
      (16, '第 15 小节降 E、D 分弓，回半把从降 B 接三指 F'),
      (20, '第 17 小节换弓到二把三指降 A，二指 G 连回一把 F'),
      (24, '第 23 小节低音 C 和高音降 B 分弓，末音空弦 G 拉三拍'),
    ],
  ),
  'study_lament': (
    _Stroke.longPairs,
    [(4, '两拍的 G 接一拍 F，第三小节附点 C 连降 B'), (8, '第 7 小节留在 G 弦二把，四、二指连弓，换弓再按四指')],
  ),
  'cp_minor': (
    _Stroke.pairs,
    [
      (2, '每两拍换弓，第二小节连 C、B，再连空弦 A、四指 G'),
      (4, 'D 弦半把四指升 F、一指升 D，二指 E 拉三拍再停一拍'),
      (6, '每拍两个短音，第 6 小节末从一指 B 换弓到三把三指 E'),
      (8, '上弓拉高音升 D，换弓回一把 B。末尾半把一指升 D 接二指 E'),
    ],
  ),
  'cp_line': (
    _Stroke.longPairs,
    [
      (4, 'D 弦三把连 G、A，下一弓连降 B、A。高音 D 两拍，C 三拍'),
      (8, '第 7 小节 D 弦三把一、四指连弓，再连三、一指。回一把拉足四拍 F'),
    ],
  ),
  'study_rondo': (
    _Stroke.pairs,
    [
      (2, '主题从空弦 D 下弓起，借空弦 A 移到 D 弦二把二指 G'),
      (4, '第一段插句在 G 弦二把连一指 B、四指 D，末音空弦 A 拉一拍'),
      (6, '主题第一次回来，二把一指升 F 连四指 A，再换弓到二指 G'),
      (8, '第二段插句用一弓上行 E、升 F、G、A，接三弓 B、G、高音 D'),
      (10, '从高音 D 回到低八度的空弦 D，重现主题，末音 G 留一拍'),
    ],
  ),
  'the_swan_theme': (
    _Stroke.pairs,
    [
      (3, '上弓连 B、D，四指从 D 移到四把高音 G，下弓拉三拍'),
      (5, '四把三指升 F 连一指 E，换弓回一把四指 D'),
      (8, '上弓连 C、B，空弦 A 和四指 G 各用一弓拉三拍'),
    ],
  ),
  'study_sequence': (
    _Stroke.pairs,
    [
      (1, '每拍四音一弓，先听空弦 D 和一指 E 两个起音'),
      (2, '下弓从升 F 起，上弓从 G 起。每拍第二音转到 A 弦并留到拍末'),
      (4, '上弓连三、四、三、一指，下弓让空弦 D 响足两拍'),
    ],
  ),
  'cp_six': (
    _Stroke.compound,
    [
      (2, '下弓三音上行，上弓从高音 D 回落，两个大拍等长'),
      (4, 'D 弦一指从 E 移到 G，四指降 B。长 F 和 A 各数三下'),
      (6, 'A 弦三把一、三、四指上行，换上弓到二把四、二、一指'),
      (8, '上弓连 G、E、升 C，G 弦伸四指按升 C，空弦 D 数六下'),
    ],
  ),
  'study_return': (
    _Stroke.pairs,
    [
      (2, '四次分弓，空弦 D 和高音 D 相隔八度，两个空弦 A 等长'),
      (4, '在 A 弦用一指从 B 移到四把 E，再回到原来的 B'),
      (6, '连升 F、升 C，下一弓用四指 D 接空弦 A'),
      (8, '下弓连 E、G，上弓连升 C、E，最后的空弦 D 数两拍'),
    ],
  ),
  'cp_echo': (
    _Stroke.pairs,
    [
      (2, '空弦 G 问，高八度 G 答。三把四指降 B 换弦连一指 D'),
      (4, '先听低音 A，再听空弦 A。两次 D、C 都用四、二指连弓'),
      (6, '高音 D 先问，低八度 D 再答。两次开头各四音分两弓'),
      (8, '二把一指升 F 连四指 A，末尾高、低两个 G 各拉两拍'),
    ],
  ),
  'study_1009a': (
    _Stroke.pairs,
    [
      (5, '上弓连 E、F，四指 G 落下弓。第 2 小节末两个 C 相隔八度，分弓拉'),
      (9, '从高音 C 连到 B，第 7 小节反过来从高音 C 跳到低音 C'),
      (13, '上弓连 B、C，落在 D。第 11 小节四指从 D 移到二把 E'),
      (17, '第 16 小节低音 C 和高音 E 分弓，二把连四指 A、三指升 G'),
      (21, '借第 20 小节空弦 D 移到三把，四指 F、三指 E 各一弓'),
      (25, '第 24 小节两个低音 G 都单独起弓，先跳向 G，再跳向 C'),
      (29, '第 27 小节高低两个 F 分弓，最后的 C 拉满三个四分音符'),
    ],
  ),
  'study_1009b': (
    _Stroke.pairs,
    [
      (5, '上弓连 C、D，二把三指降 E 落下弓。二指从 D 退回一把 C'),
      (9, '第 6 小节在 D 弦三把用四、二、一指拉降 B、降 A、G'),
      (13, '长降 E 后重新上弓连降 E、F。第 12 小节前四音留在 D 弦三把'),
      (17, '上弓连 D、C，下弓回 D。第 16 小节末二把二指 G 连一指升 F'),
      (21, '从三把一指 G 起，连二指降 A。第 19、20 小节的两个 D 换弓'),
      (25, '半把一指降 E 连空弦 D。第 23 小节从空弦 G 上行，末小节四指 C'),
    ],
  ),
  'cp_dance': (
    _Stroke.pairs,
    [
      (5, '上弓连空弦 G、三指 B，下弓落到四指 C。长 C 后休止一拍'),
      (9, '上弓连 E、G，换弦下弓连高音 C、D。四指从 D 移到二把 E'),
    ],
  ),
  'study_accent': (
    _Stroke.pairs,
    [
      (3, '上弓连空弦 A、三指升 F，下弓落到空弦 D，第二拍连 A、B'),
      (5, '上弓从升 F 连到 G，下弓落到空弦 A。末音 G 留两拍'),
      (8, '上弓连升 F、空弦 A。四指 D 后移到四把，一、三指连 E、升 F'),
    ],
  ),
  'cp_sway': (
    _Stroke.compound,
    [
      (2, '下弓连 G、A、降 B，分三格、一格、两格。上弓 D 四格、C 两格'),
      (4, '半把一指降 E 连三指 F，转到四指 G。空弦 A 和 D 各数三下'),
      (6, 'A 弦三把下弓连一、二、四指，上弓连二、一指，换弓回半把'),
      (8, 'D 弦二把连四、二、一指，空弦 D 起上弓，二指 G 拉满两大拍'),
    ],
  ),
  'study_sonata_g': (
    _Stroke.longPairs,
    [
      (2, '下弓连空弦 G 和三指 B，上弓到 D 弦，两拍一弓'),
      (4, 'G 弦二把用一、四指连 B、D。下一小节 G 和空弦 D 各留两拍'),
      (6, '把开头的四音缩到两拍。八次分弓，第三拍落在 B，下一小节落在 C'),
      (8, '第七小节先在二把上行，转到 A 弦一把。末音回到 D 弦一把四指 G'),
    ],
  ),
  'cp_drive': (
    _Stroke.pairs,
    [
      (2, '第一小节一拍一弓，第二小节每拍分成两弓。最后连 A 弦 E、D 弦 C'),
      (4, '都留在 D 弦拇指把位。拇、一、二、拇一弓，再连一、二、三、一'),
      (6, '再从 B 起，四组短音仍是两音一弓。下一小节从高音 D 向下走'),
      (8, '第二拍留在 D 弦二把，四、二、一、四指连 A、G、升 F、A'),
    ],
  ),
  'cp_elegy': (
    _Stroke.longPairs,
    [
      (2, '下弓 C 拉两拍，上弓连空弦 G、四指 C。降 E 数三格，D 数一格'),
      (4, '半把一指降 A 连空弦 G，再连 F、G。空弦 C 唱三拍，休止一拍'),
      (6, '高八度回应。第六小节三把二、一指连降 E、D，回半把连 C、降 B'),
      (8, 'D 弦三把连二指降 A、一指 G。空弦 D 接三指 B，四指 C 拉四拍'),
    ],
  ),
  'study_spark': (
    _Stroke.separate,
    [
      (2, '一宽四短，逐音换向。第二小节三把四指降 B 跳到 A 弦三指 E 再回来'),
      (4, '空弦 A 后移到四把，四、二、四指在两弦拉 C、F、C。长 G 留两拍'),
      (6, 'A 弦三把一、四、三、一指拉 D、F、E、D，最后半拍回一把 C'),
      (8, '用四指从 G 起。四个短弓上行 E、F、G、A，下弓回到空弦 D 三拍'),
    ],
  ),
  'cp_c_concerto': (
    _Stroke.pairs,
    [
      (2, '下弓连两根空弦 C、G，再连 C、E。第三拍 G 和第四拍高音 C 各一弓'),
      (4, '上行和回程都是两音一弓。第四小节空弦 G、D 分弓，高音 D 上弓两拍'),
      (6, '四把连 C、E，换到拇指把位，D 弦三指 G 连 A 弦二指 C 再回来'),
      (8, '三把三、一指连 E、D，再回一把连 C、B。最后两个 C 相隔八度，各两拍'),
    ],
  ),
  'cp_c_cantabile': (
    _Stroke.longPairs,
    [
      (2, 'A 弦四把二、四指分弓。拇指 A 连 D 弦三指 G，第三拍二指 F'),
      (4, 'D 弦拇指把位连一指 E、三指 G，换弓退到四把四指 C，再回一把'),
      (6, '拇指 A 留两拍，一指降 B 一拍。换到 D 弦三指 G、二指 F 连弓'),
      (8, 'D 弦拇指 D 单拉一拍，回一把连 C、G，二指 F 保持三拍'),
    ],
  ),
  'study_finale': (
    _Stroke.pairs,
    [
      (2, '每拍一弓。第一组依次拉 G、D、A、D 弦，第二小节从空弦 D 开始'),
      (4, '每两音换弓。第二拍五把四指 G 连一指 B，再回四把连 E、B'),
      (6, '五把先连 G、D，再连高音 G、D。低音 F 单独起弓，第六小节留在四把'),
      (8, '四个八分音符都分弓，第四音回到 G，下弓用四指拉低音 C 两拍'),
    ],
  ),
  'cp_bb_concerto': (
    _Stroke.pairs,
    [
      (2, '每拍换弓，先跳降 B 的八度，再跳降 E 的八度。听两个高音落在第二拍'),
      (4, '空弦 D 跳到高八度 D。下一小节三把四指降 B 拉两拍，回一把二指 F'),
      (6, '三把四、一指连降 B、D。换到拇指把位，D 弦二指 F 连 A 弦一指降 B'),
      (8, '先连三把 D、F，再连高音降 B、F。末尾高低两个降 B 各拉两拍'),
    ],
  ),
  'study_adagio': (
    _Stroke.longPairs,
    [
      (2, 'D 弦一指降 E 移到三把 G，换到 A 弦半把连一指降 B、三指 C'),
      (4, '同在三把。A 弦二指降 E 拉两拍，D 弦四指降 B 接一指 G 三拍'),
      (6, '二指降 A 后移到四把四指 C。三把连 F、降 E，第三拍一指 D'),
      (8, '半把三指 C 后换弓，三把连降 A、降 B，回到开头的半把一指降 E'),
    ],
  ),
  'cp_bb_rondo': (
    _Stroke.pairs,
    [
      (2, '三把下弓连降 B、D，上弓连 F、D。第二小节最后两音在 D 弦拇指把位'),
      (4, '上弓从 D 向下找降 B，下弓连 C、空弦 A。上弓落到降 B 后空一拍'),
      (6, '插句从 D 弦 G、A 起步。A 弦半把一、三指连降 B、C，下一小节倒着走'),
      (8, '三把一指跨弦连 G、D。换到拇指把位连升 F、D，再分弓拉 G、F'),
      (10, '高音 F 上弓后直接回三把，和开头一样下弓连降 B、D，不添休止'),
      (12, '第二个音改向上到 F，下一弓连 C、空弦 A，半把一指降 B 留两拍'),
    ],
  ),
};
