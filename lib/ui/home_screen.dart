import 'package:flutter/material.dart';
import '../core/score/practice_bookmark.dart';
import '../core/score/practice_history_manager.dart';
import '../core/score/sample_scores.dart';
import 'bowing_screen.dart';
import 'curriculum_screen.dart';
import 'history_screen.dart';
import 'position_screen.dart';
import 'practice_screen.dart';
import 'score_library_view.dart';
import 'tuner_view.dart';
import 'warmup_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int index = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: switch (index) {
      1 => const CurriculumScreen(),
      2 => const _Tools(),
      3 => const ScoreLibraryView(),
      4 => const PracticeHistoryScreen(),
      _ => _Today(onTab: (i) => setState(() => index = i)),
    },
    bottomNavigationBar: NavigationBar(
      selectedIndex: index,
      onDestinationSelected: (i) => setState(() => index = i),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: '今日',
        ),
        NavigationDestination(
          icon: Icon(Icons.menu_book_outlined),
          label: '课程',
        ),
        NavigationDestination(icon: Icon(Icons.tune), label: '工具'),
        NavigationDestination(
          icon: Icon(Icons.library_music_outlined),
          label: '曲谱',
        ),
        NavigationDestination(icon: Icon(Icons.insights), label: '成长'),
      ],
    ),
  );
}

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

class _Today extends StatelessWidget {
  final ValueChanged<int> onTab;
  const _Today({required this.onTab});
  @override
  Widget build(BuildContext context) {
    final history = PracticeHistoryManager();
    return Scaffold(
      appBar: AppBar(
        title: const Text('今日练琴'),
        actions: [
          TextButton.icon(
            onPressed: () => _open(context, const CelloTunerView()),
            icon: const Icon(Icons.graphic_eq),
            label: const Text('调音'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListenableBuilder(
            listenable: Listenable.merge([
              history.changeNotifier,
              PracticeBookmark.current,
            ]),
            builder: (context, _) {
              final bookmark = PracticeBookmark.current.value;
              final lastId =
                  bookmark?.scoreId ?? history.records.firstOrNull?.scoreId;
              final recent = lastId == null ? null : history.findScore(lastId);
              final score = recent ?? SampleScores.openStringsWarmup;
              final index = recent == null
                  ? 0
                  : (bookmark?.index ?? 0).clamp(0, score.allNotes.length - 1);
              final bpm = recent == null
                  ? score.tempoBpm
                  : (bookmark?.tempo ?? score.tempoBpm);
              final today = history.records
                  .where(
                    (r) => DateUtils.isSameDay(r.timestamp, DateTime.now()),
                  )
                  .fold<int>(0, (s, r) => s + r.durationSeconds);
              return ListView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xff173f37),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                recent == null
                                    ? '第一课　·　空弦长弓'
                                    : '上次练到　·　第 ${score.allNotes[index].measureNumber} 小节',
                                style: const TextStyle(
                                  color: Color(0xfff5d7a9),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.queue_music_rounded,
                              color: Color(0xfff5d7a9),
                              size: 32,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          score.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 24,
                            height: 1.32,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${score.keySignature}   /   ${bpm.round()} BPM   /   ${score.measures.length} 小节',
                          style: const TextStyle(color: Color(0xffc9e4d9)),
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () => _open(
                              context,
                              PracticeScreen(
                                initialScore: score,
                                initialIndex: index,
                                initialTempo: bpm,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xfff9e8c7),
                              foregroundColor: const Color(0xff173f37),
                            ),
                            label: Text(recent == null ? '开始第一课' : '继续练习'),
                            icon: const Icon(Icons.play_arrow_rounded),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '今日练习',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => onTab(1),
                        child: const Text('全部课程　›'),
                      ),
                    ],
                  ),
                  _Entry(
                    Icons.timelapse,
                    '五分钟热身',
                    '慢长弓、第一把位与换把',
                    () => _open(context, const WarmupScreen()),
                  ),
                  _Entry(
                    Icons.touch_app_outlined,
                    '把位专项',
                    '从半把位到拇指把位，按弦定位',
                    () => _open(context, const PositionScreen()),
                  ),
                  if (history.records.firstOrNull?.primaryWeakness
                      case final String weakness)
                    _Entry(
                      Icons.track_changes,
                      '复习上次难点',
                      weakness,
                      () => onTab(4),
                    )
                  else
                    _Entry(
                      Icons.hearing,
                      '逐音练习 · 小星星',
                      '拉准一个音，再看下一个',
                      () => _open(
                        context,
                        PracticeScreen(
                          initialScore: SampleScores.twinkleLittleStar,
                          initialMode: PracticeMode.waitForPitch,
                        ),
                      ),
                    ),
                  _Entry(
                    Icons.library_music_outlined,
                    '选择或导入曲谱',
                    '24 首分级练习与本地乐谱',
                    () => onTab(3),
                  ),
                  const SizedBox(height: 15),
                  Material(
                    color: const Color(0xffe5eee5),
                    borderRadius: BorderRadius.circular(16),
                    child: ListTile(
                      onTap: () => onTab(4),
                      title: Text(
                        today == 0
                            ? '完成跟练后，在这里查看进度'
                            : '今天已练 ${today ~/ 60} 分 ${today % 60} 秒',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                      trailing: const Icon(Icons.insights),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Tools extends StatelessWidget {
  const _Tools();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('练琴工具')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _Entry(
          Icons.graphic_eq,
          '空弦调音',
          'A4 = 440 Hz，试听四根空弦',
          () => _open(context, const CelloTunerView()),
        ),
        _Entry(
          Icons.touch_app_outlined,
          '把位专项',
          '逐音定位与换把练习',
          () => _open(context, const PositionScreen()),
        ),
        _Entry(
          Icons.timelapse,
          '五分钟热身',
          '三段计时，可随时暂停',
          () => _open(context, const WarmupScreen()),
        ),
        _Entry(
          Icons.auto_stories_outlined,
          '右手运弓工坊',
          '发音点、弓段和八种弓法',
          () => _open(context, const BowingScreen()),
        ),
      ],
    ),
  );
}

class _Entry extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback open;
  const _Entry(this.icon, this.title, this.subtitle, this.open);
  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        contentPadding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xffdcece1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: const Color(0xff195844)),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 13, color: Color(0xff52665d)),
        ),
        onTap: open,
        trailing: const Icon(Icons.chevron_right),
      ),
      const Divider(height: 1, color: Color(0xffd5ded6)),
    ],
  );
}
