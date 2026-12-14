import 'dart:math' as math;
import '../score/piano_part.dart';
import '../score/score_model.dart';
import 'instrument.dart';
import 'lessons.dart';

/// A single onset. A written tie or a sustaining pedal never adds an attack.
class KeyAttack {
  final int bar;
  final double beat;
  final Set<int> keys;
  final Map<int, String> fingers;
  KeyAttack(this.bar, this.beat, Set<int> notes, Map<int, String> labels)
    : keys = Set.unmodifiable(notes),
      fingers = Map.unmodifiable(labels);
}

class KeyboardStudy {
  final String id, title, hint;
  final MusicalScore score;
  final List<StudioLesson> hands;
  late final Map<int, String> writtenNames = {
    for (final hand in hands)
      for (final n in hand.score.allNotes)
        if (!n.isRest) n.midi: n.displayName,
  };
  final List<PianoNote> track;
  final List<KeyAttack> attacks;
  final int low, high;

  /// Inclusive written measure numbers. Even an excerpt covering every
  /// measure stays separate from a full performance in KeyboardProgress.
  final (int, int)? bars;
  int? get bar => bars?.$1;
  late final double from = bars == null
      ? score.measures.first.startBeat
      : score.measures.firstWhere((m) => m.number == bar).startBeat;
  double get until {
    final m = bars == null
        ? score.measures.last
        : score.measures.lastWhere((m) => m.number == bars!.$2);
    return m.startBeat + m.actualDurationBeats;
  }

  // Use written boundaries, including rests, even if only the other hand
  // plays at the start or end of the excerpt.
  late final (int, int) range = bars == null
      ? (0, score.allNotes.length - 1)
      : (
          score.allNotes.indexWhere((n) => n.measureNumber == bar),
          score.allNotes.lastIndexWhere((n) => n.measureNumber == bars!.$2),
        );
  KeyboardStudy._(
    this.id,
    this.title,
    this.hint,
    this.score,
    this.track,
    this.attacks,
    this.low,
    this.high,
    this.bars,
    this.hands,
  );

  factory KeyboardStudy.fromNotes(
    String id,
    String title,
    String hint,
    MusicalScore score,
    Iterable<PianoNote> notes, {
    List<StudioLesson> hands = const [],
  }) {
    final last = score.measures.last;
    final end = last.startBeat + last.actualDurationBeats;
    final track =
        notes
            .where(
              (n) =>
                  n.startBeat >= score.measures.first.startBeat - 1e-7 &&
                  n.startBeat < end - 1e-7 &&
                  n.durationBeats > 0 &&
                  n.midi >= 21 &&
                  n.midi <= 108,
            )
            .toList()
          ..sort((a, b) => a.startBeat.compareTo(b.startBeat));
    if (track.isEmpty) throw const FormatException('该声部没有可练的琴键');
    final labels = <(double, int), String>{
      for (final hand in hands)
        for (final n in hand.score.allNotes)
          if (n.pianoFinger != null)
            (n.startBeat, n.midi):
                '${hand.leftHand ? "左" : "右"}${n.pianoFinger}',
    };
    final attacks = <KeyAttack>[];
    int m = 0;
    int low = 108, high = 21;
    for (int i = 0; i < track.length;) {
      final beat = track[i].startBeat;
      while (m + 1 < score.measures.length &&
          score.measures[m + 1].startBeat <= beat + 1e-7) {
        m++;
      }
      final keys = <int>{};
      final fingers = <int, String>{};
      while (i < track.length && (track[i].startBeat - beat).abs() < 1e-7) {
        final pitch = track[i++].midi;
        keys.add(pitch);
        low = math.min(low, pitch);
        high = math.max(high, pitch);
        if (labels[(beat, pitch)] case final label?) fingers[pitch] = label;
      }
      attacks.add(KeyAttack(score.measures[m].number, beat, keys, fingers));
    }
    return KeyboardStudy._(
      id,
      title,
      hint,
      score,
      List.unmodifiable(track),
      List.unmodifiable(attacks),
      low,
      high,
      null,
      List.unmodifiable(hands),
    );
  }

  // Both hands share the right hand's ID for the duet result.
  static String lessonId(StudioLesson lesson, {required bool both}) => both
      ? 'pair/${lesson.leftHand ? lesson.partnerId : lesson.score.id}'
      : 'solo/${lesson.score.id}';

  factory KeyboardStudy.lesson(StudioLesson first, [StudioLesson? second]) {
    final hands = [first, ?second]..sort((a, b) => a.leftHand ? 1 : -1);
    final s = hands.first.score;
    return KeyboardStudy.fromNotes(
      lessonId(hands.first, both: second != null),
      s.title.split(' · ').last,
      hands.length == 2 ? '深绿是右手，赭色是左手。上下对齐的音一起按。' : first.action,
      s,
      hands.expand((h) => handTrack(h.score)),
      hands: hands,
    );
  }

