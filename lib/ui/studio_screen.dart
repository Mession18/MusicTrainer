import 'dart:async';
import 'package:flutter/material.dart';
import '../core/audio/note_converter.dart';
import '../core/instruments/instrument.dart';
import '../core/instruments/lessons.dart';
import '../core/instruments/keyboard_study.dart';
import '../core/score/daily_plan_store.dart';
import '../core/score/practice_bookmark.dart';
import '../core/score/practice_history_manager.dart';
import '../core/score/score_model.dart';
import '../theory/theory_screen.dart';
import 'audio_page.dart';
import 'import_score_screen.dart';
import 'instrument_map.dart';
import 'studio_workshop.dart';
import '../core/score/phrase_plan.dart';
import 'practice_screen.dart';
import 'sheet_music_painter.dart';
import 'string_scales_screen.dart';
import 'keyboard_library.dart';
import '../core/instruments/keyboard_progress.dart';

const _ink = Color(0xff173f37),
    _mint = Color(0xffdceee4),
    _gold = Color(0xfff9e8c7);
const _heading = TextStyle(
  fontWeight: FontWeight.bold,
  fontSize: 19,
  color: _ink,
);
const _sub = TextStyle(color: Color(0xff50685d), height: 1.45);

class StudioScreen extends StatefulWidget {
  const StudioScreen({super.key, required this.kind, required this.onSwitch});
  final Instrument kind;
  final VoidCallback onSwitch;
  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  Instrument get kind => widget.kind;
  late final history = PracticeHistoryManager.forInstrument(kind);
  late final saved = PracticeBookmark.forInstrument(kind);
  late final daily = DailyPlanStore(history);
  late final AppLifecycleListener life;
  int tab = 0;
  int? _stage;
  bool importing = false;
  static const labels = ['今日', '课程', '工具', '曲谱', '成长'];
  @override
  void initState() {
    super.initState();
    life = AppLifecycleListener(onResume: daily.refresh);
    daily.initialize();
    if (kind.isKeyboard) unawaited(KeyboardProgress.shared.initialize());
  }

  @override
  void dispose() {
    life.dispose();
    daily.dispose();
    super.dispose();
  }

  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  void _play(
    MusicalScore s, {
    int? start,
    int? end,
    int? index,
    double? tempo,
    bool loop = false,
    bool step = false,
    bool piano = false,
  }) {
    _open(
      PracticeScreen(
        initialScore: s,
        initialIndex: index ?? start ?? s.importStart ?? 0,
        initialRangeStart: start ?? s.importStart,
        initialRangeEnd: end,
        initialTempo: tempo,
        initialLoop: loop,
        resumeStepByStep: step,
        initialPiano: piano,
      ),
    );
  }

