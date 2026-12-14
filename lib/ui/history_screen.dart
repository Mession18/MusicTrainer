import 'package:flutter/material.dart';
import '../core/score/phrase_plan.dart';
import '../core/score/practice_history_manager.dart';
import '../core/score/sample_scores.dart';
import 'practice_screen.dart';
import 'practice_settings.dart' show tempoLabel;

class PracticeHistoryScreen extends StatelessWidget {
  final PracticeHistoryManager? history;
  const PracticeHistoryScreen({super.key, this.history});
  static const _ink = Color(0xff173f37);

  static String _duration(int seconds) {
    if (seconds < 60) return '$seconds 秒';
    if (seconds < 3600) return '${seconds ~/ 60} 分 ${seconds % 60} 秒';
    return '${seconds ~/ 3600} 小时 ${seconds ~/ 60 % 60} 分';
  }

  @override
  Widget build(BuildContext context) {
    final history = this.history ?? PracticeHistoryManager();
    return ListenableBuilder(
      listenable: history.changeNotifier,
      builder: (context, _) {
        final records = history.records;
        final badges = history.allBadges;
        return Scaffold(
          appBar: AppBar(title: const Text('成长档案')),
          body: SafeArea(
            top: false,
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: records.length + 1,
              itemBuilder: (context, index) {
                if (index > 0) return _record(context, records[index - 1]);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (history.storageWarning case final String message)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          message,
                          style: const TextStyle(color: Color(0xff924c1b)),
                        ),
                      ),
                    if (records.isEmpty) ...[
                      const SizedBox(height: 48),
                      const Icon(
                        Icons.music_note_outlined,
                        color: _ink,
                        size: 56,
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        '从第一段长弓开始',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 22,
                          color: _ink,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          '完成一次有琴声记录的乐谱跟练后，这里会显示练习时长和音准变化。',
                          textAlign: TextAlign.center,
                          style: TextStyle(height: 1.6),
                        ),
                      ),
                      Center(
                        child: FilledButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => PracticeScreen(
                                initialScore: SampleScores.openStringsWarmup,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('练习四弦空弦'),
                        ),
                      ),
                      const SizedBox(height: 30),
                    ] else ...[
                      Container(
                        decoration: BoxDecoration(
                          color: _ink,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '累计练习',
                              style: TextStyle(color: Colors.white70),
                            ),
                            Text(
                              _duration(history.totalPracticeSeconds),
                              style: const TextStyle(
                                fontSize: 25,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Divider(height: 28, color: Colors.white24),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _stat('连续练习', '${history.currentStreakDays} 天'),
                                _stat(
                                  '跟练音准',
                                  history.hasTimedPractice
                                      ? '${history.averageAccuracy}%'
                                      : '—',
                                ),
                                _stat(
                                  '已识别',
                                  '${history.totalNotesPracticed} 音',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      _reviewEntry(context, history),
                    ],
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(
                        '练习勋章  ${badges.where((b) => b.isUnlocked).length} / ${badges.length}',
                      ),
                      children: [
                        for (final badge in badges)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              badge.isUnlocked
                                  ? Icons.verified_outlined
                                  : Icons.lock_outline,
                              color: badge.isUnlocked ? _ink : Colors.grey,
                            ),
                            title: Text(badge.title),
                            subtitle: Text(badge.description),
                          ),
                      ],
                    ),
                    if (records.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          '练习记录  ·  ${records.length} 次',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _reviewEntry(BuildContext context, PracticeHistoryManager history) {
    final book = history.noteReviews;
    final pending = book.pending.length, improved = book.improved.length;
    final total = pending + improved;
    return Material(
      color: const Color(0xffe1efe7),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        title: const Text(
          '错音复习',
          style: TextStyle(fontWeight: FontWeight.bold, color: _ink),
        ),
        subtitle: total == 0
            ? const Text('同一位置的问题在不同日期重复出现后，就会列入复习。')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('待复习 $pending 项 · 已改善 $improved 项'),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: improved / total,
                    color: _ink,
                    backgroundColor: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
        trailing: total == 0 ? null : const Icon(Icons.chevron_right),
        onTap: total == 0
            ? null
            : () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => _ReviewScreen(history)),
              ),
      ),
    );
  }

  Widget _stat(String title, String value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        Text(
          title,
          style: const TextStyle(fontSize: 13, color: Colors.white70),
        ),
      ],
    ),
  );

