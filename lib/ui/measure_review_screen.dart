import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/audio/note_converter.dart';
import '../core/audio/practice_take.dart';
import '../core/score/practice_diagnostic_engine.dart';
import '../core/score/score_model.dart';
import 'pitch_trace_chart.dart';
import 'sheet_music_painter.dart';

typedef MeasurePracticeChoice = ({int start, int end, bool loop});

const _ink = Color(0xff173f37);
const _green = Color(0xff29836a);
const _amber = Color(0xffbb641a);
const _gray = Color(0xffa4aba9);
const _paper = Color(0xfff6f7f2);

enum _Filter {
  all('全部'),
  pitch('音准'),
  onset('起音'),
  duration('时值'),
  stable('长音稳定'),
  gap('衔接');

  const _Filter(this.label);
  final String label;
}

/// All performance evidence comes from the immutable results of this pass.
/// A partial note may have a pitch reading without a completed observation.
/// Only the engine's confirmed issues are highlighted as needing attention.
class _Bar {
  final ScoreMeasure measure;
  final int first, start, end;
  final Set<_Filter> filters = {};
  int heard = 0, confirmed = 0, matched = 0, total = 0;

  _Bar(this.measure, this.first, this.start, this.end);
  int get number => measure.number;
  int get unknown => total - confirmed - matched;
  bool get clipped => first < start || end < first + measure.notes.length - 1;

  void add(NoteResult result, NoteIssue? issue) {
    total++;
    if (result.status != null) heard++;
    if (issue != null) {
      confirmed++;
      if (issue.cents != null) filters.add(_Filter.pitch);
      if (issue.late) filters.add(_Filter.onset);
      if (issue.short) filters.add(_Filter.duration);
      if (issue.stability != null) filters.add(_Filter.stable);
      if (issue.gapMs != null) filters.add(_Filter.gap);
    } else if (result.status == PitchStatus.inTune) {
      matched++;
    }
  }
}

Future<void> _playClip(
  BuildContext context,
  PracticeTake take,
  TakeClip clip,
) async {
  if (take.position.value?.clip == clip) {
    take.stop();
    return;
  }
  try {
    await take.replay(clip);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('这个片段暂时无法播放，请重试。')));
    }
  }
}

class _BarReplay extends StatelessWidget {
  const _BarReplay({required this.take, required this.bar});
  final PracticeTake take;
  final _Bar bar;

