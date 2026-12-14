import 'dart:math';

import '../core/score/piano_part.dart';
import 'theory_audio.dart';
import 'theory_content.dart';

/// The order is pedagogical. The saved key is the title, never the list index.
enum EarTopic {
  direction('先哼住第一个音。第二个音更高就向上，更低就向下。如果能一直哼同一个音，就是同音。', [
    '跳进与同音',
    '二到五个半音',
    '半音与全音',
  ]),
  locate('第一个音是标明音名的参照音。哼第二个音，判断它离参照音多远，再在琴键上找它。可以按别的键改答案。', [
    '中央 C 上方的五指位',
    'C 大调一个八度',
    '含黑键，双向寻找',
  ]),
  melodic('两个音先后响起。先哼一遍，再听相距多少。先把三度与五度唱稳，再比较同样度数的大、小音程。', [
    '上行三度、五度、八度',
    '上下行二度至八度的常用音程',
    '十二种半音距离，含下行',
  ]),
  harmonic('两个音同时响起。试着分别哼出上、下声部，想象低音走向高音的过程。交卷后可听两个音依次响起。', [
    '三度、五度与八度',
    '加入二度、四度与六度',
    '增加三全音与七度',
  ]),
  scale('先记主音。第三音决定大、小调色彩。遇到小调，留意第六、七音离回到主音还差多远。', [
    '大调与自然小调',
    '增加和声与旋律小调上行',
    '增加多利亚和混合利底亚',
  ]),
  triad('先听根音和最高音，再找中间那个音。大、小三和弦的外框都是纯五度，中间音只相差一个半音。', [
    '大、小三和弦',
    '加入减三和弦',
    '再加入增三和弦',
  ]),
  inversion('保持三个音的音名不变，把最低音移高八度。根音在底是原位，三音在底是第一转位，五音在底是第二转位。', [
    '大三和弦的原位和第一转位',
    '大三和弦的三种位置',
    '大、小三和弦均可出现',
  ]),
  seventh('听低音上方的三和弦，再留意最高的七音。大七度距离高八度只差一个半音，小七度差两个半音。', [
    '大七与属七',
    '增加小七和弦',
    '再加入半减七与减七',
  ]),
  cadence('第一组和弦给出大调主音。跟唱最低的音，听末两组。结尾停在属和弦会有悬念，回到主和弦则有收束感。', [
    '正格终止与半终止',
    '加入变格终止',
    '加入阻碍终止，改变中间和弦',
  ]),
  echo('先听完整句，合上眼哼一遍。用第一音作锚点，记下哪些地方换了方向，再把每个音依次弹出来。这里只检查音高顺序。', [
    '三音，C 到 G 的白键',
    '五音，C 大调，含跳进',
    '八音，C、F 或 G 大调',
  ]);

  String get title => earSkills[index];
  final String guide;
  final List<String> goals;
  const EarTopic(this.guide, this.goals);

  static EarTopic named(String? name) =>
      values.where((s) => s.title == name).firstOrNull ?? direction;
}

const earSkills = [
  '高低方向',
  '听音找键',
  '旋律音程',
  '和声音程',
  '音阶调式',
  '三和弦',
  '和弦转位',
  '七和弦',
  '终止式',
  '旋律复弹',
];

/// One list per onset, so an entire seventh chord is always one attack.
class EarSound {
  final String name, cue;
  final List<List<int>> groups;
  EarSound(this.name, this.cue, this.groups);

  factory EarSound.line(String name, String cue, Iterable<int> notes) =>
      EarSound(name, cue, [
        for (final note in notes) [note],
      ]);
  List<int> get notes => groups.expand((row) => row).toList();
  bool get polyphonic => groups.any((row) => row.length > 1);
  String get fingerprint => groups.map((g) => g.join(',')).join('/');

  TheoryClip clip({bool separated = false, bool slow = false}) {
    final split = separated && polyphonic;
    final events = split
        ? [
            for (final note in notes) [note],
          ]
        : groups;
    final stride = polyphonic && !split
        ? (groups.length == 1 ? 1520 : 1020)
        : events.length > 4
        ? 445
        : 680;
    final step = (stride * (slow ? 1.4 : 1)).round();
    return TheoryClip(events.length * step + 180, [
      for (final (i, group) in events.indexed)
        for (final note in group)
          PianoNote(note, (i * step).toDouble(), step * .87),
    ]);
  }
}

