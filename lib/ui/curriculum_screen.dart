import 'package:flutter/material.dart';
import '../core/score/cello_curriculum.dart';
import '../core/score/score_model.dart';
import 'practice_screen.dart';
import 'bowing_screen.dart';

class CurriculumScreen extends StatefulWidget {
  const CurriculumScreen({super.key});

  @override
  State<CurriculumScreen> createState() => _CurriculumScreenState();
}

class _CurriculumScreenState extends State<CurriculumScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: CelloCurriculumManager.stages.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openPractice(MusicalScore score, {PracticeMode? mode}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PracticeScreen(
          initialScore: score,
          initialMode: mode,
        ),
      ),
    );
  }

  Color _getStageColor(int level) {
    switch (level) {
      case 1:
        return const Color(0xFF2ECC71); // 翡翠绿 - 启蒙筑基
      case 2:
        return const Color(0xFF3498DB); // 晴空蓝 - 初级发音
      case 3:
        return const Color(0xFF00CEC9); // 湖水青 - 把位探索
      case 4:
        return const Color(0xFFE67E22); // 暖阳橙 - 歌唱揉弦
      case 5:
        return const Color(0xFF9B59B6); // 典雅紫 - 换把飞跃
      case 6:
      default:
        return const Color(0xFFE74C3C); // 耀石红 - 大师殿堂
    }
  }

  @override
  Widget build(BuildContext context) {
    final stages = CelloCurriculumManager.stages;

    return Scaffold(
      appBar: AppBar(
        title: const Text('大提琴名派教学体系与24步进阶', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BowingScreen()),
              );
            },
            icon: const Icon(Icons.auto_stories, size: 16),
            label: const Text('运弓工坊'),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF6C5CE7),
              textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: const Color(0xFF2C3E50),
          unselectedLabelColor: Colors.grey,
          indicatorColor: const Color(0xFF6C5CE7),
          indicatorWeight: 3,
          tabs: stages.map((s) => Tab(text: s.shortName)).toList(),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: stages.map((stage) => _buildStageDetailView(stage)).toList(),
      ),
    );
  }

  Widget _buildStageDetailView(CelloCourseStage stage) {
    final color = _getStageColor(stage.levelNumber);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. Stage Banner Card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color.withAlpha(220), color.withAlpha(255)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: color.withAlpha(80),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(60),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'STAGE ${stage.levelNumber} · 阶段里程碑',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                  Text(
                    '${stage.steps.length} 个训练里程碑 · 配套精选乐谱',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                stage.name,
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                stage.subtitle,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withAlpha(35),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.people_alt_outlined, color: Colors.white70, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '适用对象：${stage.targetAudience}',
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 2. School Philosophy & Methodology
        _buildSectionHeader(Icons.account_balance, '学派渊源与教学体系', color),
        Card(
          elevation: 0,
          color: const Color(0xFFF8FAFC),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.grey.shade200)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: color.withAlpha(25),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '【传承流派】',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: color),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        stage.schoolPhilosophy,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 18),
                Text(
                  stage.methodologyOverview,
                  style: const TextStyle(fontSize: 12.5, height: 1.6, color: Color(0xFF334155)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // 3. Bowing & Left Hand Techniques
        _buildSectionHeader(Icons.auto_awesome, '核心技术与手型规范', color),
        Card(
          elevation: 0,
          color: const Color(0xFFF8FAFC),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.grey.shade200)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.brush, size: 18, color: Color(0xFF6C5CE7)),
                    SizedBox(width: 6),
                    Text('【右手运弓机能】', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                  ],
                ),
                const SizedBox(height: 8),
                ...stage.bowingTechniques.map((b) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('• $b', style: const TextStyle(fontSize: 12.5, height: 1.45, color: Color(0xFF475569))),
                )),
                const Divider(height: 20),
                const Row(
                  children: [
                    Icon(Icons.pan_tool_outlined, size: 18, color: Color(0xFF6C5CE7)),
                    SizedBox(width: 6),
                    Text('【左手按弦手型】', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                  ],
                ),
                const SizedBox(height: 8),
                ...stage.leftHandTechniques.map((lh) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('• $lh', style: const TextStyle(fontSize: 12.5, height: 1.45, color: Color(0xFF475569))),
                )),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // 4. Recommended Books & Goals
        _buildSectionHeader(Icons.menu_book, '推荐教材与考核目标', color),
        Card(
          elevation: 0,
          color: const Color(0xFFF8FAFC),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.grey.shade200)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('📚 权威教材建议：', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                ...stage.recommendedBooks.map((book) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('  ✓ $book', style: const TextStyle(fontSize: 12, color: Color(0xFF2C3E50), fontWeight: FontWeight.w600)),
                )),
                const SizedBox(height: 10),
                const Text('🎯 本阶段考核指标：', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 6),
                ...stage.practiceGoals.map((g) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('  ✓ $g', style: const TextStyle(fontSize: 12, color: Color(0xFF334155))),
                )),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),

        // 5. Stage Steps & Dedicated Practice Scores (The core 4 steps!)
        _buildSectionHeader(Icons.timeline, '本阶段 4 大里程碑步骤与配套乐谱', color),
        const SizedBox(height: 6),
        const Text(
          '每一步骤均融合学派教学法，直通配套乐谱。支持名家示范听赏与实琴智能评测：',
          style: TextStyle(fontSize: 12, color: Colors.grey),
        ),
        const SizedBox(height: 12),

        ...stage.steps.map((step) => _buildStepMilestoneCard(step, color)),
        const SizedBox(height: 30),
      ],
    );
  }

  Widget _buildSectionHeader(IconData icon, String title, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
          ),
        ],
      ),
    );
  }

  Widget _buildStepMilestoneCard(CurriculumStep step, Color stageColor) {
    final score = step.score;

    return Card(
      margin: const EdgeInsets.only(bottom: 18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: stageColor.withAlpha(60), width: 1.2),
      ),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Step Tag + Title + Difficulty Stars
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: stageColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'STEP ${step.stepNumber}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.title,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF6C5CE7).withAlpha(15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '📖 流派：${step.school}',
                          style: const TextStyle(fontSize: 11, color: Color(0xFF6C5CE7), fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                // Difficulty Stars
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    score.difficultyStars,
                    (idx) => const Icon(Icons.star, size: 13, color: Colors.amber),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Objective Card
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.flag, size: 14, color: Color(0xFF2ECC71)),
                      SizedBox(width: 6),
                      Text('训练目标：', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF334155))),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    step.objective,
                    style: const TextStyle(fontSize: 12, height: 1.45, color: Color(0xFF475569)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Biomechanics Tips
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.tips_and_updates_outlined, size: 14, color: Colors.amber),
                const SizedBox(width: 6),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      children: [
                        const TextSpan(
                          text: '动作机能：',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: Color(0xFF2C3E50)),
                        ),
                        TextSpan(
                          text: step.biomechanicsTips.join('； '),
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Common Pitfalls
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.warning_amber_rounded, size: 14, color: Colors.redAccent),
                const SizedBox(width: 6),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      children: [
                        const TextSpan(
                          text: '避坑指南：',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: Color(0xFFC0392B)),
                        ),
                        TextSpan(
                          text: step.commonPitfalls.join('； '),
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Passing Criteria
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.check_circle_outline, size: 14, color: Color(0xFF2ECC71)),
                const SizedBox(width: 6),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      children: [
                        const TextSpan(
                          text: '通关标准：',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5, color: Color(0xFF27AE60)),
                        ),
                        TextSpan(
                          text: step.passingCriteria,
                          style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B), height: 1.4),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 20),

            // Score Information Container
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: stageColor.withAlpha(12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: stageColor.withAlpha(40)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.library_music, color: Color(0xFF6C5CE7), size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '配套曲目：《${score.title}》',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${score.composer} · ${score.keySignature} · ${score.tempoBpm.toInt()} BPM · 共 ${score.totalNotesCount} 音符',
                          style: const TextStyle(fontSize: 11, color: Colors.blueGrey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Dual Action Buttons: [🔊 示范听赏] & [🎻 立即跟练]
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openPractice(score, mode: PracticeMode.demo),
                  icon: const Icon(Icons.headphones, size: 15),
                  label: const Text('范奏听赏'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF6C5CE7),
                    side: const BorderSide(color: Color(0xFF6C5CE7)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => _openPractice(score, mode: PracticeMode.tempoFollow),
                  icon: const Icon(Icons.play_arrow, size: 16),
                  label: const Text('立即跟练'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF6C5CE7),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
