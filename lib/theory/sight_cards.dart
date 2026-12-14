import 'dart:math';

import '../core/score/piano_part.dart';
import 'theory_audio.dart';
import 'theory_content.dart' show spoken;

const List<String> sightSkills = [
  '快速认音',
  '加线认读',
  '临时记号',
  '看谱找键',
  '短句视奏',
  '音程视读',
  '和弦视读',
];

enum SightSkill {
  flash,
  ledger,
  accidentals,
  key,
  phrase,
  interval,
  chord;

  String get label => sightSkills[index];
  bool get keyboard => this == key || this == phrase;
  String get guide => switch (this) {
    flash => '从线到隔壁的间，音名字母走一步。B 往上读 C 时，八度编号加一。',
    ledger => '五线外面先是一个间，再到第一条加线。向上、向下都把线和间交替数，别跳过紧贴谱表的那个间。',
    accidentals => '升号升半音，降号降半音。临时记号管到这小节结束，只影响同一八度的同名音。还原号把它变回本位音。',
    key => '先默读音名和八度，再找琴键。C 在两个黑键的左边，F 在三个黑键的左边。中央 C 是 C4。',
    phrase => '先找首音，读出每次是上行、下行还是重复。四分音符占一拍，空心带杆占两拍，一对八分音符合占一拍。',
    interval => '从低音数到高音，首尾都计入度数。再根据半音数分辨大、小、纯、增、减。紧挨的两音错开符头，仍要同时读。',
    chord =>
      '先把三个音按隔一个字母的顺序排成两组三度。大三和弦从下数是 4 加 3 个半音，小三和弦是 3 加 4 个。转位看哪个音在最低处。',
  };
}

enum SightClef {
  treble('高音', 34, '从第二线 G4 出发，小提琴常用。'),
  bass('低音', 22, '两点夹住第四线 F3，大提琴常用。'),
  alto('中音', 28, '中央 C 在第三线，中提琴常用。'),
  tenor('次中音', 26, '中央 C 在第四线，大提琴较高音区也会用到。');

  final String name, guide;
  final int center;
  const SightClef(this.name, this.center, this.guide);
  String get label => '$name谱号';
  // Keep the keyboard fixed for a given clef and level. Changing the
  // displayed range to fit the answer would give away the target pitch.
  (int, int) range(int level) {
    final span = [4, 5, 7][level - 1];
    return (natural(center - span) - 1, natural(center + span) + 1);
  }
}

int natural(int step) =>
    (step ~/ 7 + 1) * 12 + const [0, 2, 4, 5, 7, 9, 11][step % 7];

/// A printed natural is 0. No printed mark is null, so a note can inherit
/// the precise accidental from an earlier occurrence within the same bar.
class SightNote {
  final int step, change, ticks;
  final int? sign;
  final int at; // eighth-note units
  const SightNote(
    this.step, {
    this.change = 0,
    this.sign,
    this.at = 0,
    this.ticks = 2,
  });
  int get midi => natural(step) + change;
  String get name =>
      '${'CDEFGAB'[step % 7]}${switch (change) {
        1 => '♯',
        -1 => '♭',
        _ => '',
      }}${step ~/ 7}';
  String position(SightClef clef) {
    final line = step - clef.center + 4;
    if (line >= 0 && line <= 8) {
      return '第${line ~/ 2 + 1}${line.isEven ? '线' : '间'}';
    }
    final d = line < 0 ? -line : line - 8;
    return '${line < 0 ? '下' : '上'}加${(d + 1) ~/ 2}${d.isEven ? '线' : '间'}';
  }

  String describe(SightClef clef) =>
      '${position(clef)}${switch (sign) {
        1 => '升号',
        -1 => '降号',
        0 => '还原号',
        _ => '',
      }}';
}

