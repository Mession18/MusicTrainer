import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../core/audio/key_monitor.dart';
import '../core/audio/latency_calibration.dart';
import '../core/instruments/midi_input.dart';
import '../ui/keyboard_surface.dart';
import '../ui/midi_picker.dart';
import 'sight_cards.dart';
import 'sight_staff.dart';
import 'theory_audio.dart';
import 'theory_content.dart' show pitchLabel, spoken;

export 'sight_cards.dart' show sightSkills;

const _ink = Color(0xff173f37),
    _sub = Color(0xff49685d),
    _sand = Color(0xfff9e8c7),
    _mint = Color(0xffdeefe6);
const _title = TextStyle(
  color: _ink,
  fontWeight: FontWeight.w700,
  fontSize: 18,
);
const _body = TextStyle(color: _sub, height: 1.5);
const _levels = ['入门', '进阶', '挑战'];
const _rates = [60, 75, 90];

class SightLab extends StatefulWidget {
  final void Function(String skill, int level, int correct, int total) onFinish;
  final int initialLevel;
  final SightClef initialClef;
  final String? initialSkill;
  final TheoryAudio Function()? audioFactory;
  const SightLab({
    super.key,
    required this.onFinish,
    this.initialLevel = 1,
    this.initialClef = SightClef.treble,
    this.initialSkill,
    this.audioFactory,
  });
  @override
  State<SightLab> createState() => _Setup();
}

