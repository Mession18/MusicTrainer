import 'package:flutter/material.dart';
import '../core/instruments/instrument.dart';
import '../core/instruments/keyboard_progress.dart';
import '../core/instruments/keyboard_study.dart';
import '../core/instruments/lessons.dart';
import '../core/score/practice_history_manager.dart';
import '../core/score/score_model.dart';
import 'keyboard_practice_screen.dart';

void _start(BuildContext context, KeyboardStudy study) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => KeyboardPracticeScreen(study: study),
    ),
  );
}

void playLessonOnKeys(
  BuildContext context,
  StudioLesson lesson, {
  bool both = false,
}) {
  final h = PracticeHistoryManager.forInstrument(Instrument.piano);
  final other = both ? h.lessonFor(lesson.partnerId!) : null;
  _start(context, KeyboardStudy.lesson(lesson, other));
}

Future<void> chooseImportedKeys(
  BuildContext context,
  MusicalScore score,
) async {
  try {
    final tracks = KeyboardStudy.imported(score);
    final selected = tracks.length == 1
        ? tracks.first
        : await showModalBottomSheet<KeyboardStudy>(
            context: context,
            showDragHandle: true,
            useSafeArea: true,
            builder: (ctx) => ListView(
              shrinkWrap: true,
              children: [
                const ListTile(
                  title: Text('选择要弹的声部'),
                  subtitle: Text('同一时刻起音的琴键需一起按下。分轨按文件原始音高练习。'),
                ),
                for (final study in tracks)
                  ListTile(
                    title: Text(study.title),
                    subtitle: Text('${study.hint} · ${study.attacks.length} 组'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pop(ctx, study),
                  ),
              ],
            ),
          );
    if (selected != null && context.mounted) _start(context, selected);
  } on FormatException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}

class KeyboardLibrary extends StatefulWidget {
  const KeyboardLibrary({super.key});
  @override
  State<KeyboardLibrary> createState() => _LibraryState();
}

class _LibraryState extends State<KeyboardLibrary> {
  final history = PracticeHistoryManager.forInstrument(Instrument.piano);
  final progress = KeyboardProgress.shared;
  late final choices = [
    for (final l in history.lessons.where((l) => !l.leftHand))
      KeyboardStudy.lesson(l, history.lessonFor(l.partnerId!)),
  ];
  late final singles = [
    for (final lesson in history.lessons) KeyboardStudy.lesson(lesson),
  ];
  late final chords = KeyboardStudy.chords();
  @override
  void initState() {
    super.initState();
    progress.initialize();
  }

  Widget _group(
    BuildContext context,
    List<KeyboardStudy> studies,
    String help,
  ) {
    return ListenableBuilder(
      listenable: progress,
      builder: (_, _) => ListView(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        children: [
          Text(
            help,
            style: const TextStyle(height: 1.5, color: Color(0xff45665e)),
          ),
          const SizedBox(height: 14),
          for (final (i, s) in studies.indexed)
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                leading: CircleAvatar(child: Text('${i + 1}')),
                title: Text(
                  s.hands.length == 1 ? s.score.title : s.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  [
                    '${s.attacks.length} 组 · ${s.score.tempoBpm.round()} BPM',
                    if (progress.result(s.id) case final p?) '逐组最佳 ${p.best}%',
                    if (progress.result(s.id, timed: true) case final p?)
                      '跟拍最佳 ${p.best}%',
                  ].join('  '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _start(context, s),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 4,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('双手与和弦'),
        bottom: const TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelPadding: EdgeInsets.symmetric(horizontal: 13),
          tabs: [
            Tab(text: '双手合奏'),
            Tab(text: '和弦'),
            Tab(text: '分手练'),
            Tab(text: '我的导入'),
          ],
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: TabBarView(
              children: [
                _group(
                  context,
                  choices,
                  '直接按屏幕琴键或接入系统 MIDI 键盘。先练双手同向，再试旋律与伴奏。不使用麦克风。',
                ),
                _group(
                  context,
                  chords,
                  '同时按住同组的键，下一组有同音时先抬手再弹。可以逐组练习，也可以跟着节拍检查起音。',
                ),
                _group(
                  context,
                  singles,
                  '按 24 课的顺序分手练。先逐组认键，再跟拍。完成后可在「双手合奏」里合起来弹。',
                ),
                ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    const Text('在钢琴的「曲谱」中导入乐谱后，可用屏幕琴键或 MIDI 键盘练习。'),
                    for (final s in history.importedScores)
                      ListTile(
                        title: Text(s.title),
                        subtitle: Text(s.composer),
                        trailing: const Icon(Icons.piano),
                        onTap: () => chooseImportedKeys(context, s),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
