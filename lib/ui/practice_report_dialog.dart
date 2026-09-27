import 'package:flutter/material.dart';
import '../core/cello/cello_constants.dart';
import '../core/score/practice_diagnostic_engine.dart';
import '../core/score/sample_scores.dart';
import 'position_screen.dart';
import 'practice_screen.dart';

/// Interactive Post-Practice Performance Diagnostic & Evaluation Dialog.
class PracticeReportDialog extends StatelessWidget {
  final PracticeDiagnosticReport report;
  final VoidCallback onRetry;

  const PracticeReportDialog({
    super.key,
    required this.report,
    required this.onRetry,
  });

  static Future<void> show(
    BuildContext context, {
    required PracticeDiagnosticReport report,
    required VoidCallback onRetry,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PracticeReportDialog(
        report: report,
        onRetry: onRetry,
      ),
    );
  }

  Color _getScoreColor(int score) {
    if (score >= 85) return const Color(0xFF2ECC71); // Green
    if (score >= 70) return const Color(0xFF3498DB); // Blue
    if (score >= 55) return const Color(0xFFE67E22); // Orange
    return const Color(0xFFE74C3C); // Red
  }

  @override
  Widget build(BuildContext context) {
    final scoreColor = _getScoreColor(report.overallScore);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 680),
        child: Column(
          children: [
            // 1. Header Banner
            Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              decoration: BoxDecoration(
                color: scoreColor.withAlpha(20),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Row(
                children: [
                  // Circular Score
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: scoreColor.withAlpha(50),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${report.overallScore}',
                          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: scoreColor),
                        ),
                        const Text('综合评分', style: TextStyle(fontSize: 9, color: Colors.grey, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: scoreColor,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                report.performanceGrade,
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          report.score.title,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '总计 ${report.totalNotes} 音符 · 完美音准 ${report.inTuneCount} · 偏高 ${report.sharpCount} · 偏低 ${report.flatCount}',
                          style: const TextStyle(fontSize: 11, color: Colors.blueGrey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 2. Scrollable Report Body
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                children: [
                  // 2.1 Four Core Skill Metrics
                  const Text('📊 四维技能考核评分', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _buildMetricTile('音准准确率', '${report.intonationScore}%', _getScoreColor(report.intonationScore))),
                      const SizedBox(width: 8),
                      Expanded(child: _buildMetricTile('手指均衡度', '${report.fingerBalanceScore}%', _getScoreColor(report.fingerBalanceScore))),
                      const SizedBox(width: 8),
                      Expanded(child: _buildMetricTile('琴弦控制力', '${report.stringControlScore}%', _getScoreColor(report.stringControlScore))),
                      const SizedBox(width: 8),
                      Expanded(child: _buildMetricTile('完成饱满度', '${report.completionScore}%', _getScoreColor(report.completionScore))),
                    ],
                  ),
                  const Divider(height: 24),

                  // 2.2 Finger Status Breakdown
                  const Text('🖐 各手指音准与力量表现', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                  const SizedBox(height: 8),
                  ...CelloFinger.values.where((f) => f != CelloFinger.open).map((finger) {
                    final stat = report.fingerStats[finger];
                    if (stat == null || stat.totalNotes == 0) return const SizedBox.shrink();
                    final accColor = _getScoreColor(stat.accuracy);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 82,
                            child: Text(finger.label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          ),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: stat.accuracy / 100.0,
                                backgroundColor: Colors.grey.shade200,
                                valueColor: AlwaysStoppedAnimation(accColor),
                                minHeight: 8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 38,
                            child: Text(
                              '${stat.accuracy}%',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: accColor),
                              textAlign: TextAlign.end,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const Divider(height: 24),

                  // 2.3 Intelligent Diagnostics & Actionable Advice
                  Row(
                    children: [
                      const Icon(Icons.psychology, size: 18, color: Color(0xFF6C5CE7)),
                      const SizedBox(width: 6),
                      const Text(
                        '智能诊断 · 薄弱项技术解析',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...report.diagnostics.map((diag) => _buildDiagnosticCard(context, diag)),
                ],
              ),
            ),

            // 3. Bottom Action Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        onRetry();
                      },
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('再练一遍'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context),
                      style: FilledButton.styleFrom(backgroundColor: const Color(0xFF6C5CE7)),
                      child: const Text('完成练习'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricTile(String title, String val, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: color.withAlpha(15),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(val, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 2),
          Text(title, style: const TextStyle(fontSize: 10, color: Colors.blueGrey), maxLines: 1),
        ],
      ),
    );
  }

  Widget _buildDiagnosticCard(BuildContext context, SkillDiagnosticItem diag) {
    final Color badgeColor = diag.isWeakness ? const Color(0xFFE67E22) : const Color(0xFF2ECC71);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: diag.isWeakness ? const Color(0xFFFFFBF5) : const Color(0xFFF6FFF9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: diag.isWeakness ? Colors.orange.shade200 : Colors.green.shade200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                diag.skillTitle,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  diag.statusLevel,
                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '🔍 现象：${diag.symptom}',
            style: const TextStyle(fontSize: 12, color: Color(0xFF475569)),
          ),
          const SizedBox(height: 4),
          Text(
            '💡 诊断成因与秘诀：${diag.causeAndTip}',
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF334155), height: 1.4),
          ),
          if (diag.isWeakness) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                InkWell(
                  onTap: () {
                    Navigator.pop(context);
                    if (diag.recommendedPositionIndex != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const PositionScreen()),
                      );
                    } else if (diag.recommendedScoreId != null) {
                      final score = SampleScores.allCurriculumScores.firstWhere(
                        (s) => s.id == diag.recommendedScoreId,
                        orElse: () => SampleScores.bachSuiteNo1Prelude,
                      );
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => PracticeScreen(initialScore: score)),
                      );
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6C5CE7).withAlpha(15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.arrow_forward, size: 13, color: Color(0xFF6C5CE7)),
                        const SizedBox(width: 4),
                        Text(
                          '前往针对性强化训练',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF6C5CE7)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