class _Setup extends State<SightLab> {
  late int level = widget.initialLevel.clamp(1, 3);
  late SightSkill skill = SightSkill.values.firstWhere(
    (s) => s.label == widget.initialSkill,
    orElse: () => SightSkill.flash,
  );
  late SightClef? clef = widget.initialClef;
  bool clock = false;
  int rate = 75;
  late final audio = widget.audioFactory?.call() ?? TheoryAudio();
  late final AppLifecycleListener _life;
  bool playing = false;
  String? warning;
  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onHide: () => _update(() {}));
  }

  @override
  void dispose() {
    _life.dispose();
    audio.dispose();
    super.dispose();
  }

  void _update(VoidCallback edit) {
    audio.stop();
    setState(() {
      playing = false;
      warning = null;
      edit();
    });
  }

  void _listen(SightCard sample) {
    if (playing) {
      _update(() {});
      return;
    }
    setState(() {
      playing = true;
      warning = null;
    });
    unawaited(
      audio.play(sample.playback(beatMs: (60000 / rate).round()), (_) {}, (ok) {
        if (mounted) {
          setState(() {
            playing = false;
            if (!ok) warning = '示范播放中断，请再试。';
          });
        }
      }),
    );
  }

  void _start() {
    _update(() {});
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _Round(
          deck: SightDeck(skill, level, clef),
          clock: clock,
          bpm: rate,
          audioFactory: widget.audioFactory,
          onFinish: widget.onFinish,
        ),
      ),
    );
  }

  Widget _choices<T>(
    Iterable<T> values,
    T selected,
    String Function(T) label,
    void Function(T) edit,
  ) => Wrap(
    spacing: 7,
    runSpacing: 2,
    children: [
      for (final v in values)
        ChoiceChip(
          label: Text(label(v)),
          showCheckmark: false,
          selected: v == selected,
          selectedColor: _mint,
          onSelected: (_) => _update(() => edit(v)),
        ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final sample = SightDeck(
      skill,
      level,
      clef,
      random: Random(913 + level),
    ).draw(count: 1).first;
    final isPhrase = skill == SightSkill.phrase;
    return Scaffold(
      appBar: AppBar(title: const Text('读谱训练')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
              children: [
                const Text('今天想练什么？', style: _title),
                const SizedBox(height: 8),
                _choices(SightSkill.values, skill, (s) => s.label, (s) {
                  skill = s;
                  clock = false;
                }),
                const SizedBox(height: 14),
                const Text('谱号', style: _title),
                _choices<SightClef?>(
                  [...SightClef.values, null],
                  clef,
                  (c) => c?.name ?? '混合',
                  (c) => clef = c,
                ),
                Text(clef?.guide ?? '每轮轮换四种谱号。先认左边的谱号，再数线与间。', style: _body),
                const SizedBox(height: 16),
                const Text('难度', style: _title),
                _choices(
                  [1, 2, 3],
                  level,
                  (l) => _levels[l - 1],
                  (l) => level = l,
                ),
                Text(
                  switch (skill) {
                    SightSkill.flash ||
                    SightSkill.key => ['五线以内的自然音', '加入上、下加一间', '加入加线和升降号'],
                    SightSkill.ledger => ['加一线以内', '加二线以内', '加三线以内，含升降号'],
                    SightSkill.accidentals => [
                      '单个升降号',
                      '同一小节的保持与还原',
                      '换八度、跨小节与还原',
                    ],
                    SightSkill.phrase => [
                      '一小节，每拍一音',
                      '两小节，加入二分音符',
                      '两小节，加入成对八分音符与临时记号',
                    ],
                    SightSkill.interval => [
                      '看距离，数二度至八度',
                      '听辨前先读出二至六度的性质',
                      '加入七八度、增四度与减五度',
                    ],
                    SightSkill.chord => ['大、小三和弦', '加入增、减三和弦', '看低音辨原位与两种转位'],
                  }[level - 1],
                  style: _body,
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(isPhrase ? '跟拍视奏' : '限时挑战'),
                  subtitle: Text(
                    isPhrase
                        ? (clock ? '听四拍预备，按起音和音高评分。' : '按顺序弹奏，先把音读准。')
                        : '每题 ${_seconds(level, skill)} 秒，超时后可核对答案。',
                  ),
                  value: clock,
                  onChanged: (v) => _update(() => clock = v),
                ),
                if (isPhrase && clock)
                  _choices(_rates, rate, (r) => '$r BPM', (r) => rate = r),
                if (skill.keyboard)
                  const Text('可用屏幕或 MIDI 键盘。无需开启麦克风。', style: _body),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    color: _mint,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('先试读 · ${sample.clef.label}', style: _title),
                      const SizedBox(height: 4),
                      Text(skill.guide, style: _body),
                      SightStaff(card: sample),
                      Text(
                        sample.sequence,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(sample.why, style: _body),
                      TextButton.icon(
                        onPressed: () => _listen(sample),
                        icon: Icon(
                          playing ? Icons.stop : Icons.volume_up_outlined,
                        ),
                        label: Text(playing ? '停止示范' : '听示范'),
                      ),
                      if (warning != null) Text(warning!),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
          child: FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.play_arrow),
            label: Text('开始练习 · ${isPhrase ? 4 : 8} 题'),
          ),
        ),
      ),
    );
  }
}

int _seconds(int level, SightSkill skill) =>
    [8, 6, 4][level - 1] +
    (skill == SightSkill.chord || skill == SightSkill.interval ? 3 : 0);

class _Round extends StatefulWidget {
  final SightDeck deck;
  final bool clock;
  final int bpm;
  final TheoryAudio Function()? audioFactory;
  final void Function(String, int, int, int) onFinish;
  const _Round({
    required this.deck,
    required this.clock,
    required this.bpm,
    required this.audioFactory,
    required this.onFinish,
  });
  @override
  State<_Round> createState() => _RoundState();
}

