import 'package:flutter/material.dart';

import '../core/audio/note_converter.dart';
import '../core/instruments/instrument.dart';
import '../core/instruments/string_scales.dart';
import 'audio_page.dart';
import 'practice_screen.dart';
import 'sheet_music_painter.dart';

class StringScalesScreen extends StatefulWidget {
  const StringScalesScreen({super.key, required this.kind})
    : assert(kind == Instrument.violin || kind == Instrument.viola);
  final Instrument kind;

  @override
  State<StringScalesScreen> createState() => _StringScalesScreenState();
}

class _StringScalesScreenState extends State<StringScalesScreen>
    with AudioPage<StringScalesScreen> {
  late final exercises = stringScales(widget.kind).toList();
  late final scales = exercises
      .where((s) => s.pattern == StringPattern.roundTrip)
      .toList();
  late String selected = scales.first.key;
  StringPattern pattern = StringPattern.roundTrip;
  int index = 0;
  int bpm = 64;

  StringScale get exercise =>
      exercises.firstWhere((s) => s.key == selected && s.pattern == pattern);

  @override
  void onPitch(NoteInfo? note) {}
  @override
  void onInterrupted() => releaseAudio();

  void _change(String key, StringPattern shape) {
    releaseAudio();
    setState(() {
      selected = key;
      pattern = shape;
      index = 0;
    });
  }

  Future<void> _chooseKey() async {
    releaseAudio();
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        child: ListView(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                '选择调性',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            for (final s in scales)
              ListTile(
                title: Text(s.key),
                subtitle: Text(s.degrees.join('  ')),
                selected: s.key == selected,
                trailing: s.key == selected
                    ? const Icon(Icons.check_circle)
                    : null,
                onTap: () => Navigator.pop(context, s.key),
              ),
          ],
        ),
      ),
    );
    if (mounted && choice != null) _change(choice, pattern);
  }

  void _play(int i) {
    setState(() => index = i);
    preview(exercise.score.allNotes[i].midi, instrument: widget.kind);
  }

  void _practice(PracticeMode mode) {
    releaseAudio();
    final score = exercise.score;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PracticeScreen(
          initialScore: score,
          initialMode: mode,
          initialTempo: bpm.toDouble(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = exercise;
    final s = current.score;
    final note = s.allNotes[index];
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('音阶与琶音')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
              children: [
                Material(
                  color: colors.secondaryContainer,
                  borderRadius: BorderRadius.circular(20),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    title: Text(
                      selected,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      '${widget.kind.label} · ${current.degrees.join("  ")}',
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 6,
                    ),
                    trailing: const Icon(
                      Icons.expand_more,
                      semanticLabel: '选择调性',
                    ),
                    onTap: _chooseKey,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    for (final p in StringPattern.values)
                      ChoiceChip(
                        label: Text(p.label),
                        selected: pattern == p,
                        showCheckmark: false,
                        onSelected: (_) => _change(selected, p),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: [
                      SizedBox(
                        height: 188,
                        child: SheetMusicWidget(
                          score: s,
                          activeNoteIndex: index,
                          onNoteTapped: _play,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _play(index),
                        icon: const Icon(Icons.volume_up_outlined),
                        label: Text(
                          '${note.displayName} · ${widget.kind.guide(note.midi)}',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                const Text('左右滑动看全谱，点音符试听单音。', style: TextStyle(fontSize: 13)),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$bpm BPM',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      tooltip: '减慢 4 BPM',
                      onPressed: bpm <= 40
                          ? null
                          : () => setState(() => bpm -= 4),
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    IconButton(
                      tooltip: '加快 4 BPM',
                      onPressed: bpm >= 120
                          ? null
                          : () => setState(() => bpm += 4),
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
                FilledButton.icon(
                  icon: const Icon(Icons.headphones),
                  label: const Text('听示范'),
                  onPressed: () => _practice(PracticeMode.demo),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonal(
                        onPressed: () => _practice(PracticeMode.waitForPitch),
                        child: const Text('逐音练'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.tonal(
                        onPressed: () => _practice(PracticeMode.tempoFollow),
                        child: const Text('跟节拍'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(current.hint, style: const TextStyle(height: 1.5)),
                const SizedBox(height: 8),
                Text(pattern.rhythm, style: const TextStyle(height: 1.5)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
