import 'package:flutter/material.dart';
import '../core/audio/note_converter.dart';
import '../core/cello/position_exercises.dart';
import 'audio_page.dart';
import 'fingerboard_widget.dart';

class PositionScreen extends StatefulWidget {
  final int initialGroupIndex;
  const PositionScreen({super.key, this.initialGroupIndex = 0});
  @override
  State<PositionScreen> createState() => _PositionScreenState();
}

class _PositionScreenState extends State<PositionScreen>
    with AudioPage<PositionScreen> {
  final groups = CelloPositionExercises.allGroups;
  late int groupIndex = widget.initialGroupIndex.clamp(0, groups.length - 1);
  int index = 0, hits = 0;
  bool hand = true, autoPreview = false;
  final Set<int> passed = {};
  NoteInfo? detected;
  PositionExerciseGroup get group => groups[groupIndex];
  PositionExerciseItem get item => group.items[index];

  @override
  void onInterrupted() {
    releaseAudio();
    setState(() {
      hits = 0;
      detected = null;
    });
  }

  Future<void> _toggle() async {
    if (listening || micBusy) {
      onInterrupted();
      return;
    }
    if (await startMic() && autoPreview) _listen();
  }

  void _listen() {
    hits = 0;
    preview(item.midi);
  }

  void _select(int i, {int? newGroup}) {
    setState(() {
      if (newGroup != null) {
        groupIndex = newGroup;
        passed.clear();
      }
      index = i;
      detected = null;
      hits = 0;
    });
    if (autoPreview && listening) _listen();
  }

  @override
  void onPitch(NoteInfo? note) {
    final evaluated = note == null
        ? null
        : NoteConverter.evaluateAgainstTarget(note.frequency, item.midi);
    setState(() {
      detected = evaluated;
      hits = evaluated?.isInTune == true ? hits + 1 : 0;
    });
    if (hits < 8) return;
    passed.add(index);
    if (index + 1 < group.items.length) {
      _select(index + 1);
    } else {
      onInterrupted();
      final complete = passed.length == group.items.length;
      final skipped = group.items
          .asMap()
          .keys
          .where((i) => !passed.contains(i))
          .firstOrNull;
      final finished = group;
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(complete ? '本组音高全部达标' : '已到最后一个音'),
          content: Text(
            '${finished.chipLabel} · 已达标 ${passed.length} / ${finished.items.length} 音。请对照指板自查用弦与指法。',
          ),
          actions: [
            if (skipped != null)
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _select(skipped);
                },
                child: const Text('补练跳过的音'),
              ),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _select(0, newGroup: groupIndex);
              },
              child: const Text('重练本组'),
            ),
            if (groupIndex + 1 < groups.length)
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _select(0, newGroup: groupIndex + 1);
                },
                child: const Text('下一组'),
              )
            else
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('完成'),
              ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cents = detected?.cents;
    final compact =
        MediaQuery.sizeOf(context).height < 700 ||
        MediaQuery.textScalerOf(context).scale(16) >= 21;
    final board = CelloFingerboardWidget(
      targetMidi: item.midi,
      targetFingering: item.fingering,
      currentDetectedNote: detected,
      activePosition: item.position,
      showHandFrame: hand,
    );
    final name = item.title.contains('♭')
        ? item.noteName
              .replaceAll('A#', 'B♭')
              .replaceAll('D#', 'E♭')
              .replaceAll('G#', 'A♭')
              .replaceAll('C#', 'D♭')
        : item.noteName;
    return Scaffold(
      appBar: AppBar(
        title: const Text('把位专项'),
        actions: [
          IconButton(
            tooltip: '手型参考',
            isSelected: hand,
            onPressed: () => setState(() => hand = !hand),
            icon: Icon(hand ? Icons.back_hand : Icons.back_hand_outlined),
          ),
          IconButton(
            tooltip: autoPreview ? '关闭自动示范' : '开启自动示范',
            onPressed: () => setState(() => autoPreview = !autoPreview),
            icon: Icon(
              autoPreview ? Icons.volume_up : Icons.volume_off_outlined,
            ),
          ),
        ],
      ),
      bottomNavigationBar: PracticeActions(
        toggle: _toggle,
        playing: listening,
        busy: micBusy,
        back: index > 0 ? () => _select(index - 1) : null,
        next: index + 1 < group.items.length ? () => _select(index + 1) : null,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          children: [
            DropdownButtonFormField<int>(
              key: ValueKey(groupIndex),
              initialValue: groupIndex,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: '训练内容',
                border: OutlineInputBorder(),
              ),
              items: [
                for (int i = 0; i < groups.length; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text(
                      groups[i].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v != null) _select(0, newGroup: v);
              },
            ),
            SizedBox(height: compact ? 8 : 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    group.chipLabel,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text('第 ${index + 1} / ${group.items.length} 音'),
              ],
            ),
            const SizedBox(height: 8),
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      name,
                      style: TextStyle(
                        fontSize: compact ? 32 : 44,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '试听目标音',
                    onPressed: _listen,
                    icon: const Icon(Icons.volume_up_outlined),
                  ),
                ],
              ),
            ),
            Text(
              item.finger.number == 0
                  ? '${stringName(item.string.name)} · 空弦'
                  : '${stringName(item.string.name)} · ${item.position.shortName} · ${item.finger.label}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (!compact) ...[board, const SizedBox(height: 12)],
            if (audioError != null)
              errorNotice()
            else
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: cents != null && cents.abs() > 10
                      ? const Color(0xfff9e7d9)
                      : const Color(0xffdeeee4),
                ),
                padding: EdgeInsets.all(compact ? 12 : 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cents == null
                          ? (micBusy
                                ? '正在启动…'
                                : listening
                                ? '等待琴声'
                                : '准备练习')
                          : pitchLabel(cents),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      cents == null
                          ? item.tip
                          : pitchHint(cents, open: item.finger.number == 0),
                    ),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(value: hits / 8),
                  ],
                ),
              ),
            if (compact) ...[const SizedBox(height: 8), board],
            const SizedBox(height: 16),
            Text(group.description),
            const SizedBox(height: 10),
            const Text('麦克风只核对音高，请对照指板确认用弦与指法。'),
          ],
        ),
      ),
    );
  }
}
