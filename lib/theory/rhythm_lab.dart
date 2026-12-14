import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

import '../core/audio/latency_calibration.dart';
import 'pulse_pattern.dart';
import 'theory_audio.dart';
import 'theory_rhythm.dart' show TapStatus;

const _ink = Color(0xff173f37),
    _mint = Color(0xffdbeee4),
    _green = Color(0xff14634f),
    _rust = Color(0xff9b4420);
const _names = ['八分音符', '十六分音符', '复拍子'];
const _count = ['一、和', '一、哒、和、哒', '一、啦、哩'];

enum _Play { model, tryIt, mine }

class RhythmLab extends StatefulWidget {
  final void Function(String skill, int level, int correct, int total) onFinish;
  final int initialLevel;
  final String? initialSkill;
  final TheoryAudio? audio;
  final Random? random;
  const RhythmLab({
    super.key,
    required this.onFinish,
    this.initialLevel = 1,
    this.initialSkill,
    this.audio,
    this.random,
  });
  @override
  State<RhythmLab> createState() => _RhythmLabState();
}

class _RhythmLabState extends State<RhythmLab> {
  late int level = widget.initialLevel.clamp(1, 3);
  late int mode = max(0, rhythmSkills.indexOf(widget.initialSkill ?? ''));
  late final rng = widget.random ?? Random();
  late final audio = widget.audio ?? TheoryAudio();
  late final AppLifecycleListener life;
  final scroll = ScrollController();
  final clock = Stopwatch();
  final pos = ValueNotifier<int?>(null);
  final taps = <int>[], boxes = <int>{};
  final errors = <PulsePattern>[];
  var items = <PulsePattern>[];
  int bpm = 72, index = 0, generation = 0, anchor = 0, delay = 0;
  bool retrying = false, done = false, heard = false;
  _Play? playing;
  PulseReport? report;
  Timer? ticker;
  String? error;
  PulsePattern get q => items[index];
  bool get writing => mode == 2;
  bool get showing => mode == 0 || report != null;
  bool get active => playing == _Play.tryIt;
  int get elapsed => anchor + clock.elapsedMilliseconds;
  List<int> get written => (boxes.toList()..sort()).map(q.at).toList();

  @override
  void initState() {
    super.initState();
    life = AppLifecycleListener(
      onHide: () {
        if (mounted && playing != null) setState(_stop);
      },
    );
  }

  @override
  void dispose() {
    life.dispose();
    generation++;
    ticker?.cancel();
    audio.dispose();
    scroll.dispose();
    pos.dispose();
    super.dispose();
  }

  void _stop() {
    generation++;
    ticker?.cancel();
    ticker = null;
    clock.stop();
    audio.stop();
    playing = null;
    pos.value = null;
  }