class SightCard {
  final SightSkill skill;
  final SightClef clef;
  final List<SightNote> notes;
  final String prompt, answer, why;
  final List<String> options;
  SightCard(
    this.skill,
    this.clef,
    this.notes,
    this.prompt,
    this.answer,
    this.why, [
    this.options = const [],
  ]);
  bool get together =>
      skill == SightSkill.interval || skill == SightSkill.chord;
  int get bars => 1 + notes.last.at ~/ 8;
  int get endTick => notes.last.at + notes.last.ticks;
  String get sequence =>
      spoken(notes.map((n) => n.name).join(together ? ' + ' : '  '));
  List<int> get pitches => [for (final n in notes) n.midi];
  String get signature =>
      '${clef.name}/${notes.map((n) => '${n.at}:${n.name}').join('/')}';
  // Never encode answers into accessibility labels before submission.
  String get description => [
    clef.label,
    if (together) '同时发声，从下到上',
    for (final n in notes)
      '${n.at % 8 == 0 && !together ? '第${n.at ~/ 8 + 1}小节 ' : ''}${n.describe(clef)}${skill == SightSkill.phrase ? ' ${switch (n.ticks) {
              1 => '半拍',
              4 => '两拍',
              _ => '一拍',
            }}' : ''}',
  ].join('，');

  TheoryClip playback({bool split = false, int beatMs = 800}) {
    if (together && split) return TheoryClip.pitches(pitches, stepMs: 650);
    final step = beatMs / 2;
    return TheoryClip(
      (step * endTick).round() + 220,
      [
        for (final note in notes)
          PianoNote(note.midi, note.at * step, note.ticks * step * .88),
      ],
      [
        if (skill == SightSkill.phrase)
          for (int i = 0; i < endTick; i += 2)
            (at: (i * step).round(), strong: i % 8 == 0),
      ],
    );
  }

  TheoryClip metronome(int beatMs) =>
      TheoryClip(beatMs * (4 + bars * 4) + 500, const [], [
        for (int i = 0; i < 4 + bars * 4; i++)
          (at: i * beatMs, strong: i % 4 == 0),
      ]);
}

String _mark(int d) => d == 1
    ? '升'
    : d == -1
    ? '降'
    : '';

class SightDeck {
  final Random _random;
  final SightSkill skill;
  final int level;
  final SightClef? clef;
  SightDeck(this.skill, this.level, this.clef, {Random? random})
    : _random = random ?? Random(),
      assert(level >= 1 && level <= 3);
  T _one<T>(List<T> choices) => choices[_random.nextInt(choices.length)];
  List<T> _subset<T>(Iterable<T> choices, int n) =>
      (choices.toSet().toList()..shuffle(_random)).take(n).toList();
  List<String> _options(String answer, Iterable<String> rest) =>
      [answer, ..._subset(rest.where((v) => v != answer), 3)]..shuffle(_random);

  List<SightCard> draw({int count = 8}) {
    final seen = <String>{};
    final cards = <SightCard>[];
    final pool = <SightClef>[];
    final modes = <int>[];
    for (int i = 0; i < count; i++) {
      if (pool.isEmpty) {
        pool.addAll(
          clef == null
              ? (SightClef.values.toList()..shuffle(_random))
              : [clef!],
        );
      }
      final c = pool.removeLast();
      if (skill == SightSkill.accidentals && modes.isEmpty) {
        modes.addAll((level == 3 ? [0, 1, 2, 3] : [0, 1])..shuffle(_random));
      }
      final mode = modes.isEmpty ? 0 : modes.removeLast();
      SightCard q;
      int retries = 0;
      do {
        q = switch (skill) {
          SightSkill.phrase => _phrase(c),
          SightSkill.interval => _interval(c),
          SightSkill.chord => _chord(c),
          SightSkill.accidentals => _accidentals(c, mode),
          _ => _single(c),
        };
      } while ((seen.contains(q.signature) ||
              cards.isNotEmpty && cards.last.signature == q.signature) &&
          retries++ < 28);
      if (!seen.add(q.signature)) {
        seen
          ..clear()
          ..add(q.signature);
      }
      cards.add(q);
    }
    return cards;
  }

  // Avoid enharmonic white keys in single-note work. Spell explicitly when
  // needed for the letter distance of an interval or chord.
  bool _black(int step, int d) =>
      ![0, 2, 4, 5, 7, 9, 11].contains((natural(step) + d) % 12);
  int _alter(int step) => _one([
    for (final d in [-1, 1])
      if (_black(step, d)) d,
  ]);
  SightNote _printed(int step, int d) =>
      SightNote(step, change: d, sign: d == 0 ? null : d);

  SightCard _single(SightClef c) {
    final ledger = skill == SightSkill.ledger;
    final limit = ledger ? [6, 8, 10][level - 1] : [4, 5, 7][level - 1];
    final pos = _one([
      for (int d = -limit; d <= limit; d++)
        if (!ledger || d.abs() >= (level == 3 ? 6 : 5)) d,
    ]);
    final step = c.center + pos;
    final mark = level == 3 && _random.nextBool() ? _alter(step) : 0;
    final n = _printed(step, mark);
    return _pitchCard(
      c,
      [n],
      skill.keyboard ? '弹出谱上的音' : '这个音在哪个八度，叫什么？',
      '${c.guide}${n.describe(c)}，读作${spoken(n.name)}。',
    );
  }

