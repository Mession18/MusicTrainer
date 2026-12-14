import 'package:flutter/material.dart';
import '../core/score/piano_arrangement.dart';

class PianoMix {
  final PianoStyle style;
  final String? track;
  final double volume;
  const PianoMix({this.style = PianoStyle.off, this.track, this.volume = .70});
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
  const PianoControls({
    super.key,
    required this.parts,
    required this.mix,
    required this.onChanged,
    required this.practice,
  });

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
              PianoStyle.chords => '自动配和弦，每个有旋律的小节弹一次。请先听示范核对和声。',
              PianoStyle.broken => '按小节自动配和弦，分开弹出和弦音。请先听示范核对和声。',
            },
            style: const TextStyle(
              color: Color(0xff456257),
              fontSize: 13,
              height: 1.4,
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
                      PianoMix(style: mix.style, track: mix.track, volume: v),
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
