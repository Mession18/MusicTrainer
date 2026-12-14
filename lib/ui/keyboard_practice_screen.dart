import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../core/audio/key_monitor.dart';
import '../core/audio/tone_audio_service.dart';
import '../core/instruments/keyboard_progress.dart';
import '../core/instruments/keyboard_study.dart';
import '../core/instruments/midi_input.dart';
import 'instrument_map.dart';
import 'keyboard_surface.dart';
import 'midi_picker.dart';

enum _Phase { step, preparing, count, demo, timed, report }

class KeyboardPracticeScreen extends StatefulWidget {
  final KeyboardStudy study;
  final KeyboardStudy? excerpt;
  final KeyboardProgress? progress;
  final ToneAudioService? audio;
  final double speed;
  const KeyboardPracticeScreen({
    super.key,
    required this.study,
    this.excerpt,
    this.progress,
    this.audio,
    this.speed = 1,
  }) : assert(speed > 0 && speed < double.infinity);
  @override
  State<KeyboardPracticeScreen> createState() => _KeyboardPracticeScreenState();
}

class _KeyboardPracticeScreenState extends State<KeyboardPracticeScreen> {
  final _midi = MidiInput();
  final _monitor = KeyMonitor();
  late final _tones = widget.audio ?? ToneAudioService();
  late final _progress = widget.progress ?? KeyboardProgress.shared;
  final _clock = Stopwatch();
  final _subscriptions = <StreamSubscription<Object?>>[];
  late final AppLifecycleListener _life;
  late final KeyboardStudy? _focus = widget.study.focus;
  late KeyboardStudy _study = widget.excerpt ?? widget.study;
  late KeyboardRun _run = KeyboardRun(_study);
  late double _bpm = _study.score.tempoBpm * widget.speed;
  _Phase _phase = _Phase.step;
  Timer? _ticker;
  Completer<void>? _countWait;
  int _ticket = 0, _count = 0, _demoAt = 0;
  int? _wrong;
  bool _hidden = false;
  bool _reveal = true, _monitorMidi = false;
  final _pedals = <int>{};
  bool get _playing => _phase == _Phase.timed || _phase == _Phase.demo;
  bool get _busy =>
      _playing || _phase == _Phase.preparing || _phase == _Phase.count;
  String? _error;
  int _epochMs = 0;
  int get _elapsed => _epochMs + _clock.elapsedMilliseconds;
  int? _midiOrigin;
  int get _low =>
      math.max(21, math.min(_study.low, (_study.low + _study.high) ~/ 2 - 6));
  int get _high =>
      math.min(108, math.max(_study.high, (_study.low + _study.high) ~/ 2 + 6));

  @override
  void initState() {
    super.initState();
    unawaited(_progress.initialize());
    unawaited(_monitor.prepare([for (int p = _low; p <= _high; p++) p]));
    _life = AppLifecycleListener(
      onShow: () => _hidden = false,
      onHide: () {
        _hidden = true;
        if (!mounted) return;
        if (_busy) {
          _stop();
        }
        setState(() {
          _run.clear();
          _pedals.clear();
          _wrong = null;
        });
        _monitor.stop();
      },
    );
    _subscriptions.addAll([
      _midi.events.listen(_input),
      _tones.onScorePositionChanged.listen((pos) {
        if (!_playing) return;
        final ms = pos.inMilliseconds;
        if (ms >= _epochMs && ms < _elapsed + 1000) {
          _epochMs = ms;
          _clock
            ..reset()
            ..start();
          _tick();
        }
      }),
      _tones.onScorePlayerComplete.listen((_) {
        if (_phase == _Phase.demo) {
          _stop();
        } else if (_phase == _Phase.timed) {
          _run.end();
          _report();
        }
      }),
      _tones.onPlaybackError.listen((msg) {
        if (mounted && _busy) {
          _stop(message: msg);
        }
      }),
    ]);
  }

  void _halt() {
    _ticket++;
    _ticker?.cancel();
    _countWait?.complete();
    _countWait = null;
    _clock
      ..stop()
      ..reset();
    _midiOrigin = null;
    _epochMs = 0;
    _monitor.stop();
    unawaited(_tones.stop());
  }

  @override
  void dispose() {
    _life.dispose();
    for (final sub in _subscriptions) {
      unawaited(sub.cancel());
    }
    _midi.dispose();
    _halt();
    _monitor.dispose();
    super.dispose();
  }

