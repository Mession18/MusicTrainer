import 'dart:async';
import 'package:flutter/material.dart';
import '../core/score/piano_part.dart';
import 'lesson_examples.dart';
import 'sight_cards.dart';
import 'sight_staff.dart';
import 'theory_audio.dart';
import 'theory_content.dart';
import 'theory_progress.dart';
import 'theory_quiz.dart';
import 'workshops.dart';

const _head = TextStyle(
  fontSize: 18,
  fontWeight: FontWeight.bold,
  color: Color(0xff173f37),
);
const _body = TextStyle(fontSize: 15, height: 1.65, color: Color(0xff2e5046));

class LessonGuide extends StatefulWidget {
  final TheoryLesson lesson;
  final TheoryProgress progress;
  final TheoryAudio? audio;
  const LessonGuide({
    super.key,
    required this.lesson,
    required this.progress,
    this.audio,
  });
  @override
  State<LessonGuide> createState() => _LessonGuideState();
}

class _LessonGuideState extends State<LessonGuide> {
  late final audio = widget.audio ?? TheoryAudio();
  late final lesson = widget.lesson;
  late final example = lessonExamples[lesson.id]!;
  late final stage = theoryStages.firstWhere((s) => s.lessons.contains(lesson));
  late final AppLifecycleListener life;
  int? current;
  bool failed = false;
  int ticket = 0;
  @override
  void initState() {
    super.initState();
    life = AppLifecycleListener(onHide: _stop);
  }

  void _stop() {
    ticket++;
    audio.stop();
    if (mounted) setState(() => current = null);
  }

  @override
  void dispose() {
    ticket++;
    life.dispose();
    audio.dispose();
    super.dispose();
  }

  void _play({bool slow = false, int? single}) {
    if (current != null) {
      _stop();
      return;
    }
    final token = ++ticket;
    final all = example.clip(slow: slow);
    final time = (all.ms - 240) ~/ example.cells.length;
    final clip = single == null
        ? all
        : TheoryClip(
            900,
            [
                  for (final n in all.keys)
                    if (n.startBeat == single * time) n,
                ]
                .map((n) => PianoNote(n.midi, 0, 700, velocity: n.velocity))
                .toList(),
          );
    setState(() {
      current = single ?? 0;
      failed = false;
    });
    unawaited(
      audio.play(
        clip,
        (ms) {
          if (mounted &&
              ticket == token &&
              single == null &&
              current != ms ~/ time) {
            setState(() => current = ms ~/ time);
          }
        },
        (ok) {
          if (mounted && ticket == token) {
            setState(() {
              current = null;
              failed = !ok;
            });
          }
        },
      ),
    );
  }

  void _quiz() {
    _stop();
    final todo = lesson.questions
        .where((q) => !widget.progress.passed(q.id))
        .toList();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TheoryQuiz(
          title: lesson.title,
          progress: widget.progress,
          questions: todo.isEmpty ? lesson.questions : todo,
        ),
      ),
    );
  }

  Widget _clefs() => Wrap(
    alignment: WrapAlignment.spaceEvenly,
    children: [
      for (final clef in SightClef.values)
        if (lesson.id == 'adv-clefs' || clef != SightClef.tenor)
          SizedBox(
            width: 114,
            child: Column(
              children: [
                SightStaff(
                  card: SightCard(
                    SightSkill.flash,
                    clef,
                    const [SightNote(28)],
                    '',
                    '',
                    '',
                  ),
                ),
                Text('${clef.name} · C4', style: _body),
              ],
            ),
          ),
    ],
  );

  Widget _clip() {
    final cells = example.cells;
    final anchor = lesson.id == 'anchors' || lesson.id == 'adv-clefs';
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('听一听', style: _head),
            const SizedBox(height: 6),
            Text(example.listen, style: _body),
            if (anchor) _clefs(),
            if (lesson.id == 'steps' || lesson.id == 'alter')
              SightStaff(
                card: SightCard(
                  SightSkill.key,
                  SightClef.treble,
                  lesson.id == 'steps'
                      ? const [
                          SightNote(30),
                          SightNote(31, at: 1),
                          SightNote(32, at: 2),
                          SightNote(34, at: 3),
                          SightNote(32, at: 4),
                        ]
                      : const [
                          SightNote(31),
                          SightNote(31, change: 1, sign: 1),
                          SightNote(31, sign: 0),
                        ],
                  '',
                  '',
                  '',
                ),
                focus: current,
              ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 5,
              runSpacing: 6,
              children: [
                for (final (i, cell) in cells.indexed)
                  Material(
                    color: current == i
                        ? const Color(0xff15614e)
                        : example.pulse > 0 && i % example.pulse == 0
                        ? const Color(0xfffbe5bd)
                        : const Color(0xffe1efe8),
                    borderRadius: BorderRadius.circular(9),
                    child: InkWell(
                      onTap: current != null || example.pitches(cell).isEmpty
                          ? null
                          : () => _play(single: i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 10,
                        ),
                        child: Text(
                          example.name(cell),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: current == i
                                ? Colors.white
                                : const Color(0xff173f37),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              example.pulse > 0 ? '浅金色是拍点。点音名可单独听。' : '点一个音或一组和弦，可以单独听。',
              style: const TextStyle(fontSize: 12, color: Color(0xff52665d)),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: _play,
                  key: const ValueKey('lesson-play'),
                  icon: Icon(
                    current == null ? Icons.volume_up_outlined : Icons.stop,
                  ),
                  label: Text(current == null ? '播放示范' : '停止'),
                ),
                if (current == null)
                  TextButton(
                    onPressed: () => _play(slow: true),
                    child: const Text('75% 慢速'),
                  ),
              ],
            ),
            if (failed) const Text('播放中断，请检查音频输出后再试。'),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final i = theoryLessons.indexOf(lesson);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '第 ${stage.number} 阶 · 第 ${stage.lessons.indexOf(lesson) + 1} 课',
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 670),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 34),
              children: [
                Text(lesson.title, style: _head.copyWith(fontSize: 24)),
                const SizedBox(height: 12),
                Text(lesson.guide, style: _body),
                const SizedBox(height: 18),
                _clip(),
                const SizedBox(height: 20),
                const Text('自己试试', style: _head),
                const SizedBox(height: 6),
                Text(example.tryIt, style: _body),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _quiz,
                  icon: const Icon(Icons.edit_note),
                  label: Text('本课练习 · ${lesson.questions.length} 题'),
                ),
                const SizedBox(height: 6),
                OutlinedButton(
                  onPressed: () {
                    _stop();
                    openLab(
                      context,
                      widget.progress,
                      example.track,
                      skill: example.skill,
                      level: example.level,
                    );
                  },
                  child: Text('专项训练 · ${example.skill}'),
                ),
                if (i + 1 < theoryLessons.length)
                  TextButton(
                    onPressed: () {
                      _stop();
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute<void>(
                          builder: (_) => LessonGuide(
                            lesson: theoryLessons[i + 1],
                            progress: widget.progress,
                          ),
                        ),
                      );
                    },
                    child: Text('下一课 · ${theoryLessons[i + 1].title}'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
