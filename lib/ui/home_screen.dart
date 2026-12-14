import 'package:flutter/material.dart';
import '../core/audio/tone_audio_service.dart';
import '../core/instruments/instrument.dart';
import '../core/instruments/learning_direction.dart';
import '../theory/theory_screen.dart';
import 'studio_screen.dart';
import '../core/score/daily_plan_store.dart';
import '../core/score/practice_bookmark.dart';
import '../core/score/practice_history_manager.dart';
import '../core/score/sample_scores.dart';
import '../core/score/score_model.dart';
import '../core/score/study_books.dart';
import 'bowing_screen.dart';
import 'curriculum_screen.dart';
import 'daily_plan_screen.dart';
import 'history_screen.dart';
import 'latency_screen.dart';
import '../core/audio/latency_calibration.dart';
import 'position_screen.dart';
import 'practice_screen.dart';
import 'practice_settings.dart' show tempoLabel;
import 'score_library_view.dart';
import 'suzuki_screen.dart';
import 'tuner_view.dart';
import 'warmup_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _daily = DailyPlanStore(PracticeHistoryManager());
  late final AppLifecycleListener _lifecycle;
  int index = 0;
  bool switching = false;

  Future<void> _switch() async {
    if (switching) return;
    switching = true;
    try {
      final chosen = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (context) => SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ListTile(
                  title: Text(
                    '选择学习方向',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text('每个方向单独保存进度和练习记录。'),
                ),
                for (final kind in <Instrument?>[...Instrument.values, null])
                  ListTile(
                    leading: Icon(switch (kind) {
                      null => Icons.school_outlined,
                      Instrument.piano => Icons.piano_outlined,
                      _ => Icons.music_note_outlined,
                    }),
                    title: Text(kind?.label ?? '乐理'),
                    subtitle: Text(switch (kind) {
                      null => '36 课 · 听音、读谱与节奏训练',
                      Instrument.cello => '24 课与十册伴学',
                      Instrument.piano => '36 课 · 分手到双手合奏',
                      _ => '${kind.clefLabel} · 空弦到换把',
                    }),
                    selected: LearningDirection.current.value == kind,
                    trailing: LearningDirection.current.value == kind
                        ? const Icon(Icons.check_circle)
                        : null,
                    onTap: () => Navigator.pop(context, kind?.name ?? 'theory'),
                  ),
              ],
            ),
          ),
        ),
      );
      if (!mounted ||
          chosen == null ||
          chosen == (LearningDirection.current.value?.name ?? 'theory')) {
        return;
      }
      final kind = chosen == 'theory' ? null : Instrument.values.byName(chosen);
      await ToneAudioService().stop();
      if (!mounted) return;
      index = 0;
      final ok = await LearningDirection.select(kind);
      if (!ok && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('本次切换已生效，暂时无法保存学习方向。')));
      }
    } finally {
      switching = false;
    }
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _daily.refresh);
    _daily.initialize();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _daily.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Instrument?>(
    valueListenable: LearningDirection.current,
    builder: (context, kind, _) => switch (kind) {
      null => TheoryScreen(onSwitch: _switch),
      Instrument.cello => _cello(),
      _ => StudioScreen(key: ValueKey(kind), kind: kind, onSwitch: _switch),
    },
  );

  Widget _cello() => Scaffold(
    body: switch (index) {
      1 => const CurriculumScreen(),
      2 => const _Tools(),
      3 => const ScoreLibraryView(),
      4 => const PracticeHistoryScreen(),
      _ => _Today(
        daily: _daily,
        onSwitch: _switch,
        onTab: (i) => setState(() => index = i),
      ),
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

String _bars(MusicalScore score, int start, int end) {
  final first = score.allNotes[start].measureNumber;
  final last = score.allNotes[end].measureNumber;
  return first == last ? '第 $first 小节' : '第 $first–$last 小节';
}

class _Today extends StatelessWidget {
  final DailyPlanStore daily;
  final ValueChanged<int> onTab;
  final VoidCallback onSwitch;
  const _Today({
    required this.daily,
    required this.onTab,
    required this.onSwitch,
  });
  @override
  Widget build(BuildContext context) {
    final history = daily.history;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 8,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton.icon(
                key: const ValueKey('switch-direction'),
                onPressed: onSwitch,
                icon: const Text(
                  '大提琴',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                ),
                label: const Icon(Icons.expand_more),
              ),
              const Text(
                '今日练琴',
                style: TextStyle(fontSize: 15, color: Color(0xff58746c)),
              ),
            ],
          ),
        ),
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
            listenable: Listenable.merge([daily, PracticeBookmark.current]),
            builder: (context, _) {
              final records = history.records;
              final last = records.firstOrNull;
              final lastScore = last == null
                  ? null
                  : history.findScore(last.scoreId);
              final saved = PracticeBookmark.current.value;
              final savedScore = saved == null
                  ? null
                  : history.findScore(saved.scoreId);
              // A removed import must never lend its bounds to a different score.
              final bookmark = savedScore == null ? null : saved;
              final recent = savedScore ?? lastScore;
              final score = recent ?? SampleScores.openStringsWarmup;
              final limit = score.allNotes.length - 1;
              final start = (bookmark?.start ?? 0).clamp(0, limit);
              final end = (bookmark?.end ?? limit).clamp(start, limit);
              final index = (bookmark?.index ?? 0).clamp(start, end);
              final bpm = bookmark?.tempo ?? score.tempoBpm;
              final loop = bookmark?.loop ?? false;
              final stepByStep = bookmark?.waitForPitch ?? false;
              final study = studyFor(history.lastStudy);
              final span = start == 0 && end == limit
                  ? '${score.measures.length} 小节'
                  : _bars(score, start, end);
              final today = records
                  .where(
                    (r) => DateUtils.isSameDay(
                      r.timestamp.toLocal(),
                      daily.plan.day,
                    ),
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
                          [
                            score.keySignature,
                            if (stepByStep) '逐音练' else '${tempoLabel(bpm)} BPM',
                            loop ? '$span 循环' : span,
                          ].join('   /   '),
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
                                initialRangeStart: start,
                                initialRangeEnd: end,
                                initialLoop: loop,
                                resumeStepByStep: stepByStep,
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
                  const SizedBox(height: 12),
                  DailyPlanEntry(daily),
                  const SizedBox(height: 10),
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
                    Icons.menu_book_outlined,
                    '铃木伴学',
                    study == null
                        ? '第 1–${studyBooks.length} 册 · 分曲练习与曲谱'
                        : '上次翻到第 ${study.volume} 册 · ${study.title}',
                    () => _open(context, const SuzukiScreen()),
                  ),
                  if (last != null &&
                      (last.primaryWeakness != null ||
                          last.reviewStart != null))
                    _review(context, last, lastScore),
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
                  if (last?.primaryWeakness == null &&
                      last?.reviewStart == null)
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
                    '分级练习、铃木伴学与本地乐谱',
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

  Widget _review(
    BuildContext context,
    PracticeRecord record,
    MusicalScore? score,
  ) {
    final start = record.reviewStart, end = record.reviewEnd;
    if (score == null ||
        start == null ||
        end == null ||
        start < 0 ||
        end < start ||
        end >= score.allNotes.length ||
        !score.allNotes.getRange(start, end + 1).any((n) => !n.isRest)) {
      // Older records store a text recommendation only.
      return _Entry(
        Icons.track_changes,
        '复习上次难点',
        record.primaryWeakness ?? '在成长记录中查看上次练习',
        () => onTab(4),
      );
    }
    return _Entry(
      Icons.track_changes,
      '复习上次难点',
      '${score.title}\n${record.primaryWeakness ?? _bars(score, start, end)} · 75% 速度循环',
      () => _open(
        context,
        PracticeScreen(
          initialScore: score,
          initialIndex: start,
          initialRangeStart: start,
          initialRangeEnd: end,
          initialTempo: score.tempoBpm * .75,
          initialLoop: true,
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
        ListenableBuilder(
          listenable: LatencySettings.instance,
          builder: (context, _) => _Entry(
            Icons.sync_alt_rounded,
            '音频延迟校准',
            '${LatencySettings.instance.active.label} · 跟拍补偿 ${LatencySettings.instance.delayMs} 毫秒',
            () => _open(context, const LatencyScreen()),
          ),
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