  void _stop({KeyboardStudy? study, String? message}) {
    _halt();
    setState(() {
      _study = study ?? _study;
      _phase = _Phase.step;
      _run = KeyboardRun(_study, speed: _bpm);
      _wrong = null;
      _error = message;
    });
  }

  void _report() {
    if (_phase == _Phase.report) return;
    _ticker?.cancel();
    _ticket++;
    _clock.stop();
    if (_playing) unawaited(_tones.stop());
    unawaited(_progress.finish(_run));
    setState(() => _phase = _Phase.report);
  }

  void _tick() {
    if (!_playing || !mounted) return;
    final ms = _elapsed;
    if (_phase == _Phase.demo) {
      final times = _run.times;
      var i = _demoAt;
      while (i + 1 < times.length && ms >= times[i + 1]) {
        i++;
      }
      if (_demoAt != i) setState(() => _demoAt = i);
      return;
    }
    final before = _run.index;
    _run.advance(ms);
    // Wait for the player's completion. The last onset may be followed by
    // several beats of sustained notes and rests, even in a one-bar excerpt.
    if (_run.index != before) setState(() => _wrong = null);
  }

  Future<void> _listen() async {
    if (_study.hands.length != 2) return _play(true);
    final right = _study.handDemo(leftHand: false);
    final left = _study.handDemo(leftHand: true);
    final selected = await _sheet<KeyboardStudy>(
      context,
      (ctx) => ListView(
        shrinkWrap: true,
        children: [
          const ListTile(
            title: Text('示范声部'),
            subtitle: Text('分手听完后，仍按双手合奏练习。'),
          ),
          for (final (label, source) in [
            ('听双手', _study),
            ('只听右手', right),
            ('只听左手', left),
          ])
            ListTile(
              leading: const Icon(Icons.headphones),
              title: Text(label),
              enabled: source != null,
              subtitle: source == null ? const Text('这一段没有起音') : null,
              onTap: () => Navigator.pop(ctx, source),
            ),
        ],
      ),
    );
    if (mounted && selected != null) await _play(true, example: selected);
  }

  Future<void> _play(bool demo, {KeyboardStudy? example}) async {
    _halt();
    final request = _ticket;
    final source = example ?? _study;
    final s = source.score;
    final (a, b) = source.range;
    final bar = s.measures.firstWhere(
      (m) => m.number == s.allNotes[a].measureNumber,
    );
    setState(() {
      _error = null;
      _wrong = null;
      _demoAt = 0;
      _run = KeyboardRun(source, timed: !demo, speed: _bpm);
      _phase = _Phase.preparing;
    });
    try {
      final track = demo ? source.track : const <Never>[];
      await _tones.prepareScore(
        s,
        tempoBpm: _bpm,
        startIndex: a,
        endIndex: b,
        piano: track,
        pianoVolume: .9,
        includeMelody: false,
        includeMetronome: !demo,
      );
      if (!mounted || request != _ticket) return;
      if (!demo) {
        final speed = s.timeline.bpmAt(source.from, _bpm);
        final watch = Stopwatch()..start();
        final pulses = bar.timeSignatureNumerator.clamp(1, 8);
        double beats = 0;
        for (int i = 0; i < pulses; i++) {
          setState(() {
            _phase = _Phase.count;
            _count = pulses - i;
          });
          final pulse = bar.countInBefore(source.from, pulses - i);
          beats += pulse.duration;
          unawaited(_tones.playClick(isDownbeat: pulse.number == 1));
          final wait = _countWait = Completer<void>();
          _ticker = Timer(
            Duration(
              microseconds: math.max(
                0,
                (60000000 * beats / speed).round() - watch.elapsedMicroseconds,
              ),
            ),
            () {
              _countWait = null;
              wait.complete();
            },
          );
          await wait.future;
          if (!mounted || request != _ticket) return;
        }
      }
      final ok = await _tones.playScore(
        s,
        tempoBpm: _bpm,
        startIndex: a,
        endIndex: b,
        piano: track,
        pianoVolume: .9,
        includeMelody: false,
        includeMetronome: !demo,
      );
      if (!mounted || request != _ticket) return;
      if (!ok) {
        _stop(message: _tones.lastError ?? '播放失败，请重试');
        return;
      }
      _clock
        ..reset()
        ..start();
      _epochMs = 0;
      _midiOrigin = null;
      setState(() {
        if (demo && _run.times.first > 0) _demoAt = -1;
        _phase = demo ? _Phase.demo : _Phase.timed;
      });
      _ticker = Timer.periodic(
        const Duration(milliseconds: 24),
        (_) => _tick(),
      );
    } on Object catch (_) {
      if (mounted && request == _ticket) _stop(message: '无法播放这一段，请检查音频输出。');
    }
  }

