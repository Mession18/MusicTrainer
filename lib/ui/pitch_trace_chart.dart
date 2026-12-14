import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/audio/note_converter.dart';
import '../core/audio/practice_take.dart';
import '../core/score/pitch_trace.dart';
import '../core/score/score_model.dart';

const _ink = Color(0xff173f37);
const _green = Color(0xff14785b);
const _slate = Color(0xff625f98);
const _muted = Color(0xff52665d);
const _limit = 50.0;
const _height = 106.0;
const _tick = TextStyle(fontSize: 12, color: _muted);

/// Each column corresponds to one note in the selected score range. The
/// horizontal position within that column is relative to its own take.
class PitchTraceChart extends StatefulWidget {
  final MusicalScore score;
  final int start, end;
  final PitchTrace current;
  final PitchTrace? previous;
  final PracticeTake? take;
  final int? activeIndex;

  const PitchTraceChart({
    super.key,
    required this.score,
    required this.start,
    required this.end,
    required this.current,
    this.previous,
    this.take,
    this.activeIndex,
  });

  @override
  State<PitchTraceChart> createState() => _PitchTraceChartState();
}

class _PitchTraceChartState extends State<PitchTraceChart> {
  int? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.activeIndex;
  }

  void _inspect(int index) {
    if (widget.take?.position.value != null) widget.take?.stop();
    setState(() => _selected = index);
  }

  @override
  void didUpdateWidget(PitchTraceChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.score != widget.score ||
        oldWidget.start != widget.start ||
        oldWidget.end != widget.end ||
        oldWidget.current != widget.current) {
      _selected = null;
    }
    if (widget.activeIndex != null) _selected = widget.activeIndex;
  }

  @override
  Widget build(BuildContext context) {
    final notes = widget.score.allNotes;
    final start = widget.start, end = widget.end;
    if (start < 0 || end >= notes.length) return const SizedBox.shrink();

    int? first;
    var compare = false;
    for (var i = start; i <= end; i++) {
      if (notes[i].isRest || widget.current[i] == null) continue;
      first ??= i;
      if (widget.previous?[i] != null) {
        compare = true;
        break;
      }
    }
    if (first == null) return const SizedBox.shrink();
    final candidate = _selected;
    final selected = candidate != null && candidate >= start && candidate <= end
        ? candidate
        : first;
    final previous = compare ? widget.previous : null;
    final note = notes[selected];
    final profile = note.isRest ? null : widget.current.profile(selected);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.white,
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final count = end - start + 1;
          final capacity = math.max(1, ((box.maxWidth - 34) / 48).floor());
          final offset = (selected - start) ~/ capacity * capacity;
          final from = start + offset;
          final to = math.min(end, from + capacity - 1);
          final clipped =
              [
                for (int i = from; i <= to; i++)
                  if (!notes[i].isRest) ...[widget.current[i], previous?[i]],
              ].any(
                (frames) =>
                    frames != null &&
                    frames.any((v) => v != null && v.abs() > _limit),
              );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    '音准轨迹',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: _ink,
                    ),
                  ),
                  if (count > capacity)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: '上一组音符',
                          onPressed: from == start
                              ? null
                              : () => _inspect(from - capacity),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${offset + 1}–${to - start + 1}/$count',
                              style: _tick,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: '下一组音符',
                          onPressed: to == end ? null : () => _inspect(to + 1),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                ],
              ),
              const Text('按音符对齐 · 浅绿区为 ±10 音分', style: _tick),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 34,
                    height: _height,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final label in const ['+50', '0', '−50'])
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(label, style: _tick),
                          ),
                      ],
                    ),
                  ),
                  for (var i = from; i <= to; i++)
                    Expanded(
                      child: _NoteColumn(
                        key: ValueKey('trace-note-$i'),
                        label: notes[i].displayName,
                        selected: selected == i,
                        current: notes[i].isRest ? null : widget.current[i],
                        previous: notes[i].isRest ? null : previous?[i],
                        onTap: () => _inspect(i),
                        index: i,
                        take: widget.activeIndex == i ? widget.take : null,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              if (note.isRest)
                const Text('休止 · 不参与音准对比', style: _tick)
              else
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${note.displayName} 中位偏差',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _ink,
                      ),
                    ),
                    _Reading(frames: widget.current[selected]),
                    if (previous != null)
                      _Reading(frames: previous[selected], previous: true),
                  ],
                ),
              if (profile != null) ...[
                const SizedBox(height: 6),
                _PitchDetail(profile, previous?.profile(selected)),
              ],
              if (clipped) const Text('超过 ±50 音分的点显示在边缘。', style: _tick),
              if (widget.current.truncated || previous?.truncated == true)
                const Text('轨迹达到记录上限，部分音符未显示。', style: _tick),
            ],
          );
        },
      ),
    );
  }
}

class _PitchDetail extends StatelessWidget {
  final PitchProfile profile;
  final PitchProfile? previous;
  const _PitchDetail(this.profile, this.previous);