  void _reset() {
    _stop();
    heard = false;
    error = null;
    report = null;
    taps.clear();
    boxes.clear();
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void _start({bool repeat = false}) {
    setState(() {
      if (repeat) {
        items = List.of(errors);
      } else {
        final unique = <String, PulsePattern>{};
        while (unique.length < 5) {
          final p = PulsePattern.make(rng, level, bpm);
          unique[p.key] = p;
        }
        items = unique.values.toList();
      }
      errors.clear();
      done = false;
      retrying = repeat;
      index = 0;
      _reset();
    });
  }

  void _grade() {
    if (report != null) return;
    report = q.evaluate(writing ? written : taps, exact: writing);
    if (!report!.passed) errors.add(q);
    if (index + 1 == items.length && !retrying) {
      widget.onFinish(
        rhythmSkills[mode],
        level,
        items.length - errors.length,
        items.length,
      );
    }
  }

  void _next() {
    setState(() {
      _reset();
      if (index == items.length - 1) {
        done = true;
      } else {
        index++;
      }
    });
  }

  void _play(_Play action) {
    _stop();
    final ticket = generation;
    delay = LatencySettings.instance.delayMs;
    setState(() {
      error = null;
      playing = action;
      if (active) taps.clear();
    });
    final clip = q.clip(switch (action) {
      _Play.model => q.onsets,
      _Play.tryIt => const [],
      _Play.mine => writing ? written : taps,
    });
    unawaited(
      audio.play(
        clip,
        (ms) {
          if (!mounted || ticket != generation) return;
          anchor = ms - delay - q.intro;
          clock
            ..reset()
            ..start();
          pos.value = elapsed;
          ticker ??= Timer.periodic(const Duration(milliseconds: 32), (_) {
            if (ticket == generation) pos.value = elapsed;
          });
        },
        (ok) {
          if (!mounted || ticket != generation) return;
          final ready = clock.isRunning && elapsed >= 0;
          setState(() {
            _stop();
            if (!ok || (action == _Play.tryIt && !ready)) {
              error = '播放中断或没有收到拍点，请重新开始。';
            } else if (action == _Play.model) {
              heard = true;
            } else if (action == _Play.tryIt) {
              if (taps.isEmpty) {
                error = '没有收到点按。这次不计分，听完预备拍再试一次。';
              } else {
                _grade();
              }
            }
          });
        },
      ),
    );
  }

  void _tap() {
    if (!active || !clock.isRunning || taps.length >= 96) return;
    final ms = elapsed;
    if (ms < -q.step / 2 || ms >= q.end) return;
    setState(() => taps.add(ms));
  }

  Widget _setup() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        '把拍子分小，再连成两小节',
        style: TextStyle(
          fontSize: 21,
          color: _ink,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 14),
      for (final (i, skill) in rhythmSkills.indexed)
        Card(
          color: mode == i ? _mint : Colors.white,
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            selected: mode == i,
            title: Text(skill),
            subtitle: Text(
              ['照着起音格，跟木鱼声打节奏。', '听钢琴示范，再凭记忆拍回来。', '听完两小节，填出每个音的起点。'][i],
            ),
            trailing: Icon(
              mode == i ? Icons.check_circle : Icons.circle_outlined,
            ),
            onTap: () => setState(() => mode = i),
          ),
        ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 6,
        children: [
          for (final (i, name) in _names.indexed)
            ChoiceChip(
              showCheckmark: false,
              label: Text(name),
              selected: i + 1 == level,
              onSelected: (_) => setState(() => level = i + 1),
            ),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        [
          '把一拍分成两格。先数「一、和、二、和」，再试只拍每个「和」。',
          '一拍均分成四格。第 1、4 格各点一次，听附点八分音符接十六分音符的长短关系。',
          '6/8、9/8、12/8 每三个八分音符组成一个大拍。每拍数「一、啦、哩」，先重读第一个字。',
        ][level - 1],
        style: const TextStyle(height: 1.6),
      ),
      const SizedBox(height: 14),
      Text('每分钟 $bpm ${level == 3 ? "大" : ""}拍'),
      Slider(
        value: bpm.toDouble(),
        min: 48,
        max: 96,
        divisions: 8,
        label: '$bpm',
        onChanged: (v) => setState(() => bpm = v.round()),
      ),
      FilledButton.icon(
        onPressed: _start,
        icon: const Icon(Icons.play_arrow),
        label: const Text('开始训练 · 5 题'),
      ),
      const SizedBox(height: 10),
      Text(
        writing
            ? '每题只写起音，无需区分延音与休止。可先回听自己的填写，再核对。'
            : '先听一小节预备。只在起音处点按，休止和延音不用点。跟拍判定使用设备的延迟补偿。',
      ),
    ],
  );

  Widget _grid(int? ms) {
    final cell = ms == null ? -1 : q.cellAt(ms);
    return Column(
      children: [
        for (int m = 0; m < 2; m++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '第 ${m + 1} 小节',
                  style: const TextStyle(fontSize: 12, color: _ink),
                ),
                const SizedBox(height: 4),
                LayoutBuilder(
                  builder: (_, box) {
                    final columns = box.maxWidth / q.bar < 30
                        ? (q.pulses / 2).ceil()
                        : q.pulses;
                    return Wrap(
                      runSpacing: 5,
                      children: [
                        for (int beat = 0; beat < q.pulses; beat++)
                          SizedBox(
                            width: box.maxWidth / columns,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Row(
                                children: [
                                  for (int j = 0; j < q.division; j++)
                                    Expanded(
                                      child: _cell(
                                        m * q.bar + beat * q.division + j,
                                        cell,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _cell(int i, int current) {
    final bad =
        report != null &&
        (report!.surplus.contains(i) ||
            (q.cells[i] && report!.status[i] != TapStatus.onTime));
    final on = showing ? q.cells[i] : boxes.contains(i);
    final editable = writing && heard && report == null && playing == null;
    final label =
        '第 ${i ~/ q.bar + 1} 小节，第 ${i % q.bar ~/ q.division + 1} 拍，第 ${i % q.division + 1} 格';
    return Semantics(
      label: label,
      selected: on,
      button: editable,
      child: InkWell(
        key: ValueKey('pulse-$i'),
        onTap: editable
            ? () => setState(() {
                if (!boxes.add(i)) boxes.remove(i);
              })
            : null,
        child: Container(
          height: 48,
          margin: const EdgeInsets.only(right: 1),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            color: bad
                ? _rust
                : on
                ? _green
                : i % q.division == 0
                ? _mint
                : const Color(0xffebeeeb),
            border: current == i
                ? Border.all(width: 3, color: const Color(0xffecab44))
                : null,
          ),
          child: Icon(
            on
                ? Icons.circle
                : bad
                ? Icons.close
                : Icons.remove,
            size: on ? 13 : 16,
            color: on || bad ? Colors.white : const Color(0xff697a73),
          ),
        ),
      ),
    );
  }

  Widget _exercise() {
    final result = report;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${retrying ? "复练" : rhythmSkills[mode]}  ·  ${index + 1} / ${items.length}',
          style: const TextStyle(color: _green, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          '${q.meter} 拍   ·   $bpm BPM',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
        ),
        Text('以${q.pulseName}为一拍，每拍数「${_count[level - 1]}」。'),
        const SizedBox(height: 10),
        ValueListenableBuilder<int?>(
          valueListenable: pos,
          builder: (_, ms, child) {
            if (!showing && !writing) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text('先听第一小节，记住重拍之后的起音。答完再看标准节奏。'),
              );
            }
            return _grid(ms);
          },
        ),
        if (showing || writing)
          Text(
            result != null
                ? '圆点为标准起音，橙色为需要复习的位置。'
                : writing
                ? '听完示范，点格子写入起音，再点一次撤销。'
                : '每个圆点敲一次。短横线只数拍，不要点。',
          ),
        if (error != null) Text(error!, style: const TextStyle(color: _rust)),
        const SizedBox(height: 10),
        if (playing != null)
          OutlinedButton.icon(
            onPressed: () => setState(_stop),
            icon: const Icon(Icons.stop),
            label: const Text('停止'),
          )
        else ...[
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _play(_Play.model),
                icon: const Icon(Icons.volume_up_outlined),
                label: Text(heard ? '重听示范' : '听示范'),
              ),
              if (writing
                  ? boxes.isNotEmpty
                  : taps.isNotEmpty && result != null)
                TextButton(
                  onPressed: () => _play(_Play.mine),
                  child: const Text('听我的节奏'),
                ),
              if (writing && boxes.isNotEmpty && result == null)
                TextButton(
                  onPressed: () => setState(boxes.clear),
                  child: const Text('清空'),
                ),
            ],
          ),
          if (result == null && (heard || showing))
            FilledButton(
              onPressed: writing
                  ? (boxes.isEmpty ? null : () => setState(_grade))
                  : () => _play(_Play.tryIt),
              child: Text(writing ? '核对节奏' : '开始点拍'),
            ),
        ],
        if (result != null) ...[
          const SizedBox(height: 12),
          Text(
            result.passed ? '节奏正确' : '再对照听一遍',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 19,
              color: result.passed ? _green : _rust,
            ),
          ),
          Text(
            [
              if (!writing)
                '抢拍 ${result.count(TapStatus.early)} · 拖拍 ${result.count(TapStatus.late)}',
              '漏掉 ${result.count(TapStatus.missed)} · 多出 ${result.extras}',
            ].join(' · '),
          ),
          if (!writing) Text('每个起音前后 ${q.tolerance} 毫秒以内算合拍。'),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _next,
            child: Text(index + 1 == items.length ? '查看结果' : '下一题'),
          ),
        ],
      ],
    );
  }

  Widget _pad() => Semantics(
    label: '点按节奏',
    button: true,
    onTap: _tap,
    child: Listener(
      onPointerDown: (_) => _tap(),
      child: Container(
        height: 86,
        color: _ink,
        alignment: Alignment.center,
        child: ValueListenableBuilder<int?>(
          valueListenable: pos,
          builder: (_, ms, child) {
            final step = ms == null ? null : q.cellAt(ms);
            return FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                step == null
                    ? '准备中…'
                    : step < 0
                    ? '预备 ${(-step / q.division).ceil()}'
                    : step >= q.cells.length
                    ? '结束'
                    : '点按  ·  第 ${step ~/ q.bar + 1} 小节  第 ${(step % q.bar) ~/ q.division + 1} 拍',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
  Widget _results() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        '${rhythmSkills[mode]} · ${_names[level - 1]}',
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      ),
      Text('本轮正确 ${items.length - errors.length} / ${items.length} 题'),
      const SizedBox(height: 14),
      if (errors.isNotEmpty)
        FilledButton(
          onPressed: () => _start(repeat: true),
          child: Text('再练 ${errors.length} 处难点'),
        ),
      OutlinedButton(onPressed: () => _start(), child: const Text('再来五题')),
      TextButton(
        onPressed: () => setState(() {
          _reset();
          items = [];
          done = false;
        }),
        child: const Text('更换练习'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('完成训练'),
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('节奏训练')),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 26),
                  children: [
                    items.isEmpty
                        ? _setup()
                        : done
                        ? _results()
                        : _exercise(),
                  ],
                ),
              ),
              if (active) _pad(),
            ],
          ),
        ),
      ),
    ),
  );
}
