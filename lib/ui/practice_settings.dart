import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import '../core/score/score_model.dart';
import '../core/instruments/instrument.dart';
import '../core/score/piano_arrangement.dart';
import 'piano_controls.dart';
import 'latency_screen.dart';
import '../core/audio/latency_calibration.dart';

enum CelloTrackMode {
  metronomeOnly('仅节拍器'),
  solo('静音'),
  melodyOnly('仅琴声'),
  full('琴声与节拍');

  final String label;
  const CelloTrackMode(this.label);
  bool get melody => this == full || this == melodyOnly;
  bool get metronome => this == full || this == metronomeOnly;
  String output(bool piano, [Instrument kind = Instrument.cello]) => !piano
      ? label
      : switch (this) {
          solo => '仅钢琴',
          metronomeOnly => '钢琴与节拍',
          melodyOnly => kind.isKeyboard ? '旋律与伴奏' : '钢琴与${kind.label}',
          full => kind.isKeyboard ? '旋律、伴奏与节拍' : '钢琴、${kind.label}与节拍',
        };
}

class PracticeOptions {
  final double bpm;
  final int start, end;
  final bool loop, hand, replay, trajectory, expressive;
  final CelloTrackMode track;
  final PianoMix piano;
  final bool adaptive;
  const PracticeOptions({
    required this.bpm,
    required this.start,
    required this.end,
    this.loop = false,
    this.hand = true,
    this.replay = false,
    this.trajectory = false,
    this.expressive = true,
    this.track = CelloTrackMode.metronomeOnly,
    this.piano = const PianoMix(),
    this.adaptive = false,
  });
  PracticeOptions section(
    int from,
    int to,
    double tempo, {
    bool repeat = false,
  }) => PracticeOptions(
    bpm: tempo,
    start: from,
    end: to,
    loop: repeat,
    track: track,
    piano: piano,
    adaptive: adaptive,
    replay: replay,
    hand: hand,
    trajectory: trajectory,
    expressive: expressive,
  );
}

String tempoLabel(double bpm) => bpm.toStringAsFixed(
  bpm == bpm.round() ? 0 : (bpm * 10 == (bpm * 10).round() ? 1 : 2),
);