  void _input(MidiInputEvent e) {
    if (!mounted) return;
    if (e.type == MidiInputType.reset) {
      if (!_midi.connected && _busy && _run.timed) {
        _stop(message: '键盘连接中断，本轮不记成绩。重新连接或改用触屏后再跟拍。');
      }
      setState(() {
        _run.releaseMidi(e.channel);
        if (e.channel == 0) {
          _pedals.clear();
          _midiOrigin = null;
        } else {
          _pedals.remove(e.channel);
        }
      });
      return;
    }
    // Ignore new attacks behind a dialog, but always release held keys.
    if ((e.type == MidiInputType.noteOn ||
            (e.type == MidiInputType.sustain && e.sustain)) &&
        (_hidden || ModalRoute.of(context)?.isCurrent != true)) {
      return;
    }
    final owner = (e.channel, e.note);
    switch (e.type) {
      case MidiInputType.noteOn:
        int ms = _elapsed;
        // Native timestamps retain spacing when Android delivers several
        // attacks in one batch. Re-anchor on a large discontinuity.
        if (_phase == _Phase.timed && e.timestampMicros > 0) {
          final stamp = e.timestampMicros ~/ 1000;
          if (_midiOrigin == null || (stamp - _midiOrigin! - ms).abs() > 120) {
            _midiOrigin = stamp - ms;
          }
          ms = stamp - _midiOrigin!;
        }
        _down(owner, e.note, ms: ms, velocity: e.velocity, sound: _monitorMidi);
      case MidiInputType.noteOff:
        _up(owner);
      case MidiInputType.sustain:
        setState(() {
          if (e.sustain) {
            _pedals.add(e.channel);
          } else {
            _pedals.remove(e.channel);
          }
        });
      case MidiInputType.reset:
        break;
    }
  }

  void _down(
    Object id,
    int pitch, {
    int? ms,
    int velocity = 86,
    bool sound = true,
  }) {
    if (_phase != _Phase.step && _phase != _Phase.timed) return;
    if (_run.done || _hidden) return;
    if (sound && _tones.isAudioEnabled) _monitor.play(pitch, velocity);
    setState(() {
      final hit = _run.press(id, pitch, ms ?? _elapsed);
      _wrong = !hit && _run.current?.keys.contains(pitch) == false
          ? pitch
          : null;
    });
    if (_run.done && !_run.timed) _report();
  }

  void _up(Object id) {
    if (mounted) setState(() => _run.release(id));
  }

  Future<void> _midiMenu() async {
    if (_busy) _stop();
    _run.clear();
    await showMidiPicker(context, _midi);
    if (mounted) {
      setState(() {
        _run.clear();
        _pedals.clear();
      });
    }
  }

