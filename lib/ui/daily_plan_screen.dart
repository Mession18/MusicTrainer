import 'package:flutter/material.dart';

import '../core/score/daily_plan.dart';
import '../core/score/daily_plan_store.dart';
import '../core/score/score_model.dart';
import 'practice_screen.dart';
import 'practice_settings.dart' show tempoLabel;

const _ink = Color(0xff173f37);
const _mint = Color(0xffdaeee3);

class DailyPlanEntry extends StatelessWidget {
  final DailyPlanStore store;
  const DailyPlanEntry(this.store, {super.key});

  @override
  Widget build(BuildContext context) {
    final plan = store.plan;
    final next = plan.next;
    return Material(
      color: _mint,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: SizedBox.square(
          dimension: 42,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: plan.completed.length / plan.tasks.length,
                  backgroundColor: Colors.white,
                  color: _ink,
                  strokeWidth: 3,
                ),
              ),
              Text(
                '${plan.completed.length}/${plan.tasks.length}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _ink,
                ),
              ),
            ],
          ),
        ),
        title: const Text(
          '每日计划',
          style: TextStyle(fontWeight: FontWeight.bold, color: _ink),
        ),
        subtitle: Text(
          next == null ? '今天已完成，回看练习' : '下一项 · ${plan.tasks[next].title}',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => DailyPlanScreen(store)),
        ),
      ),
    );
  }
}

class DailyPlanScreen extends StatelessWidget {
  final DailyPlanStore store;
  const DailyPlanScreen(this.store, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('每日计划')),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListenableBuilder(
            listenable: store,
            builder: (context, _) {
              final plan = store.plan;
              final day = plan.day;
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 22),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${day.month} 月 ${day.day} 日　·　已完成 ${plan.completed.length}/${plan.tasks.length} 项',
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: _ink,
                          ),
                        ),
                        const SizedBox(height: 10),
                        LinearProgressIndicator(
                          value: plan.completed.length / plan.tasks.length,
                          minHeight: 6,
                          backgroundColor: _mint,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        const SizedBox(height: 12),
                        const Text('每项跟节拍拉完一遍，全部音符被识别就计入。一遍只记一项，逐音练和示范不计。'),
                        const SizedBox(height: 4),
                        const Text(
                          '新手从空弦开始，每天按之前的跟拍记录更新。',
                          style: TextStyle(color: Color(0xff52665d)),
                        ),
                      ],
                    ),
                  ),
                  for (final (i, task) in plan.tasks.indexed)
                    _task(context, task, i),
                  if (store.temporary) const Text('本次换曲暂未写入本地，关闭应用后可能无法保留。'),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );

  Widget _task(BuildContext context, DailyTask task, int index) {
    final plan = store.plan;
    final done = plan.completed.contains(index);
    final next = plan.next == index;
    final last = index == plan.tasks.length - 1;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: next ? _ink : const Color(0xffe2e9e4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: next ? _ink : _mint,
                  foregroundColor: next ? Colors.white : _ink,
                  child: done
                      ? const Icon(Icons.check, size: 18, semanticLabel: '已完成')
                      : Text('${index + 1}'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    task.title,
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                if (last)
                  TextButton(
                    onPressed: () => _choose(context),
                    child: const Text('换一首'),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              task.score.title,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 17),
            ),
            if (task.score.id.startsWith('import_'))
              Text(
                task.score.composer,
                style: const TextStyle(color: Color(0xff476758), fontSize: 13),
              ),
            const SizedBox(height: 4),
            Text(
              '${task.bars} · ${tempoLabel(task.bpm)} BPM${task.loop ? ' · 循环' : ''}',
              style: const TextStyle(color: Color(0xff825123)),
            ),
            const SizedBox(height: 8),
            Text(task.cue),
            if (task.review != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  done ? '已完成复测，去成长档案查看改善情况。' : '跟拍拉完整段，测到目标项才计入今天的复习。',
                  style: const TextStyle(
                    color: Color(0xff476758),
                    fontSize: 13,
                  ),
                ),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: ValueKey('daily-practice-$index'),
                style: FilledButton.styleFrom(
                  backgroundColor: next ? _ink : _mint,
                  foregroundColor: next ? Colors.white : _ink,
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PracticeScreen(
                      initialScore: task.score,
                      initialIndex: task.start,
                      initialTempo: task.bpm,
                      initialRangeStart: task.start,
                      initialRangeEnd: task.end,
                      initialLoop: task.loop,
                    ),
                  ),
                ),
                icon: Icon(done ? Icons.replay : Icons.play_arrow_rounded),
                label: Text(
                  done
                      ? '再练一遍'
                      : task.review != null
                      ? '跟拍复测'
                      : '进入练习',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _choose(BuildContext context) async {
    final today = store.plan.day;
    final selected = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => _ChooseScore(
          scores: [...store.history.importedScores, ...store.history.builtIns],
          custom: store.plan.custom,
        ),
      ),
    );
    if (selected == null || !context.mounted || today != store.plan.day) return;
    await store.choose(selected.isEmpty ? null : selected);
  }
}

class _ChooseScore extends StatefulWidget {
  final List<MusicalScore> scores;
  final bool custom;
  const _ChooseScore({required this.scores, required this.custom});

  @override
  State<_ChooseScore> createState() => _ChooseScoreState();
}

class _ChooseScoreState extends State<_ChooseScore> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final matches = widget.scores
        .where(
          (s) => '${s.title} ${s.composer} ${s.tags.join(' ')}'
              .toLowerCase()
              .contains(query),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          decoration: const InputDecoration(
            hintText: '搜索曲名或作曲家',
            border: InputBorder.none,
          ),
          onChanged: (text) =>
              setState(() => query = text.trim().toLowerCase()),
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView.builder(
              key: ValueKey(query),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: matches.length + 1,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '替换今天的第 3 项',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Text('练习开头一段。可从首页「曲谱」导入自己的乐谱。'),
                        if (widget.custom)
                          TextButton.icon(
                            onPressed: () => Navigator.pop(context, ''),
                            icon: const Icon(Icons.restore),
                            label: const Text('恢复推荐'),
                          ),
                        if (matches.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 24),
                            child: Text('没有找到匹配的曲目'),
                          ),
                      ],
                    ),
                  );
                }
                final score = matches[i - 1];
                return ListTile(
                  title: Text(score.title),
                  subtitle: Text('${score.stageLevel} · ${score.composer}'),
                  trailing: const Icon(Icons.add_circle_outline),
                  onTap: () => Navigator.pop(context, score.id),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
