import 'package:flutter/material.dart';
import '../core/audio/practice_take.dart';
import '../core/cello/cello_constants.dart';
import '../core/score/practice_diagnostic_engine.dart';
import '../core/score/practice_history_manager.dart';
import 'measure_review_screen.dart';
import 'position_screen.dart';
import 'practice_screen.dart';
import 'practice_settings.dart';
import 'tuner_view.dart';

class PracticeReportDialog extends StatefulWidget {
  final PracticeDiagnosticReport report;
  final bool waitForPitch;
  final VoidCallback onRetry;
  final void Function(int, int)? onPracticeRange;
  final void Function(int, int)? onPracticeTransition;
  final void Function(PracticeDrill)? onPracticeDrill;
  final VoidCallback? onReturnToPhrase;
  final void Function(int, int)? onRetestRange;
  final Future<void> Function()? onReplay;
  final VoidCallback? onStopReplay;
  final PracticeTake? take;

  const PracticeReportDialog({
    super.key,
    required this.report,
    this.waitForPitch = false,
    required this.onRetry,
    this.onPracticeRange,
    this.onPracticeTransition,
    this.onPracticeDrill,
    this.onReturnToPhrase,
    this.onRetestRange,
    this.onReplay,
    this.onStopReplay,
    this.take,
  });

  static Future<void> show(
    BuildContext context, {
    required PracticeDiagnosticReport report,
    bool waitForPitch = false,
    required VoidCallback onRetry,
    void Function(int, int)? onPracticeRange,
    void Function(int, int)? onPracticeTransition,
    void Function(PracticeDrill)? onPracticeDrill,
    VoidCallback? onReturnToPhrase,
    void Function(int, int)? onRetestRange,
    Future<void> Function()? onReplay,
    VoidCallback? onStopReplay,
    PracticeTake? take,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PracticeReportDialog(
        report: report,
        waitForPitch: waitForPitch,
        onRetry: onRetry,
        onPracticeRange: onPracticeRange,
        onPracticeTransition: onPracticeTransition,
        onPracticeDrill: onPracticeDrill,
        onReturnToPhrase: onReturnToPhrase,
        onRetestRange: onRetestRange,
        onReplay: onReplay,
        onStopReplay: onStopReplay,
        take: take,
      ),
    );
  }

  @override
  State<PracticeReportDialog> createState() => _PracticeReportDialogState();
}

class _PracticeReportDialogState extends State<PracticeReportDialog> {
  static const _ink = Color(0xff173f37);
  bool _closed = false;
  bool get _guided => widget.waitForPitch || widget.report.waitForPitch;

  void _stopOnClose() {
    if (_closed) return;
    _closed = true;
    widget.onStopReplay?.call();
  }

  void _close() {
    _stopOnClose();
    Navigator.pop(context);
  }

  @override
  void dispose() {
    _stopOnClose();
    super.dispose();
  }