  Future<T?> _sheet<T>(BuildContext context, WidgetBuilder builder) =>
      showModalBottomSheet<T>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        isScrollControlled: true,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .82,
        ),
        builder: builder,
      );

  String _section(KeyboardStudy study) {
    final span = study.bars;
    if (span == null) return '全曲';
    final (first, last) = span;
    if (first == last) return '单练 · 第 $first 小节';
    final tag = span == _focus?.bars ? '重点段' : '选段';
    return '$tag · 第 $first–$last 小节';
  }

  void _select(KeyboardStudy study) {
    if (identical(study, _focus)) {
      _bpm = study.score.tempoBpm * .75;
    } else if (study.bars == null) {
      _bpm = study.score.tempoBpm;
    }
    _stop(study: study);
  }

  Future<void> _chooseBar() async {
    if (_busy) _stop();
    final options = widget.study.attacks.map((a) => a.bar).toSet().toList();
    final selected = await _sheet<KeyboardStudy>(context, (ctx) {
      void pick(KeyboardStudy choice) => Navigator.pop(ctx, choice);
      final shortcuts = [
        for (final timed in [false, true])
          if (_progress.result(_study.id, timed: timed)?.reviewBar
              case final int bar)
            if (options.contains(bar))
              ListTile(
                leading: const Icon(Icons.history),
                title: Text('上次${timed ? "跟拍" : "逐组"}难点 · 第 $bar 小节'),
                onTap: () => pick(widget.study.onlyBar(bar)),
              ),
        ListTile(
          leading: const Icon(Icons.library_music_outlined),
          title: const Text('回到全曲'),
          selected: _study.bars == null,
          onTap: () => pick(widget.study),
        ),
        if (_focus case final focus?)
          ListTile(
            leading: const Icon(Icons.center_focus_strong),
            title: Text(_section(focus)),
            subtitle: const Text('从 75% 速度开始'),
            selected: _study.bars == focus.bars,
            onTap: () => pick(focus),
          ),
        ListTile(
          leading: const Icon(Icons.tune),
          title: const Text('自选起止小节'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            final range = await _sheet<KeyboardStudy>(
              ctx,
              (_) => _BarRangePicker(study: widget.study),
            );
            if (ctx.mounted && range != null) pick(range);
          },
        ),
      ];
      return ListView.builder(
        shrinkWrap: true,
        itemCount: options.length + shortcuts.length,
        itemBuilder: (_, row) {
          if (row < shortcuts.length) return shortcuts[row];
          final number = options[row - shortcuts.length];
          return ListTile(
            title: Text('第 $number 小节'),
            selected: _study.bars == (number, number),
            onTap: () => pick(widget.study.onlyBar(number)),
          );
        },
      );
    });
    if (mounted && selected != null) _select(selected);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_study.title, style: const TextStyle(fontSize: 17)),
        actions: [
          IconButton(
            tooltip: _reveal ? '隐藏琴键提示' : '显示琴键提示',
            onPressed: () => setState(() => _reveal = !_reveal),
            icon: Icon(
              _reveal
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
          ),
          ListenableBuilder(
            listenable: _midi,
            builder: (_, _) => TextButton.icon(
              icon: Icon(
                _midi.connected ? Icons.usb_rounded : Icons.piano_outlined,
              ),
              label: Text(_midi.connected ? '已连接' : 'MIDI'),
              onPressed: _midiMenu,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: _phase == _Phase.report ? _results() : _exercise(),
          ),
        ),
      ),
    );
  }

  String _name(int pitch) => _study.writtenNames[pitch] ?? midiLabel(pitch);

  Widget _exercise() {
    final demo = _phase == _Phase.demo;
    final waiting = demo && _demoAt < 0;
    final ending = _phase == _Phase.timed && _run.done;
    final source = _run.study;
    final index = demo
        ? math.max(0, _demoAt)
        : ending
        ? source.attacks.length - 1
        : _run.index;
    final attack = source.attacks[index];
    final total = source.attacks.length;
    final section = _study.bars == null
        ? '全曲 · 第 ${attack.bar} 小节'
        : _section(_study);
    final multiple = _study.bars?.$1 != _study.bars?.$2;
    final tag = switch (_phase) {
      _Phase.count => '预备  $_count',
      _Phase.preparing => '准备中…',
      _Phase.demo when source.hands.length == 1 =>
        '${source.hands.first.leftHand ? "左手" : "右手"}示范中',
      _Phase.demo => '示范中',
      _Phase.timed => '跟拍 · ${_run.hits.length} 组命中',
      _ =>
        _wrong != null
            ? '刚按下 ${_name(_wrong!)}'
            : '逐组练 · ${attack.keys.length > 1 ? "同时按下" : "单音"}',
    };
    final labels = (attack.keys.toList()..sort()).map(
      (p) =>
          '${_name(p)}${attack.fingers[p] == null ? "" : " · ${attack.fingers[p]}"}',
    );
    return LayoutBuilder(
      builder: (_, box) {
        final short = box.maxHeight < 370;
        final surface = PlayableKeys(
          low: _low,
          high: _high,
          target: waiting || ending ? null : attack,
          writtenNames: _study.writtenNames,
          pressed: _run.held,
          reveal: _reveal,
          down: (id, p) => _down(id, p),
          up: _up,
        );
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LinearProgressIndicator(
                value: waiting ? 0 : (index + 1) / total,
                color: keyGreen,
                minHeight: 4,
              ),
              const SizedBox(height: 5),
              if (!short)
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _chooseBar,
                          icon: const Icon(Icons.tune, size: 17),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                          ),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(section, maxLines: 1),
                          ),
                        ),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth * .36),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '第 ${waiting ? 0 : index + 1} / $total 组',
                          style: const TextStyle(
                            color: keyGreen,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              Expanded(
                child: ListView(
                  children: [
                    if (!short)
                      Container(
                        height: source.hands.length == 2
                            ? math.min(235.0, box.maxHeight * .29)
                            : 116,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: KeyboardScore(study: source, index: index),
                      ),
                    if (!short) const SizedBox(height: 9),
                    Text(
                      short
                          ? '$section · $tag'
                          : multiple && !waiting
                          ? '第 ${attack.bar} 小节 · $tag'
                          : tag,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _wrong == null
                            ? keyGreen
                            : const Color(0xffab461f),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          waiting
                              ? '休止 · 等待起音'
                              : ending
                              ? '收尾 · 按谱数完最后几拍'
                              : labels.join('    +    '),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Color(0xff173f37),
                          ),
                        ),
                      ),
                    ),
                    if (_error != null)
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                    ListenableBuilder(
                      listenable: _midi,
                      builder: (_, _) => Column(
                        children: [
                          if (_midi.error case final error?) Text(error),
                          if (_midi.connected)
                            SwitchListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '${_midi.name} · ${_pedals.isNotEmpty ? "踏板按下" : "按键监听"}',
                              ),
                              subtitle: const Text('用手机播放按键音，电钢琴自带扬声器时可关闭'),
                              value: _monitorMidi,
                              onChanged: (v) =>
                                  setState(() => _monitorMidi = v),
                            ),
                        ],
                      ),
                    ),
                    if (!short)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Text(
                          source.hint,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13, height: 1.45),
                        ),
                      ),
                    if (_high - _low > 34)
                      const Text('音域较宽，推荐连接 MIDI 键盘或横屏练习。'),
                    if (!_busy && !short)
                      const Text(
                        '直接按键逐组练习，按齐才前进。跟拍时只听节拍，连按同音先松键。',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xff4d6c61),
                        ),
                        textAlign: TextAlign.center,
                      ),
                  ],
                ),
              ),
              SizedBox(
                height: short
                    ? box.maxHeight * .46
                    : math.min(244, math.max(170, box.maxHeight * .33)),
                child: surface,
              ),
              const SizedBox(height: 5),
              _controls(short: short),
              const SizedBox(height: 6),
            ],
          ),
        );
      },
    );
  }

  Widget _controls({required bool short}) => Row(
    children: [
      if (short)
        IconButton(
          tooltip: '选择小节',
          icon: const Icon(Icons.tune),
          onPressed: _chooseBar,
        ),
      IconButton(
        tooltip: '重新开始',
        icon: const Icon(Icons.replay),
        onPressed: _busy ? null : () => _stop(),
      ),
      Expanded(
        child: PopupMenuButton<double>(
          tooltip: '练习速度',
          enabled: !_busy,
          onSelected: (value) {
            _bpm = value;
            _stop();
          },
          itemBuilder: (_) => [
            for (final rate in [.5, .65, .75, .85, 1.0, 1.15])
              PopupMenuItem(
                value: _study.score.tempoBpm * rate,
                child: Text(
                  '${(rate * 100).round()}% · ${(_study.score.tempoBpm * rate).round()} BPM',
                ),
              ),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('${_bpm.round()} BPM ▾'),
            ),
          ),
        ),
      ),
      const SizedBox(width: 6),
      if (_busy)
        Expanded(
          flex: 2,
          child: FilledButton.icon(
            onPressed: () => _stop(),
            icon: const Icon(Icons.stop),
            label: const Text('停止'),
          ),
        )
      else ...[
        Expanded(
          child: FilledButton.tonal(
            style: _style,
            onPressed: _listen,
            child: const FittedBox(child: Text('听示范')),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: FilledButton(
            style: _style,
            onPressed: () => _play(false),
            child: const FittedBox(child: Text('跟拍')),
          ),
        ),
      ],
    ],
  );
  ButtonStyle get _style => FilledButton.styleFrom(
    padding: const EdgeInsets.symmetric(horizontal: 6),
  );

  Widget _results() {
    final total = _study.attacks.length;
    final errors = {..._run.mistakes, ..._run.missed}.toList()..sort();
    final noInput = !_run.receivedInput;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          _study.bar == null ? '全曲报告' : '小节练习报告',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 12),
        Text(
          noInput
              ? '未收到按键，本轮不记成绩'
              : '${_run.accuracy}% · ${_run.clean} / $total 组一次弹对',
          style: const TextStyle(
            fontSize: 21,
            color: keyGreen,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _run.timed
              ? '漏弹或未按齐 ${_run.missed.length} 组。按谱面落键，误差容许最多 175 毫秒，和弦各音应在 120 毫秒内按齐。'
              : '按错后可以重试，首次正确的组计入正确率。只核对按键，未评估节奏。',
        ),
        if (_run.timing case final timing?) ...[
          const SizedBox(height: 10),
          Text(
            '首次弹对的组中，提前 ${timing.early} 组，拍点前后 60 毫秒内 ${timing.centered} 组，偏晚 ${timing.late} 组。',
          ),
          Text(
            timing.early > timing.centered + timing.late
                ? '先等一拍再进入。把每拍均分成两下，休止也照样数。'
                : timing.late > timing.centered + timing.early
                ? '试着在前一拍找好下组的键位。若总是偏晚，可改用有线耳机检查音频延迟。'
                : '以应用节拍为准，设备延迟也会影响结果。',
          ),
        ],
        if (_study.bar != null) ...[
          Text(_section(_study)),
          const Text('小节单练不影响全曲成绩。'),
        ],
        ListenableBuilder(
          listenable: _progress,
          builder: (_, _) {
            final record = _progress.result(_study.id, timed: _run.timed);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_study.bar == null && !noInput && record != null)
                  Text(
                    '${_run.timed ? "跟拍" : "逐组"}最佳 ${record.best}% · 完成 ${record.attempts} 轮',
                  ),
                if (_progress.temporary) const Text('当前设备无法保存，成绩仅临时保留。'),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        if ((noInput, _run.reviewBar) case (false, final int bar))
          FilledButton.tonalIcon(
            onPressed: () => _stop(study: widget.study.onlyBar(bar)),
            icon: const Icon(Icons.repeat),
            label: Text('重点复习第 $bar 小节'),
          ),
        FilledButton(onPressed: () => _stop(), child: const Text('再练一遍')),
        if (_study.bar != null)
          TextButton(
            onPressed: () => _select(widget.study),
            child: const Text('回到全曲'),
          ),
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('完成练习'),
        ),
        if (!noInput)
          for (final i in errors.take(32))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                '第 ${_study.attacks[i].bar} 小节 · ${_study.attacks[i].keys.map(_name).join(" + ")}',
              ),
              subtitle: Text(
                [
                  if (_run.missed.contains(i)) '漏弹或未按齐',
                  if (_run.wrong[i] case final wrong?)
                    '误按 ${wrong.map(_name).join("、")}',
                  if (_run.mistakes.contains(i) && _run.wrong[i] == null)
                    '起音偏早或按键分散',
                ].join(' · '),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  _stop(study: widget.study.onlyBar(_study.attacks[i].bar)),
            ),
        if (!noInput && errors.length > 32)
          Text('已显示前 32 处，共 ${errors.length} 处。'),
      ],
    );
  }
}