  Future<void> _import({ScoreExample? example}) async {
    if (importing) return;
    setState(() => importing = true);
    try {
      bool piano = false;
      final score = await pickPracticeScore(
        context,
        example: example,
        instrument: kind,
        onPiano: (v) => piano = v,
      );
      if (!mounted || score == null) return;
      if (example == ScoreExample.forest) {
        await chooseImportedKeys(context, score);
      } else {
        _play(score, piano: piano);
      }
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is FormatException ? e.message : '乐谱未能保存，请检查文件和可用空间。',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  Future<void> _remove(MusicalScore s) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('移除本地曲谱？'),
        content: Text('只移除${kind.label}里的《${s.title}》。保留原文件、其他方向的副本和练习记录。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('移除'),
          ),
        ],
      ),
    );
    if (!mounted || confirm != true) return;
    try {
      await history.removeImport(s.id);
    } on Object catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('未能移除这份谱，请稍后重试。')));
      }
    }
  }

  Future<void> _choose() async {
    final result = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: const Text('按课程顺序推荐'),
              leading: const Icon(Icons.auto_stories_outlined),
              onTap: () => Navigator.pop(ctx, ''),
            ),
            for (final s in [
              ...history.importedScores,
              ...history.builtIns,
              ...history.scales,
            ])
              ListTile(
                title: Text(s.title),
                subtitle: Text(s.stageLevel),
                onTap: () => Navigator.pop(ctx, s.id),
              ),
          ],
        ),
      ),
    );
    if (mounted && result != null) {
      await daily.choose(result.isEmpty ? null : result);
    }
  }

  List<String> get _names => kind.isKeyboard
      ? const [
          '右手五指位',
          '左手五指位',
          '音阶与穿指',
          '旋律与伴奏',
          '对答与节奏',
          '合奏小品',
          '双手独立',
          '和声与织体',
          '进阶小品',
        ]
      : const [
          '空弦与按指',
          '节奏与短句',
          '进阶手型',
          '运弓与节奏',
          '音阶与和声',
          '原创小曲',
          '三把位入门',
          '换把与乐句',
          '进阶小品',
        ];
  List<Widget> _course() {
    final lessons = history.lessons;
    final done = lessons
        .map((l) => history.records.any((r) => _passed(r, l.score)))
        .toList();
    final recommended = done.indexOf(false);
    final stage =
        _stage ?? (recommended < 0 ? _names.length - 1 : recommended ~/ 4);
    return [
      Text(
        '${kind.label} · ${_names.length} 阶 ${lessons.length} 课',
        style: _heading,
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          icon: const Icon(Icons.tips_and_updates_outlined, size: 19),
          onPressed: () => _open(
            StudioPrimer(
              kind: kind,
              firstLesson: () => _LessonDetail(lesson: lessons.first),
            ),
          ),
          label: Text(kind.isKeyboard ? '课前准备 · 坐姿与落键' : '课前准备 · 持琴与运弓'),
        ),
      ),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final (i, label) in _names.indexed)
            ChoiceChip(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              labelPadding: const EdgeInsets.symmetric(horizontal: 4),
              showCheckmark: false,
              selected: i == stage,
              selectedColor: _mint,
              label: Text(
                '${done.skip(i * 4).take(4).every((v) => v) ? "✓" : i + 1} $label',
                style: const TextStyle(fontSize: 13),
              ),
              onSelected: (_) => setState(() => _stage = i),
            ),
        ],
      ),
      const SizedBox(height: 14),
      Text(
        '第 ${stage + 1} 阶  ·  ${_names[stage]}     ${done.skip(stage * 4).take(4).where((v) => v).length} / 4',
        style: const TextStyle(fontWeight: FontWeight.bold, color: _ink),
      ),
      const SizedBox(height: 10),
      for (var i = stage * 4; i < stage * 4 + 4; i++) _lesson(lessons[i], i),
      if (stage + 1 < _names.length)
        OutlinedButton(
          onPressed: () => setState(() => _stage = stage + 1),
          child: Text('下一阶 · ${_names[stage + 1]}'),
        ),
      _workshop(),
    ];
  }

  Widget _lesson(StudioLesson l, int index) {
    final complete = history.records.any((r) => _passed(r, l.score));
    final phrases = PhrasePlan.forStudio(l.score).phrases;
    final checked = phrases
        .where((p) => history.reviewed(p.reviewKey(l.score.id)))
        .length;
    final progress = [
      if (checked > 0) '自查 $checked/${phrases.length} 句',
      if (kind.isKeyboard)
        for (final both in [false, true])
          if (KeyboardProgress.shared.result(
                KeyboardStudy.lessonId(l, both: both),
                timed: true,
              )
              case final record?)
            '${both ? "双手" : "单手"}键盘最佳 ${record.best}%',
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        leading: CircleAvatar(
          backgroundColor: _mint,
          child: complete ? const Icon(Icons.done) : Text('${index + 1}'),
        ),
        title: Text(
          l.score.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          [
            '${l.score.measures.length} 小节 · ${l.score.tempoBpm.round()} BPM${complete ? " · 已完整跟拍" : ""}',
            if (progress.isNotEmpty) progress.join(' · '),
          ].join('\n'),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _open(_LessonDetail(lesson: l)),
      ),
    );
  }

  bool _passed(PracticeRecord r, MusicalScore s) =>
      r.scoreId == s.id &&
      !r.waitForPitch &&
      r.complete &&
      r.rangeFinished &&
      r.rangeStart == 0 &&
      r.rangeEnd == s.allNotes.length - 1;

  void _resume(MusicalScore s, PracticeBookmark mark) => _play(
    s,
    start: mark.start,
    end: mark.end,
    index: mark.index,
    tempo: mark.tempo,
    loop: mark.loop,
    step: mark.waitForPitch,
  );

  List<Widget> _today() {
    final b = saved.value;
    final prior = b == null ? null : history.findScore(b.scoreId);
    final records = history.records;
    final pending = history.lessons
        .where((l) => !records.any((r) => _passed(r, l.score)))
        .firstOrNull;
    final previousLesson = prior == null ? null : history.lessonFor(prior.id);
    // A completed pass bookmarks its start. Offer the next lesson without
    // touching the saved position or displacing an active drill or import.
    final finished =
        prior != null &&
        b != null &&
        !b.loop &&
        !b.waitForPitch &&
        b.start == 0 &&
        b.index == 0 &&
        b.end == prior.allNotes.length - 1 &&
        previousLesson != null &&
        records.isNotEmpty &&
        _passed(records.first, prior);
    final next = pending ?? previousLesson ?? history.lessons.last;
    final mark = prior == null || finished ? null : b;
    final s = finished ? next.score : prior ?? next.score;
    final current =
        s.allNotes[(mark?.index ?? 0).clamp(0, s.allNotes.length - 1)];
    final plan = daily.plan;
    return [
      Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: _ink,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${kind.clefLabel}   /   ${mark == null ? s.stageLevel : "上次练到第 ${current.measureNumber} 小节"}',
              style: const TextStyle(color: _gold, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 14),
            Text(
              s.title,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              s.teachingFocus,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _mint, height: 1.45),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: _ink,
              ),
              onPressed: () => mark == null
                  ? _open(_LessonDetail(lesson: next))
                  : _resume(s, mark),
              icon: const Icon(Icons.play_arrow),
              label: Text(
                mark != null
                    ? '继续练习'
                    : pending == null
                    ? '复习课程'
                    : finished
                    ? '学习${s.stageLevel}'
                    : '开始学习',
              ),
            ),
            if (finished && pending != null)
              TextButton.icon(
                onPressed: () => _resume(prior, b),
                style: TextButton.styleFrom(foregroundColor: _mint),
                icon: const Icon(Icons.replay),
                label: Text('复习上次课程 · ${prior.title}'),
              ),
          ],
        ),
      ),
      const SizedBox(height: 22),
      Row(
        children: [
          Expanded(
            child: Text('今日任务  ${plan.completed.length}/3', style: _heading),
          ),
          TextButton(onPressed: _choose, child: const Text('换一首')),
        ],
      ),
      const Text('完整跟拍并识别选段内的每个音，即可完成一项。', style: _sub),
      const SizedBox(height: 8),
      for (final (i, t) in plan.tasks.indexed)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            plan.completed.contains(i)
                ? Icons.check_circle
                : Icons.radio_button_unchecked,
            color: _ink,
          ),
          title: Text(
            t.title,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Text('${t.score.title} · ${t.bars}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _play(
            t.score,
            start: t.start,
            end: t.end,
            tempo: t.bpm,
            loop: t.loop,
          ),
        ),
      _workshop(),
      if (daily.temporary) const Text('本次选曲仅临时保存。'),
      const Divider(),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.school_outlined),
        title: const Text('配套乐理'),
        subtitle: const Text('从看谱、听音开始'),
        onTap: () => _open(const TheoryScreen()),
      ),
    ];
  }

  Widget _workshop() => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      kind.isKeyboard ? Icons.piano_outlined : Icons.music_note_outlined,
    ),
    title: Text(kind.isKeyboard ? '双手与和弦' : '音阶与琶音'),
    subtitle: Text(
      kind.isKeyboard ? '双手合奏、和弦、屏幕键盘与 MIDI' : '12 种音阶 · 往返、上行、下行与琶音',
    ),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => _open(
      kind.isKeyboard
          ? const KeyboardLibrary()
          : StringScalesScreen(kind: kind),
    ),
  );

  List<Widget> _library() => [
    FilledButton.tonalIcon(
      onPressed: importing ? null : _import,
      icon: const Icon(Icons.file_open_outlined),
      label: Text(importing ? '正在读取…' : '导入我的乐谱'),
    ),
    const SizedBox(height: 12),
    Text(
      '支持 MuseScore、MusicXML 和 MIDI。选择一条旋律跟练，音域 ${midiLabel(kind.minMidi)}–${midiLabel(kind.maxMidi)}。',
      style: _sub,
    ),
    const SizedBox(height: 18),
    if (kind.isKeyboard)
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.piano_outlined),
        title: const Text('试试《林间列车》'),
        subtitle: Text(ScoreExample.forest.caption),
        onTap: importing ? null : () => _import(example: ScoreExample.forest),
        trailing: const Icon(Icons.chevron_right),
      ),
    ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.wb_twilight_outlined),
      title: const Text('试试《晨风》'),
      subtitle: Text(ScoreExample.dawn.caption),
      onTap: importing ? null : () => _import(example: ScoreExample.dawn),
      trailing: const Icon(Icons.chevron_right),
    ),
    Text('我的导入 · ${history.importedScores.length} 首', style: _heading),
    for (final s in history.importedScores) ...[
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(s.title),
        subtitle: Text('${s.measures.length} 小节 · ${s.tempoBpm.round()} BPM'),
        onTap: () => _play(s),
        trailing: IconButton(
          tooltip: '移除本地曲谱',
          onPressed: () => _remove(s),
          icon: const Icon(Icons.delete_outline),
        ),
      ),
      if (kind.isKeyboard)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.piano),
            label: const Text('键盘与 MIDI 跟练'),
            onPressed: () => chooseImportedKeys(context, s),
          ),
        ),
    ],
    const SizedBox(height: 20),
    const Text('课程曲谱', style: _heading),
    for (final s in history.builtIns)
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(s.title),
        subtitle: Text(s.stageLevel),
        trailing: const Icon(Icons.play_circle_outline),
        onTap: () => _play(s),
      ),
  ];

  List<Widget> _growth() {
    final done = history.lessons
        .where((l) => history.records.any((r) => _passed(r, l.score)))
        .length;
    final seconds = history.totalPracticeSeconds;
    final reviews = history.noteReviews;
    return [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _mint,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('完整跟拍  $done / ${history.lessons.length} 课', style: _heading),
            const SizedBox(height: 12),
            LinearProgressIndicator(value: done / history.lessons.length),
            const SizedBox(height: 12),
            Text(
              '${seconds ~/ 60} 分 ${seconds % 60} 秒 · 已识别 ${history.totalNotesPracticed} 音',
            ),
            if (done > 0)
              Text(
                done == history.lessons.length ? '成就 · 九阶通关' : '成就 · 第一次完整跟拍',
              ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      if (kind.isKeyboard)
        ListenableBuilder(
          listenable: KeyboardProgress.shared,
          builder: (_, _) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.piano),
            title: const Text('键盘练习 · 屏幕与 MIDI'),
            subtitle: Text(
              '完成 ${KeyboardProgress.shared.total} 轮 · ${KeyboardProgress.shared.passed} 项满分\n单独统计，不计入麦克风跟拍成绩。',
            ),
            onTap: () => _open(const KeyboardLibrary()),
            trailing: const Icon(Icons.chevron_right),
          ),
        ),
      Text('跨日复习 · ${reviews.pending.length} 处', style: _heading),
      if (reviews.pending.isEmpty)
        const Text('不同练习日重复出现的同一处问题会放在这里。', style: _sub),
      for (final item in reviews.pending.take(15))
        ListTile(
          title: Text(item.score.title),
          subtitle: Text('${item.location} · ${item.observation}'),
          onTap: () => _play(
            item.score,
            start: item.start,
            end: item.end,
            tempo: item.bpm,
          ),
        ),
      const SizedBox(height: 20),
      const Text('最近练习', style: _heading),
      if (history.records.isEmpty) const Text('逐音练或跟节拍后，在这里查看记录。', style: _sub),
      for (final r in history.records.take(50))
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(r.scoreTitle),
          subtitle: Text(
            '${r.timestamp.toLocal().toString().substring(0, 16)} · ${r.waitForPitch ? "逐音练" : "跟节拍"}\n识别 ${r.recognizedNotes}/${r.totalNotes} 音 · 达标 ${r.accuracy}%',
          ),
          onTap: history.findScore(r.scoreId) == null
              ? null
              : () => _play(
                  history.findScore(r.scoreId)!,
                  start: r.rangeStart,
                  end: r.rangeEnd,
                  tempo: r.tempoBpm,
                  step: r.waitForPitch,
                ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      titleSpacing: 8,
      title: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton.icon(
              key: const ValueKey('switch-direction'),
              onPressed: widget.onSwitch,
              icon: Text(
                kind.label,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              label: const Icon(Icons.expand_more),
            ),
            Text(
              tab == 0 ? '今日练琴' : labels[tab],
              style: const TextStyle(fontSize: 15, color: _subColor),
            ),
          ],
        ),
      ),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListenableBuilder(
            listenable: Listenable.merge([
              saved,
              daily,
              if (kind.isKeyboard) KeyboardProgress.shared,
            ]),
            builder: (context, _) => ListView(
              key: ValueKey(tab),
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
              children: [
                if (history.storageWarning case final warning?) Text(warning),
                ...switch (tab) {
                  0 => _today(),
                  1 => _course(),
                  2 => [
                    _workshop(),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        kind.isKeyboard ? Icons.piano : Icons.graphic_eq,
                      ),
                      title: Text(kind.isKeyboard ? '键盘定位与听音' : '空弦调音与指距'),
                      subtitle: Text(
                        kind.isKeyboard ? '点键试听，用麦克风检查单音' : '核对空弦，比较一、三把位指法',
                      ),
                      onTap: () => _open(_Reference(kind: kind)),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.school_outlined),
                      title: const Text('乐理练习'),
                      onTap: () => _open(const TheoryScreen()),
                    ),
                  ],
                  3 => _library(),
                  _ => _growth(),
                },
              ],
            ),
          ),
        ),
      ),
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: tab,
      onDestinationSelected: (i) => setState(() => tab = i),
      destinations: [
        for (final (i, icon) in [
          Icons.home_outlined,
          Icons.menu_book_outlined,
          Icons.tune,
          Icons.library_music_outlined,
          Icons.insights,
        ].indexed)
          NavigationDestination(icon: Icon(icon), label: labels[i]),
      ],
    ),
  );
}

