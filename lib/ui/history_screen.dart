import 'package:flutter/material.dart';
import '../core/score/practice_history_manager.dart';
import '../core/score/sample_scores.dart';
import 'practice_screen.dart';

/// Practice Growth Archive & Habit Diary Screen
class PracticeHistoryScreen extends StatefulWidget {
  const PracticeHistoryScreen({super.key});

  @override
  State<PracticeHistoryScreen> createState() => _PracticeHistoryScreenState();
}

class _PracticeHistoryScreenState extends State<PracticeHistoryScreen> {
  final PracticeHistoryManager _historyManager = PracticeHistoryManager();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _historyManager.changeNotifier,
      builder: (context, _) {
        final records = _historyManager.records;
        final totalMin = (_historyManager.totalPracticeSeconds / 60).round();
        final streak = _historyManager.currentStreakDays;
        final avgAcc = _historyManager.averageAccuracy;
        final totalNotes = _historyManager.totalNotesPracticed;
        final badges = _historyManager.allBadges;
        final unlockedCount = badges.where((b) => b.isUnlocked).length;

        return Scaffold(
          appBar: AppBar(
            title: const Text('练琴档案与成长日记', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          ),
          body: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            children: [
              // 1. Overall Stats Summary Card
              _buildStatsCard(streak, totalMin, avgAcc, totalNotes),

              const SizedBox(height: 16),

              // 2. Achievement Badges Wall
              _buildBadgesSection(badges, unlockedCount),

              const SizedBox(height: 16),

              // 3. Weakness Diagnosis & Target Prescription Card
              _buildWeaknessPrescriptionCard(records),

              const SizedBox(height: 16),

              // 4. Session History List
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '历史练琴日志',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                  ),
                  Text(
                    '共 ${records.length} 次练习',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              if (records.isEmpty)
                Container(
                  padding: const EdgeInsets.all(32),
                  alignment: Alignment.center,
                  child: const Text('暂无练习记录，快去乐谱库开始首次跟练吧！', style: TextStyle(color: Colors.grey)),
                )
              else
                ...records.map((r) => _buildRecordCard(r)),

              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatsCard(int streak, int totalMin, int avgAcc, int totalNotes) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2C3E50), Color(0xFF34495E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(30),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_graph, color: Color(0xFF00CEC9), size: 18),
              SizedBox(width: 6),
              Text(
                '大提琴技能精进档案',
                style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _buildStatTile('🔥 连续练习', '$streak', '天'),
              _buildStatTile('⏳ 累计时长', '$totalMin', '分钟'),
              _buildStatTile('🎯 综合音准', '$avgAcc', '%'),
              _buildStatTile('🎵 练习音符', '$totalNotes', '音'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatTile(String label, String value, String unit) {
    return Expanded(
      child: Column(
        children: [
          RichText(
            text: TextSpan(
              text: value,
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
              children: [
                TextSpan(
                  text: ' $unit',
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.normal, color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10)),
        ],
      ),
    );
  }

  Widget _buildBadgesSection(List<CelloBadge> badges, int unlockedCount) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              '勋章成就墙',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
            Text(
              '已解锁 $unlockedCount / ${badges.length}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF6C5CE7)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 96,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: badges.length,
            separatorBuilder: (context, index) => const SizedBox(width: 8),
            itemBuilder: (context, idx) {
              final badge = badges[idx];
              return Container(
                width: 140,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: badge.isUnlocked ? const Color(0xFFF0EBF8) : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: badge.isUnlocked ? const Color(0xFF6C5CE7).withAlpha(120) : Colors.grey.shade300,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(badge.iconEmoji, style: const TextStyle(fontSize: 18)),
                        const Spacer(),
                        Icon(
                          badge.isUnlocked ? Icons.check_circle : Icons.lock_outline,
                          size: 14,
                          color: badge.isUnlocked ? const Color(0xFF2ECC71) : Colors.grey,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      badge.title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: badge.isUnlocked ? const Color(0xFF2C3E50) : Colors.grey,
                      ),
                    ),
                    Text(
                      badge.description,
                      style: TextStyle(fontSize: 9, color: Colors.grey.shade600),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildWeaknessPrescriptionCard(List<PracticeRecord> records) {
    // Find the most frequent weakness in recent sessions
    final weaknessCounts = <String, int>{};
    for (final r in records) {
      if (r.primaryWeakness != null && r.primaryWeakness!.isNotEmpty) {
        weaknessCounts[r.primaryWeakness!] = (weaknessCounts[r.primaryWeakness!] ?? 0) + 1;
      }
    }

    String focusWeakness = '小指(4指)偏低';
    if (weaknessCounts.isNotEmpty) {
      focusWeakness = weaknessCounts.entries.reduce((a, b) => a.value > b.value ? a : b).key;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9E6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFD56B)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.psychology, color: Color(0xFFE67E22), size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'AI 提琴导师 · 智能薄弱点诊断',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF874D00)),
                ),
                const SizedBox(height: 4),
                Text(
                  '近期高频需提升技能：【$focusWeakness】。\n建议在练琴前先进行针对性手架与把位慢练，保持小指弧度垂直站立。',
                  style: const TextStyle(fontSize: 11, height: 1.4, color: Color(0xFF874D00)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordCard(PracticeRecord r) {
    Color accColor = const Color(0xFF2ECC71);
    if (r.accuracy < 75) {
      accColor = const Color(0xFF3498DB);
    } else if (r.accuracy < 85) {
      accColor = const Color(0xFFE67E22);
    }

    final durationMin = (r.durationSeconds / 60).toStringAsFixed(1);
    final dateStr = '${r.timestamp.month}月${r.timestamp.day}日 ${r.timestamp.hour.toString().padLeft(2, '0')}:${r.timestamp.minute.toString().padLeft(2, '0')}';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Accuracy circular badge
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: accColor.withAlpha(20),
              shape: BoxShape.circle,
              border: Border.all(color: accColor, width: 2),
            ),
            alignment: Alignment.center,
            child: Text(
              '${r.accuracy}%',
              style: TextStyle(color: accColor, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
          const SizedBox(width: 12),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        r.scoreTitle,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xFF6C5CE7).withAlpha(25),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        r.stageLevel,
                        style: const TextStyle(color: Color(0xFF6C5CE7), fontSize: 9, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '$dateStr · 时长 $durationMin 分钟 · ${r.inTuneNotes}/${r.totalNotes} 音准音',
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                ),
                if (r.primaryWeakness != null && r.primaryWeakness!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    '⚠️ 诊断点：${r.primaryWeakness}',
                    style: const TextStyle(fontSize: 10, color: Color(0xFFE67E22), fontWeight: FontWeight.w500),
                  ),
                ],
              ],
            ),
          ),
          // Practice again button
          IconButton(
            icon: const Icon(Icons.play_circle_outline, color: Color(0xFF6C5CE7)),
            tooltip: '再次练习此曲目',
            onPressed: () {
              final score = SampleScores.allCurriculumScores.firstWhere(
                (s) => s.id == r.scoreId,
                orElse: () => SampleScores.bachSuiteNo1Prelude,
              );
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => PracticeScreen(initialScore: score)),
              );
            },
          ),
        ],
      ),
    );
  }
}
