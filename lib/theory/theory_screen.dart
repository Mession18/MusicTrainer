import 'dart:async';
import 'package:flutter/material.dart';

import 'theory_content.dart';
import 'theory_progress.dart';
import 'theory_quiz.dart';

const _ink = Color(0xff173f37);
const _mint = Color(0xffdaeee3);
const _sand = Color(0xfff5d7a9);
const _soft = Color(0xff51655e);
const _icons = [
  Icons.music_note_rounded,
  Icons.graphic_eq,
  Icons.stairs_outlined,
  Icons.piano_outlined,
];
const _descriptions = [
  '认谱号、找音名、读升降',
  '辨时值、数休止、跟拍点按',
  '听距离、认调号、补全音阶',
  '辨和弦、听进行、写两小节',
];

class TheoryScreen extends StatefulWidget {
  final VoidCallback? onSwitch;
  final int? initialStage;
  final TheoryProgress? progress;
  const TheoryScreen({
    super.key,
    this.onSwitch,
    this.initialStage,
    this.progress,
  });
  @override
  State<TheoryScreen> createState() => _TheoryScreenState();
}

class _TheoryScreenState extends State<TheoryScreen> {
  late final _progress = widget.progress ?? TheoryProgress.shared;
  late final AppLifecycleListener _lifecycle;
  Timer? _rollover;
  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    _refresh();
    unawaited(_progress.initialize());
  }

  void _refresh() {
    _rollover?.cancel();
    _progress.refreshDay();
    final now = DateTime.now();
    _rollover = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      _refresh,
    );
  }

  @override
  void dispose() {
    _rollover?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _quiz(String title, List<TheoryQuestion> questions) {
    if (questions.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            TheoryQuiz(title: title, progress: _progress, questions: questions),
      ),
    );
  }

  void _lesson(TheoryLesson lesson) {
    final todo = lesson.questions
        .where((q) => !_progress.passed(q.id))
        .toList();
    _quiz(lesson.title, todo.isEmpty ? lesson.questions : todo);
  }

  Widget _today() {
    final count = _progress.dailyDone, total = _progress.dailyCount;
    final wrong = _progress.mistakes;
    final next = theoryLessons.firstWhere(
      (l) => l.questions.any((q) => !_progress.passed(q.id)),
      orElse: () => theoryLessons.first,
    );
    final done = count == total;
    return Container(
      decoration: BoxDecoration(
        color: _ink,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '今日五题  ·  $count / $total',
                  style: const TextStyle(
                    color: _sand,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(Icons.headphones_rounded, color: _sand, size: 29),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            done
                ? '今日五题已完成'
                : lessonByQuestion[_progress.remainingToday.first.id]!.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '已掌握 ${_progress.mastered} / ${theoryQuestions.length} 题   ·   待复习 ${wrong.length} 题',
            style: const TextStyle(color: Color(0xffd8e9e2)),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            key: const ValueKey('theory-today'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xffffe7c0),
              foregroundColor: _ink,
            ),
            onPressed: done
                ? () => _lesson(next)
                : () => _quiz('今日五题', _progress.remainingToday),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              done
                  ? (_progress.mastered == theoryQuestions.length
                        ? '从头复习'
                        : '继续课程')
                  : count == 0
                  ? '开始练习'
                  : '继续今日练习',
            ),
          ),
        ],
      ),
    );
  }

  Widget _progressPanel() {
    final mistakes = _progress.mistakes;
    final latest = _progress.lastLesson;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: EdgeInsets.zero,
          color: _mint,
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            leading: const Icon(Icons.history_edu_rounded, color: _ink),
            title: const Text(
              '错题重练',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              mistakes.isEmpty ? '答错的题会留在这里' : '还有 ${mistakes.length} 题，答对后移出',
            ),
            trailing: mistakes.isEmpty ? null : const Icon(Icons.chevron_right),
            onTap: mistakes.isEmpty ? null : () => _quiz('错题重练', mistakes),
          ),
        ),
        if (latest != null) ...[
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.bookmark_outline_rounded),
              title: Text('上次学到 · ${latest.title}'),
              subtitle: Text(
                '累计作答 ${_progress.attempts} 次，答对 ${_progress.hits} 次',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _lesson(latest),
            ),
          ),
        ],
      ],
    );
  }

  Widget _stageTile(TheoryStage stage) {
    final solved = _progress.count(stage.questions),
        total = stage.questions.length;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        key: ValueKey('theory-stage-${stage.number}'),
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                TheoryScreen(initialStage: stage.number, progress: _progress),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: _mint,
                foregroundColor: _ink,
                child: Icon(_icons[stage.number - 1]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '第 ${stage.number} 阶   ·   $solved / $total 题',
                      style: const TextStyle(fontSize: 13, color: _soft),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      stage.title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _descriptions[stage.number - 1],
                      style: const TextStyle(color: _soft, fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: solved / total,
                        color: const Color(0xff288364),
                        backgroundColor: const Color(0xffe5eee9),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                solved == total
                    ? Icons.check_circle_outline
                    : Icons.chevron_right,
                color: _ink,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lessonTile(TheoryLesson lesson, int index) {
    final total = lesson.questions.length,
        done = _progress.count(lesson.questions);
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '第 $index 课   ·   已掌握 $done / $total 题',
              style: const TextStyle(color: _soft, fontSize: 13),
            ),
            const SizedBox(height: 6),
            Text(
              lesson.title,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              lesson.guide,
              style: const TextStyle(height: 1.65, fontSize: 15),
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              key: ValueKey('theory-lesson-${lesson.id}'),
              onPressed: () => _lesson(lesson),
              icon: Icon(
                done == total ? Icons.replay : Icons.play_arrow_rounded,
              ),
              label: Text(
                done == total
                    ? '再练一遍'
                    : done == 0
                    ? '开始本课'
                    : '继续本课',
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stage = theoryStages
        .where((s) => s.number == widget.initialStage)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.onSwitch == null,
        title: stage == null && widget.onSwitch != null
            ? TextButton(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  foregroundColor: _ink,
                ),
                onPressed: widget.onSwitch,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '乐理',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 21,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(Icons.keyboard_arrow_down_rounded),
                  ],
                ),
              )
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  stage == null ? '乐理' : '第 ${stage.number} 阶 · ${stage.title}',
                ),
              ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListenableBuilder(
              listenable: _progress,
              builder: (context, _) {
                if (!_progress.ready) {
                  return const Center(child: CircularProgressIndicator());
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
                  children: [
                    if (_progress.temporary)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10),
                        child: Text(
                          '本机暂时无法保存，当前学习进度仅在本次运行中保留。',
                          style: TextStyle(color: Color(0xff8a4b13)),
                        ),
                      ),
                    if (stage == null) ...[
                      _today(),
                      const SizedBox(height: 12),
                      _progressPanel(),
                      const SizedBox(height: 22),
                      const Text(
                        '乐理课程',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 20,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final item in theoryStages) _stageTile(item),
                    ] else ...[
                      for (final (i, l) in stage.lessons.indexed)
                        _lessonTile(l, i + 1),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