class EarItem {
  final String prompt;
  final EarSound target;
  final List<EarSound> options;
  final int? keyboardBase;
  final bool flat;
  final List<int> answer;
  EarItem(
    this.prompt,
    this.target,
    this.options, {
    this.keyboardBase,
    this.flat = false,
    this.answer = const [],
  });
  bool get keyboard => keyboardBase != null;
  String label(int n) => pitchLabel(n, flat: flat);
  String get solution => keyboard ? answer.map(label).join('  ') : target.name;
  bool matches(List<int> notes) =>
      keyboard &&
      notes.length == answer.length &&
      notes.indexed.every((p) => answer[p.$1] == p.$2);

  EarSound replay(List<int> notes) => EarSound.line('我的答案', '', [
    if (answer.length == 1) target.notes.first,
    ...notes,
  ]);

  String correction(List<int> notes) {
    if (matches(notes)) return target.cue;
    for (final (i, pitch) in notes.indexed) {
      final delta = pitch - answer[i];
      if (delta == 0) continue;
      final location = answer.length == 1 ? '目标音' : '第 ${i + 1} 音';
      return '$location 是 ${label(answer[i])}。你弹了 ${label(pitch)}，'
          '比目标${delta > 0 ? "高" : "低"} ${delta.abs()} 个半音。'
          '${i == 0 ? "对照首音再试。" : "从前一个音开始哼这一段。"}';
    }
    return '还差 ${answer.length - notes.length} 个音。';
  }
}

class EarGenerator {
  EarGenerator([Random? random]) : _rng = random ?? Random();
  final Random _rng;
  T _pick<T>(List<T> values) => values[_rng.nextInt(values.length)];

  /// Never repeat a recording in one round. Keep its target for review.
  EarItem example(EarTopic topic, int level) => _draw(topic, level);
  List<EarItem> round(EarTopic topic, int level) {
    RangeError.checkValueInInterval(level, 1, 3);
    final items = <EarItem>[];
    final used = <String>{};
    final counts = <String, int>{};
    for (var i = 0; i < 5; i++) {
      EarItem? next;
      for (var trial = 0; trial < 40; trial++) {
        final item = _draw(topic, level);
        if (used.contains(item.target.fingerprint)) continue;
        if (next == null ||
            (counts[item.target.name] ?? 0) < (counts[next.target.name] ?? 0)) {
          next = item;
        }
        if (item.keyboard || !counts.containsKey(next.target.name)) break;
      }
      // Independent fallback for a degenerate or deterministic random source.
      for (int seed = 0; next == null && seed < 192; seed++) {
        final item = EarGenerator(Random(seed))._draw(topic, level);
        if (!used.contains(item.target.fingerprint)) next = item;
      }
      if (next == null) throw StateError('题目音型不足');
      items.add(next);
      used.add(next.target.fingerprint);
      counts.update(next.target.name, (n) => n + 1, ifAbsent: () => 1);
    }
    return items;
  }

  EarItem _draw(EarTopic topic, int level) {
    final root = _pick([53, 55, 57, 59, 60, 62, 64, 65, 67]);
    return switch (topic) {
      EarTopic.direction => _direction(level, root),
      EarTopic.locate => _locate(level),
      EarTopic.melodic ||
      EarTopic.harmonic => _interval(level, root, topic == EarTopic.harmonic),
      EarTopic.scale => _scale(level, _pick([48, 50, 53, 55, 57, 60, 62, 65])),
      EarTopic.triad ||
      EarTopic.inversion ||
      EarTopic.seventh => _chords(topic, level, root),
      EarTopic.cadence => _cadence(level, _pick([48, 50, 52, 53, 55, 57, 60])),
      EarTopic.echo => _echo(level),
    };
  }

  EarItem _choice(String prompt, List<EarSound> pool, {int limit = 9}) {
    pool.shuffle(_rng);
    final options = pool.take(limit).toList();
    return EarItem(prompt, _pick(options), options);
  }

  EarItem _direction(int level, int root) {
    final jump = switch (level) {
      1 => _pick([5, 7, 9, 12]),
      2 => _pick([2, 3, 4, 5]),
      _ => _pick([1, 2]),
    };
    return _choice('两个音先后响起，第二个音往哪边走？', [
      EarSound.line('升高', '第二音高了 $jump 个半音。把声音从第一音向上滑到第二音。', [
        root,
        root + jump,
      ]),
      EarSound.line('同音', '两次都按下同一琴键。只听音高，忽略第二次起音的轻重。', [root, root]),
      EarSound.line('降低', '第二音低了 $jump 个半音。从第一音向下哼唱到第二音。', [root, root - jump]),
    ]);
  }