class _RoundState extends State<_Round> {
  late final audio = widget.audioFactory?.call() ?? TheoryAudio();
  final midi = MidiInput();
  final monitor = KeyMonitor();
  final controller = ScrollController();
  late final AppLifecycleListener _life;
  late final StreamSubscription<MidiInputEvent> _input;
  final _held = <Object, int>{};
  final _typed = <int>[];
  final _live = <(int, int)>[];
  final _stopwatch = Stopwatch();
  final _wrong = <SightCard>[];
  final _results = <(SightClef, bool)>[];
  late List<SightCard> _cards;
  Timer? _timer;
  int _anchor = -1, _budget = 0, _delay = 0;
  int? _midiOrigin;
  bool hidden = false,
      paused = false,
      report = false,
      review = false,
      listening = false,
      running = false;
  String? selected, warning;
  SightTake? take;
  SightSkill get skill => widget.deck.skill;
  bool get beat => skill == SightSkill.phrase && widget.clock;
  bool get timer => widget.clock && !beat && !review;
  int get step => (60000 / widget.bpm).round();
  int get limit => _seconds(widget.deck.level, skill) * 10;
  int get elapsed => _anchor + _stopwatch.elapsedMilliseconds - 4 * step;
  SightCard get q => _cards[_results.length - (answered ? 1 : 0)];
  bool get answered => selected != null;
  int get hits => _results.length - _wrong.length;
  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onHide: () {
        hidden = true;
        _stop();
        setState(() {
          _held.clear();
          if (timer && !answered && !report) paused = true;
        });
      },
      onShow: () {
        hidden = false;
      },
    );
    _input = midi.events.listen(_event);
    _begin(false);
    if (skill.keyboard) {
      unawaited(monitor.prepare([for (int i = 32; i <= 88; i++) i]));
    }
  }

  @override
  void dispose() {
    _life.dispose();
    _timer?.cancel();
    _stopwatch.stop();
    unawaited(_input.cancel());
    midi.dispose();
    audio.dispose();
    monitor.dispose();
    controller.dispose();
    super.dispose();
  }

  void _stop() {
    _timer?.cancel();
    audio.stop();
    monitor.stop();
    _stopwatch.stop();
    running = false;
    listening = false;
  }

  void _begin(bool again) {
    _cards = again
        ? List.of(_wrong)
        : widget.deck.draw(count: skill == SightSkill.phrase ? 4 : 8);
    review = again;
    report = false;
    _results.clear();
    _wrong.clear();
    _next();
  }

  void _next() {
    _stop();
    // A keyboard can be removed by a correct touch before pointer up.
    // Keep hardware keys held until their explicit note-off arrives.
    _held.removeWhere((id, _) => id is int);
    _typed.clear();
    _live.clear();
    selected = null;
    warning = null;
    take = null;
    paused = false;
    _budget = limit;
    if (controller.hasClients) controller.jumpTo(0);
    if (timer) _countdown();
  }

  void _countdown() {
    _timer?.cancel();
    // The exact tick count prevents slow frames from extending a challenge.
    final base = _budget;
    _timer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted || answered || report || paused || hidden) {
        t.cancel();
        return;
      }
      setState(() => _budget = max(0, base - t.tick));
      if (_budget == 0) _submit('已超时', false);
    });
  }

  void _submit(String answer, bool correct) {
    if (answered || report) return;
    final card = q;
    _timer?.cancel();
    setState(() {
      selected = answer;
      if (!correct) _wrong.add(card);
      _results.add((card.clef, correct));
    });
    if (_results.length == _cards.length && !review) {
      widget.onFinish(skill.label, widget.deck.level, hits, _cards.length);
    }
    if (controller.hasClients) controller.jumpTo(0);
  }

  void _advance() {
    _stop();
    if (controller.hasClients) controller.jumpTo(0);
    setState(() {
      if (_results.length == _cards.length) {
        report = true;
      } else {
        _next();
      }
    });
  }

  void _event(MidiInputEvent e) {
    if (!mounted) return;
    final id = (e.channel, e.note);
    switch (e.type) {
      case MidiInputType.noteOn:
        if (ModalRoute.of(context)?.isCurrent != true) return;
        int ms = elapsed;
        if (running && e.timestampMicros > 0) {
          final stamp = e.timestampMicros ~/ 1000;
          if (_midiOrigin == null || (stamp - _midiOrigin! - ms).abs() > 120) {
            _midiOrigin = stamp - ms;
          }
          ms = stamp - _midiOrigin!;
        }
        _press(id, e.note, ms: ms, local: false);
      case MidiInputType.noteOff:
        _release(id);
      case MidiInputType.reset:
        setState(_held.clear);
      case MidiInputType.sustain:
        break;
    }
  }

  void _release(Object id) {
    if (mounted) setState(() => _held.remove(id));
  }

  void _press(Object id, int pitch, {int? ms, bool local = true}) {
    if (hidden ||
        paused ||
        answered ||
        report ||
        _held.containsKey(id) ||
        (beat && !running)) {
      return;
    }
    if (pitch < 21 || pitch > 108) return;
    final duplicate = _held.containsValue(pitch);
    setState(() => _held[id] = pitch);
    if (duplicate) return;
    if (local) monitor.play(pitch, 85);
    if (beat) {
      final time = ms ?? elapsed;
      if (_anchor < 0 || time < -180 || time >= q.bars * 4 * step) return;
      _live.add((time, pitch));
      return;
    }
    _typed.add(pitch);
    if (_typed.length == q.notes.length) {
      take = SightTake([..._typed], List.filled(_typed.length, null), 0);
      _submit('已弹奏', take!.passed(q));
    }
  }

  void _track() {
    _stop();
    if (controller.hasClients) controller.jumpTo(0);
    setState(() {
      running = true;
      warning = null;
      _anchor = -1;
      _midiOrigin = null;
      _delay = LatencySettings.instance.delayMs;
      _live.clear();
    });
    unawaited(
      audio.play(
        q.metronome(step),
        (ms) {
          if (!mounted || !running) return;
          setState(() {
            _anchor = ms - _delay;
            _stopwatch
              ..reset()
              ..start();
          });
        },
        (ok) {
          if (!mounted || !running) return;
          _stopwatch.stop();
          setState(() {
            running = false;
            if (!ok || _anchor < 4 * step) {
              warning = '节拍中断，请重新开始。';
            } else if (_live.isEmpty) {
              warning = '没有收到琴键输入，请再试一次。';
            } else {
              take = SightTake.match(q, step, _live);
            }
          });
          if (take != null) _submit('跟拍完成', take!.passed(q));
        },
      ),
    );
  }

  void _compare(TheoryClip clip) {
    if (listening) {
      setState(_stop);
      return;
    }
    setState(() {
      listening = true;
      warning = null;
    });
    unawaited(
      audio.play(clip, (_) {}, (ok) {
        if (mounted) {
          setState(() {
            listening = false;
            if (!ok) warning = '播放中断，请重试。';
          });
        }
      }),
    );
  }

  Future<void> _connect() async {
    if (timer && !answered) {
      _timer?.cancel();
      setState(() => paused = true);
    }
    _held.clear();
    await showMidiPicker(context, midi);
    if (!mounted) return;
    setState(() => _held.clear());
  }

  String get _cue {
    if (!running) return '预备四拍 · ${widget.bpm} BPM';
    if (_anchor < 0) return '准备中…';
    if (elapsed < 0) return '预备  ${(-elapsed / step).ceil()}';
    return '第 ${min(q.bars, elapsed ~/ (step * 4) + 1)} 小节 · ${elapsed ~/ step % 4 + 1} 拍';
  }

  int? get _focus {
    if (answered || !skill.keyboard) return null;
    if (!beat) return _typed.length;
    if (!running || elapsed < 0) return null;
    return q.notes.lastIndexWhere((n) => n.at * step / 2 <= elapsed);
  }

  Widget _music() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
    ),
    child: SightStaff(
      card: q,
      compact: skill.keyboard && MediaQuery.sizeOf(context).height < 620,
      focus: _focus,
      marked: take == null
          ? null
          : [for (final (i, n) in q.notes.indexed) take!.played[i] == n.midi],
    ),
  );

  Widget _board() {
    final (a, b) = q.clef.range(widget.deck.level);
    return LayoutBuilder(
      builder: (_, area) {
        final short = MediaQuery.sizeOf(context).height < 460;
        return SizedBox(
          height: short ? 108 : 178,
          child: PlayableKeys(
            low: a,
            high: b,
            pressed: _held.values.toSet(),
            target: null,
            reveal: false,
            down: (id, p) => _press(id, p),
            up: _release,
          ),
        );
      },
    );
  }

  Widget _questions() => ListView(
    controller: controller,
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
    children: [
      if (!running)
        Text('${q.clef.label} · ${q.prompt}', style: _title)
      else
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text('${q.clef.label} · $_cue', style: _title),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.stop_circle_outlined),
              tooltip: '停止',
              onPressed: () => setState(_stop),
            ),
          ],
        ),
      const SizedBox(height: 6),
      _music(),
      if (!answered && timer) ...[
        const SizedBox(height: 8),
        LinearProgressIndicator(value: _budget / limit, minHeight: 5),
        Text(
          '还剩 ${(_budget / 10).ceil()} 秒',
          textAlign: TextAlign.end,
          style: _body,
        ),
      ],
      if (answered)
        ..._feedback()
      else if (!skill.keyboard) ...[
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (_, area) => Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in q.options)
                SizedBox(
                  width: (area.maxWidth - 8) / 2,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 52),
                      padding: const EdgeInsets.all(5),
                    ),
                    onPressed: () => _submit(option, option == q.answer),
                    child: Text(spoken(option), textAlign: TextAlign.center),
                  ),
                ),
            ],
          ),
        ),
      ] else ...[
        if (running)
          const SizedBox.shrink()
        else if (beat) ...[
          const SizedBox(height: 10),
          Text(_cue, textAlign: TextAlign.center, style: _title),
          FilledButton.tonalIcon(
            onPressed: _track,
            icon: const Icon(Icons.timer_outlined),
            label: const Text('开始跟拍'),
          ),
          Text(
            '每个音需在拍点前后 ${min(180, (step * .24).floor())} 毫秒内按下。设备延迟会影响结果。',
            style: _body,
          ),
        ] else if (skill == SightSkill.phrase)
          Row(
            children: [
              Expanded(
                child: Text(
                  '已弹 ${_typed.length} / ${q.notes.length} 音',
                  style: _body,
                ),
              ),
              TextButton(
                onPressed: _typed.isEmpty
                    ? null
                    : () => setState(_typed.removeLast),
                child: const Text('退一音'),
              ),
            ],
          )
        else
          const Text('找到对应的琴键，留意八度。', style: _body),
        ListenableBuilder(
          listenable: midi,
          builder: (_, _) => Text(
            midi.error ??
                (midi.connected ? '已接入 ${midi.name}' : '可在屏幕上按键，或连接 MIDI 键盘。'),
            style: _body,
          ),
        ),
      ],
      if (warning != null) Text(warning!, style: _body),
      if (!answered && !running)
        TextButton(
          onPressed: () => _submit('已跳过', false),
          child: const Text('看答案 · 记入错题'),
        ),
    ],
  );

  List<Widget> _feedback() {
    final right = _results.last.$2;
    final result = take;
    return [
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: right ? _mint : _sand,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              right
                  ? '读对了'
                  : selected == '已超时'
                  ? '时间到'
                  : '再看一遍',
              style: _title,
            ),
            if (!skill.keyboard)
              Text(
                '${right ? "" : "你的答案  ${spoken(selected!)}\n"}正确答案  ${spoken(q.answer)}',
              ),
            if (skill.keyboard || q.together || q.notes.length > 1)
              Text('谱上是  ${q.sequence}'),
            if (result != null) ...[
              Text(
                '你弹了  ${result.played.map((n) => n == null ? "—" : spoken(pitchLabel(n))).join("  ")}',
              ),
              if (beat) ...[
                Text(
                  '按键相差（毫秒）  ${result.offset.map((n) => n == null
                      ? "—"
                      : n < 0
                      ? "$n"
                      : "+$n").join("  ")}',
                ),
                Text(
                  '负数表示提前，正数表示偏晚。漏音 ${result.played.where((v) => v == null).length} 个，额外按键 ${result.extras} 次。',
                ),
              ],
              if (q.notes.any((n) => n.change == -1))
                const Text('黑键可能显示等音，如降 B 和升 A 是同一个键。'),
            ],
            const SizedBox(height: 6),
            Text(q.why, style: _body),
          ],
        ),
      ),
      Wrap(
        spacing: 10,
        children: [
          TextButton.icon(
            onPressed: () => _compare(q.playback(beatMs: step)),
            icon: Icon(listening ? Icons.stop : Icons.volume_up_outlined),
            label: Text(listening ? '停止' : '听正确答案'),
          ),
          if (q.together && !listening)
            TextButton(
              onPressed: () => _compare(q.playback(split: true)),
              child: const Text('分开听'),
            ),
        ],
      ),
    ];
  }

  Widget _result() => ListView(
    controller: controller,
    padding: const EdgeInsets.all(18),
    children: [
      Container(
        decoration: BoxDecoration(
          color: _ink,
          borderRadius: BorderRadius.circular(18),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_levels[widget.deck.level - 1]} · ${skill.label}',
              style: const TextStyle(color: _mint),
            ),
            Text(
              '$hits / ${_cards.length} 题正确',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: hits / _cards.length,
              color: _sand,
              backgroundColor: Colors.white30,
            ),
            const SizedBox(height: 14),
            for (final c in _results.map((r) => r.$1).toSet())
              Text(
                '${c.label}   ${_results.where((r) => r.$1 == c && r.$2).length} / ${_results.where((r) => r.$1 == c).length}',
                style: const TextStyle(color: _mint),
              ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Text(
        _wrong.isEmpty
            ? '本轮全部读对。试试下一种谱号或加快读谱速度。'
            : '先复练${_wrong.first.clef.label}。${_wrong.first.clef.guide}',
        style: _body,
      ),
      if (review) const Text('本轮是错题回练，保留首次训练成绩。', style: _body),
      const SizedBox(height: 18),
      if (_wrong.isNotEmpty)
        FilledButton.icon(
          onPressed: () => setState(() => _begin(true)),
          icon: const Icon(Icons.replay),
          label: Text('错题重练 · ${_wrong.length} 题'),
        ),
      FilledButton.tonal(
        onPressed: () => setState(() => _begin(false)),
        child: const Text('换一组新题'),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('调整训练'),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        report
            ? '${review ? "复练" : "训练"}结果'
            : '${skill.label}  ${min(_results.length + (answered ? 0 : 1), _cards.length)}/${_cards.length}',
        style: const TextStyle(fontSize: 17),
      ),
      actions: [
        if (!report && skill.keyboard)
          ListenableBuilder(
            listenable: midi,
            builder: (_, _) => TextButton.icon(
              onPressed: running ? null : _connect,
              icon: Icon(midi.connected ? Icons.usb : Icons.piano_outlined),
              label: Text(midi.connected ? '已连接' : 'MIDI'),
            ),
          ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: report
              ? _result()
              : paused
              ? FilledButton(
                  onPressed: () {
                    setState(() => paused = false);
                    _countdown();
                  },
                  child: const Text('继续挑战'),
                )
              : _questions(),
        ),
      ),
    ),
    bottomNavigationBar: report || paused
        ? null
        : SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 3, 12, 8),
              child: answered
                  ? FilledButton(
                      onPressed: _advance,
                      child: Text(
                        _results.length == _cards.length ? '查看成绩' : '下一题',
                      ),
                    )
                  : skill.keyboard
                  ? _board()
                  : const SizedBox.shrink(),
            ),
          ),
  );
}
