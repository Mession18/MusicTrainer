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
  const KeyboardPracticeScreen({super.key, required this.study});
  @override
  State<KeyboardPracticeScreen> createState() => _KeyboardPracticeScreenState();
}

class _KeyboardPracticeScreenState extends State<KeyboardPracticeScreen> {
  final _midi = MidiInput();
  final _monitor = KeyMonitor();
  final _tones = ToneAudioService();
  final _progress = KeyboardProgress.shared;
  final _clock = Stopwatch();
  final _subscriptions = <StreamSubscription<Object?>>[];
  late final AppLifecycleListener _life;
  late KeyboardStudy _study = widget.study;
  late KeyboardRun _run = KeyboardRun(_study);
  late double _bpm = _study.score.tempoBpm;
  _Phase _phase = _Phase.step;
  Timer? _ticker;
  int _ticket = 0, _count = 0, _demoAt = 0;
  int? _wrong;
  bool _hidden = false;
  bool _reveal = true, _sustain = false, _monitorMidi = false;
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
          _sustain = false;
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
    if (_run.done) {
      _report();
      return;
    }
    if (_run.index != before) setState(() => _wrong = null);
  }

  Future<void> _play(bool demo) async {
    _halt();
    final request = _ticket;
    final s = _study.score;
    final (a, b) = _study.range;
    final bar = s.measures.firstWhere(
      (m) => m.number == s.allNotes[a].measureNumber,
    );
    setState(() {
      _error = null;
      _wrong = null;
      _demoAt = 0;
      _run = KeyboardRun(_study, timed: !demo, speed: _bpm);
      _phase = _Phase.preparing;
    });
    try {
      final track = demo ? _study.track : const <Never>[];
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
        final pulse =
            (60000000 * bar.beatStep / s.timeline.bpmAt(_study.from, _bpm))
                .round();
        final watch = Stopwatch()..start();
        final pulses = bar.timeSignatureNumerator.clamp(1, 8);
        for (int i = 0; i < pulses; i++) {
          setState(() {
            _phase = _Phase.count;
            _count = pulses - i;
          });
          unawaited(_tones.playClick(isDownbeat: i == 0));
          await Future<void>.delayed(
            Duration(
              microseconds: math.max(
                0,
                pulse * (i + 1) - watch.elapsedMicroseconds,
              ),
            ),
          );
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
      setState(() => _phase = demo ? _Phase.demo : _Phase.timed);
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
      setState(() {
        _run.clear();
        _sustain = false;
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
        setState(() => _sustain = e.sustain);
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
    if (sound && _tones.isAudioEnabled) _monitor.play(pitch, velocity);
    final expected = _run.current!;
    setState(() {
      _wrong = expected.keys.contains(pitch) ? null : pitch;
      _run.press(id, pitch, ms ?? _elapsed);
    });
    if (_run.done) _report();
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
        _sustain = false;
      });
    }
  }

  Future<void> _chooseBar() async {
    final options = widget.study.attacks.map((a) => a.bar).toSet().toList();
    final last = <String, int>{
      for (final timed in [false, true])
        if (_progress.result(_study.id, timed: timed)?.reviewBar
            case final int bar)
          if (options.contains(bar)) (timed ? '跟拍' : '逐组'): bar,
    };
    final selected = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => ListView.builder(
        shrinkWrap: true,
        itemCount: options.length + last.length + 1,
        itemBuilder: (_, row) {
          if (row < last.length) {
            final prior = last.entries.elementAt(row);
            return ListTile(
              leading: const Icon(Icons.history),
              title: Text('上次${prior.key}难点 · 第 ${prior.value} 小节'),
              onTap: () => Navigator.pop(ctx, options.indexOf(prior.value) + 1),
            );
          }
          final i = row - last.length;
          return ListTile(
            title: Text(i == 0 ? '回到全曲' : '第 ${options[i - 1]} 小节'),
            selected: i == 0
                ? _study.bar == null
                : _study.bar == options[i - 1],
            onTap: () => Navigator.pop(ctx, i),
          );
        },
      ),
    );
    if (mounted && selected != null) {
      _stop(
        study: selected == 0
            ? widget.study
            : widget.study.onlyBar(options[selected - 1]),
      );
    }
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
    final index = demo ? _demoAt : _run.index;
    final attack = _study.attacks[index];
    final total = _study.attacks.length;
    final tag = switch (_phase) {
      _Phase.count => '预备  $_count',
      _Phase.preparing => '准备中…',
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
          target: attack,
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
                value: (index + 1) / total,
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
                          onPressed: _busy ? null : _chooseBar,
                          icon: const Icon(Icons.tune, size: 17),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                          ),
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${_study.bar == null ? "全曲" : "单练"} · 第 ${attack.bar} 小节',
                              maxLines: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth * .36),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '第 ${index + 1} / $total 组',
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
                        height: _study.hands.length == 2
                            ? math.min(235.0, box.maxHeight * .29)
                            : 116,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: KeyboardScore(study: _study, index: index),
                      ),
                    if (!short) const SizedBox(height: 9),
                    Text(
                      tag,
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
                          labels.join('    +    '),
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
                                '${_midi.name} · ${_sustain ? "踏板按下" : "按键监听"}',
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
                          _study.hint,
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
              _controls(),
              const SizedBox(height: 6),
            ],
          ),
        );
      },
    );
  }

  Widget _controls() => Row(
    children: [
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
            onPressed: () => _play(true),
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
        if (_study.bar != null) const Text('小节单练不影响全曲成绩。'),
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
            onPressed: () => _stop(study: widget.study),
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
