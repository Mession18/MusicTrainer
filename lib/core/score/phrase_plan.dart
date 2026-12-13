import 'score_model.dart';

/// A suggested stroke in this app's practice edition. Carry connects
/// this note to the preceding one without reversing the direction.
enum BowMark { down, up, carry, rest }

class PracticePhrase {
  final int number, start, end, firstBar, lastBar;
  final String cue;
  const PracticePhrase(
    this.number,
    this.start,
    this.end,
    this.firstBar,
    this.lastBar,
    this.cue,
  );
  String get bars =>
      firstBar == lastBar ? '第 $firstBar 小节' : '第 $firstBar–$lastBar 小节';
}

/// These are edition-specific exercises, not inferred bowings for user imports.
/// One plan drives both the drawing and the articulation of the demo audio.
class PhrasePlan {
  final List<PracticePhrase> phrases;
  final List<BowMark> marks;
  const PhrasePlan._(this.phrases, this.marks);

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
      if (bar < measures.length && pickup > 0) {
        // Take the next anacrusis back across the printed bar line.
        final cut = last.startBeat + last.actualDurationBeats - pickup;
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
    for (final m in measures) {
      for (final n in m.notes) {
        final i = marks.length;
        if (n.isRest) {
          marks.add(BowMark.rest);
          continue;
        }
        if (starts.contains(i) && i > 0 && notes[i - 1].isRest) {
          direction = pickup > 0 ? BowMark.up : BowMark.down;
        }
        final carry =
            i > 0 &&
            !starts.contains(i) &&
            _join(lesson.$1, m, notes[i - 1], n);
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

  static bool _join(_Stroke style, ScoreMeasure m, ScoreNote a, ScoreNote b) {
    if (style == _Stroke.separate ||
        a.measureNumber != b.measureNumber ||
        a.isRest ||
        a.midi == b.midi ||
        (a.startBeat + a.durationBeats - b.startBeat).abs() > 1e-7) {
      return false;
    }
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
    if (marks[first] != BowMark.carry) return marks;
    var i = first;
    while (i > 0 && marks[i] == BowMark.carry) {
      i--;
    }
    return List.unmodifiable([...marks]..[first] = marks[i]);
  }
}

enum _Stroke { separate, pairs, longPairs, compound }

// Each number is the last printed measure touched by the phrase. A weak
// pickup may therefore share its printed measure with the preceding phrase.
const _lessons = <String, (_Stroke, List<(int, String)>)>{
  'rep_witch': (
    _Stroke.separate,
    [(4, '升 F 轻起，短休止也要数准'), (8, '听清低音 A 到高音 A 的八度')],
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
  'rep_gav': (
    _Stroke.separate,
    [(4, '短弓均分，两个 D 相隔八度'), (8, '先回到主题，收尾听 A 的高低呼应')],
  ),
  'open_strings_warmup': (
    _Stroke.separate,
    [(4, '四根弦，每音四拍'), (7, '逐弦返回，收住低音 C')],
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
  'cp_bounce': (_Stroke.pairs, [(5, '两颗弱起一弓，第一拍换弓'), (9, '带上前一小节的 D、E 再起句')]),
};