  static const _five = [0, 2, 4, 5, 7];
  static const _major = [0, 2, 4, 5, 7, 9, 11, 12];
  EarItem _locate(int level) {
    const base = 60;
    final reference = level == 3 ? 67 : base;
    final target =
        base +
        (level == 3
            ? _rng.nextInt(13)
            : _pick<int>(level == 1 ? _five : _major));
    final distance = target - reference;
    final relation = distance == 0
        ? '和参照音相同'
        : '比参照音${distance > 0 ? "高" : "低"} ${distance.abs()} 个半音';
    return EarItem(
      '先听 ${pitchLabel(reference)}，再找第二个音。',
      EarSound.line(pitchLabel(target), '目标${pitchLabel(target)}，$relation。', [
        reference,
        target,
      ]),
      const [],
      keyboardBase: base,
      answer: [target],
    );
  }

  EarItem _echo(int level) {
    final base = level == 3 ? _pick([55, 60, 65]) : 60;
    final scale = level == 1 ? _five : _major;
    final count = [3, 5, 8][level - 1];
    int degree = level == 1 ? 0 : _pick([0, 2, 4]);
    final notes = [base + scale[degree]];
    for (int i = 1; i < count; i++) {
      final limit = level == 1 ? 2 : level + 1;
      final next = [
        for (int j = 0; j < scale.length; j++)
          if ((j - degree).abs() <= limit &&
              (j != degree || level == 3 && i > 1))
            j,
      ];
      degree = _pick(next);
      notes.add(base + scale[degree]);
    }
    final start = pitchLabel(notes.first, flat: base == 65);
    final name = pitchLabel(base)[0];
    return EarItem(
      '$name 大调，从 $start 开始，依次弹出 $count 个音。',
      EarSound.line('$count 音短句', '试着从 $start 开始连唱，再跟原句逐音对照。', notes),
      const [],
      keyboardBase: base,
      flat: base == 65,
      answer: notes,
    );
  }

  static const _intervalLabels = [
    '',
    '小二度',
    '大二度',
    '小三度',
    '大三度',
    '纯四度',
    '三全音',
    '纯五度',
    '小六度',
    '大六度',
    '小七度',
    '大七度',
    '纯八度',
  ];
  static const _intervalTips = [
    '',
    '想象 E 到 F，两键紧贴。',
    'C 到 D 之间隔着一个黑键。',
    '把小三和弦的根音唱到三音。',
    '把大三和弦的根音唱到三音。',
    '从 C 数到 F，比纯五度窄一个全音。',
    '正好把八度分为相等的两半。',
    '想象从 C 到 G，大、小三和弦的外框都是这个距离。',
    '想象 C 到降 A，比纯五度再宽半音。',
    '想象 C 到 A，比纯五度再宽全音。',
    '比八度还差全音。',
    '再多一个半音就是八度。',
    '两个音的音名相同，相隔一个八度。',
  ];

  EarItem _interval(int level, int root, bool harmonic) {
    final distances = switch (level) {
      1 => [3, 4, 7, 12],
      2 => [1, 2, 3, 4, 5, 7, 8, 9, 12],
      _ => List.generate(12, (i) => i + 1),
    };
    final sign = !harmonic && level > 1 && _rng.nextBool() ? -1 : 1;
    final motion = harmonic
        ? '同时响起'
        : sign == 1
        ? '上行'
        : '下行';
    return _choice('两个音$motion，构成什么音程？', [
      for (final delta in distances)
        EarSound(
          _intervalLabels[delta],
          '相距 $delta 个半音。${_intervalTips[delta]}',
          harmonic
              ? [
                  [root, root + delta],
                ]
              : [
                  [root],
                  [root + sign * delta],
                ],
        ),
    ], limit: level == 1 ? 4 : 6);
  }