  Future<void> _replay() async {
    try {
      await widget.onReplay!();
    } catch (_) {
      if (mounted && !_closed) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('暂时无法播放本轮录音。')));
      }
    }
  }

  Future<void> _reviewMeasures() async {
    final choice = await Navigator.of(context).push<MeasurePracticeChoice>(
      MaterialPageRoute(
        builder: (_) => MeasureReviewScreen(
          report: widget.report,
          guided: _guided,
          onReplay: widget.onReplay == null ? null : _replay,
          onStopReplay: widget.onStopReplay,
          take: widget.take,
          allowLoop:
              widget.onReturnToPhrase == null && widget.onPracticeRange != null,
          allowRetest:
              widget.onReturnToPhrase == null && widget.onRetestRange != null,
        ),
      ),
    );
    widget.take?.stop();
    if (!mounted || _closed || choice == null) return;
    final practice = choice.loop
        ? widget.onPracticeRange
        : widget.onRetestRange;
    if (practice == null) return;
    _close();
    practice(choice.start, choice.end);
  }

  void _openExercise(SkillDiagnosticItem item) {
    final navigator = Navigator.of(context);
    final group = item.recommendedPositionIndex;
    final score = group == null
        ? PracticeHistoryManager().findScore(item.recommendedScoreId ?? '')
        : null;
    if (group == null && score == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('暂时找不到该曲目。')));
      return;
    }
    _close();
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => group != null
            ? PositionScreen(initialGroupIndex: group)
            : PracticeScreen(initialScore: score!),
      ),
    );
  }

  Widget _comparison(PracticeDiagnosticReport r, PreviousPass before) {
    final guided = _guided;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xffe5f0e9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '同一片段 · 上轮 → 本轮',
            style: TextStyle(fontWeight: FontWeight.bold, color: _ink),
          ),
          const SizedBox(height: 6),
          if (guided)
            Text(
              '逐音达标  ${before.inTuneCount} → ${r.inTuneCount} 音，共 ${r.totalNotes} 音',
            )
          else ...[
            Text(
              '${r.adaptive || r.score.tempoChanges.isNotEmpty ? "基准速度" : "速度"}  ${tempoLabel(before.tempoBpm)} → ${tempoLabel(r.tempoBpm)} BPM',
            ),
            Text('音准率  ${before.accuracy}% → ${r.overallScore}%'),
          ],
          Text('覆盖率  ${before.coverage}% → ${r.completionScore}%'),
          if (!guided &&
              before.timedCount > 0 &&
              r.timedCount > 0 &&
              before.lateCount +
                      before.shortCount +
                      r.lateCount +
                      r.shortCount >
                  0) ...[
            Text('可估算节奏  ${before.timedCount} → ${r.timedCount} 音'),
            if (before.lateCount + r.lateCount > 0)
              Text('起音偏晚  ${before.lateCount} → ${r.lateCount} 音'),
            if (before.shortCount + r.shortCount > 0)
              Text('长音偏短  ${before.shortCount} → ${r.shortCount} 音'),
          ],
        ],
      ),
    );
  }

  Widget _soundFeedback(PracticeDiagnosticReport r) {
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 10),
        ExpansionTile(
          dense: true,
          shape: shape,
          collapsedShape: shape,
          backgroundColor: const Color(0xffe5f0e9),
          collapsedBackgroundColor: const Color(0xffe5f0e9),
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          title: DefaultTextStyle(
            style: const TextStyle(
              color: _ink,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
            child: Wrap(
              spacing: 14,
              runSpacing: 5,
              children: [
                if (r.rhythmScore case final value?) Text('跟拍 $value%'),
                if (r.stabilityScore case final value?) Text('长音稳定 $value%'),
                if (r.gapCount case final value?) Text('衔接间隙 $value 次'),
              ],
            ),
          ),
          subtitle: const Text('查看计算依据', style: TextStyle(fontSize: 12)),
          children: [
            if (r.rhythmScore != null)
              Text(
                r.score.instrument.isKeyboard
                    ? '在 ${r.rhythmSamples} 个能分辨落键的音里，统计起音没有明显偏晚的比例。晚至少 180 毫秒且达到音长的 22% 时计作偏晚。钢琴声会自然衰减，不按持续时间或音间停顿扣分。'
                    : '跟拍取 ${r.rhythmSamples} 个能分辨起音的音，统计起音没有明显偏晚、长音也未明显偏短的比例。起音晚至少 180 毫秒且达到音长的 22%，或长音发声不足 65%，每音最多扣一次。',
              ),
            if (r.stabilityScore != null)
              Text(
                '长音稳定取 ${r.stabilitySamples} 个长音，平均计算中段落在自身音高中位数 ±15 音分内的比例。音高偏低也可以很稳定，揉弦会影响结果。',
              ),
            if (r.gapCount != null)
              Text(
                '在 ${r.gapSamples} 处相邻音之间，连续至少 200 毫秒未识别到音高记为一次间隙。休止、断奏和延音连接不计入。',
              ),
            const SizedBox(height: 6),
            Text(
              '这些指标独立于音准率。只分析声音，无法判断${r.score.instrument.isKeyboard ? "指法" : "运弓动作"}。弱音和设备延迟会影响估算。',
            ),
          ],
        ),
        if (r.gapDetail != null && r.focusText != r.gapDetail)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(r.gapDetail!, style: const TextStyle(height: 1.5)),
          ),
      ],
    );
  }

  Widget _rangeButton({
    required int start,
    required int end,
    required IconData icon,
    required String label,
    required void Function(int, int) action,
  }) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: FilledButton.tonalIcon(
      onPressed: () {
        _close();
        action(start, end);
      },
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        minimumSize: const Size(0, 48),
      ),
      icon: Icon(icon),
      label: Text(label, textAlign: TextAlign.center),
    ),
  );

  Future<void> _showIssues() async {
    final report = widget.report;
    final practice = widget.onPracticeDrill;
    final drills = practice == null ? const <PracticeDrill>[] : report.drills;
    final recommended = drills.map((d) => d.focus.index).toSet();
    final remaining = report.noteIssues
        .where((issue) => !recommended.contains(issue.index))
        .toList();
    final selected = await showModalBottomSheet<PracticeDrill>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: const Color(0xfff7f7f2),
      constraints: BoxConstraints(
        maxWidth: 540,
        maxHeight: MediaQuery.sizeOf(context).height * .88,
      ),
      builder: (context) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 6, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '逐音反馈 · ${report.noteIssues.length} 处',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '返回报告',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                itemCount: drills.length + remaining.length,
                itemBuilder: (context, i) {
                  final drill = i < drills.length ? drills[i] : null;
                  final issue = drill?.focus ?? remaining[i - drills.length];
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (i == 0 && drills.isNotEmpty)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 12),
                          child: Text('建议先练这些原谱片段。逐音练核对音高，节奏和时值回原段复测。'),
                        ),
                      if (i == drills.length && i > 0)
                        const Padding(
                          padding: EdgeInsets.only(top: 6, bottom: 4),
                          child: Text(
                            '其余反馈 · 按谱面顺序',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: drill == null
                              ? Colors.white
                              : const Color(0xffe5f0e9),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '${issue.location} · ${issue.noteName}',
                              style: const TextStyle(
                                color: _ink,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              issue.detail,
                              style: const TextStyle(
                                color: Color(0xff8a461a),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              drill?.tip ?? issue.tip,
                              style: const TextStyle(height: 1.5),
                            ),
                            if (drill != null) ...[
                              const SizedBox(height: 10),
                              FilledButton(
                                key: ValueKey(
                                  'drill-${drill.start}-${drill.end}',
                                ),
                                onPressed: () => Navigator.pop(context, drill),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 48),
                                  padding: const EdgeInsets.all(10),
                                ),
                                child: Text(
                                  '逐音练习 · ${drill.title}',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (!mounted || _closed || selected == null || practice == null) return;
    _close();
    practice(selected);
  }

  Widget _transitionReview(TransitionReview transition) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xfff5ebd9),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          transition.title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xff73451a),
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 4),
        Text(transition.tip, style: const TextStyle(height: 1.5)),
        if (widget.onPracticeTransition case final practice?) ...[
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () {
              _close();
              practice(transition.start, transition.end);
            },
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            ),
            child: const Text('逐音拆练这两音', textAlign: TextAlign.center),
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final r = widget.report;
    final a = r.suggestedStartIndex, b = r.suggestedEndIndex;
    final review = a != null && b != null;
    final soundFeedback = !_guided && r.hasSoundFeedback;
    final changedTempo = (r.tempoBpm - r.score.tempoBpm).abs() > .01;
    final fingers = r.fingerStats.values.where(
      (s) => s.finger != CelloFinger.open && s.totalNotes > 0,
    );
    final strings = r.stringStats.values.where((s) => s.totalNotes > 0);
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _stopOnClose();
      },
      child: Dialog(
        backgroundColor: const Color(0xfff7f7f2),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 700),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  children: [
                    Container(
                      color: _ink,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.score.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (r.hasEvidence) ...[
                            Text(
                              _guided
                                  ? '逐音达标  ${r.inTuneCount} / ${r.totalNotes} 音'
                                  : '音准达标率  ${r.overallScore}%',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 25,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '识别 ${r.recognizedCount} / ${r.totalNotes} 音  ·  覆盖率 ${r.completionScore}%',
                              style: const TextStyle(color: Colors.white),
                            ),
                            if (!_guided && r.tempoBpm > 0)
                              Text(
                                '${r.adaptive
                                    ? "跟速 · 基准"
                                    : r.score.tempoChanges.isNotEmpty
                                    ? "原谱变速 · 基准"
                                    : "跟节拍  · "} ${tempoLabel(r.tempoBpm)} BPM${changedTempo ? '（原速 ${tempoLabel(r.score.tempoBpm)}）' : ''}',
                                style: const TextStyle(
                                  color: Color(0xffcae6d7),
                                ),
                              ),
                            const SizedBox(height: 10),
                            LinearProgressIndicator(
                              value: r.completionScore / 100,
                              color: const Color(0xffabd9bb),
                              backgroundColor: Colors.white24,
                            ),
                          ] else
                            Text(
                              r.performanceGrade,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (widget.onReturnToPhrase case final resume?)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: FilledButton(
                                onPressed: () {
                                  _close();
                                  resume();
                                },
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 48),
                                ),
                                child: const Text(
                                  '回到原段跟练',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          if (MeasureReviewScreen.available(r))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: OutlinedButton.icon(
                                onPressed: _reviewMeasures,
                                icon: const Icon(Icons.view_week_outlined),
                                label: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text('小节复盘'),
                                    if (r.trace.isNotEmpty ||
                                        widget.take != null)
                                      Text(
                                        [
                                          if (r.trace.isNotEmpty)
                                            r.previousTrace?.isNotEmpty == true
                                                ? '两轮音准对比'
                                                : '音准轨迹',
                                          if (widget.take != null) '分段回听',
                                        ].join(' · '),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.normal,
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                  ],
                                ),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 48),
                                ),
                              ),
                            ),
                          if (!r.hasEvidence && !soundFeedback)
                            const Text(
                              '本轮未评分，也没有写入档案。请检查麦克风权限，靠近设备奏一个长音，再试一次。',
                              style: TextStyle(height: 1.6),
                            )
                          else ...[
                            if (_guided)
                              const Padding(
                                padding: EdgeInsets.only(bottom: 12),
                                child: Text('逐音练允许反复尝试，达标进度不计入跟节拍的音准率。'),
                              ),
                            if (!r.hasEvidence)
                              const Text('以下声音分析仅供本轮参考，未写入档案。')
                            else
                              Wrap(
                                spacing: 14,
                                runSpacing: 6,
                                children: [
                                  Text(
                                    '达标 ${r.inTuneCount}',
                                    style: const TextStyle(
                                      color: _ink,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text('偏高 ${r.sharpCount}'),
                                  Text('偏低 ${r.flatCount}'),
                                  Text('未识别 ${r.missedCount}'),
                                ],
                              ),
                            if (r.hasEvidence && r.missedCount > 0)
                              const Padding(
                                padding: EdgeInsets.only(top: 8),
                                child: Text('跳过或未识别的音只影响覆盖率。'),
                              ),
                            if (soundFeedback) _soundFeedback(r),
                            const SizedBox(height: 12),
                            if (r.focusText != null) ...[
                              Text(
                                r.focusText!,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: _ink,
                                  fontSize: 17,
                                ),
                              ),
                              if (r.focusTip != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    r.focusTip!,
                                    style: const TextStyle(height: 1.5),
                                  ),
                                ),
                              if (r.checkTuning)
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    onPressed: () {
                                      widget.onStopReplay?.call();
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              const CelloTunerView(),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.graphic_eq),
                                    label: const Text('去调音'),
                                  ),
                                ),
                            ] else if (r.missedCount == 0 && !_guided)
                              Text(
                                r.performanceGrade,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: _ink,
                                ),
                              ),
                            if (!_guided && r.noteIssues.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: FilledButton.tonalIcon(
                                  onPressed: _showIssues,
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 48),
                                    padding: const EdgeInsets.all(10),
                                  ),
                                  icon: const Icon(Icons.queue_music_rounded),
                                  label: Text(
                                    [
                                      '逐音反馈 ${r.noteIssues.length} 处',
                                      if (widget.onPracticeDrill != null &&
                                          r.drills.isNotEmpty)
                                        '专项练习 ${r.drills.length} 组',
                                    ].join(' · '),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            if (r.transition case final transition?)
                              _transitionReview(transition),
                            if (!_guided &&
                                (r.lateCount > 0 || r.shortCount > 0))
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  [
                                    if (r.lateCount > 0) '起音偏晚 ${r.lateCount}',
                                    if (r.shortCount > 0)
                                      '长音偏短 ${r.shortCount}',
                                    '弱音和延迟会影响估算',
                                  ].join(' · '),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                            if (review && widget.onPracticeRange != null)
                              _rangeButton(
                                start: a,
                                end: b,
                                icon: Icons.repeat,
                                label: '75% 速度循环',
                                action: widget.onPracticeRange!,
                              ),
                            if (widget.onReturnToPhrase == null &&
                                widget.onRetestRange != null &&
                                r.endIndex >= r.startIndex &&
                                (changedTempo || review || _guided))
                              _rangeButton(
                                start: changedTempo
                                    ? r.startIndex
                                    : a ?? r.startIndex,
                                end: changedTempo
                                    ? r.endIndex
                                    : b ?? r.endIndex,
                                icon: Icons.play_arrow_rounded,
                                label: _guided ? '原速跟练' : '原速复测',
                                action: widget.onRetestRange!,
                              ),
                            if (r.previousPass case final before?)
                              _comparison(r, before),
                          ],
                          if (widget.take?.atLimit == true)
                            const Text('本轮录音已达 3 分钟上限，仅保留前 3 分钟。'),
                          if (widget.onReplay != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _replay,
                                      icon: const Icon(Icons.headphones),
                                      label: const Text('听本轮录音'),
                                    ),
                                  ),
                                  if (widget.onStopReplay != null)
                                    IconButton(
                                      tooltip: '停止回放',
                                      onPressed: widget.onStopReplay,
                                      icon: const Icon(
                                        Icons.stop_circle_outlined,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          if (fingers.isNotEmpty || strings.isNotEmpty)
                            ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              title: const Text(
                                '按推荐指法与用弦查看',
                                style: TextStyle(fontSize: 15),
                              ),
                              expandedCrossAxisAlignment:
                                  CrossAxisAlignment.stretch,
                              children: [
                                const Text('根据乐谱分组，无法确认实际用指和用弦。'),
                                for (final d in r.diagnostics) ...[
                                  const Divider(height: 16),
                                  Text(
                                    d.skillTitle,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: _ink,
                                    ),
                                  ),
                                  Text(
                                    d.causeAndTip,
                                    style: const TextStyle(height: 1.5),
                                  ),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton.icon(
                                      onPressed: () => _openExercise(d),
                                      label: Text(d.recommendedAction),
                                      icon: const Icon(Icons.arrow_forward),
                                    ),
                                  ),
                                ],
                                for (final f in fingers)
                                  _stat(
                                    f.finger.label,
                                    f.inTuneNotes,
                                    f.totalNotes,
                                  ),
                                for (final s in strings)
                                  _stat(
                                    s.string.name,
                                    s.inTuneNotes,
                                    s.totalNotes,
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () {
                          _close();
                          widget.onRetry();
                        },
                        child: const Text('再练一遍'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: _close,
                        child: const Text('完成练习'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, int good, int total) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text('$good / $total 达标'),
      ],
    ),
  );
}
