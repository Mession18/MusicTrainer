import 'dart:async';
import 'package:flutter/material.dart';
import '../core/audio/latency_calibration.dart';
import 'theory_audio.dart';
import 'theory_content.dart';
import 'theory_progress.dart';
import 'theory_rhythm.dart';
import 'theory_staff.dart';

const _ink = Color(0xff173f37);
const _good = Color(0xff11654d);
const _mint = Color(0xffdaeee3);
const _amber = Color(0xff87420f);
const _sand = Color(0xffffebd2);
const _muted = Color(0xff52665d);

enum _Play { question, reference, split, key, tap, mine }

class TheoryQuiz extends StatefulWidget {
  final String title;
  final TheoryProgress progress;
  final List<TheoryQuestion> questions;
  final TheoryAudio? audio;

  /// Zero selects the placement paper. Units are numbered starting at one.
  final int? assessment;
  final Widget Function(TheoryLesson lesson)? studyBuilder;
  const TheoryQuiz({
    super.key,
    required this.title,
    required this.progress,
    required this.questions,
    this.audio,
    this.assessment,
    this.studyBuilder,
  }) : assert(questions.length > 0);
  @override
  State<TheoryQuiz> createState() => _TheoryQuizState();
}

class _TheoryQuizState extends State<TheoryQuiz> {
  late final _audio = widget.audio ?? TheoryAudio();
  late final AppLifecycleListener _lifecycle;
  late List<TheoryQuestion> _questions;
  late List<String> _choices;
  final _scroll = ScrollController();
  final _errors = <TheoryQuestion>[];
  final _written = <int>[];
  final _taps = <int>[];
  final _clock = Stopwatch();
  final _position = ValueNotifier<int>(-1);
  int _index = 0, _version = 0, _anchor = -1, _delay = 0;
  bool _listened = false, _summary = false, _correction = false;
  bool get _checking => widget.assessment != null && !_correction;
  bool? _correct;
  RhythmReview? _rhythm;
  String? _response, _error;
  _Play? _playing;

  TheoryQuestion get q => _questions[_index];
  bool get _answered => _correct != null;

  @override
  void initState() {
    super.initState();
    _questions = widget.questions;
    _reset();
    _lifecycle = AppLifecycleListener(
      onHide: () {
        if (!mounted) return;
        _stop();
        setState(() {});
      },
    );
  }

  void _reset() {
    _choices = List.of(q.choices)..shuffle();
    _response = _error = null;
    _rhythm = null;
    _correct = null;
    _listened = false;
    _summary = false;
    _written.clear();
    _taps.clear();
  }

  void _stop() {
    _version++;
    _playing = null;
    _clock.stop();
    _position.value = -1;
    _audio.stop();
  }

  @override
  void dispose() {
    _version++;
    _lifecycle.dispose();
    _scroll.dispose();
    _position.dispose();
    _audio.dispose();
    super.dispose();
  }

  void _play(_Play mode, TheoryClip clip) {
    final ticket = ++_version;
    _clock.stop();
    _anchor = -1;
    _position.value = -1;
    _delay = LatencySettings.instance.delayMs;
    setState(() {
      _error = null;
      _playing = mode;
      if (mode == _Play.tap) _taps.clear();
    });
    unawaited(
      _audio.play(
        clip,
        (ms) {
          if (!mounted || ticket != _version) return;
          _anchor = ms - _delay;
          _clock
            ..reset()
            ..start();
          if ((_anchor - _position.value).abs() >= 24 || _position.value < 0) {
            _position.value = _anchor;
          }
        },
        (ok) {
          if (!mounted || ticket != _version) return;
          _version++;
          _clock.stop();
          _position.value = -1;
          setState(() {
            _playing = null;
            if (!ok) {
              _error = '播放中断，请检查音频输出后再试。';
            } else if (mode == _Play.tap) {
              if (_anchor < q.rhythm!.countInMs) {
                _error = '没有读到有效拍点，请重新开始。';
                return;
              }
              _rhythm = q.rhythm!.evaluate(_taps);
              _submit(_rhythm!.correct);
            } else if (mode == _Play.question || mode == _Play.split) {
              _listened = true;
            }
          });
        },
      ),
    );
  }

  void _submit(bool correct) {
    if (_answered) return;
    _correct = correct;
    if (!correct) _errors.add(q);
    widget.progress.answer(q, correct);
    if (_checking && _index + 1 == _questions.length) {
      widget.progress.finishCheck(widget.assessment!, _questions, _errors);
    }
  }