/// Pick written boundaries rather than attacks. Silence can be part of a
/// phrase on either side, but there must be at least one key to practise.
class _BarRangePicker extends StatefulWidget {
  const _BarRangePicker({required this.study});
  final KeyboardStudy study;

  @override
  State<_BarRangePicker> createState() => _BarRangePickerState();
}

class _BarRangePickerState extends State<_BarRangePicker> {
  int? _start;
  late final _bars = [
    for (final m in widget.study.score.measures)
      if (m.notes.isNotEmpty) m.number,
  ];

  @override
  Widget build(BuildContext context) {
    final first = _start;
    final attacks = widget.study.attacks;
    final offset = first == null ? 0 : _bars.indexOf(first);
    final firstAttack = first == null
        ? null
        : attacks.firstWhere((a) => a.bar >= first).bar;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: BackButton(
            onPressed: () {
              if (first == null) {
                Navigator.pop(context);
              } else {
                setState(() => _start = null);
              }
            },
          ),
          title: Text(first == null ? '选择起始小节' : '从第 $first 小节起，选择结束小节'),
        ),
        Flexible(
          child: ListView.builder(
            key: ValueKey(first),
            shrinkWrap: true,
            itemCount: _bars.length - offset,
            itemBuilder: (_, index) {
              final number = _bars[offset + index];
              final enabled = firstAttack == null
                  ? number <= attacks.last.bar
                  : number >= firstAttack;
              return ListTile(
                title: Text('第 $number 小节'),
                enabled: enabled,
                subtitle: enabled ? null : const Text('这段没有起音'),
                onTap: () {
                  if (first == null) {
                    setState(() => _start = number);
                  } else {
                    Navigator.pop(
                      context,
                      widget.study.onlyBars(first, number),
                    );
                  }
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