Future<PracticeOptions?> editPractice(
  BuildContext context,
  MusicalScore score,
  PracticeOptions options,
  int index, {
  required bool canRecord,
  required bool withTempo,
  required bool withTracks,
  bool pianoFirst = false,
}) {
  var bpm = options.bpm;
  var start = options.start, end = options.end;
  var track = options.track;
  var piano = options.piano;
  var adaptive = options.adaptive;
  final parts = PianoArrangement(score);
  Widget pianoSection(StateSetter update) => PianoControls(
    parts: parts,
    currentMeasure: score.allNotes[index].measureNumber,
    bpm: bpm,
    mix: piano,
    practice: withTracks,
    onChanged: (mix) => update(() => piano = mix),
  );
  var expressive = options.expressive;
  var loop = options.loop,
      hand = options.hand,
      replay = options.replay,
      trajectory = options.trajectory;
  final last = score.allNotes.length - 1;
  return showModalBottomSheet<PracticeOptions>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .76,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    if (pianoFirst && withTempo) pianoSection(update),
                    if (!canRecord) ...[
                      const Text(
                        '示范音色',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final (value, label) in [
                            (true, '自然演奏'),
                            (false, '平稳示范'),
                          ])
                            ChoiceChip(
                              label: Text(label),
                              selected: expressive == value,
                              onSelected: (_) =>
                                  update(() => expressive = value),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        score.instrument != Instrument.cello
                            ? '采用${score.instrument.voice}采样。${expressive ? "保留原谱力度变化。" : "以平稳力度示范。"}'
                            : expressive
                            ? '采用大提琴实录单音，力度随乐句变化，部分长音带轻微揉弦。'
                            : '采用大提琴实录单音，不额外添加揉弦，方便听辨音准。',
                        style: const TextStyle(
                          color: Color(0xff496657),
                          height: 1.5,
                        ),
                      ),
                      const Divider(height: 24),
                    ],
                    if (withTempo) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            tooltip: '减速',
                            onPressed: () =>
                                update(() => bpm = (bpm - 5).clamp(10, 300)),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Flexible(
                            child: Text(
                              '${tempoLabel(bpm)} BPM',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 21,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: '加速',
                            onPressed: () =>
                                update(() => bpm = (bpm + 5).clamp(10, 300)),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final speed in [.5, .75, 1.0])
                            ChoiceChip(
                              label: Text('$speed×'),
                              selected: bpm == score.tempoBpm * speed,
                              onSelected: (_) =>
                                  update(() => bpm = score.tempoBpm * speed),
                            ),
                        ],
                      ),
                      if (score.tempoChanges.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '原谱有变速。上方为基准速度，所有速度按相同比例调整。选段起点 ${tempoLabel(score.timeline.bpmAt(score.allNotes[start].startBeat, bpm))} BPM。',
                          ),
                        ),
                      const Divider(height: 22),
                    ],
                    if (!pianoFirst && withTempo) pianoSection(update),
                    if (withTracks) ...[
                      DropdownButtonFormField<CelloTrackMode>(
                        initialValue: track,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: '伴音输出',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final t in CelloTrackMode.values)
                            DropdownMenuItem(
                              value: t,
                              child: Text(
                                t.output(piano.enabled, score.instrument),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) => update(() {
                          track = value!;
                          if (track.melody) adaptive = false;
                        }),
                      ),
                      if (track.melody)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            '请戴耳机，避免伴音被识别为自己的演奏。',
                            style: TextStyle(color: Color(0xff9a411c)),
                          ),
                        ),
                      if (defaultTargetPlatform == TargetPlatform.android)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('智能跟速'),
                          value: adaptive,
                          onChanged: track.melody
                              ? null
                              : (v) => update(() => adaptive = v),
                          subtitle: Text(
                            track.melody
                                ? '先关闭旋律伴音，避免把示范当成你的演奏。'
                                : '连续换音后，伴奏和谱面随你调整，最多 ±15%。',
                          ),
                        ),
                      ListenableBuilder(
                        listenable: LatencySettings.instance,
                        builder: (context, _) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.sync_alt_rounded),
                          title: const Text('音频延迟校准'),
                          subtitle: Text(
                            '${LatencySettings.instance.active.label} · ${LatencySettings.instance.delayMs} 毫秒',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const LatencyScreen(),
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      '练习范围　${start + 1} – ${end + 1} 音',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (last > 0)
                      RangeSlider(
                        min: 0,
                        max: last.toDouble(),
                        divisions: last,
                        values: RangeValues(start.toDouble(), end.toDouble()),
                        labels: RangeLabels('${start + 1}', '${end + 1}'),
                        onChanged: (v) => update(() {
                          start = v.start.round();
                          end = v.end.round();
                        }),
                      ),
                    Wrap(
                      spacing: 4,
                      children: [
                        TextButton(
                          onPressed: () => update(() {
                            start = index;
                            if (end < start) end = last;
                          }),
                          child: const Text('当前设为 A'),
                        ),
                        TextButton(
                          onPressed: () => update(() {
                            end = index;
                            if (start > end) start = 0;
                          }),
                          child: const Text('当前设为 B'),
                        ),
                        TextButton(
                          onPressed: () => update(() {
                            start = 0;
                            end = last;
                            loop = false;
                          }),
                          child: const Text('全曲'),
                        ),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: loop,
                      onChanged: (v) => update(() => loop = v),
                      title: const Text('A–B 循环'),
                      subtitle: Text(
                        canRecord ? '每轮有效练习单独存档。暂停后可查看当前轮报告。' : '从 A 到 B 重复播放。',
                      ),
                    ),
                    if (score.instrument == Instrument.cello)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: hand,
                        onChanged: (v) => update(() => hand = v),
                        title: const Text('指板手型参考'),
                      ),
                    if (canRecord) ...[
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: trajectory,
                        onChanged: (v) => update(() => trajectory = v),
                        title: const Text('乐谱音准轨迹'),
                        subtitle: withTempo
                            ? const Text('练习时在乐谱上实时显示。跟节拍结束后也可在小节复盘里查看音准。')
                            : null,
                      ),
                      if (defaultTargetPlatform == TargetPlatform.android)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: replay,
                          onChanged: (v) => update(() => replay = v),
                          title: const Text('练后回听录音'),
                          subtitle: const Text(
                            '可按小节回听。本轮前 3 分钟仅存于内存，下一轮、关闭报告或退出即清除，不上传。',
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(
                      context,
                      PracticeOptions(
                        bpm: bpm,
                        start: start,
                        end: end,
                        loop: loop,
                        hand: hand,
                        track: track,
                        piano: piano,
                        adaptive: adaptive,
                        replay: replay,
                        trajectory: trajectory,
                        expressive: expressive,
                      ),
                    ),
                    child: const Text('应用设置'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