  void _choose(String choice) {
    if (_answered) return;
    _stop();
    setState(() {
      _response = choice;
      _submit(choice == q.choices.first);
    });
    if (q.kind == TheoryKind.staff || q.kind == TheoryKind.scale) {
      _play(_Play.question, TheoryClip.example(q));
    }
  }

  void _key(int note) {
    if (_answered || _written.length >= q.pitches.length) return;
    setState(() => _written.add(note));
    _play(_Play.key, TheoryClip.pitches([note], stepMs: 360));
  }

  void _tap() {
    if (_playing != _Play.tap || !_clock.isRunning) return;
    final pattern = q.rhythm!;
    final ms = _anchor + _clock.elapsedMilliseconds - pattern.countInMs;
    if (ms < -(RhythmPattern.unitMs ~/ 2) ||
        ms >= pattern.durationMs ||
        _taps.length >= 64) {
      return;
    }
    setState(() => _taps.add(ms));
  }

  void _next() {
    _stop();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      if (_index + 1 == _questions.length) {
        _summary = true;
        return;
      }
      _index++;
      _reset();
    });
  }

  void _retry() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _correction = true;
      _questions = List.of(_errors);
      _errors.clear();
      _index = 0;
      _reset();
    });
  }

  Widget _playButton(
    String name,
    _Play mode,
    TheoryClip Function() clip, {
    bool primary = false,
  }) {
    final playing = mode == _playing;
    final disabled = _playing == _Play.tap && !playing;
    final icon = Icon(
      playing
          ? Icons.stop_rounded
          : mode == _Play.tap
          ? Icons.touch_app_outlined
          : Icons.volume_up_outlined,
    );
    final label = Text(playing ? (mode == _Play.tap ? '取消点拍' : '停止播放') : name);
    void press() {
      if (playing) {
        setState(_stop);
      } else {
        _play(mode, clip());
      }
    }

    return primary
        ? FilledButton.icon(
            onPressed: disabled ? null : press,
            icon: icon,
            label: label,
          )
        : OutlinedButton.icon(
            onPressed: disabled ? null : press,
            icon: icon,
            label: label,
          );
  }

  Widget _question() {
    final guide = lessonByQuestion[q.id]!.guide;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              spoken(q.prompt),
              style: const TextStyle(
                color: _ink,
                fontSize: 20,
                height: 1.35,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (q.kind == TheoryKind.staff ||
                q.kind == TheoryKind.scale ||
                q.kind == TheoryKind.dictation && _answered)
              TheoryStaff(question: q, reveal: _answered),
            if (q.kind == TheoryKind.staff)
              Text(
                q.clef.label,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _muted),
              ),
            if (q.listening || _answered && q.pitches.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _playButton(
                    _answered
                        ? '听正确答案'
                        : _listened
                        ? '再听一遍'
                        : '播放题目',
                    _Play.question,
                    () => TheoryClip.example(q),
                    primary: true,
                  ),
                  if (q.kind == TheoryKind.chord ||
                      q.kind == TheoryKind.harmony)
                    _playButton(
                      '分开听',
                      _Play.split,
                      () => TheoryClip.example(q, separated: true),
                    ),
                  if (q.kind == TheoryKind.dictation) ...[
                    _playButton(
                      '听 C4',
                      _Play.reference,
                      () => TheoryClip.pitches([60]),
                    ),
                    if (_written.isNotEmpty)
                      _playButton(
                        '听我的答案',
                        _Play.mine,
                        () => TheoryClip.pitches(
                          _written,
                          stepMs: 625,
                          melody: true,
                        ),
                      ),
                  ],
                ],
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: _amber)),
            ],
            if (!_checking || _answered)
              ExpansionTile(
                key: ValueKey('guide-${q.id}'),
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 8),
                title: const Text(
                  '知识提示',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                shape: const Border(),
                collapsedShape: const Border(),
                children: [Text(guide, style: const TextStyle(height: 1.6))],
              ),
          ],
        ),
      ),
    );
  }

  Widget _options() {
    final enabled = !_answered && (!q.listening || _listened);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (q.listening && !_listened)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text('听完题目再选择，可以反复听。'),
          ),
        for (final (i, choice) in _choices.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: _answered && choice == q.choices.first
                  ? _mint
                  : _response == choice
                  ? _sand
                  : Colors.white,
              borderRadius: BorderRadius.circular(14),
              child: ListTile(
                key: ValueKey('choice-$choice'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: CircleAvatar(
                  radius: 15,
                  backgroundColor: enabled ? _mint : const Color(0xfff1f3ef),
                  foregroundColor: _ink,
                  child: Text('${i + 1}', style: const TextStyle(fontSize: 14)),
                ),
                title: Text(
                  spoken(choice),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: enabled || _answered ? _ink : _muted,
                  ),
                ),
                trailing: _answered && choice == q.choices.first
                    ? const Icon(Icons.check_circle, color: _good)
                    : _response == choice
                    ? const Icon(Icons.cancel_outlined, color: _amber)
                    : null,
                onTap: enabled ? () => _choose(choice) : null,
              ),
            ),
          ),
      ],
    );
  }

  Widget _dictation() {
    const pitches = [60, 62, 64, 65, 67, 69, 71, 72];
    final editing = _listened && !_answered;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _answered ? '逐音对照 · 上排为作答，下排为原音' : '4/4 拍 · 每小节四个四分音符',
          style: const TextStyle(fontSize: 14, color: _muted),
        ),
        const SizedBox(height: 8),
        for (final start in [0, 4])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(width: 30, child: Text('${start ~/ 4 + 1}')),
                for (int i = start; i < start + 4; i++)
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: _answered
                            ? (i < _written.length &&
                                      _written[i] == q.pitches[i]
                                  ? _mint
                                  : _sand)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: i == _written.length
                            ? Border.all(color: _ink, width: 1.5)
                            : null,
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: 11,
                        horizontal: 3,
                      ),
                      child: Column(
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              i < _written.length ? q.label(_written[i]) : '—',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color:
                                    _answered &&
                                        (i >= _written.length ||
                                            _written[i] != q.pitches[i])
                                    ? _amber
                                    : _ink,
                              ),
                            ),
                          ),
                          if (_answered)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(q.label(q.pitches[i])),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (!_answered) ...[
          const SizedBox(height: 6),
          Text(_listened ? '从 C4 到 C5，点白键输入' : '先听完整的两小节，再点白键输入。'),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              final keyWidth = box.maxWidth / 8;
              return SizedBox(
                height: 110,
                child: Stack(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final midi in pitches)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 1,
                              ),
                              child: Material(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6),
                                child: InkWell(
                                  key: ValueKey('theory-key-$midi'),
                                  onTap: editing && _written.length < 8
                                      ? () => _key(midi)
                                      : null,
                                  child: Align(
                                    alignment: const Alignment(0, .82),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        q.label(midi),
                                        style: TextStyle(
                                          color: editing ? _ink : _muted,
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    for (final i in [1, 2, 4, 5, 6])
                      Positioned(
                        left: (i - .25) * keyWidth,
                        top: 0,
                        width: keyWidth * .5,
                        height: 57,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: _ink,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            children: [
              TextButton(
                onPressed: editing && _written.isNotEmpty
                    ? () => setState(() {
                        _stop();
                        _written.clear();
                      })
                    : null,
                child: const Text('清空'),
              ),
              TextButton.icon(
                onPressed: editing && _written.isNotEmpty
                    ? () => setState(() {
                        _stop();
                        _written.removeLast();
                      })
                    : null,
                icon: const Icon(Icons.backspace_outlined),
                label: const Text('撤回'),
              ),
            ],
          ),
          FilledButton(
            onPressed: editing && _written.length == 8
                ? () {
                    _stop();
                    setState(
                      () => _submit(
                        q.pitches.indexed.every((p) => p.$2 == _written[p.$1]),
                      ),
                    );
                  }
                : null,
            child: Text('核对答案  ${_written.length} / 8'),
          ),
        ],
      ],
    );
  }

  Widget _beatGrid(RhythmPattern pattern, int pos) {
    final t = pos - pattern.countInMs;
    final playing = _playing != null;
    final barSize = pattern.beats * 2;
    final current = !playing || t < 0 ? -1 : t ~/ RhythmPattern.unitMs;
    final counting = playing && pos >= 0 && t < 0;
    final target = _playing == _Play.tap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              '${pattern.beats}/4 拍 · 80 BPM',
              style: const TextStyle(fontWeight: FontWeight.w700, color: _ink),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                !playing
                    ? '预备一小节'
                    : pos < 0
                    ? '准备中'
                    : counting
                    ? '预备 ${pos ~/ RhythmPattern.beatMs + 1}'
                    : current >= pattern.cells.length
                    ? '收尾'
                    : '第 ${current ~/ barSize + 1} 小节',
                textAlign: TextAlign.end,
                style: const TextStyle(
                  color: _good,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (int i = 0; i < pattern.cells.length; i += barSize)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (int j = i; j < i + barSize; j++)
                  Expanded(child: _beat(pattern, j, current == j)),
              ],
            ),
          ),
        const Text(
          '一格半拍，只点「敲」。长音保持，休止留空。',
          style: TextStyle(fontSize: 13, color: _muted),
        ),
        const SizedBox(height: 12),
        if (target)
          Semantics(
            label: '点拍',
            button: true,
            onTap: _tap,
            child: Listener(
              key: const ValueKey('theory-tap-pad'),
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => _tap(),
              child: Container(
                alignment: Alignment.center,
                height: 100,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: t < 0 ? _mint : _ink,
                ),
                child: Text(
                  t < 0 ? '等预备拍' : '点拍  ·  ${_taps.length} 次',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: t < 0 ? _ink : Colors.white,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _beat(RhythmPattern pattern, int j, bool current) {
    final cell = pattern.cells[j];
    final hit = _rhythm?.hits.where((h) => h.index == j).firstOrNull;
    final issue = hit != null && hit.status != TapStatus.onTime;
    return Padding(
      padding: EdgeInsets.only(left: j.isEven ? 2 : 1, right: j.isOdd ? 2 : 1),
      child: Container(
        decoration: BoxDecoration(
          color: issue
              ? _sand
              : cell == 'x'
              ? _ink
              : cell == '-'
              ? _mint
              : Colors.white,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: current ? const Color(0xffd67823) : Colors.transparent,
            width: 3,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  j.isEven ? '${j ~/ 2 % pattern.beats + 1}' : '+',
                  style: TextStyle(
                    color: issue
                        ? _amber
                        : cell == 'x'
                        ? Colors.white
                        : _ink,
                    fontSize: 13,
                  ),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  issue
                      ? hit.status.label[0]
                      : cell == 'x'
                      ? '敲'
                      : cell == '-'
                      ? '延'
                      : '休',
                  style: TextStyle(
                    fontSize: 16,
                    color: issue
                        ? _amber
                        : cell == 'x'
                        ? Colors.white
                        : _ink,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rhythmTask(RhythmPattern pattern) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueListenableBuilder<int>(
          valueListenable: _position,
          builder: (_, ms, _) => _beatGrid(pattern, ms),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (!_answered)
              _playButton(
                '开始点拍',
                _Play.tap,
                () => TheoryClip.taps(pattern, const []),
                primary: true,
              ),
            if (_playing != _Play.tap)
              _playButton(
                _answered ? '听标准节奏' : '听示范',
                _Play.question,
                () => TheoryClip.example(q),
              ),
            if (_answered && _taps.isNotEmpty)
              _playButton(
                '回放点拍',
                _Play.mine,
                () => TheoryClip.taps(pattern, _taps),
              ),
          ],
        ),
        if (_rhythm case final review?) ...[
          const SizedBox(height: 10),
          Text(
            [
              for (final s in TapStatus.values) '${s.label} ${review.count(s)}',
              if (review.extras > 0) '多点 ${review.extras}',
            ].join(' · '),
          ),
          for (final hit in review.hits)
            if (hit.status != TapStatus.onTime)
              Text(
                '第 ${hit.index ~/ (pattern.beats * 2) + 1} 小节 · 第 ${hit.index ~/ 2 % pattern.beats + 1} 拍${hit.index.isOdd ? "后半拍" : ""}  ${hit.status.label}${hit.deltaMs == null ? "" : " ${hit.deltaMs!.abs()} 毫秒"}',
                style: const TextStyle(color: _amber, height: 1.6),
              ),
        ],
        const SizedBox(height: 6),
        Text(
          '相差 100 毫秒内算合拍，已补偿 ${LatencySettings.instance.delayMs} 毫秒。触屏和耳机延迟会影响估算。',
          style: const TextStyle(color: _muted, fontSize: 13),
        ),
      ],
    );
  }

  Widget _feedback() {
    final ok = _correct == true;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: ok ? _mint : _sand,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            ok ? '回答正确' : '已加入错题',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: ok ? _good : _amber,
            ),
          ),
          if (q.choices.isNotEmpty)
            Text(
              '正确答案 · ${spoken(q.choices.first)}',
              style: const TextStyle(fontWeight: FontWeight.bold, height: 1.6),
            ),
          if (q.kind == TheoryKind.interval ||
              q.kind == TheoryKind.chord ||
              q.kind == TheoryKind.harmony)
            Wrap(
              spacing: 10,
              children: [
                for (int i = 0; i < q.pitches.length; i += 3)
                  Text(
                    spoken(q.pitches.skip(i).take(3).map(q.label).join('  ')),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
              ],
            ),
          const SizedBox(height: 4),
          Text(spoken(q.why), style: const TextStyle(height: 1.55)),
        ],
      ),
    );
  }

  Widget _recommendation() {
    final check = widget.progress.check(widget.assessment!)!;
    final lesson = theoryLessons
        .where((l) => l.id == check.recommendation)
        .firstOrNull;
    final pass = check.stage == 0
        ? (lesson == null
              ? '十个阶段的抽查题全部答对。可以选择阶段测验继续检查。'
              : '先补最早出错的知识点，再顺着课程练下去。')
        : (check.passed ? '本轮达到 80% 目标，可进入下一阶。' : '先补习错题对应的知识点，再用下一组题自测。');
    final next =
        lesson ??
        (check.stage > 0 && check.stage < theoryStages.length
            ? theoryStages[check.stage].lessons.first
            : null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(pass, textAlign: TextAlign.center),
        if (next != null && widget.studyBuilder != null)
          OutlinedButton(
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => widget.studyBuilder!(next),
              ),
            ),
            child: Text('学习 · ${next.title}'),
          ),
      ],
    );
  }

  Widget _result() {
    final n = _questions.length, missed = _errors.length;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.task_alt_rounded, size: 48, color: _good),
                const SizedBox(height: 12),
                Text(
                  '本轮答对 ${n - missed} / $n 题',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                if (_checking)
                  _recommendation()
                else
                  Text(
                    missed == 0
                        ? '完成这一组。可以回到课程继续下一课。'
                        : '再听一次或回看知识提示，答对就能移出错题。',
                    textAlign: TextAlign.center,
                  ),
                if (widget.progress.temporary) const Text('本机暂时无法保存进度。'),
                const SizedBox(height: 20),
                if (missed > 0)
                  FilledButton.icon(
                    onPressed: _retry,
                    icon: const Icon(Icons.replay_rounded),
                    label: Text('重做 $missed 道错题'),
                  ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('返回学习'),
                ),
              ],
            ),
          ),
        ),
        for (final item in _errors)
          ListTile(
            title: Text(spoken(item.prompt)),
            subtitle: Text(spoken(item.why)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: FittedBox(fit: BoxFit.scaleDown, child: Text(widget.title)),
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: _summary
              ? _result()
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  widget.title != lessonByQuestion[q.id]!.title
                                      ? lessonByQuestion[q.id]!.title
                                      : switch (q.kind) {
                                          TheoryKind.staff => '看谱选音',
                                          TheoryKind.choose => '乐理辨析',
                                          TheoryKind.rhythm => '节奏点按',
                                          TheoryKind.interval => '听音辨析',
                                          TheoryKind.scale => '补全音阶',
                                          TheoryKind.chord => '和弦听辨',
                                          TheoryKind.harmony => '和声进行',
                                          TheoryKind.dictation => '短句听写',
                                        },
                                  style: const TextStyle(color: _muted),
                                ),
                              ),
                              Text(
                                '${_index + 1} / ${_questions.length}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          LinearProgressIndicator(
                            value:
                                (_index + (_answered ? 1 : 0)) /
                                _questions.length,
                            backgroundColor: _mint,
                            color: _good,
                          ),
                          const SizedBox(height: 14),
                          _question(),
                          const SizedBox(height: 14),
                          if (_answered) ...[
                            _feedback(),
                            const SizedBox(height: 10),
                          ],
                          if (q.rhythm case final pattern?)
                            _rhythmTask(pattern)
                          else if (q.kind == TheoryKind.dictation)
                            _dictation()
                          else
                            _options(),
                          if (_checking &&
                              !_answered &&
                              _playing == null &&
                              (!q.listening || _listened))
                            TextButton(
                              onPressed: () => setState(() => _submit(false)),
                              child: const Text('还不会，加入复习'),
                            ),
                        ],
                      ),
                    ),
                    if (_answered)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: _next,
                            child: Text(
                              _index + 1 == _questions.length
                                  ? '查看本轮结果'
                                  : '下一题',
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    ),
  );
}