  @override
  Widget build(BuildContext context) {
    final clip = take.clip(bar.start, bar.end);
    if (clip == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          take.atLimit ? '此处没有录音，仅保留前 3 分钟。' : '这一小节没有足够的录音可回听。',
          style: const TextStyle(color: Color(0xff52665d), fontSize: 13),
        ),
      );
    }
    final length = clip.duration.inMicroseconds;
    final seconds = (length / 1e6).toStringAsFixed(1);
    return ValueListenableBuilder<TakePosition?>(
      valueListenable: take.position,
      builder: (context, progress, _) {
        final active = progress?.clip == clip;
        final fraction = active
            ? (progress!.elapsed.inMicroseconds / length).clamp(0.0, 1.0)
            : 0.0;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: const Color(0xffe0efe7),
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const ValueKey('bar-replay'),
              onTap: () => _playClip(context, take, clip),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 12,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          active
                              ? Icons.stop_circle_rounded
                              : Icons.play_circle_fill_rounded,
                          color: _ink,
                          size: 28,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            active ? '停止回听' : '回听第 ${bar.number} 小节',
                            style: const TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${clip.partial ? "片段 · " : ""}$seconds 秒',
                          style: const TextStyle(color: _ink, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  LinearProgressIndicator(
                    minHeight: 3,
                    value: fraction,
                    color: _green,
                    backgroundColor: Colors.transparent,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class MeasureReviewScreen extends StatefulWidget {
  final PracticeDiagnosticReport report;
  final bool guided, allowLoop, allowRetest;
  final VoidCallback? onReplay, onStopReplay;
  final PracticeTake? take;

  const MeasureReviewScreen({
    super.key,
    required this.report,
    required this.guided,
    required this.allowLoop,
    required this.allowRetest,
    this.onReplay,
    this.onStopReplay,
    this.take,
  });

  static bool available(PracticeDiagnosticReport report) =>
      report.startIndex >= 0 &&
      report.endIndex >= report.startIndex &&
      report.endIndex < report.score.allNotes.length &&
      report.results.length == report.endIndex - report.startIndex + 1 &&
      (!report.hasEvidence || report.results.any((r) => r.status != null));

  @override
  State<MeasureReviewScreen> createState() => _MeasureReviewScreenState();
}

class _MeasureReviewScreenState extends State<MeasureReviewScreen> {
  static const _pageSize = 12;
  final _bars = <_Bar>[];
  final _issues = <int, NoteIssue>{};
  final _counts = <_Filter, int>{};
  int _withFeedback = 0;
  final _detail = GlobalKey();
  final _replayTarget = GlobalKey();
  int? _playing, _focus;
  TakeClip? _activeClip;
  bool _syncTrace = false;
  late List<_Bar> _shown;
  _Filter _filter = _Filter.all;
  int _current = 0;
  _Bar get _selected => _shown[_current];
  int get _pageStart => _current ~/ _pageSize * _pageSize;
  int get _pageEnd => math.min(_shown.length, _pageStart + _pageSize);
  PracticeDiagnosticReport get _report => widget.report;

  @override
  void initState() {
    super.initState();
    _shown = _bars;
    if (!MeasureReviewScreen.available(_report)) return;
    if (!widget.guided) {
      for (final issue in _report.noteIssues) {
        _issues[issue.index] = issue;
      }
    }
    int offset = 0;
    for (final measure in _report.score.measures) {
      final first = offset;
      offset += measure.notes.length;
      if (first > _report.endIndex) break;
      final start = math.max(first, _report.startIndex);
      final end = math.min(offset - 1, _report.endIndex);
      if (start > end) continue;
      final bar = _Bar(measure, first, start, end);
      for (int i = start; i <= end; i++) {
        if (_report.score.allNotes[i].isRest) continue;
        bar.add(_report.results[i - _report.startIndex], _issues[i]);
      }
      for (final f in bar.filters) {
        _counts.update(f, (n) => n + 1, ifAbsent: () => 1);
      }
      _bars.add(bar);
      if (bar.confirmed > 0) _withFeedback++;
      if (bar.confirmed > _selected.confirmed ||
          (_selected.total == 0 && bar.total > 0)) {
        _current = _bars.length - 1;
      }
    }
    widget.take?.position.addListener(_follow);
    _follow();
  }

  @override
  void dispose() {
    widget.take?.position.removeListener(_follow);
    super.dispose();
  }

  void _follow() {
    if (!mounted || _bars.isEmpty) return;
    final take = widget.take;
    final position = take?.position.value;
    final cursor = take?.cursorAt(position);
    final next =
        cursor != null &&
            cursor.index >= _report.startIndex &&
            cursor.index <= _report.endIndex
        ? cursor.index
        : null;
    final sync = cursor?.syncTrace ?? false;
    // The trace painter handles movement within a note. Rebuild the score
    // only when the actual recorded visit moves to a different note or bar.
    if (next == _playing &&
        sync == _syncTrace &&
        _activeClip == position?.clip) {
      return;
    }
    final changedBar =
        next != null && (next < _selected.start || next > _selected.end);
    final reveal = _playing == null || changedBar;
    setState(() {
      _playing = next;
      _activeClip = position?.clip;
      _syncTrace = sync;
      if (next == null) return;
      _focus = next;
      if (changedBar) {
        _filter = _Filter.all;
        _shown = _bars;
        int low = 0, high = _bars.length - 1;
        while (low < high) {
          final mid = (low + high) ~/ 2;
          if (_bars[mid].end < next) {
            low = mid + 1;
          } else {
            high = mid;
          }
        }
        _current = low;
      }
    });
    if (next != null && reveal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _replayTarget.currentContext;
        if (mounted &&
            _playing != null &&
            target != null &&
            ModalRoute.of(context)?.isCurrent == true) {
          Scrollable.ensureVisible(target);
        }
      });
    }
  }

  void _stopClip() {
    final take = widget.take;
    if (take?.position.value != null) take?.stop();
    _focus = null;
  }

  void _page(int index) {
    _stopClip();
    setState(() => _current = index);
  }

  void _applyFilter(_Filter filter) {
    _stopClip();
    final old = _selected;
    setState(() {
      _filter = filter;
      _shown = filter == _Filter.all
          ? _bars
          : _bars.where((b) => b.filters.contains(filter)).toList();
      _current = math.max(0, _shown.indexOf(old));
    });
  }

  void _select(int i) {
    _page(i);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _detail.currentContext;
      if (target != null && mounted) {
        Scrollable.ensureVisible(
          target,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  Future<void> _jump() async {
    String? error;
    var value = '';
    final index = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          void submit() {
            final number = int.tryParse(value.trim());
            final i = _bars.indexWhere((b) => b.number == number);
            if (i < 0) {
              update(() => error = '请选择本轮范围内的小节');
            } else {
              Navigator.pop(context, i);
            }
          }

          return AlertDialog(
            scrollable: true,
            title: const Text('跳到小节'),
            content: TextField(
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: '小节号',
                hintText: '${_bars.first.number}–${_bars.last.number}',
                errorText: error,
              ),
              onChanged: (text) => value = text,
              onSubmitted: (_) => submit(),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('取消'),
              ),
              FilledButton(onPressed: submit, child: const Text('跳转')),
            ],
          );
        },
      ),
    );
    if (!mounted || index == null) return;
    _applyFilter(_Filter.all);
    _select(index);
  }

  Widget _cell(int i) {
    final b = _shown[i];
    final selected = i == _current;
    final mark = b.total == 0
        ? '休止'
        : b.confirmed > 0
        ? '${b.confirmed} 处'
        : b.matched == 0
        ? '—'
        : '${b.matched}/${b.total}';
    return Semantics(
      button: true,
      selected: selected,
      label:
          '第 ${b.number} 小节，${b.total == 0 ? '休止' : '共 ${b.total} 音，${b.confirmed} 处反馈，${b.unknown} 音待确认'}',
      child: Material(
        color: selected ? const Color(0xffe0efe7) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: selected ? _ink : const Color(0xffd8e2dd),
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('review-bar-${b.number}'),
          onTap: () => _select(i),
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
              child: Column(
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${b.number}',
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      height: 6,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (b.confirmed > 0)
                            Expanded(
                              flex: b.confirmed,
                              child: const ColoredBox(color: _amber),
                            ),
                          if (b.matched > 0)
                            Expanded(
                              flex: b.matched,
                              child: const ColoredBox(color: _green),
                            ),
                          if (b.unknown > 0)
                            Expanded(
                              flex: b.unknown,
                              child: const ColoredBox(color: _gray),
                            ),
                          if (b.total == 0) const Spacer(),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      mark,
                      style: TextStyle(
                        color: b.confirmed > 0 ? const Color(0xff874110) : _ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _legend(Color color, String title) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.circle, size: 10, color: color),
      const SizedBox(width: 5),
      Text(title, style: const TextStyle(fontSize: 13, color: _ink)),
    ],
  );

  void _replayNote(PracticeTake take, int index) {
    final rest = _report.score.allNotes[index].isRest;
    final clip = rest ? null : take.clip(index, index);
    if (clip == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(rest ? '休止符不单独回听。' : '这个音没有足够的录音可回听。'),
            duration: const Duration(seconds: 2),
          ),
        );
      return;
    }
    _playClip(context, take, clip);
  }

  Widget _replaySheet(PracticeTake take, _Bar b) {
    final active = _playing;
    final focus = _focus ?? b.start;
    final notes = _report.score.allNotes;
    // A bar can have individually playable earlier notes even when the
    // latest visit ended too soon to play that bar as one continuous clip.
    if (active == null && take.clip(b.start, b.end) == null) {
      bool any = false;
      for (int i = b.start; i <= b.end; i++) {
        if (!notes[i].isRest && take.clip(i, i) != null) {
          any = true;
          break;
        }
      }
      if (!any) return const SizedBox.shrink();
    }
    return Container(
      key: _replayTarget,
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Text(
              active == null
                  ? '第 ${b.number} 小节 · 点乐谱回听单音'
                  : '第 ${b.number} 小节 · 正在回听 ${notes[active].displayName}',
              style: const TextStyle(
                color: _ink,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          SizedBox(
            height: MediaQuery.sizeOf(context).height < 650 ? 132 : 160,
            child: SheetMusicWidget(
              key: const ValueKey('review-sheet'),
              score: _report.score,
              activeNoteIndex: focus,
              rangeStart: b.start,
              rangeEnd: b.end,
              onNoteTapped: (i) => _replayNote(take, i),
            ),
          ),
          if (active != null && !_syncTrace && _report.trace[active] != null)
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Text(
                '较早或不完整的录音，未同步音准轨迹。',
                style: TextStyle(color: Color(0xff52665d), fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _overview() {
    final b = _selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _report.score.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 20,
            color: _ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          widget.guided
              ? '逐音练 · 本轮 ${_bars.length} 小节，只看音高达标进度'
              : '本轮 ${_bars.length} 小节 · $_withFeedback 小节有反馈',
          style: const TextStyle(color: Color(0xff52665d)),
        ),
        if (_counts.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              for (final f in _Filter.values)
                if (f == _Filter.all || _counts.containsKey(f))
                  ChoiceChip(
                    key: ValueKey('review-filter-${f.name}'),
                    label: Text('${f.label} ${_counts[f] ?? _bars.length} 节'),
                    selected: _filter == f,
                    showCheckmark: false,
                    selectedColor: _ink,
                    labelStyle: TextStyle(
                      color: _filter == f ? Colors.white : _ink,
                    ),
                    onSelected: (active) =>
                        _applyFilter(active ? f : _Filter.all),
                  ),
            ],
          ),
        ],
        if (_bars.length > _pageSize)
          Row(
            children: [
              IconButton(
                tooltip: '上一组小节',
                icon: const Icon(Icons.chevron_left),
                onPressed: _pageStart == 0
                    ? null
                    : () => _page(_pageStart - _pageSize),
              ),
              Expanded(
                child: TextButton(
                  onPressed: _jump,
                  child: Text(
                    '第 ${_shown[_pageStart].number}–${_shown[_pageEnd - 1].number} 小节 · 跳转',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              IconButton(
                tooltip: '下一组小节',
                icon: const Icon(Icons.chevron_right),
                onPressed: _pageEnd == _shown.length
                    ? null
                    : () => _page(_pageEnd),
              ),
            ],
          ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth >= 410 ? 6 : 4;
            final width = (box.maxWidth - (columns - 1) * 6) / columns;
            return Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (int i = _pageStart; i < _pageEnd; i++)
                  SizedBox(width: width, child: _cell(i)),
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            if (!widget.guided) _legend(_amber, '有反馈'),
            _legend(_green, '音高达标'),
            _legend(_gray, '待确认'),
          ],
        ),
        const SizedBox(height: 18),
        Column(
          key: _detail,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '第 ${b.number} 小节${b.clipped ? ' · 仅选段' : ''}${b.measure.isPickup ? ' · 弱起' : ''}',
              style: const TextStyle(
                fontSize: 18,
                color: _ink,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            if (!widget.guided &&
                _report.tempoBpm > 0 &&
                _report.score.tempoChanges.isNotEmpty)
              Text(
                '本轮选段起点 · ${_report.score.timeline.bpmAt(_report.score.allNotes[b.start].startBeat, _report.tempoBpm).round()} BPM${_report.adaptive ? '（跟速前）' : ''}',
              ),
            if (b.total == 0)
              const Text('这段只有休止符，不参与评分。')
            else ...[
              Text(
                '识别 ${b.heard}/${b.total} 音${b.confirmed > 0 ? ' · ${b.confirmed} 处反馈' : ''}',
              ),
              if (b.unknown > 0)
                const Text(
                  '跳过、未奏完或未识别的音不标为错误。',
                  style: TextStyle(fontSize: 13, color: Color(0xff596762)),
                ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (widget.take case final take?) ...[
          _BarReplay(take: take, bar: b),
          _replaySheet(take, b),
        ],
        if (!widget.guided && _report.trace.isNotEmpty)
          PitchTraceChart(
            key: ValueKey(b.start),
            score: _report.score,
            start: b.start,
            end: b.end,
            current: _report.trace,
            previous: _report.previousTrace,
            take: widget.take,
            activeIndex: _syncTrace ? _playing : null,
          ),
      ],
    );
  }

  Widget _note(int i) {
    final n = _report.score.allNotes[i];
    final result = _report.results[i - _report.startIndex];
    final issue = _issues[i];
    final beat = _selected.measure.beatNumberAt(n.startBeat);
    final take = widget.take;
    final clip = n.isRest ? null : take?.clip(i, i);
    final matches = result.status == PitchStatus.inTune;
    final position = issue?.location ?? '第 $beat 拍';
    final text = n.isRest
        ? '休止'
        : issue?.detail ??
              (matches
                  ? '音高达标'
                  : result.status == null
                  ? '未识别或跳过'
                  : '仅有部分拾音，暂不判断');
    return Container(
      key: ValueKey('review-note-$i'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: issue != null ? const Color(0xfff7ead7) : Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$position · ${n.displayName}${n.tiedFromPrevious ? '（延音）' : ''}${n.tupletIndex != null ? ' · ${n.tupletLabel} ${n.tupletIndex! + 1}/${n.tupletCount}' : ''}',
            style: const TextStyle(fontWeight: FontWeight.bold, color: _ink),
          ),
          if (!n.isRest) ...[
            const SizedBox(height: 3),
            Text(
              text,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: issue != null
                    ? const Color(0xff854512)
                    : matches
                    ? _green
                    : const Color(0xff596762),
              ),
            ),
          ],
          if (issue != null) ...[
            const SizedBox(height: 5),
            Text(issue.tip, style: const TextStyle(height: 1.5)),
          ],
          if (take != null && clip != null)
            TextButton.icon(
              key: ValueKey('replay-note-$i'),
              onPressed: () => _replayNote(take, i),
              icon: Icon(
                _activeClip == clip
                    ? Icons.stop_circle_outlined
                    : Icons.play_circle_outline,
              ),
              label: Text(
                _activeClip == clip
                    ? '停止单音'
                    : clip.partial
                    ? '回听单音片段'
                    : '回听单音',
              ),
            ),
        ],
      ),
    );
  }

  Widget _actions() {
    final b = _selected, notes = _report.score.allNotes;
    if (b.total == 0 || (!widget.allowLoop && !widget.allowRetest)) {
      return const SizedBox.shrink();
    }
    int start = b.start, end = b.end;
    while (start > _report.startIndex && notes[start].tiedFromPrevious) {
      start--;
    }
    while (end < _report.endIndex && notes[end + 1].tiedFromPrevious) {
      end++;
    }
    void choose(bool loop) =>
        Navigator.pop(context, (start: start, end: end, loop: loop));
    final style = FilledButton.styleFrom(
      minimumSize: const Size(0, 48),
      padding: const EdgeInsets.all(8),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '复练第 ${b.number} 小节${b.clipped ? '选段' : ''}${start != b.start || end != b.end ? ' · 包含跨小节延音' : ''}',
            style: const TextStyle(fontSize: 13, color: _ink),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (widget.allowLoop)
                Expanded(
                  child: FilledButton.tonal(
                    style: style,
                    onPressed: () => choose(true),
                    child: const Text('75% 循环'),
                  ),
                ),
              if (widget.allowLoop && widget.allowRetest)
                const SizedBox(width: 8),
              if (widget.allowRetest)
                Expanded(
                  child: FilledButton(
                    style: style,
                    onPressed: () => choose(false),
                    child: const Text('原速跟练'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const FittedBox(fit: BoxFit.scaleDown, child: Text('小节复盘')),
      actions: [
        if (widget.onReplay != null) ...[
          IconButton(
            tooltip: '回听整轮录音',
            icon: const Icon(Icons.headphones),
            onPressed: widget.onReplay,
          ),
          if (widget.onStopReplay != null)
            IconButton(
              tooltip: '停止回放',
              icon: const Icon(Icons.stop_circle_outlined),
              onPressed: widget.onStopReplay,
            ),
        ],
      ],
    ),
    backgroundColor: _paper,
    body: _bars.isEmpty
        ? const Center(child: Text('本轮没有可定位的小节。'))
        : SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  children: [
                    Expanded(
                      child: CustomScrollView(
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                            sliver: SliverToBoxAdapter(child: _overview()),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                            sliver: SliverList.builder(
                              itemCount: _selected.end - _selected.start + 1,
                              itemBuilder: (_, i) => _note(_selected.start + i),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _actions(),
                  ],
                ),
              ),
            ),
          ),
  );
}
