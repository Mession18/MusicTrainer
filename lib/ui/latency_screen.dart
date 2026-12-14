import 'dart:async';

import 'package:flutter/material.dart';
import '../core/audio/latency_calibration.dart';
import '../core/audio/note_converter.dart';
import 'audio_page.dart';

class LatencyScreen extends StatefulWidget {
  const LatencyScreen({super.key});
  @override
  State<LatencyScreen> createState() => _LatencyScreenState();
}

class _LatencyScreenState extends State<LatencyScreen>
    with AudioPage<LatencyScreen> {
  final prefs = LatencySettings.instance;
  late ListeningRoute route = prefs.active;
  late int ms = prefs.delayMs;
  final clock = Stopwatch();
  double get wallMs => clock.elapsedMicroseconds / 1000;
  LatencyProbe? trial;
  LatencyResult? result;
  bool automatic = false, saving = false;
  String? message;
  int beat = -1;
  StreamSubscription<Duration>? positions;
  StreamSubscription<void>? completion;
  StreamSubscription<String>? errors;
  Timer? timeout;
  bool get running => trial != null;

  @override
  void onPitch(NoteInfo? note) {}

  void _detach() {
    positions?.cancel();
    completion?.cancel();
    errors?.cancel();
    timeout?.cancel();
    trial = null;
    clock.stop();
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  void onInterrupted() {
    if (running) _stop('校准已中断，请重新测量。');
  }

  void _stop(String? warning, {bool finish = false}) {
    final value = finish ? trial?.estimate(automatic: automatic) : null;
    _detach();
    releaseAudio();
    setState(() {
      result = value;
      if (value != null) ms = value.ms;
      message = warning;
      if (finish && value == null) {
        message = automatic
            ? '未测到足够稳定的回声。确认使用手机外放，或改用跟拍估算。'
            : '没有足够一致的点拍。听稳节拍，再跟着声音点击。';
      }
    });
  }

  Future<void> _start(bool auto) async {
    if (running || saving) return;
    final probe = LatencyProbe();
    setState(() {
      trial = probe;
      automatic = auto;
      result = null;
      message = audioError = null;
      beat = -1;
    });
    bool current() => mounted && trial == probe;
    try {
      await tones.stop();
      if (!current()) return;
      await tones.prepareScore(
        LatencyProbe.score,
        tempoBpm: 80,
        includeMelody: false,
        includeMetronome: true,
      );
      if (!current()) return;
      clock
        ..reset()
        ..start();
      if (auto) {
        final ok = await startMic(
          onPcm: (pcm) {
            if (current()) probe.addPcm(pcm, wallMs);
          },
        );
        if (!current()) return;
        if (!ok) {
          _stop(null);
          return;
        }
      }
      positions = tones.onScorePositionChanged.listen((pos) {
        if (!current()) return;
        probe.observePosition(pos, wallMs);
        final step = (pos.inMilliseconds ~/ LatencyProbe.stepMs).clamp(
          0,
          LatencyProbe.beats,
        );
        if (step != beat) setState(() => beat = step);
      });
      completion = tones.onScorePlayerComplete.listen((_) {
        if (current()) _stop(null, finish: true);
      });
      errors = tones.onPlaybackError.listen((error) {
        if (current()) _stop(error);
      });
      timeout = Timer(const Duration(seconds: 12), () {
        if (current()) _stop('没有收到完整节拍，请检查播放设备。');
      });
      final ok = await tones.playScore(
        LatencyProbe.score,
        tempoBpm: 80,
        includeMelody: false,
        includeMetronome: true,
        volume: .82,
      );
      if (current() && !ok) _stop('校准音播放失败，请重试。');
    } catch (_) {
      if (current()) _stop('校准未完成，请检查音频设备。');
    }
  }

  Future<void> _save() async {
    if (saving || running) return;
    setState(() => saving = true);
    final ok = await prefs.apply(route, ms);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? '${route.label} · 已应用 $ms 毫秒' : '存储不可用，本次使用已应用 $ms 毫秒。',
        ),
      ),
    );
    Navigator.pop(context);
  }

  void _tap() {
    if (!automatic && clock.isRunning && trial?.tap(wallMs) == true) {
      setState(() {});
    }
  }

  Widget _measuring() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          automatic ? '正在测量外放回声' : '跟着听到的声音点击',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        LinearProgressIndicator(
          value: beat < 0 ? null : (beat + 1) / 9,
          minHeight: 6,
          borderRadius: BorderRadius.circular(6),
        ),
        const SizedBox(height: 10),
        Text(
          beat < 0
              ? '准备节拍…'
              : automatic
              ? '已播放 ${beat + 1} / 9 拍 · 请保持安静'
              : '已点击 ${trial?.tapCount ?? 0} 次 · 第一拍仅作预备',
        ),
        const SizedBox(height: 20),
        if (!automatic)
          Semantics(
            button: true,
            label: '跟着节拍点击',
            onTap: _tap,
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => _tap(),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 48),
                decoration: BoxDecoration(
                  color: const Color(0xff194d41),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.touch_app_outlined,
                      color: Colors.white,
                      size: 48,
                    ),
                    SizedBox(height: 8),
                    Text(
                      '点拍',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 24,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: () => _stop('已取消，原设置不变。'),
          child: const Text('取消测量'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final speaker = route == ListeningRoute.speaker;
    return Scaffold(
      appBar: AppBar(title: const Text('音频延迟校准')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 660),
            child: ListView(
              key: ValueKey(running),
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
              children: running
                  ? [_measuring()]
                  : [
                      const Text('选择正在使用的声音输出。更换耳机或外放后，请在这里切换方案。'),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final device in ListeningRoute.values)
                            ChoiceChip(
                              label: Text(device.label),
                              selected: route == device,
                              onSelected: saving
                                  ? null
                                  : (_) => setState(() {
                                      route = device;
                                      ms = prefs.valueFor(route);
                                      message = audioError = null;
                                      result = null;
                                    }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xffdceee3),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '${route.label}  ·  跟拍补偿',
                              style: const TextStyle(
                                color: Color(0xff305749),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$ms 毫秒',
                              style: const TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.bold,
                                color: Color(0xff173f37),
                              ),
                            ),
                            if (result case final r?)
                              Text(
                                '${automatic ? "回声测量" : "跟拍估算"} ${r.ms} 毫秒 · 有效 ${r.hits} 拍，最大差 ${r.spreadMs} 毫秒',
                              ),
                            Slider(
                              value: ms.toDouble(),
                              max: 450,
                              divisions: 90,
                              label: '$ms 毫秒',
                              semanticFormatterCallback: (v) =>
                                  '${v.round()} 毫秒',
                              onChanged: saving
                                  ? null
                                  : (v) => setState(() => ms = v.round()),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('0 ms'),
                                Flexible(
                                  child: TextButton(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                    ),
                                    onPressed: saving
                                        ? null
                                        : () => setState(() => ms = 0),
                                    child: const Text(
                                      '恢复为零',
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                                const Text('450 ms'),
                              ],
                            ),
                            const Text(
                              '跟节拍时推迟谱面和判分窗口，伴奏速度不变。示范和逐音练不受影响。',
                              style: TextStyle(fontSize: 13, height: 1.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (audioError != null) errorNotice(),
                      if (message case final m?)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            m,
                            style: const TextStyle(color: Color(0xff934712)),
                          ),
                        ),
                      if (speaker) ...[
                        const Text(
                          '自动测量会播放 9 拍并开启麦克风。请用日常练琴音量，保持安静。声音仅在本机分析，不保存录音。',
                        ),
                        const SizedBox(height: 8),
                        FilledButton.tonalIcon(
                          onPressed: saving ? null : () => _start(true),
                          icon: const Icon(Icons.graphic_eq),
                          label: const Text('测量外放延迟'),
                        ),
                        const SizedBox(height: 14),
                      ],
                      const Text(
                        '也可以听 1 拍预备，再跟着声音点 8 次。点拍估算包含手指反应时间，不用麦克风，可手动微调。',
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: saving ? null : () => _start(false),
                        icon: const Icon(Icons.touch_app_outlined),
                        label: const Text('跟拍估算'),
                      ),
                    ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: running
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                child: FilledButton(
                  onPressed: saving ? null : _save,
                  child: Text('保存并应用 · $ms 毫秒'),
                ),
              ),
            ),
    );
  }
}