  /// Practices the selected melody at the imported octave. A separate option
  /// keeps every simultaneous note of a MIDI track at its original pitch.
  static List<KeyboardStudy> imported(MusicalScore score) {
    final raw = score.pianoSources.original;
    final end =
        score.measures.last.startBeat + score.measures.last.actualDurationBeats;
    final parts = [?raw, ...score.pianoSources.keyboard];
    final melody = <PianoNote>[];
    for (final n in score.allNotes) {
      if (n.isRest) continue;
      if (n.tiedFromPrevious &&
          melody.isNotEmpty &&
          melody.last.midi == n.midi) {
        final prev = melody.removeLast();
        melody.add(
          PianoNote(
            n.midi,
            prev.startBeat,
            n.startBeat + n.durationBeats - prev.startBeat,
            velocity: prev.velocity,
          ),
        );
      } else {
        melody.add(
          PianoNote(
            n.midi,
            n.startBeat,
            n.durationBeats,
            velocity: n.expression.attackVelocity(n.startBeat),
          ),
        );
      }
    }
    return [
      KeyboardStudy.fromNotes(
        'melody/${score.id}',
        score.title,
        '所选旋律 · 按导入谱音高弹奏',
        score,
        melody,
      ),
      for (final part in parts)
        if (part.notes.any(
          (n) => n.startBeat < end - 1e-7 && n.midi >= 21 && n.midi <= 108,
        ))
          KeyboardStudy.fromNotes(
            'track/${score.id}/${part.key}',
            part.label,
            '原音高与和弦 · 仅限所选旋律的时间范围',
            score,
            part.notes,
          ),
    ];
  }

  KeyboardStudy onlyBar(int number) => onlyBars(number, number);

  KeyboardStudy onlyBars(int first, int last) {
    if (first > last ||
        (bars != null && (first < bars!.$1 || last > bars!.$2)) ||
        !score.allNotes.any((n) => n.measureNumber == first) ||
        !score.allNotes.any((n) => n.measureNumber == last)) {
      throw ArgumentError('小节范围无效');
    }
    final selected = attacks.where((a) => a.bar >= first && a.bar <= last);
    if (selected.isEmpty) throw ArgumentError('所选小节没有起音');
    return KeyboardStudy._(
      id,
      title,
      hint,
      score,
      track,
      List.unmodifiable(selected),
      low,
      high,
      (first, last),
      hands,
    );
  }

  KeyboardStudy? get focus {
    if (hands.isEmpty || bars != null) return null;
    final (first, last) = hands.first.focus;
    return onlyBars(first, last);
  }

  /// A listening view only. Build the cursor and track from the same hand
  /// so asynchronous entries are preserved independently of the treble line.
  KeyboardStudy? handDemo({required bool leftHand}) {
    final hand = hands.where((h) => h.leftHand == leftHand).firstOrNull;
    final end = until;
    if (hand == null ||
        !hand.score.allNotes.any(
          (n) => !n.isRest && n.startBeat >= from && n.startBeat < end,
        )) {
      return null;
    }
    final solo = KeyboardStudy.lesson(hand);
    return bars == null ? solo : solo.onlyBars(bars!.$1, bars!.$2);
  }

  static List<KeyboardStudy> chords() {
    KeyboardStudy build(
      int index,
      String name,
      String hint,
      List<List<int>> groups,
    ) {
      final score = MusicalScore(
        id: 'chord_$index',
        title: name,
        composer: 'MusicTrainer',
        instrument: Instrument.piano,
        tempoBpm: 60,
        measures: [
          for (int i = 0; i < groups.length ~/ 2; i++)
            ScoreMeasure(
              number: i + 1,
              notes: [
                ScoreNote(
                  id: i,
                  midi: 0,
                  noteName: 'R',
                  octave: 0,
                  isRest: true,
                  durationBeats: 4,
                  startBeat: i * 4.0,
                  measureNumber: i + 1,
                  celloFingering: false,
                ),
              ],
            ),
        ],
      );
      return KeyboardStudy.fromNotes(score.id, name, hint, score, [
        for (final (i, g) in groups.indexed)
          for (final pitch in g) PianoNote(pitch, i * 2.0, 1.78),
      ]);
    }

    const c = [60, 64, 67],
        f = [60, 65, 69],
        g = [59, 62, 67],
        am = [60, 64, 69];
    return [
      build(1, '双音 · 三度', '右手一、三指开始，依次换二、四指和三、五指。', [
        [60, 64],
        [62, 65],
        [64, 67],
        [62, 65],
        [60, 64],
        [64, 67],
        [62, 65],
        [60, 64],
      ]),
      build(2, '大三和弦与小三和弦', '只移动中间的琴键。先听大三度，再听小三度。', [
        c,
        [60, 63, 67],
        c,
        [60, 63, 67],
        [62, 66, 69],
        [62, 65, 69],
        [62, 66, 69],
        [62, 65, 69],
      ]),
      build(3, 'C 大调 · 原位与转位', '保持手腕放松。找最下面的音 C、E、G，再回到原位。', [
        c,
        [64, 67, 72],
        [67, 72, 76],
        [72, 76, 79],
        [67, 72, 76],
        [64, 67, 72],
        [67, 72, 76],
        c,
      ]),
      build(
        4,
        '和声进行 · I–IV–V–I',
        '第一轮 C、F、G、C，第二轮把 F 换成 Am。听主和弦与下属和弦的共同音 C，再听 G 回到 C。',
        [c, f, g, c, c, am, g, c],
      ),
      build(5, '低音与和弦', '左手弹低音，右手按三和弦。先分手找好键位。', [
        [48, ...c],
        [53, ...f],
        [55, ...g],
        [48, ...c],
        [45, ...am],
        [53, ...f],
        [55, ...g],
        [48, ...c],
      ]),
    ];
  }
}

