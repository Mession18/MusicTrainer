import 'package:flutter/material.dart';
import '../core/score/cello_curriculum.dart';
import 'practice_screen.dart';
import 'bowing_screen.dart';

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
  Widget _section(String title, Iterable<String> lines) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(line, style: const TextStyle(height: 1.55)),
          ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    return ListView(
      key: PageStorageKey(stage.id),
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 30),
      children: [
        Text(
          stage.name,
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(stage.subtitle),
        const SizedBox(height: 14),
        for (final step in stage.steps)
          Card(
            margin: const EdgeInsets.only(bottom: 14),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '第 ${step.stepNumber} 课　/　${step.score.measures.length} 小节',
                    style: const TextStyle(color: Color(0xff855122)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    step.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(step.objective),
                  _section('练习曲', [step.score.title]),
                  const SizedBox(height: 14),
                  Wrap(
                    runSpacing: 8,
                    spacing: 8,
                    children: [
                      for (final (mode, label) in [
                        (PracticeMode.demo, '听示范'),
                        (PracticeMode.waitForPitch, '逐音练'),
                        (PracticeMode.tempoFollow, '跟节拍'),
                      ])
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PracticeScreen(
                                initialScore: step.score,
                                initialMode: mode,
                              ),
                            ),
                          ),
                          child: Text(label),
                        ),
                    ],
                  ),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    shape: const Border(),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    title: const Text(
                      '动作提示与自查',
                      style: TextStyle(fontSize: 15),
                    ),
                    children: [
                      _section('动作提示', step.biomechanicsTips),
                      _section('常见问题', step.commonPitfalls),
                      _section('自查目标', [step.passingCriteria]),
                      _section('教学参考', [step.school]),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ExpansionTile(
          title: const Text('本阶段目标与教学参考'),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _section('适合人群', [stage.targetAudience]),
            _section('练习目标', stage.practiceGoals),
            _section('运弓', stage.bowingTechniques),
            _section('左手', stage.leftHandTechniques),
            _section('教学思路', [
              stage.methodologyOverview,
              stage.schoolPhilosophy,
            ]),
            _section('参考教材', stage.recommendedBooks),
          ],
        ),
      ],
    );
  }
}
