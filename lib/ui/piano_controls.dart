import 'dart:async';
import 'package:flutter/material.dart';
import '../core/audio/tone_audio_service.dart';
import '../core/score/piano_arrangement.dart';

class PianoMix {
  final PianoStyle style;
  final String? track;
  final double volume;
  final Map<int, PianoChord> changes;
  const PianoMix({
    this.style = PianoStyle.off,
    this.track,
    this.volume = .70,
    this.changes = const {},
  });
  bool get enabled => style != PianoStyle.off;

  String get label => switch (style) {
    PianoStyle.original => '原谱钢琴',
    PianoStyle.off => '关闭',
    _ => style.label,
  };
}

class PianoControls extends StatelessWidget {
  final PianoArrangement parts;
  final PianoMix mix;
  final ValueChanged<PianoMix> onChanged;
  final bool practice;
  final int? currentMeasure;
  final double? bpm;
  const PianoControls({
    super.key,
    required this.parts,
    required this.mix,
    required this.onChanged,
    required this.practice,
    this.currentMeasure,
    this.bpm,
  });

  Future<void> _edit(BuildContext context) async {
    final result = await Navigator.of(context).push<Map<int, PianoChord>>(
      MaterialPageRoute(
        builder: (_) => _HarmonyEditor(
          parts: parts,
          mix: mix,
          currentMeasure: currentMeasure,
          bpm: bpm ?? parts.score.tempoBpm,
        ),
      ),
    );
    if (!context.mounted || result == null) return;
    onChanged(
      PianoMix(
        style: mix.style,
        track: mix.track,
        volume: mix.volume,
        changes: result,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final original = mix.style == PianoStyle.original;
    final combined = parts.keyboards.length > 1;
    final xml = parts.score.tags.any(
      (t) => t == 'MuseScore' || t == 'MusicXML',
    );
    final key = mix.track ?? parts.defaultTrack;
    final track = parts.tracks.where((t) => t.key == key).firstOrNull;
    final label = track?.label ?? '合奏 · ${parts.keyboards.length} 条钢琴轨';
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: mix.enabled ? const Color(0xffe9f3ea) : const Color(0xfff1f2ec),
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.piano_outlined, color: Color(0xff195948), size: 23),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '钢琴伴奏',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          LayoutBuilder(
            builder: (context, box) {
              final styles = PianoStyle.values
                  .where(
                    (s) => s != PianoStyle.original || parts.tracks.isNotEmpty,
                  )
                  .toList();
              final columns = box.maxWidth >= styles.length * 104
                  ? styles.length
                  : styles.length == 4
                  ? 2
                  : 3;
              final width = (box.maxWidth - 8 * (columns - 1)) / columns;
              return Wrap(
                spacing: 8,
                children: [
                  for (final style in styles)
                    SizedBox(
                      width: width,
                      child: ChoiceChip(
                        showCheckmark: false,
                        selectedColor: const Color(0xff185949),
                        labelPadding: EdgeInsets.zero,
                        labelStyle: TextStyle(
                          fontWeight: mix.style == style
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: mix.style == style
                              ? Colors.white
                              : const Color(0xff254a3d),
                        ),
                        label: SizedBox(
                          width: width,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              xml && style == PianoStyle.original
                                  ? '原谱钢琴'
                                  : style.label,
                            ),
                          ),
                        ),
                        selected: mix.style == style,
                        onSelected: (_) => onChanged(
                          PianoMix(
                            style: style,
                            track: mix.track,
                            volume: mix.volume,
                            changes: mix.changes,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          if (original) ...[
            if (parts.tracks.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 8),
                child: DropdownButtonFormField<String>(
                  initialValue: key ?? '',
                  decoration: const InputDecoration(
                    labelText: '用钢琴演奏的音轨',
                    border: OutlineInputBorder(),
                  ),
                  isExpanded: true,
                  isDense: false,
                  itemHeight: null,
                  items: [
                    if (combined)
                      DropdownMenuItem(
                        value: '',
                        child: Text('合奏 · ${parts.keyboards.length} 条钢琴轨'),
                      ),
                    for (final t in parts.tracks)
                      DropdownMenuItem(
                        value: t.key,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            t.label,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                  ],
                  onChanged: (v) => onChanged(
                    PianoMix(
                      style: mix.style,
                      track: v == '' ? null : v,
                      volume: mix.volume,
                      changes: mix.changes,
                    ),
                  ),
                ),
              )
            else
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 4),
          Text(
            switch (mix.style) {
              PianoStyle.off =>
                parts.tracks.isEmpty
                    ? '根据旋律配和弦，可选整齐落键或逐音展开。'
                    : xml
                    ? '可用原谱中的钢琴声部，也可按旋律自动配和弦。'
                    : '可选 MIDI 里的其他音轨，也可按旋律自动配和弦。',
              PianoStyle.original =>
                xml ? '保留原谱钢琴声部的和弦与节奏，只评估你选择的旋律。' : '保留所选音轨的和弦和力度，用钢琴音色演奏。',
              PianoStyle.chords => '每个有旋律的小节弹一次。可逐节试听并修正和声。',
              PianoStyle.broken => '按小节分开弹出和弦音。可逐节试听并修正和声。',
            },
            style: const TextStyle(
              color: Color(0xff456257),
              fontSize: 13,
              height: 1.4,
            ),
          ),
          if (mix.enabled && !original && parts.automatic.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: OutlinedButton.icon(
                onPressed: () => _edit(context),
                icon: const Icon(Icons.tune_rounded),
                label: Text(
                  mix.changes.isEmpty
                      ? '按小节调整和弦'
                      : '调整和弦 · 已改 ${mix.changes.length} 节',
                ),
              ),
            ),
          if (mix.enabled) ...[
            Row(
              children: [
                const Icon(Icons.volume_down_outlined),
                Expanded(
                  child: Slider(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 20,
                    ),
                    min: .1,
                    max: 1,
                    divisions: 18,
                    semanticFormatterCallback: (v) =>
                        '钢琴音量 ${(v * 100).round()}%',
                    value: mix.volume,
                    onChanged: (v) => onChanged(
                      PianoMix(
                        style: mix.style,
                        track: mix.track,
                        volume: v,
                        changes: mix.changes,
                      ),
                    ),
                  ),
                ),
                Text('${(mix.volume * 100).round()}%'),
              ],
            ),
            if (practice)
              const Text(
                '建议戴耳机，避免麦克风拾取钢琴声。',
                style: TextStyle(color: Color(0xff8b4819), fontSize: 13),
              ),
          ],
        ],
      ),
    );
  }
}

class _HarmonyEditor extends StatefulWidget {
  final PianoArrangement parts;
  final PianoMix mix;
  final int? currentMeasure;
  final double bpm;
  const _HarmonyEditor({
    required this.parts,
    required this.mix,
    required this.currentMeasure,
    required this.bpm,
  });

  @override
  State<_HarmonyEditor> createState() => _HarmonyEditorState();
}

class _HarmonyEditorState extends State<_HarmonyEditor> {
  final _audio = ToneAudioService();
  late final _bars = widget.parts.automatic.keys.toList();
  late final Map<int, PianoChord> _changes = Map.of(widget.mix.changes);
  late int _index = _bars
      .indexWhere((v) => v == widget.currentMeasure)
      .clamp(0, _bars.length - 1);
  int get _number => _bars[_index];
  PianoChord get _auto => widget.parts.automatic[_number]!;
  PianoChord get _current => _changes[_number] ?? _auto;
  StreamSubscription<void>? _done;
  StreamSubscription<String>? _error;
  late final AppLifecycleListener _lifecycle;
  int _ticket = 0;
  bool? _playingAuto;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _done = _audio.onScorePlayerComplete.listen((_) {
      if (mounted && _playingAuto != null) setState(() => _playingAuto = null);
    });
    _error = _audio.onPlaybackError.listen((message) {
      if (mounted && _playingAuto != null) {
        setState(() {
          _playingAuto = null;
          _problem = message;
        });
      }
    });
    _lifecycle = AppLifecycleListener(
      onHide: () {
        if (mounted && _playingAuto != null) setState(_stop);
      },
    );
  }

  void _stop() {
    _ticket++;
    if (_playingAuto != null) unawaited(_audio.stop());
    _playingAuto = null;
    _problem = null;
  }

  @override
  void dispose() {
    _stop();
    _lifecycle.dispose();
    _done?.cancel();
    _error?.cancel();
    super.dispose();
  }

  Future<void> _listen(bool automatic) async {
    if (_playingAuto == automatic) {
      setState(_stop);
      return;
    }
    final part = widget.parts, score = part.score;
    final start = score.allNotes.indexWhere((n) => n.measureNumber == _number);
    final end = score.allNotes.lastIndexWhere(
      (n) => n.measureNumber == _number,
    );
    if (start < 0 || end < start) return;
    final ticket = ++_ticket;
    setState(() {
      _playingAuto = automatic;
      _problem = null;
    });
    final ok = await _audio.playScore(
      score,
      startIndex: start,
      endIndex: end,
      tempoBpm: widget.bpm,
      piano: part.notes(
        widget.mix.style,
        widget.mix.track,
        automatic ? const {} : _changes,
      ),
      pianoVolume: widget.mix.volume,
      volume: .82,
    );
    if (mounted && ticket == _ticket && !ok) {
      setState(() {
        _playingAuto = null;
        _problem = _audio.lastError ?? '暂时无法试听，请检查音频输出后重试。';
      });
    }
  }

  void _select(int index) {
    setState(() {
      _stop();
      _index = index;
    });
  }

  void _change(PianoChord chord) {
    setState(() {
      _stop();
      if (chord == _auto) {
        _changes.remove(_number);
      } else {
        _changes[_number] = chord;
      }
    });
  }

  Future<void> _jump() async {
    setState(_stop);
    String? error;
    var text = '';
    final picked = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          void go() {
            final index = _bars.indexWhere(
              (n) => n == int.tryParse(text.trim()),
            );
            if (index < 0) {
              update(() => error = '请选择有旋律的小节');
              return;
            }
            Navigator.pop(context, index);
          }

          return AlertDialog(
            scrollable: true,
            title: const Text('跳到小节'),
            content: TextField(
              decoration: InputDecoration(
                labelText: '小节号',
                hintText: '${_bars.first}–${_bars.last}',
                errorText: error,
              ),
              autofocus: true,
              keyboardType: TextInputType.number,
              onChanged: (v) => text = v,
              onSubmitted: (_) => go(),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('取消'),
              ),
              FilledButton(onPressed: go, child: const Text('跳转')),
            ],
          );
        },
      ),
    );
    if (mounted && picked != null) _select(picked);
  }

  @override
  Widget build(BuildContext context) {
    final changed = _changes.containsKey(_number);
    final selected = _current;
    final notes = widget.parts.score.measures
        .firstWhere((m) => m.number == _number)
        .notes;
    final melody = notes
        .where((n) => !n.isRest)
        .map((n) => n.displayName)
        .join('  ');
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _stop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const FittedBox(fit: BoxFit.scaleDown, child: Text('调整和弦')),
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
                      children: [
                        Row(
                          children: [
                            IconButton(
                              tooltip: '上一小节',
                              onPressed: _index == 0
                                  ? null
                                  : () => _select(_index - 1),
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Expanded(
                              child: TextButton(
                                onPressed: _jump,
                                child: Text(
                                  '第 $_number 小节 · 跳转',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: '下一小节',
                              onPressed: _index == _bars.length - 1
                                  ? null
                                  : () => _select(_index + 1),
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                        Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  '旋律  $melody',
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  changed
                                      ? '${_auto.label}  →  ${selected.label}'
                                      : '自动配和弦 · ${_auto.label}',
                                  style: const TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xff173f37),
                                  ),
                                ),
                                if (selected.tones.isNotEmpty)
                                  Text(
                                    '和弦音  ${selected.tones.map((t) => PianoChord.names[t]).join('  ')}',
                                  )
                                else
                                  const Text('本小节只保留旋律'),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    FilledButton.icon(
                                      onPressed: () => _listen(false),
                                      icon: Icon(
                                        _playingAuto == false
                                            ? Icons.stop
                                            : Icons.play_arrow,
                                      ),
                                      label: Text(
                                        _playingAuto == false ? '停止试听' : '试听本节',
                                      ),
                                    ),
                                    if (changed)
                                      OutlinedButton(
                                        onPressed: () => _listen(true),
                                        child: Text(
                                          _playingAuto == true
                                              ? '停止试听'
                                              : '听自动和弦',
                                        ),
                                      ),
                                  ],
                                ),
                                if (_problem != null)
                                  Text(
                                    _problem!,
                                    style: const TextStyle(
                                      color: Color(0xff87420f),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          '根音',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 6),
                        LayoutBuilder(
                          builder: (context, box) {
                            final count = box.maxWidth >= 410 ? 6 : 4;
                            final width =
                                (box.maxWidth - (count - 1) * 6) / count;
                            return Wrap(
                              spacing: 6,
                              children: [
                                for (final (root, name)
                                    in PianoChord.names.indexed)
                                  SizedBox(
                                    width: width,
                                    child: ChoiceChip(
                                      key: ValueKey('chord-root-$root'),
                                      label: SizedBox(
                                        width: width,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(name),
                                        ),
                                      ),
                                      labelPadding: EdgeInsets.zero,
                                      showCheckmark: false,
                                      selected:
                                          selected.root == root &&
                                          selected.quality !=
                                              PianoQuality.silent,
                                      onSelected: (_) => _change(
                                        PianoChord(
                                          root,
                                          selected.quality ==
                                                  PianoQuality.silent
                                              ? PianoQuality.major
                                              : selected.quality,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          '和弦类型',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final quality in PianoQuality.values)
                              ChoiceChip(
                                label: Text(quality.label),
                                selected: quality == selected.quality,
                                onSelected: (_) =>
                                    _change(PianoChord(selected.root, quality)),
                              ),
                          ],
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            TextButton(
                              onPressed: changed ? () => _change(_auto) : null,
                              child: const Text('还原本节'),
                            ),
                            TextButton(
                              onPressed: _changes.isEmpty
                                  ? null
                                  : () => setState(() {
                                      _stop();
                                      _changes.clear();
                                    }),
                              child: const Text('全部还原'),
                            ),
                          ],
                        ),
                        if (_changes.isNotEmpty) ...[
                          const Text('点已改的小节可回看'),
                          Wrap(
                            spacing: 6,
                            children: [
                              for (final b in _bars.where(_changes.containsKey))
                                ActionChip(
                                  label: Text('第 $b 节 · ${_changes[b]!.label}'),
                                  onPressed: () => _select(_bars.indexOf(b)),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 10),
                        const Text(
                          '仅本次练习有效。轻柔和弦与分解和弦共用修改，原谱伴奏保持不变。确认后还需点「应用设置」。',
                          style: TextStyle(
                            height: 1.5,
                            color: Color(0xff456257),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => Navigator.pop(
                          context,
                          Map<int, PianoChord>.unmodifiable(_changes),
                        ),
                        child: Text('确认和弦 · 已改 ${_changes.length} 节'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