  SightCard _pitchCard(
    SightClef c,
    List<SightNote> notes,
    String prompt,
    String why,
  ) {
    final n = notes.last;
    final otherOctave = n.step + (n.step > c.center ? -7 : 7);
    final altered = notes.first.change;
    final choice = altered == 0
        ? [
            for (final d in [-2, -1, 1, 2, otherOctave - n.step])
              SightNote(n.step + d).name,
          ]
        : [
            for (final step in [n.step, otherOctave])
              for (final d in [0, altered]) _printed(step, d).name,
          ];
    return SightCard(
      skill,
      c,
      notes,
      prompt,
      n.name,
      why,
      skill.keyboard ? const [] : _options(n.name, choice),
    );
  }

  SightCard _accidentals(SightClef c, int mode) {
    final step = c.center + _random.nextInt(9) - 4;
    final d = _alter(step);
    final tonic = _printed(step, d);
    if (level == 1) {
      return _pitchCard(
        c,
        [tonic],
        '读出带临时记号的音',
        '先看${tonic.position(c)}，再${_mark(d)}半音，得到${spoken(tonic.name)}。',
      );
    }
    final side = step + (step > c.center ? -1 : 1);
    final other = step + (step > c.center ? -7 : 7);
    final notes = [
      tonic,
      SightNote(side, at: 2),
      SightNote(step, at: 4, change: d),
      if (mode == 0)
        SightNote(step, at: 6, sign: 0)
      else if (mode == 1)
        SightNote(step, at: 6, change: d)
      else if (mode == 2)
        SightNote(other, at: 6)
      else ...[
        SightNote(side, at: 6),
        SightNote(step, at: 8, ticks: 8),
      ],
    ];
    final why = switch (mode) {
      0 => '还原号取消了前面的${_mark(d)}号。',
      1 => '同一小节、同一个谱位，前面的${_mark(d)}号仍有效。',
      2 => '末音换了八度，不沿用前面那个谱位的${_mark(d)}号。',
      _ => '小节线会结束前面临时记号的作用。下一小节按本位音读。',
    };
    return _pitchCard(
      c,
      notes,
      '框内的末音怎么读？',
      '$why 所以读${spoken(notes.last.name)}。',
    );
  }

  SightCard _phrase(SightClef c) {
    final span = [4, 5, 7][level - 1];
    int pos = _random.nextInt(7) - 3;
    final notes = <SightNote>[];
    int at = 0;
    for (int bar = 0; bar < (level == 1 ? 1 : 2); bar++) {
      final state = <int, int>{};
      final lengths = switch (level) {
        1 => [2, 2, 2, 2],
        2 => _one([
          [4, 2, 2],
          [2, 2, 4],
          [2, 2, 2, 2],
        ]),
        _ => _one([
          [1, 1, 2, 4],
          [2, 1, 1, 2, 2],
          [2, 4, 1, 1],
          [1, 1, 2, 2, 1, 1],
        ]),
      };
      for (final ticks in lengths) {
        final step = c.center + pos;
        int d = state[step] ?? 0;
        int? sign;
        if (level == 3 && _random.nextInt(5) == 0) {
          sign = d == 0 ? _alter(step) : 0;
          d = state[step] = sign;
        }
        notes.add(SightNote(step, at: at, ticks: ticks, change: d, sign: sign));
        at += ticks;
        final leap = level == 1 ? 2 : 3;
        pos += _one([
          for (int i = -leap; i <= leap; i++)
            if ((i != 0 || level > 1) && (pos + i).abs() <= span) i,
        ]);
      }
    }
    return SightCard(
      skill,
      c,
      notes,
      '从左到右，按谱弹奏',
      '',
      '首音在${notes.first.position(c)}，先读${spoken(notes.first.name)}。${level == 3 ? "两音共用一条横梁时，一拍里弹两次。" : "眼睛提前看下一个音的位置。"}',
    );
  }