const _subColor = Color(0xff58746c);

class _LessonDetail extends StatelessWidget {
  const _LessonDetail({required this.lesson});
  final StudioLesson lesson;
  @override
  Widget build(BuildContext context) {
    final s = lesson.score;
    final (a, b) = lesson.focusRange;
    final piano = s.instrument.isKeyboard;
    final lessons = PracticeHistoryManager.forInstrument(s.instrument).lessons;
    final i = lessons.indexOf(lesson);
    final plan = PhrasePlan.forStudio(s);
    void practice(
      PracticeMode mode, {
      bool focus = false,
      bool partner = false,
    }) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PracticeScreen(
          initialScore: s,
          initialMode: mode,
          initialPiano: partner,
          initialIndex: focus ? a : 0,
          initialRangeStart: focus ? a : null,
          initialRangeEnd: focus ? b : null,
          initialLoop: focus && mode == PracticeMode.tempoFollow,
          initialTempo: focus ? s.tempoBpm * .75 : null,
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text('${s.instrument.label} · ${s.stageLevel}')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Text(
                  s.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 24,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${s.instrument.clefLabel} · ${s.keySignature} · ${s.tempoBpm.round()} BPM',
                  style: _sub,
                ),
                const SizedBox(height: 14),
                Card(
                  child: SizedBox(
                    height: 192,
                    child: SheetMusicWidget(score: s, activeNoteIndex: 0),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => practice(PracticeMode.demo),
                  icon: const Icon(Icons.headphones),
                  label: const Text('听示范'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonal(
                        onPressed: () => practice(PracticeMode.waitForPitch),
                        child: const Text('逐音练'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.tonal(
                        onPressed: () => practice(PracticeMode.tempoFollow),
                        child: const Text('跟节拍'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Material(
                  color: _mint,
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: const Icon(Icons.queue_music_rounded, color: _ink),
                    title: Text(
                      '分句精练 · ${plan.phrases.length} 句',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                    subtitle: Text(piano ? '拆开练指法，再合手对拍' : '练两音衔接，再连成整句'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            StudioWorkshop(lesson: lesson, plan: plan),
                      ),
                    ),
                  ),
                ),
                if (piano) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => playLessonOnKeys(context, lesson),
                        icon: const Icon(Icons.piano_outlined),
                        label: const Text('单手键盘练习'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            playLessonOnKeys(context, lesson, both: true),
                        icon: const Icon(Icons.piano),
                        label: const Text('双手合奏'),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            practice(PracticeMode.demo, partner: true),
                        icon: const Icon(Icons.headphones),
                        label: const Text('听双手示范'),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            practice(PracticeMode.tempoFollow, partner: true),
                        icon: const Icon(Icons.music_note),
                        label: Text('跟${lesson.leftHand ? "右" : "左"}手伴奏练'),
                      ),
                    ],
                  ),
                  const Text('键盘练习支持触屏和 MIDI。麦克风练单手时，建议戴耳机听另一手。', style: _sub),
                ],
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _mint,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '重点段 · 第 ${lesson.focus.$1}–${lesson.focus.$2} 小节',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(lesson.check, style: const TextStyle(height: 1.5)),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: () =>
                                practice(PracticeMode.demo, focus: true),
                            child: const Text('听慢速示范'),
                          ),
                          TextButton(
                            onPressed: () => practice(
                              PracticeMode.waitForPitch,
                              focus: true,
                            ),
                            child: const Text('逐音拆练'),
                          ),
                          TextButton(
                            onPressed: () =>
                                practice(PracticeMode.tempoFollow, focus: true),
                            child: const Text('75% 循环'),
                          ),
                          if (piano)
                            TextButton.icon(
                              onPressed: () => playLessonOnKeys(
                                context,
                                lesson,
                                focus: true,
                              ),
                              icon: const Icon(Icons.piano_outlined),
                              label: const Text('单手慢练重点段'),
                            ),
                          if (piano)
                            TextButton.icon(
                              onPressed: () => playLessonOnKeys(
                                context,
                                lesson,
                                both: true,
                                focus: true,
                              ),
                              icon: const Icon(Icons.piano),
                              label: const Text('双手慢练重点段'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                for (final (title, body) in [
                  ('先听一遍', lesson.listen),
                  ('动手试试', lesson.action),
                  (
                    '练完自查',
                    '回到全曲，按原速跟拍。报告中先检查第 ${lesson.focus.$1}–${lesson.focus.$2} 小节，再复练未达标的音。',
                  ),
                ]) ...[
                  const SizedBox(height: 20),
                  Text(title, style: _heading),
                  const SizedBox(height: 6),
                  Text(body, style: const TextStyle(height: 1.55)),
                ],
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => TheoryScreen(initialStage: lesson.theory),
                    ),
                  ),
                  icon: const Icon(Icons.school_outlined),
                  label: const Text('学习相关乐理'),
                ),
                LessonLabs(lesson: lesson),
                if (i >= 0 && i + 1 < lessons.length)
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute<void>(
                        builder: (_) => _LessonDetail(lesson: lessons[i + 1]),
                      ),
                    ),
                    icon: const Icon(Icons.arrow_forward),
                    label: Text('下一课 · ${lessons[i + 1].score.title}'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Reference extends StatefulWidget {
  final Instrument kind;
  const _Reference({required this.kind});
  @override
  State<_Reference> createState() => _ReferenceState();
}

class _ReferenceState extends State<_Reference> with AudioPage<_Reference> {
  late int target = widget.kind.isKeyboard ? 60 : widget.kind.openStrings[1];
  int? _string;
  int _position = 1;
  NoteInfo? heard;
  @override
  void onPitch(NoteInfo? value) => setState(
    () => heard = value == null
        ? null
        : NoteConverter.evaluateAgainstTarget(value.frequency, target),
  );
  @override
  void onInterrupted() {
    releaseAudio();
    setState(() => heard = null);
  }

  void select(int midi, {int? string}) {
    if (listening || micBusy) releaseAudio();
    setState(() {
      target = midi;
      _string = string;
      heard = null;
    });
    preview(midi, instrument: widget.kind, seconds: 1.15);
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    return Scaffold(
      appBar: AppBar(title: Text('${kind.label} · 单音核对')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            if (!kind.isKeyboard) ...[
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 1, label: Text('一把位')),
                  ButtonSegment(value: 3, label: Text('三把位')),
                ],
                selected: {_position},
                onSelectionChanged: (selection) {
                  final string =
                      _string ??
                      kind.placement(target, position: _position)?.string ??
                      1;
                  releaseAudio();
                  setState(() {
                    _string = string;
                    _position = selection.single;
                    final root = kind.openStrings[string];
                    // Keep the same string and note when switching frames.
                    target = target.clamp(
                      root + (_position == 3 ? 5 : 0),
                      root + (_position == 3 ? 11 : 7),
                    );
                    heard = null;
                  });
                },
              ),
              const SizedBox(height: 12),
            ],
            Text(
              kind.isKeyboard
                  ? '点击琴键试听'
                  : _position == 3
                  ? '弦名右侧从一指开始，每格升半音'
                  : '左列为空弦，每向右一格升半音',
              style: _heading,
            ),
            const SizedBox(height: 18),
            InstrumentMap(
              kind: kind,
              midi: target,
              onPlay: select,
              preferredString: _string,
              position: _position,
              onStringPlay: (midi, string) => select(midi, string: string),
            ),
            if (kind.isKeyboard)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: target < 48 ? null : () => select(target - 12),
                    child: const Text('低八度'),
                  ),
                  TextButton(
                    onPressed: target >= 72 ? null : () => select(target + 12),
                    child: const Text('高八度'),
                  ),
                ],
              ),
            const SizedBox(height: 22),
            Text(
              '${midiLabel(target, kind)} · ${NoteConverter.midiToFrequency(target).toStringAsFixed(1)} Hz',
              style: _heading,
            ),
            Text(
              kind.guide(target, preferredString: _string, position: _position),
            ),
            if (_position == 3)
              const Text('同一根弦上，三把位一指可以接替一把位三指。切换把位，比较同音的两种指法。', style: _sub),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => select(target, string: _string),
              icon: const Icon(Icons.volume_up),
              label: const Text('再听参考音'),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: Icon(listening ? Icons.stop : Icons.mic_none),
              onPressed: micBusy
                  ? null
                  : listening
                  ? onInterrupted
                  : () async {
                      if (previewing) {
                        await tones.stop();
                      }
                      if (mounted) await startMic();
                    },
              label: Text(listening ? '停止拾音' : '开始核对'),
            ),
            const SizedBox(height: 18),
            if (audioError != null)
              errorNotice()
            else if (listening)
              Text(
                heard == null ? '等待单音…' : pitchLabel(heard!.cents),
                style: _heading,
              ),
          ],
        ),
      ),
    );
  }
}