  @override
  Widget build(BuildContext context) {
    final center = profile.centerCents;
    final drift = profile.driftCents;
    final gain = profile.improvementFrom(previous);
    return Wrap(
      spacing: 10,
      runSpacing: 4,
      children: [
        Text('中段偏差 ${center > 0 ? '+' : ''}$center 音分', style: _tick),
        if (drift != null)
          Text('音尾比音头${drift > 0 ? '高' : '低'} ${drift.abs()} 音分', style: _tick),
        if (gain != null)
          Text(
            '中段比上轮${gain > 0 ? '更接近' : '更偏离'}目标音 ${gain.abs()} 音分',
            style: _tick.copyWith(
              fontWeight: FontWeight.w600,
              color: gain > 0 ? _green : const Color(0xff854512),
            ),
          ),
      ],
    );
  }
}

class _Reading extends StatelessWidget {
  final List<double?>? frames;
  final bool previous;
  const _Reading({required this.frames, this.previous = false});

  String get _median {
    final values = frames?.whereType<double>().toList();
    if (values == null || values.isEmpty) return '—';
    values.sort();
    final cents =
        (values[(values.length - 1) ~/ 2] + values[values.length ~/ 2]) / 2;
    final rounded = cents.round();
    return '${rounded > 0 ? '+' : ''}$rounded';
  }

  @override
  Widget build(BuildContext context) {
    final color = previous ? _slate : _green;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          previous ? Icons.linear_scale : Icons.horizontal_rule,
          size: 20,
          color: color,
        ),
        const SizedBox(width: 2),
        Text(
          '${previous ? '上轮' : '本轮'} $_median',
          style: TextStyle(
            fontSize: 13,
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _NoteColumn extends StatelessWidget {
  final String label;
  final bool selected;
  final List<double?>? current, previous;
  final VoidCallback onTap;
  final int index;
  final PracticeTake? take;

  const _NoteColumn({
    super.key,
    required this.label,
    required this.selected,
    required this.current,
    required this.previous,
    required this.onTap,
    required this.index,
    required this.take,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? const Color(0xfff0f7f3) : Colors.white,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Column(
          children: [
            SizedBox(
              width: double.infinity,
              height: _height,
              child: CustomPaint(
                key: const ValueKey('trace-plot'),
                painter: _Plot(current, previous, index, take),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 3),
              decoration: BoxDecoration(
                color: selected ? _ink : null,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: selected ? Colors.white : _ink,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Plot extends CustomPainter {
  final List<double?>? current, previous;
  final int index;
  final PracticeTake? take;
  _Plot(this.current, this.previous, this.index, this.take)
    : super(repaint: take?.position);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.height / 2;
    final unit = (center - 9) / _limit;
    final tolerance = unit * NoteConverter.inTuneCentsThreshold;
    final band = Rect.fromLTRB(
      0,
      center - tolerance,
      size.width,
      center + tolerance,
    );
    canvas.drawRect(band, Paint()..color = const Color(0xffdcefe4));
    final grid = Paint()..color = const Color(0xffe2eae5);
    canvas.drawLine(Offset.zero, Offset(0, size.height), grid);
    for (final y in [9.0, size.height - 9]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    canvas.drawLine(
      Offset(0, center),
      Offset(size.width, center),
      grid..color = const Color(0xff96b6a5),
    );

    void draw(List<double?>? frames, {required bool before}) {
      if (frames == null) return;
      final brush = Paint()
        ..strokeWidth = before ? 1.3 : 2.4
        ..color = before ? _slate : _green
        ..strokeCap = StrokeCap.round;
      Offset? last;
      var dotX = double.negativeInfinity;
      for (int i = 0; i < frames.length; i++) {
        final cents = frames[i];
        if (cents == null) {
          last = null;
          continue;
        }
        final here = Offset(
          3 + (size.width - 6) * (i + .5) / frames.length,
          center - cents.clamp(-_limit, _limit) * unit,
        );
        if (last != null) canvas.drawLine(last, here, brush);
        if (last == null || (before && here.dx - dotX >= 9)) {
          canvas.drawCircle(here, before ? 2.0 : 1.6, brush);
          dotX = here.dx;
        }
        last = here;
      }
    }

    draw(previous, before: true);
    draw(current, before: false);

    // Only the active note listens for position updates. Missing pitch
    // frames get a time cursor without inventing an interpolated reading.
    final playback = take;
    final frames = current;
    if (playback == null || frames == null) return;
    final cursor = playback.cursorAt(playback.position.value);
    if (cursor == null || cursor.index != index || !cursor.syncTrace) return;
    final x = 3 + (size.width - 6) * cursor.progress;
    final marker = Paint()
      ..color = const Color(0xffad530c)
      ..strokeWidth = 1.8;
    canvas.drawLine(Offset(x, 3), Offset(x, size.height - 3), marker);
    final frame = math.min(
      frames.length - 1,
      (frames.length * cursor.progress).floor(),
    );
    final value = frames[frame];
    if (value != null) {
      final point = Offset(x, center - value.clamp(-_limit, _limit) * unit);
      canvas.drawCircle(point, 4.5, Paint()..color = Colors.white);
      canvas.drawCircle(point, 3.4, marker);
    }
  }

  @override
  bool shouldRepaint(_Plot oldDelegate) =>
      current != oldDelegate.current ||
      previous != oldDelegate.previous ||
      index != oldDelegate.index ||
      take != oldDelegate.take;
}
