import 'package:flutter/material.dart';

import '../core/score/cello_curriculum.dart';
import '../core/score/score_model.dart';
import '../core/score/study_books.dart';
import 'bowing_screen.dart';
import 'practice_screen.dart';
import 'suzuki_screen.dart';

class CurriculumScreen extends StatelessWidget {
  const CurriculumScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final stages = CelloCurriculumManager.stages;
    return DefaultTabController(
      length: stages.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('分级课程'),
          actions: [
            TextButton.icon(
              icon: const Icon(Icons.auto_stories_outlined),
              label: const Text('运弓工坊'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BowingScreen()),
              ),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [for (final stage in stages) Tab(text: stage.shortName)],
          ),
        ),
        body: TabBarView(children: [for (final stage in stages) _Stage(stage)]),
      ),
    );
  }
}

class _Stage extends StatelessWidget {
  final CelloCourseStage stage;
  const _Stage(this.stage);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: ListView(
          key: PageStorageKey(stage.id),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
          children: [
            Material(
              color: const Color(0xff173f37),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SuzukiScreen()),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.library_music_outlined,
                        color: Color(0xfff5d7a9),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '铃木伴学',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '第 1–${studyBooks.length} 册 · 分曲练习与曲谱',
                              style: const TextStyle(
                                color: Color(0xffd8eadd),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: Colors.white),
                    ],
                  ),
                ),
              ),
            ),
            ExpansionTile(
              key: PageStorageKey('overview-${stage.id}'),
              title: Text(
                stage.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              subtitle: Text(stage.subtitle),
              tilePadding: const EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 6,
              ),
              shape: const Border(),
              childrenPadding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _section('适合人群', [stage.targetAudience]),
                _section('本阶段目标', stage.practiceGoals),
                _section('运弓', stage.bowingTechniques),
                _section('左手', stage.leftHandTechniques),
                _section('练习方法', [
                  stage.methodologyOverview,
                  stage.schoolPhilosophy,
                ]),
                _section('参考教材', stage.recommendedBooks),
              ],
            ),
            for (final step in stage.steps)
              _Lesson(step, key: ValueKey(step.score.id)),
          ],
        ),
      ),
    );
  }
}

Widget _section(String title, Iterable<String> lines) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
      ),
      for (final line in lines)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(line, style: const TextStyle(height: 1.5)),
        ),
    ],
  ),
);

class _Lesson extends StatefulWidget {
  final CurriculumStep step;
  const _Lesson(this.step, {super.key});

  @override
  State<_Lesson> createState() => _LessonState();
}

class _LessonState extends State<_Lesson> {
  bool _targetOnly = true;
  CurriculumStep get step => widget.step;

  void _practice(PracticeMode mode) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PracticeScreen(
          initialScore: step.score,
          initialMode: mode,
          initialIndex: _targetOnly ? step.startIndex : 0,
          initialRangeStart: _targetOnly ? step.startIndex : null,
          initialRangeEnd: _targetOnly ? step.endIndex : null,
        ),
      ),
    );
  }

  Widget _mode(PracticeMode mode) {
    final style = FilledButton.styleFrom(
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
    );
    final label = FittedBox(fit: BoxFit.scaleDown, child: Text(mode.label));
    return Expanded(
      child: mode == PracticeMode.demo
          ? FilledButton(
              onPressed: () => _practice(mode),
              style: style,
              child: label,
            )
          : FilledButton.tonal(
              onPressed: () => _practice(mode),
              style: style,
              child: label,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final score = step.score;
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '第 ${step.stepNumber} 课　·　${score.tempoBpm.round()} BPM',
              style: const TextStyle(
                color: Color(0xff855122),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              step.title,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              step.objective,
              style: const TextStyle(fontSize: 15, height: 1.45),
            ),
            const SizedBox(height: 12),
            Text(
              score.title,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(step.rangeLabel),
                  selected: _targetOnly,
                  onSelected: (_) => setState(() => _targetOnly = true),
                ),
                ChoiceChip(
                  label: Text('全曲 ${score.measures.length} 小节'),
                  selected: !_targetOnly,
                  onSelected: (_) => setState(() => _targetOnly = false),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _mode(PracticeMode.demo),
                const SizedBox(width: 6),
                _mode(PracticeMode.waitForPitch),
                const SizedBox(width: 6),
                _mode(PracticeMode.tempoFollow),
              ],
            ),
            ExpansionTile(
              key: PageStorageKey('guide-${score.id}'),
              tilePadding: EdgeInsets.zero,
              shape: const Border(),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              title: const Text(
                '听辨、指法与自查',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              children: [
                _section('练习准备', [step.prerequisite]),
                _section('先听一遍', [step.listenFor]),
                _section('怎么拉', step.biomechanicsTips),
                _section('${step.rangeLabel} · 建议指法', [
                  '按顺序读指号，0 是空弦，1 到 4 是食指到小指，拇代表拇指。',
                  for (final bar in step.targetMeasures) _fingeringLine(bar),
                ]),
                _section('遇到困难', step.commonPitfalls),
                _section('回听自查', [step.passingCriteria]),
                const Text(
                  '麦克风无法确认指法和弓路，请对照谱面与动作提示自行检查。',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: Color(0xff52665d),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Keep every repeated note. A new group begins whenever the bow changes string.
String _fingeringLine(ScoreMeasure bar) {
  final line = StringBuffer('第 ${bar.number} 小节');
  String? string;
  for (final note in bar.notes) {
    final fingering = note.recommendedFingering;
    if (fingering == null) {
      line.write(note.isRest ? ' 休' : ' —');
      string = null;
      continue;
    }
    final current = fingering.string.openNoteName[0];
    if (string != current) {
      line.write('　$current弦');
      string = current;
    }
    final finger = fingering.finger.number;
    line.write(finger < 0 ? ' 拇' : ' $finger');
  }
  return line.toString();
}
