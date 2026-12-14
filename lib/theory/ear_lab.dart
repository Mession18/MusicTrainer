import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../ui/keyboard_surface.dart';
import 'ear_generator.dart';
import 'theory_audio.dart';
import 'theory_content.dart';
import 'theory_staff.dart';

export 'ear_generator.dart' show earSkills;

const _ink = Color(0xff173f37);
const _mint = Color(0xffdaeee3);
const _accent = Color(0xff11654d);
const _warm = Color(0xffffebd2);
const _amber = Color(0xff87420f);
const _body = TextStyle(color: _ink, height: 1.55, fontSize: 15);
const _title = TextStyle(
  color: _ink,
  fontWeight: FontWeight.w700,
  fontSize: 20,
  height: 1.35,
);
const _levels = ['入门', '进阶', '挑战'];

class EarLab extends StatefulWidget {
  final void Function(String skill, int level, int correct, int total) onFinish;
  final int initialLevel;
  final String? initialSkill;
  final TheoryAudio? audio;
  final Random? random;
  const EarLab({
    super.key,
    required this.onFinish,
    this.initialLevel = 1,
    this.initialSkill,
    this.audio,
    this.random,
  });
  @override
  State<EarLab> createState() => _EarLabState();
}

class _EarLabState extends State<EarLab> {
  late EarTopic _topic = EarTopic.named(widget.initialSkill);
  late int _level = widget.initialLevel.clamp(1, 3);
  late final _engine = EarGenerator(widget.random);
  late final _audio = widget.audio ?? TheoryAudio();
  late final AppLifecycleListener _life;
  final _scroll = ScrollController();
  late EarItem _example = _engine.example(_topic, _level);
  List<EarItem> _round = [];
  final _misses = <EarItem>[];
  List<EarSound> _options = [];
  final _input = <int>[];
  int _index = 0, _request = 0;
  int? _cursor;
  String? _playing;
  bool _error = false, _listened = false, _review = false, _summary = false;
  EarSound? _picked;
  bool? _correct;
  EarItem get _item => _round[_index];
  bool get _setup => _round.isEmpty;
  bool get _canAnswer =>
      _listened && _correct == null && (_playing == null || _playing == 'key');
  int get _hits => _round.length - _misses.length;
  bool get _last => _index + 1 == _round.length;
  String get _levelLabel => _levels[_level - 1];

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onHide: () {
        if (mounted) setState(_stop);
      },
    );
  }

  void _stop() {
    _request++;
    _playing = null;
    _error = false;
    _audio.stop();
  }

  @override
  void dispose() {
    _request++;
    _life.dispose();
    _audio.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _play(String id, TheoryClip clip, {bool unlock = false}) {
    if (_playing == id && id != 'key') {
      setState(_stop);
      return;
    }
    final ticket = ++_request;
    setState(() {
      _playing = id;
      _error = false;
    });
    unawaited(
      _audio.play(clip, (_) {}, (ok) {
        if (!mounted || ticket != _request) return;
        _request++;
        setState(() {
          _error = !ok;
          _playing = null;
          if (ok && unlock) _listened = true;
        });
      }),
    );
  }

  void _top() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _reset() {
    _stop();
    _correct = null;
    _input.clear();
    _cursor = null;
    _picked = null;
    _listened = _summary = false;
    if (!_setup) _options = List.of(_item.options)..shuffle(widget.random);
    _top();
  }

  void _settings({EarTopic? topic, int? level}) {
    setState(() {
      _round = [];
      _topic = topic ?? _topic;
      _level = level ?? _level;
      _example = _engine.example(_topic, _level);
      _reset();
    });
  }

  void _start({bool review = false}) {
    setState(() {
      _round = review
          ? (List<EarItem>.of(_misses)..shuffle(widget.random))
          : _engine.round(_topic, _level);
      _review = review;
      _misses.clear();
      _index = 0;
      _reset();
    });
  }

  void _mark([EarSound? selected]) {
    if (!_canAnswer) return;
    if (_item.keyboard && _input.length != _item.answer.length) return;
    setState(() {
      _stop();
      _picked = selected;
      _correct = _item.keyboard
          ? _item.matches(_input)
          : selected == _item.target;
      if (!_correct!) _misses.add(_item);
      _top();
    });
    // Report a fresh five-question attempt once. Reviewing the same errors
    // must never inflate a learner's running score.
    if (_last && !_review) {
      widget.onFinish(_topic.title, _level, _hits, _round.length);
    }
  }

  void _next() {
    if (_correct == null) return;
    setState(() {
      if (_last) {
        _stop();
        _summary = true;
        _top();
      } else {
        _index++;
        _reset();
      }
    });
  }

  void _key(int note) {
    if (!_canAnswer) return;
    setState(() {
      if (_cursor case final i?) {
        _input[i] = note;
        _cursor = null;
      } else if (_input.length < _item.answer.length) {
        _input.add(note);
      } else if (_input.length == 1) {
        _input[0] = note;
      }
    });
    _play('key', TheoryClip.pitches([note], stepMs: 430));
  }

  Widget _listen(
    String id,
    String label,
    EarSound sound, {
    bool slow = false,
    bool split = false,
    bool unlock = false,
    bool primary = false,
  }) {
    final active = _playing == id;
    final icon = Icon(
      active ? Icons.stop_rounded : Icons.volume_up_outlined,
      size: 20,
    );
    final text = Text(active ? '停止' : spoken(label));
    void play() => _play(
      id,
      sound.clip(slow: slow, separated: split),
      unlock: unlock,
    );
    return primary
        ? FilledButton.icon(
            key: ValueKey('ear-play-$id'),
            onPressed: play,
            icon: icon,
            label: text,
          )
        : OutlinedButton.icon(
            key: ValueKey('ear-play-$id'),
            onPressed: play,
            icon: icon,
            label: text,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 13),
            ),
          );
  }

  Future<void> _chooseSkill() async {
    setState(_stop);
    final next = await showModalBottomSheet<EarTopic>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * .69,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(22, 0, 20, 10),
                child: Text('选择听音专项', style: _title),
              ),
              for (final t in EarTopic.values)
                ListTile(
                  key: ValueKey('ear-topic-${t.name}'),
                  leading: CircleAvatar(
                    radius: 17,
                    backgroundColor: t == _topic ? _ink : _mint,
                    child: Text(
                      '${t.index + 1}',
                      style: TextStyle(
                        fontSize: 14,
                        color: t == _topic ? Colors.white : _ink,
                      ),
                    ),
                  ),
                  title: Text(t.title),
                  subtitle: Text(t.goals[_level - 1]),
                  trailing: t == _topic
                      ? const Icon(Icons.check_circle, color: _accent)
                      : null,
                  onTap: () => Navigator.pop(ctx, t),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || next == null || next == _topic) return;
    _settings(topic: next);
  }

  Widget _panel(List<Widget> children, {Color color = Colors.white}) =>
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );

  List<Widget> _guide() {
    final example = _example;
    return [
      Material(
        color: _ink,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          key: const ValueKey('ear-topic'),
          onTap: _chooseSkill,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '专项 ${_topic.index + 1} / ${earSkills.length}  ·  切换训练',
                        style: const TextStyle(
                          color: Color(0xfff5d7a9),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        _topic.title,
                        style: _title.copyWith(
                          color: Colors.white,
                          fontSize: 25,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.expand_more, color: _mint, size: 28),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 14),
      Wrap(
        spacing: 9,
        runSpacing: 3,
        children: [
          for (final (i, name) in _levels.indexed)
            ChoiceChip(
              key: ValueKey('ear-level-${i + 1}'),
              label: Text(name),
              selected: _level == i + 1,
              showCheckmark: false,
              selectedColor: _mint,
              onSelected: (_) => _settings(level: i + 1),
            ),
        ],
      ),
      const SizedBox(height: 12),
      Text(_topic.goals[_level - 1], style: _title),
      const SizedBox(height: 8),
      Text(_topic.guide, style: _body),
      const SizedBox(height: 16),
      _panel([
        Row(
          children: [
            const Expanded(child: Text('先听示范', style: _title)),
            TextButton(
              onPressed: () => setState(() {
                _stop();
                _example = _engine.example(_topic, _level);
              }),
              child: const Text('换一组'),
            ),
          ],
        ),
        Text(example.prompt, style: _body),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 5,
          children: [
            _listen(
              'demo',
              '听${example.target.name}',
              example.target,
              primary: true,
            ),
            if (example.target.polyphonic)
              _listen('split', '分开听', example.target, split: true),
            if (!example.keyboard)
              _listen(
                'contrast',
                '对比${example.options.firstWhere((s) => s != example.target).name}',
                example.options.firstWhere((s) => s != example.target),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (example.keyboard) Text(spoken(example.solution), style: _title),
        Text(spoken(example.target.cue), style: _body),
      ]),
      if (_error) _warning,
      const SizedBox(height: 16),
      const Text('每轮 5 题，可以重听。完成后能单独重练错题，无需打开麦克风。', style: _body),
    ];
  }

  Widget get _warning => const Padding(
    padding: EdgeInsets.only(top: 12),
    child: Text('播放中断，请检查音量或音频设备，再试一次。', style: TextStyle(color: _amber)),
  );
  List<Widget> _keys() {
    final base = _item.keyboardBase!;
    final full = _input.length == _item.answer.length;
    return [
      // Reserve every slot before playing. A new line of notes must not
      // move the keys away from the learner's fingertips mid-phrase.
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (int i = 0; i < _item.answer.length; i++)
            SizedBox(
              width: 64,
              height: 48,
              child: OutlinedButton(
                key: ValueKey('ear-tone-$i'),
                onPressed: i >= _input.length
                    ? null
                    : () => setState(() => _cursor = _cursor == i ? null : i),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  backgroundColor: _cursor == i ? _mint : null,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    i < _input.length
                        ? spoken(_item.label(_input[i]))
                        : '${i + 1}',
                  ),
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 132,
        child: PlayableKeys(
          low: base,
          high: base + 12,
          pressed: const {},
          target: null,
          reveal: false,
          writtenNames: {
            for (int n = base; n <= base + 12; n++) n: _item.label(n),
          },
          down: (_, pitch) => _key(pitch),
          up: (_) {},
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          _cursor == null
              ? full
                    ? (_input.length == 1 ? '按另一个键可以改答案。' : '点上方音名再按键，即可修改。')
                    : '已弹 ${_input.length} / ${_item.answer.length} 个音'
              : '按键替换第 ${_cursor! + 1} 音',
          style: _body,
        ),
      ),
      if (_input.isNotEmpty)
        Wrap(
          spacing: 10,
          runSpacing: 4,
          children: [
            _listen('mine', '听我的答案', _item.replay(_input)),
            TextButton.icon(
              icon: const Icon(Icons.backspace_outlined),
              label: const Text('撤回'),
              onPressed: () => setState(() {
                _stop();
                _cursor = null;
                _input.removeLast();
              }),
            ),
          ],
        ),
    ];
  }

  Widget _choices() => Wrap(
    spacing: 10,
    runSpacing: 10,
    children: [
      for (final (i, s) in _options.indexed)
        OutlinedButton(
          key: ValueKey('ear-answer-$i'),
          onPressed: _canAnswer ? () => _mark(s) : null,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(88, 51),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(s.name, style: const TextStyle(fontSize: 16)),
        ),
    ],
  );

  Widget _feedback() {
    final ok = _correct!;
    final sound = _item.target;
    final other = _item.keyboard ? _item.replay(_input) : _picked!;
    return _panel([
      Text(
        ok ? '答对了' : '再听一听',
        style: _title.copyWith(color: ok ? _accent : _amber),
      ),
      const SizedBox(height: 7),
      Text(spoken(_item.solution), style: _title),
      if (_topic == EarTopic.echo)
        TheoryStaff(
          question: TheoryQuestion(
            'ear-answer',
            sound.notes.length == 8 ? TheoryKind.dictation : TheoryKind.staff,
            '',
            '',
            pitches: sound.notes,
            flat: _item.flat,
          ),
          reveal: true,
        ),
      if (!ok)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            spoken(
              '你的答案  ${_item.keyboard ? _input.map(_item.label).join("  ") : other.name}',
            ),
            style: _body.copyWith(color: _amber),
          ),
        ),
      const SizedBox(height: 10),
      Text(
        spoken(_item.keyboard ? _item.correction(_input) : sound.cue),
        style: _body,
      ),
      if (!ok && !_item.keyboard)
        Text('对比${other.name}。${other.cue}', style: _body),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          _listen('right', '听正确答案', sound, primary: true),
          if (sound.polyphonic) _listen('split', '分开听', sound, split: true),
          if (!ok) _listen('mine', '听我的答案', other),
          if (_item.keyboard && !ok && _item.answer.length > 1)
            _listen('correction', '慢听错音附近', _context(), slow: true),
        ],
      ),
    ], color: ok ? _mint : _warm);
  }

  EarSound _context() {
    final target = _item.answer;
    final index = target.indexed.firstWhere((p) => _input[p.$1] != p.$2).$1;
    return EarSound.line(
      '',
      '',
      target.sublist(max(0, index - 1), min(target.length, index + 2)),
    );
  }

  List<Widget> _question() {
    final answered = _correct != null;
    return [
      Text(
        '${_review ? "错题重练" : _levelLabel}   ·   第 ${_index + 1} / ${_round.length} 题',
        style: _body.copyWith(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 9),
      LinearProgressIndicator(
        minHeight: 5,
        borderRadius: BorderRadius.circular(6),
        color: _accent,
        backgroundColor: _mint,
        value: (_index + (answered ? 1 : 0)) / _round.length,
      ),
      const SizedBox(height: 16),
      if (answered)
        _feedback()
      else ...[
        _panel([
          Text(spoken(_item.prompt), style: _title),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              _listen(
                'question',
                _listened ? '再听一遍' : '播放题目',
                _item.target,
                primary: true,
                unlock: true,
              ),
              _listen('slow', '慢速听', _item.target, slow: true, unlock: true),
            ],
          ),
        ]),
        const SizedBox(height: 18),
        if (!_listened)
          const Text('完整听完题目后即可作答。', style: _body)
        else if (_item.keyboard)
          ..._keys()
        else
          _choices(),
        const SizedBox(height: 18),
        ExpansionTile(
          key: ValueKey('ear-tip-$_index'),
          title: const Text(
            '怎样听',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          tilePadding: EdgeInsets.zero,
          children: [Text(_topic.guide, style: _body)],
        ),
      ],
      if (_error) _warning,
    ];
  }

  List<Widget> _results() {
    final all = _misses.isEmpty;
    return [
      _panel([
        Text(_review ? '本次订正' : '本轮答对', style: _title),
        Text('$_hits / ${_round.length}', style: _title.copyWith(fontSize: 37)),
        const SizedBox(height: 6),
        Text(
          all
              ? _review
                    ? '本轮错题都已改对。换一组新题再验证。'
                    : _level < 3
                    ? '这一档都答对了，可以试试下一档。'
                    : '三档中的最高难度已通过。可以试试其他专项。'
              : '还有 ${_misses.length} 题可以重练。先回想两种声音的差别，再重新判断。',
          style: _body,
        ),
      ], color: _mint),
      const SizedBox(height: 14),
      if (_review) const Text('错题重练用于巩固，不重复记录整轮成绩。', style: _body),
      if (!all)
        FilledButton.icon(
          key: const ValueKey('ear-review'),
          onPressed: () => _start(review: true),
          icon: const Icon(Icons.replay),
          label: Text('错题重练 · ${_misses.length} 题'),
        ),
      if (all && !_review && _level < 3)
        FilledButton(
          onPressed: () => _settings(level: _level + 1),
          child: Text('学习下一档 · ${_levels[_level]}'),
        ),
      OutlinedButton(onPressed: () => _start(), child: const Text('换一组新题')),
      TextButton(onPressed: () => _settings(), child: const Text('返回训练设置')),
    ];
  }

  Widget? _bottom() {
    final Widget action;
    if (_setup) {
      action = FilledButton.icon(
        key: const ValueKey('ear-start'),
        onPressed: () => _start(),
        icon: const Icon(Icons.headphones_rounded),
        label: const Text('开始听音 · 5 题'),
      );
    } else if (_summary) {
      return null;
    } else if (_correct != null) {
      action = FilledButton(
        key: const ValueKey('ear-next'),
        onPressed: _next,
        child: Text(_last ? '查看成绩' : '下一题'),
      );
    } else if (_item.keyboard && _listened) {
      action = FilledButton(
        key: const ValueKey('ear-submit'),
        onPressed: _canAnswer && _input.length == _item.answer.length
            ? () => _mark()
            : null,
        child: const Text('核对答案'),
      );
    } else {
      return null;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: action,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = _bottom();
    return PopScope(
      canPop: _setup,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_setup && mounted) _settings();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: !_setup ? BackButton(onPressed: () => _settings()) : null,
          title: Text(_setup ? '听音训练' : _topic.title),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                      children: _setup
                          ? _guide()
                          : _summary
                          ? _results()
                          : _question(),
                    ),
                  ),
                  ?bottom,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