  EarItem _scale(int level, int root) {
    const shapes = [
      ('自然大调', _major, '主音到第三音为大三度。听第三到第四、第七到第八两处半音。'),
      ('自然小调', [0, 2, 3, 5, 7, 8, 10, 12], '主音到第三音是小三度，第七音距高主音还有一个全音。'),
      ('和声小调', [0, 2, 3, 5, 7, 8, 11, 12], '自然小调的第七音升高半音，第六到第七音跨了三个半音。'),
      ('旋律小调上行', [0, 2, 3, 5, 7, 9, 11, 12], '在自然小调上行中同时升高第六和第七音，后半段与大调相同。'),
      (
        '多利亚调式',
        [0, 2, 3, 5, 7, 9, 10, 12],
        '与自然小调相比，只有第六音升高半音。试唱 D 到上方 D 的白键。',
      ),
      ('混合利底亚调式', [0, 2, 4, 5, 7, 9, 10, 12], '大调的第七音降低半音。试唱 G 到上方 G 的白键。'),
    ];
    return _choice('音阶从低到高走完一个八度。听到哪种调式？', [
      for (final shape in shapes.take(2 * level))
        EarSound.line(shape.$1, shape.$3, shape.$2.map((step) => step + root)),
    ]);
  }

  EarItem _chords(EarTopic topic, int level, int root) {
    if (topic == EarTopic.inversion) {
      final minor = level == 3 && _rng.nextBool();
      final third = root + (minor ? 3 : 4);
      return _choice('这是${minor ? "小" : "大"}三和弦。哪个和弦音在最低声部？', [
        EarSound('原位 · 根音', '最低是根音，底部是三度，外框是五度。', [
          [root, third, root + 7],
        ]),
        EarSound('第一转位 · 三音', '最低是三音。先听三度，再向上听到纯四度。', [
          [third, root + 7, root + 12],
        ]),
        if (level >= 2)
          EarSound('第二转位 · 五音', '最低是五音。纯四度在下，三度在上。', [
            [root + 7, root + 12, third + 12],
          ]),
      ]);
    }
    const triads = [
      ('大三和弦', [0, 4, 7], '下面大三度，上面小三度。把中音降半音就变成小三和弦。'),
      ('小三和弦', [0, 3, 7], '下面小三度，上面大三度。中音比同根音大三和弦低半音。'),
      ('减三和弦', [0, 3, 6], '两层都是小三度，外框只有六个半音。'),
      ('增三和弦', [0, 4, 8], '两层都是大三度，外框有八个半音。'),
    ];
    const sevenths = [
      ('大七和弦', [0, 4, 7, 11], '大三和弦加大七度。最高音离高八度只差半音。'),
      ('属七和弦', [0, 4, 7, 10], '大三和弦加小七度，三音与七音相隔三全音。'),
      ('小七和弦', [0, 3, 7, 10], '小三和弦加小七度。与属七和弦相比，三音低半音。'),
      ('半减七和弦', [0, 3, 6, 10], '减三和弦加小七度。最高两音之间是大三度。'),
      ('减七和弦', [0, 3, 6, 9], '连续三层小三度，分开听时相邻音距离完全相等。'),
    ];
    final seventh = topic == EarTopic.seventh;
    final shapes = seventh
        ? sevenths.take([2, 3, 5][level - 1])
        : triads.take(level + 1);
    return _choice('听同时响起的${seventh ? "四" : "三"}个音，辨认原位和弦。', [
      for (final shape in shapes)
        EarSound(shape.$1, shape.$3, [
          [for (final k in shape.$2) root + k],
        ]),
    ]);
  }

  EarItem _cadence(int level, int root) {
    // Root-position triads in a major key. The supporting chords and key
    // are held fixed for every comparison, changing just the final motion.
    const chords = [
      [0, 4, 7],
      [2, 5, 9],
      [4, 7, 11],
      [5, 9, 12],
      [7, 11, 14],
      [9, 12, 16],
    ];
    final bridge = level == 3 ? _pick([3, 6]) : 6;
    final opener = level == 1 ? [1] : [1, bridge];
    final shapes = [
      ('正格终止', [5, 1], 'V 到 I。属和弦回主和弦，低声部从第五级回到主音。'),
      ('半终止', [2, 5], 'ii 到 V，最后停在属和弦，像一句问话。'),
      ('变格终止', [4, 1], 'IV 到 I。也回到主和弦，但来自第四级。'),
      ('阻碍终止', [5, 6], 'V 到 vi。低音从第五级向上走一步，出乎意料地落到小三和弦。'),
    ];
    return _choice('第一组是大调主和弦。最后两组是什么终止式？', [
      for (final shape in shapes.take(level + 1))
        EarSound(shape.$1, shape.$3, [
          for (final degree in [...opener, ...shape.$2])
            [for (final k in chords[degree - 1]) root + k],
        ]),
    ]);
  }
}
