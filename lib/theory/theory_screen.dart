import 'dart:async';
import 'package:flutter/material.dart';

import 'theory_content.dart';
import 'theory_progress.dart';
import 'theory_quiz.dart';
import 'lesson_guide.dart';
import 'workshops.dart';

const _ink = Color(0xff173f37);
const _mint = Color(0xffdaeee3);
const _sand = Color(0xfff5d7a9);
const _soft = Color(0xff51655e);
const _icons = [
  Icons.music_note_rounded,
  Icons.graphic_eq,
  Icons.stairs_outlined,
  Icons.piano_outlined,
  Icons.av_timer_outlined,
  Icons.rotate_right_rounded,
  Icons.height,
  Icons.queue_music,
  Icons.swap_vert,
  Icons.library_music_outlined,
];
const _descriptions = [
  '认谱号、找音名、读升降',
  '辨时值、数休止、跟拍点按',
  '听距离、认调号、补全音阶',
  '辨和弦、听进行、写两小节',
  '切分、复拍、三连音与不规则拍子',
  '五度圈、关系调与三种小调',
  '音程度数、性质、转位和等音',
  '和弦转位、属七和弦与终止式',
  '四种谱号、八度、移调与实音',
  '力度、奏法、配器和曲式',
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
  int _page = 0;
  void _guide(TheoryLesson lesson) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonGuide(lesson: lesson, progress: _progress),
      ),
    );
  }

  void _check(int stage) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TheoryQuiz(
          title: stage == 0 ? '起点测评' : '第 $stage 阶测验',
          assessment: stage,
          studyBuilder: (lesson) =>
              LessonGuide(lesson: lesson, progress: _progress),
          progress: _progress,
          questions: _progress.paper(stage),
        ),
      ),
    );
  }

  Widget _assessment(int stage) {
    final past = _progress.check(stage);
    final intro = stage == 0;
    final next = theoryLessons
        .where((l) => l.id == past?.recommendation)
        .firstOrNull;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            key: ValueKey('check-$stage'),
            contentPadding: const EdgeInsets.symmetric(
              vertical: 4,
              horizontal: 14,
            ),
            leading: Icon(
              past != null && past.passed
                  ? Icons.verified_outlined
                  : Icons.fact_check_outlined,
              color: _ink,
            ),
            title: Text(
              intro ? '起点测评' : '第 $stage 阶测验',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              past == null
                  ? intro
                        ? '每阶抽一道题，找适合你的起点'
                        : '每课抽两题，答对 80% 建议进阶'
                  : '上次 ${past.correct} / ${past.total}   ·   最佳 ${past.best} / ${past.total}',
            ),
            onTap: () => _check(stage),
            trailing: const Icon(Icons.chevron_right),
          ),
          if (next != null)
            TextButton(
              onPressed: () => _guide(next),
              child: Text('建议先学 · ${next.title}'),
            ),
        ],
      ),
    );
  }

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
    final next = _progress.nextLesson;
    final stage = theoryStages.firstWhere((s) => s.lessons.contains(next));
    final done = count == total;
    return Container(
      decoration: BoxDecoration(
        color: _ink,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '第 ${stage.number} 阶   /   ${stage.title}',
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
            next.title,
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
            key: const ValueKey('theory-guide'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xffffe7c0),
              foregroundColor: _ink,
            ),
            onPressed: () => _guide(next),
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(
              _progress.mastered == theoryQuestions.length
                  ? '从头复习'
                  : _progress.attempts == 0
                  ? '开始第一课'
                  : '继续学习',
            ),
          ),
          const SizedBox(height: 4),
          TextButton.icon(
            key: const ValueKey('theory-today'),
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: done
                ? () => setState(() => _page = 1)
                : () => _quiz('今日五题', _progress.remainingToday),
            icon: Icon(done ? Icons.check_circle_outline : Icons.edit_note),
            label: Text(done ? '今日五题已完成 · 去练专项' : '今日五题  $count / $total'),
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
        if (_progress.due.isNotEmpty)
          ListTile(
            leading: const Icon(Icons.history_rounded),
            title: Text('间隔复习 · ${_progress.due.length} 题'),
            subtitle: const Text('每次最多十题，正确后延长复习间隔'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _quiz('间隔复习', _progress.due.take(10).toList()),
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
            OutlinedButton.icon(
              key: ValueKey('guide-open-${lesson.id}'),
              onPressed: () => _guide(lesson),
              icon: const Icon(Icons.volume_up_outlined),
              label: const Text('听例子，跟着练'),
            ),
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
      bottomNavigationBar: stage != null
          ? null
          : NavigationBar(
              selectedIndex: _page,
              onDestinationSelected: (v) => setState(() => _page = v),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.auto_stories_outlined),
                  label: '课程',
                ),
                NavigationDestination(
                  icon: Icon(Icons.headphones_outlined),
                  label: '专项',
                ),
                NavigationDestination(
                  icon: Icon(Icons.insights_rounded),
                  label: '复习与记录',
                ),
              ],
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
                  key: ValueKey('theory-list-$_page'),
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
                    if (stage != null) ...[
                      _assessment(stage.number),
                      const SizedBox(height: 10),
                      for (final (i, l) in stage.lessons.indexed)
                        _lessonTile(l, i + 1),
                    ] else if (_page == 0) ...[
                      _today(),
                      const SizedBox(height: 14),
                      LabShortcuts(_progress),
                      const SizedBox(height: 6),
                      _assessment(0),
                      const SizedBox(height: 12),
                      const Text(
                        '系统课程 · 10 阶 36 课',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 20,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final item in theoryStages) _stageTile(item),
                    ] else if (_page == 1)
                      ...workshopPlan(context, _progress)
                    else ...[
                      _progressPanel(),
                      const SizedBox(height: 20),
                      const Text(
                        '阶段测验',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '已达标 ${theoryStages.where((s) => _progress.check(s.number)?.passed == true).length} / ${theoryStages.length} 阶 · 以上次测验为准',
                      ),
                      if (_progress.check(0) != null) _assessment(0),
                      for (final item in theoryStages)
                        if (_progress.check(item.number) != null)
                          _assessment(item.number),
                      const SizedBox(height: 18),
                      ...workshopLog(context, _progress),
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