/// A chord is credited only after fresh attacks on all its keys overlap.
/// A held common note cannot impersonate the next attack. No credit comes
/// from pedal changes, duplicate channels or a pointer auto-repeat.
class KeyboardRun {
  final KeyboardStudy study;
  final bool timed;
  final double bpm;
  final Map<Object, int> _pressed = {};
  final Map<int, int> _at = {};
  final Set<int> mistakes = {}, missed = {}, hits = {};
  final Map<int, Set<int>> wrong = {};
  final Map<int, int> offsets = {};
  late final times = [
    for (final a in study.attacks)
      (study.score.timeline.secondsBetween(study.from, a.beat, bpm) * 1000)
          .round(),
  ];
  int index = 0;
  bool receivedInput = false;
  KeyboardRun(this.study, {this.timed = false, double? speed})
    : bpm = speed ?? study.score.tempoBpm;
  Set<int> get held => _pressed.values.toSet();
  Set<int> get struck => _at.keys.toSet();
  bool get done => index >= study.attacks.length;
  KeyAttack? get current => done ? null : study.attacks[index];
  int get clean => hits.where((i) => !mistakes.contains(i)).length;
  int get accuracy => performancePercent(clean, study.attacks.length);

  // Timing trends cover only clean groups, relative to the app clock.
  // Never assign a direction to missed, spread or corrected attacks.
  ({int early, int centered, int late})? get timing {
    if (!timed) return null;
    int early = 0, centered = 0, late = 0;
    for (final entry in offsets.entries) {
      if (mistakes.contains(entry.key)) continue;
      if (entry.value < -60) {
        early++;
      } else if (entry.value > 60) {
        late++;
      } else {
        centered++;
      }
    }
    if (early + centered + late < 3) return null;
    return (early: early, centered: centered, late: late);
  }

  int get requiredKeys =>
      study.attacks.fold(0, (n, a) => math.max(n, a.keys.length));
  int? get reviewBar {
    final counts = <int, int>{};
    for (final i in {...mistakes, ...missed}) {
      final bar = study.attacks[i].bar;
      counts[bar] = (counts[bar] ?? 0) + 1;
    }
    return counts.isEmpty
        ? null
        : counts.keys.reduce((a, b) => counts[a]! >= counts[b]! ? a : b);
  }

  int _radius(int i) {
    final before = i == 0 ? 400 : times[i] - times[i - 1];
    final after = i == times.length - 1 ? 400 : times[i + 1] - times[i];
    return (math.min(before, after) * .48).floor().clamp(0, 175);
  }

  void clear() {
    _at.clear();
    _pressed.clear();
  }

  void release(Object owner) {
    final pitch = _pressed.remove(owner);
    if (pitch != null && !_pressed.containsValue(pitch)) _at.remove(pitch);
  }

  /// MIDI owners are (channel, note). Preserve fingers still physically
  /// down on the screen or a different channel after All Notes Off.
  void releaseMidi(int channel) {
    final keys = _pressed.keys
        .whereType<(int, int)>()
        .where((key) => channel == 0 || key.$1 == channel)
        .toList();
    for (final key in keys) {
      release(key);
    }
  }

  void advance(int ms) {
    if (!timed) return;
    while (!done && ms > times[index] + _radius(index)) {
      missed.add(index++);
      _at.clear();
    }
  }

  void end() {
    if (timed) advance(1 << 50);
    clear();
  }

  bool press(Object owner, int pitch, int ms) {
    if (done || _pressed.containsKey(owner)) return false;
    advance(ms);
    if (done) return false;
    if (ms >= 0) receivedInput = true;
    final duplicate = _pressed.containsValue(pitch);
    _pressed[owner] = pitch;
    if (duplicate) return false;
    if (timed && ms < times[index] - _radius(index)) {
      if (ms >= 0) mistakes.add(index);
      return false;
    }
    final expected = current!.keys;
    if (!expected.contains(pitch)) {
      mistakes.add(index);
      (wrong[index] ??= <int>{}).add(pitch);
      return false;
    }
    _at[pitch] = ms;
    if (!expected.every(_at.containsKey)) return false;
    if (timed) {
      final span = _at.values.reduce(math.max) - _at.values.reduce(math.min);
      if (span > 120) mistakes.add(index);
      offsets[index] =
          (_at.values.reduce((a, b) => a + b) / expected.length).round() -
          times[index];
    }
    hits.add(index++);
    _at.clear();
    return true;
  }
}