  SightCard _interval(SightClef c) {
    // Letter distance, chromatic distance and interval name.
    const pairs = [
      (1, 1, '小二度'),
      (1, 2, '大二度'),
      (2, 3, '小三度'),
      (2, 4, '大三度'),
      (3, 5, '纯四度'),
      (4, 7, '纯五度'),
      (5, 8, '小六度'),
      (5, 9, '大六度'),
      (6, 10, '小七度'),
      (6, 11, '大七度'),
      (7, 12, '纯八度'),
      (3, 6, '增四度'),
      (4, 6, '减五度'),
    ];
    final pool = pairs.take(level == 2 ? 8 : 13).toList();
    final (gap, semi, name) = _one(pool);
    final root = _one([
      for (int i = c.center - 5; i + gap <= c.center + 5; i++)
        if ((natural(i) + semi - natural(i + gap)).abs() <= 1) i,
    ]);
    final top = root + gap;
    final diff = natural(root) + semi - natural(top);
    final notes = [SightNote(root), _printed(top, diff)];
    const degrees = ['二度', '三度', '四度', '五度', '六度', '七度', '八度'];
    final label = level == 1 ? degrees[gap - 1] : name;
    return SightCard(
      skill,
      c,
      notes,
      level == 1 ? '从下往上数，这是几度？' : '这两个音构成什么音程？',
      label,
      '首尾都算，共跨 ${gap + 1} 个音名字母，实际相隔 $semi 个半音，因此是$name。',
      _options(label, level == 1 ? degrees : pool.map((p) => p.$3)),
    );
  }

  SightCard _chord(SightClef c) {
    const specs = [
      ('大三和弦', 4, 7),
      ('小三和弦', 3, 7),
      ('减三和弦', 3, 6),
      ('增三和弦', 4, 8),
    ];
    final pool = specs.take(level == 1 ? 2 : 4);
    final (label, t, f) = _one(pool.toList());
    final inv = level == 3 ? _random.nextInt(3) : 0;
    final root = _one([
      for (int s = c.center - 5 - 2 * inv; s <= c.center + 1; s++)
        if ((natural(s) + f - natural(s + 4)).abs() <= 1 &&
            (natural(s) + t - natural(s + 2)).abs() <= 1 &&
            (inv == 0 || s + (inv == 1 ? 7 : 9) <= c.center + 5))
          s,
    ]);
    final chord = [
      for (final (d, semi) in [(0, 0), (2, t), (4, f)])
        _printed(root + d, natural(root) + semi - natural(root + d)),
    ];
    final notes = [
      ...chord.skip(inv),
      for (final n in chord.take(inv)) _printed(n.step + 7, n.change),
    ];
    const positions = ['原位', '第一转位', '第二转位'];
    final result = level == 3 ? positions[inv] : label;
    return SightCard(
      skill,
      c,
      notes,
      level == 3 ? '根据最低音判断三和弦的位置' : '识别三和弦的性质',
      result,
      '按根音起排为${spoken(chord.map((n) => n.name.replaceAll(RegExp(r"\d"), "")).join("、"))}，两段距离为 $t 和 ${f - t} 个半音，是$label。最低音是${['根音', '三音', '五音'][inv]}，所以是${positions[inv]}。',
      _options(result, level == 3 ? positions : pool.map((p) => p.$1)),
    );
  }
}

/// Pulse grading uses actual note attacks, not just the observed pitch at
/// sample time. A duplicate or an out-of-window onset is still an extra.
class SightTake {
  final List<int?> played;
  final List<int?> offset;
  final int extras;
  const SightTake(this.played, this.offset, this.extras);
  factory SightTake.match(SightCard q, int beatMs, List<(int, int)> input) {
    final played = List<int?>.filled(q.notes.length, null);
    final offset = List<int?>.filled(q.notes.length, null);
    for (final (ms, pitch) in input) {
      int? best;
      for (final (i, n) in q.notes.indexed) {
        final delta = ms - (n.at * beatMs / 2).round();
        if (delta.abs() > min(180, beatMs * .24)) continue;
        if (offset[i] == null || delta.abs() < offset[i]!.abs()) {
          offset[i] = delta;
          best = i;
        }
        break;
      }
      if (best != null) played[best] = pitch;
    }
    return SightTake(
      played,
      offset,
      input.length - played.whereType<int>().length,
    );
  }
  bool passed(SightCard card) =>
      extras == 0 &&
      played.length == card.notes.length &&
      card.notes.indexed.every((item) => played[item.$1] == item.$2.midi);
}
