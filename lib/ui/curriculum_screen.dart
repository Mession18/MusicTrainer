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

  void _openPractice(MusicalScore score) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PracticeScreen(initialScore: score),
      ),
    );
  }

  Color _getStageColor(int level) {
    switch (level) {
      case 1:
        return const Color(0xFF2ECC71); // Green
      case 2:
        return const Color(0xFF3498DB); // Blue
      case 3:
        return const Color(0xFFE67E22); // Orange
      case 4:
      default:
        return const Color(0xFF9B59B6); // Purple
    }
  }

  @override
  Widget build(BuildContext context) {
    final stages = CelloCurriculumManager.stages;

    return Scaffold(
      appBar: AppBar(
        title: const Text('大提琴体系化教学与各阶段跟练', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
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
                      color: Colors.white.withAlpha(50),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'STAGE ${stage.levelNumber}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                  Text(
                    '${stage.scores.length} 首跟练乐谱',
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
                  color: Colors.black.withAlpha(30),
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

        // 2. Methodology & Core Philosophy
        _buildSectionHeader(Icons.lightbulb_outline, '教学理念与阶段总述', color),
        Card(
          elevation: 0,
          color: const Color(0xFFF8FAFC),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: Colors.grey.shade200)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              stage.methodologyOverview,
              style: const TextStyle(fontSize: 13, height: 1.6, color: Color(0xFF334155)),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // 3. Bowing & Left Hand Techniques (2 Columns or cards)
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
                    Text('【右手运弓核心】', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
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
                    Text('【左手按弦手型】', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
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
        _buildSectionHeader(Icons.menu_book, '推荐教材与通关考核', color),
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

        // 5. Stage Scores for Follow-Along Practice
        _buildSectionHeader(Icons.library_music, '本阶段配套乐谱智能跟练', color),
        const SizedBox(height: 6),
        const Text('支持等音练琴（拉准才走）与节拍跟练（参考旋律伴音同步播放）：', style: TextStyle(fontSize: 12, color: Colors.grey)),
        const SizedBox(height: 12),

        ...stage.scores.map((score) => _buildScorePracticeCard(score, color)),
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

  Widget _buildScorePracticeCard(MusicalScore score, Color stageColor) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    score.title,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                  ),
                ),
                // Star difficulty
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    score.difficultyStars,
                    (idx) => const Icon(Icons.star, size: 14, color: Colors.amber),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${score.composer} · ${score.keySignature} · ${score.tempoBpm.toInt()} BPM · ${score.totalNotesCount} 音符',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            // Tags
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: score.tags.map((tag) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: stageColor.withAlpha(20),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  tag,
                  style: TextStyle(fontSize: 11, color: stageColor, fontWeight: FontWeight.w600),
                ),
              )).toList(),
            ),
            const SizedBox(height: 10),
            // Teaching Tip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.school_outlined, size: 15, color: Colors.blueGrey),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '教学重点：${score.teachingFocus}',
                      style: const TextStyle(fontSize: 11.5, color: Color(0xFF334155)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                FilledButton.icon(
                  onPressed: () => _openPractice(score),
                  icon: const Icon(Icons.play_arrow, size: 18),
                  label: const Text('进入智能跟练'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF6C5CE7),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