  Widget _record(BuildContext context, PracticeRecord r) {
    final score = (history ?? PracticeHistoryManager()).findScore(r.scoreId);
    final start = r.rangeStart, end = r.rangeEnd;
    var range = '';
    if (score != null &&
        start != null &&
        end != null &&
        start >= 0 &&
        start <= end &&
        end < score.allNotes.length) {
      final phrase = PhrasePlan.forScore(score)?.match(start, end);
      final a = score.allNotes[start].measureNumber,
          b = score.allNotes[end].measureNumber;
      range = phrase != null
          ? '第 ${phrase.number} 句 · ${phrase.bars}'
          : start == 0 && end == score.allNotes.length - 1
          ? '全谱'
          : a == b
          ? '第 $a 小节选段'
          : '第 $a–$b 小节选段';
    }
    final time = r.timestamp.toLocal();
    final date =
        '${time.year}年${time.month}月${time.day}日  ${TimeOfDay.fromDateTime(time).format(context)}';
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$date  ·  ${_duration(r.durationSeconds)}'
              '${r.adaptive ? "  ·  跟速基准" : ""}'
              '${r.tempoBpm != null && !r.waitForPitch ? "  ·  ${r.tempoBpm!.round()} BPM" : ""}',
              style: const TextStyle(fontSize: 13, color: Color(0xff496657)),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    r.scoreTitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: _ink,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '再次练习此曲目',
                  icon: const Icon(
                    Icons.play_circle_outline,
                    color: _ink,
                    size: 28,
                  ),
                  onPressed: () {
                    if (score == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('未找到原乐谱，请在曲谱库重新导入同一文件。')),
                      );
                      return;
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => PracticeScreen(
                          initialScore: score,
                          initialRangeStart: range.isEmpty ? null : start,
                          initialRangeEnd: range.isEmpty ? null : end,
                          initialIndex: range.isEmpty ? 0 : start!,
                          initialTempo: r.tempoBpm,
                          resumeStepByStep: r.waitForPitch,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            if (range.isNotEmpty)
              Text(
                range,
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            Text(
              r.waitForPitch
                  ? '逐音练  ·  达标 ${r.inTuneNotes}/${r.totalNotes} 音'
                  : '音准达标 ${r.accuracy}%  ·  识别 ${r.recognizedNotes}/${r.totalNotes} 音',
            ),
            if (!r.waitForPitch &&
                (r.rhythmScore != null ||
                    r.stabilityScore != null ||
                    r.gapCount != null))
              Text(
                [
                  if (r.rhythmScore case final rhythm?) '跟拍 $rhythm%',
                  if (r.stabilityScore case final stable?) '长音稳定 $stable%',
                  if (r.gapCount case final gaps?) '衔接间隙 $gaps 处',
                ].join('  ·  '),
                style: const TextStyle(color: _ink),
              ),
            if (r.primaryWeakness case final String focus)
              Text(
                '下次关注  $focus',
                style: const TextStyle(color: Color(0xff924c1b)),
              ),
          ],
        ),
      ),
    );
  }
}

class _ReviewScreen extends StatelessWidget {
  final PracticeHistoryManager history;
  const _ReviewScreen(this.history);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('错音复习')),
    body: SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: history.changeNotifier,
        builder: (context, _) {
          final book = history.noteReviews;
          final count = book.pending.length;
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: count + book.improved.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '待复习 $count 项 · 已改善 ${book.improved.length} 项',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: PracticeHistoryScreen._ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        '同一位置的同类问题在至少两天出现，就会列入复习。跟拍拉完一遍，测到这项已达标就记为改善。逐音练和漏听的音不计。',
                      ),
                    ],
                  ),
                );
              }
              final item = i <= count
                  ? book.pending[i - 1]
                  : book.improved[i - count - 1];
              return _card(context, item);
            },
          );
        },
      ),
    ),
  );

  Widget _card(BuildContext context, NoteReview item) {
    final score = item.score;
    final date = item.improvedAt ?? item.lastSeen;
    final done = item.improvedAt != null;
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              score.title,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 17,
                color: PracticeHistoryScreen._ink,
              ),
            ),
            if (score.id.startsWith('import_')) Text(score.composer),
            const SizedBox(height: 6),
            Text(
              item.location,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(
              '${date.month} 月 ${date.day} 日 · '
              '${done ? "${item.skill.label}已改善" : item.observation} · 共 ${item.days} 天出现',
              style: TextStyle(
                color: done
                    ? PracticeHistoryScreen._ink
                    : const Color(0xff854716),
              ),
            ),
            if (!done) ...[
              const SizedBox(height: 6),
              Text(item.tip),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('跟拍复测 · ${tempoLabel(item.bpm)} BPM'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.all(10),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => PracticeScreen(
                      initialScore: score,
                      initialRangeStart: item.start,
                      initialIndex: item.start,
                      initialRangeEnd: item.end,
                      initialTempo: item.bpm,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
