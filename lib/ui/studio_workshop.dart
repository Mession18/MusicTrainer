import 'package:flutter/material.dart';
import '../core/audio/note_converter.dart';
import '../core/instruments/instrument.dart';
import '../core/instruments/lessons.dart';
import '../core/score/phrase_plan.dart';
import '../core/score/practice_history_manager.dart';
import '../core/score/score_model.dart';
import '../theory/sight_cards.dart';
import '../theory/theory_path.dart';
import '../theory/theory_progress.dart';
import '../theory/workshops.dart';
import 'audio_page.dart';
import 'instrument_map.dart';
import 'keyboard_library.dart';
import 'practice_screen.dart';
import 'sheet_music_painter.dart';

part 'studio_primer.dart';

const _ink = Color(0xff173f37);
const _mint = Color(0xffe0f0e6);
const _title = TextStyle(
  fontSize: 18,
  fontWeight: FontWeight.w700,
  color: _ink,
);
const _body = TextStyle(height: 1.5, color: Color(0xff425d53), fontSize: 15);

Widget _page(String title, List<Widget> children) => Scaffold(
  appBar: AppBar(title: Text(title)),
  body: SafeArea(
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: children,
        ),
      ),
    ),
  ),
);

/// The level and clef are starting points. Each lab keeps its normal
/// difficulty selector and records the completed round in theory progress.
class LessonLabs extends StatelessWidget {
  final StudioLesson lesson;
  final TheoryProgress? progress;
  const LessonLabs({super.key, required this.lesson, this.progress});
  @override
  Widget build(BuildContext context) {
    final s = lesson.score;
    final clef = s.instrument == Instrument.viola
        ? SightClef.alto
        : lesson.leftHand
        ? SightClef.bass
        : SightClef.treble;
    final index = PracticeHistoryManager.forInstrument(
      s.instrument,
    ).lessons.indexWhere((l) => l.score.id == s.id);
    final level = (index ~/ 12 + 1).clamp(1, 3);
    final sight = index < 8
        ? (s.instrument.isKeyboard ? SightSkill.key : SightSkill.flash)
        : index < 20 && s.allNotes.any((n) => n.accidental != null)
        ? SightSkill.accidentals
        : SightSkill.phrase;
    final ear = switch ((index, lesson.theory)) {
      (< 4, _) => s.instrument.isKeyboard ? '听音找键' : '高低方向',
      (_, 8) => '和弦转位',
      (>= 30, _) => '旋律复弹',
      (_, 4) => '三和弦',
      (_, 3) => '音阶调式',
      _ => '旋律音程',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 14),
        const Text('配套专项', style: _title),
        Text(
          '${clef.label} · ${const ["入门", "进阶", "挑战"][level - 1]}，先练同类题，再回到本课。',
          style: _body,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final (track, skill, icon) in [
              (LabTrack.sight, sight.label, Icons.music_note),
              (LabTrack.ear, ear, Icons.headphones),
              (
                LabTrack.rhythm,
                level == 1
                    ? '看谱点拍'
                    : level == 2
                    ? '听后模拍'
                    : '节奏听写',
                Icons.graphic_eq,
              ),
            ])
              ActionChip(
                avatar: Icon(icon, size: 18),
                label: Text(skill),
                onPressed: () async {
                  final progress = this.progress ?? TheoryProgress.shared;
                  await progress.initialize();
                  if (context.mounted) {
                    openLab(
                      context,
                      progress,
                      track,
                      skill: skill,
                      level: level,
                      clef: clef,
                    );
                  }
                },
              ),
          ],
        ),
      ],
    );
  }
}

class StudioWorkshop extends StatefulWidget {
  const StudioWorkshop({super.key, required this.lesson, required this.plan});
  final StudioLesson lesson;
  final PhrasePlan plan;
  @override
  State<StudioWorkshop> createState() => _StudioWorkshopState();
}

class _StudioWorkshopState extends State<StudioWorkshop>
    with AudioPage<StudioWorkshop> {
  StudioLesson get lesson => widget.lesson;
  MusicalScore get score => lesson.score;
  List<PracticePhrase> get phrases => widget.plan.phrases;
  late final history = PracticeHistoryManager.forInstrument(score.instrument);
  late PracticePhrase current =
      history.selectedPhrase(score.id, widget.plan) ??
      phrases.where((p) => !_done(p)).firstOrNull ??
      phrases.first;
  late int index = current.start;
  int rate = 75;
  @override
  void onPitch(NoteInfo? value) {}
  @override
  void onInterrupted() => releaseAudio();

  bool _done(PracticePhrase p) => history.reviewed(p.reviewKey(score.id));
  void _choose(PracticePhrase p) {
    releaseAudio();
    setState(() {
      current = p;
      index = p.start;
    });
    history.choosePhrase(score.id, p);
  }

  void _listen(int i) {
    setState(() => index = i);
    final n = score.allNotes[i];
    if (n.isRest) {
      releaseAudio();
      return;
    }
    preview(n.midi, instrument: score.instrument);
  }

  void _play(
    PracticeMode mode, {
    bool pair = false,
    bool whole = false,
    bool partner = false,
  }) {
    releaseAudio();
    final (a, b) = whole
        ? (0, score.allNotes.length - 1)
        : pair
        ? current.connection!
        : (current.start, current.end);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PracticeScreen(
          initialScore: score,
          initialMode: mode,
          initialIndex: a,
          initialRangeStart: a,
          initialRangeEnd: b,
          initialPiano: partner,
          initialLoop: !whole && mode == PracticeMode.tempoFollow,
          initialTempo: score.tempoBpm * (whole ? 1 : rate / 100),
        ),
      ),
    );
  }

  void _keys(bool both) {
    releaseAudio();
    playLessonOnKeys(
      context,
      lesson,
      both: both,
      bars: (from: current.firstBar, to: current.lastBar),
      speed: rate / 100,
    );
  }

  String _where(ScoreNote n) => n.isRest
      ? '按谱休止'
      : '${n.displayName} · ${lesson.fingering(n) ?? score.instrument.guide(n.midi, preferredString: n.studioString, position: n.studioPosition)}';

  String _coordination() {
    final start = score.allNotes[current.start].startBeat;
    final last = score.allNotes[current.end];
    final end = last.startBeat + last.durationBeats;
    final other = score.pianoSources.keyboard.first.notes
        .where((n) => n.startBeat >= start && n.startBeat < end)
        .map((n) => n.startBeat)
        .toSet();
    final line = score.allNotes
        .getRange(current.start, current.end + 1)
        .where((n) => !n.isRest)
        .map((n) => n.startBeat)
        .toSet();
    final synch = line.intersection(other).length;
    final own = lesson.leftHand ? '左' : '右';
    final partner = lesson.leftHand ? '右' : '左';
    return '这一句有 $synch 次双手同时落键，$own手单独起音 ${line.length - synch} 次，$partner手单独起音 ${other.length - synch} 次。先在桌面敲出两手的节奏。';
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: history.changeNotifier,
    builder: (context, _) {
      final keys = score.instrument.isKeyboard;
      final n = score.allNotes[index];
      final (a, b) = current.connection!;
      final pass = history.completePass(score.id, current);
      final timed = history.records
          .where(
            (r) =>
                r.scoreId == score.id &&
                !r.waitForPitch &&
                r.rangeStart == current.start &&
                r.rangeEnd == current.end &&
                r.rangeFinished &&
                r.recognizedNotes > 0,
          )
          .take(2)
          .toList();
      final number = current.number;
      final done = phrases.where(_done).length;
      final next = number < phrases.length ? phrases[number] : null;
      return _page('${score.stageLevel} · 分句精练', [
        Text(score.title, style: _title),
        const SizedBox(height: 6),
        Text(
          '${current.bars}    ·    自查完成 $done / ${phrases.length} 句',
          style: _body,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          children: [
            for (final p in phrases)
              ChoiceChip(
                label: Text('第 ${p.number} 句'),
                selectedColor: _mint,
                selected: p == current,
                showCheckmark: false,
                avatar: _done(p)
                    ? const Icon(Icons.check_circle_outlined, size: 17)
                    : null,
                onSelected: (_) => _choose(p),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Card(
          margin: EdgeInsets.zero,
          child: SizedBox(
            height: 190,
            child: SheetMusicWidget(
              score: score,
              activeNoteIndex: index,
              rangeStart: current.start,
              rangeEnd: current.end,
              onNoteTapped: _listen,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text('${_where(n)} · 点谱试听', style: _body),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          decoration: BoxDecoration(
            color: _mint,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                current.cue,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 16,
                  height: 1.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (a != b)
                _buttonPairs([
                  TextButton.icon(
                    onPressed: () => _listen(a),
                    icon: const Icon(Icons.volume_up_outlined, size: 18),
                    label: Text('起音 ${score.allNotes[a].displayName}'),
                  ),
                  TextButton.icon(
                    onPressed: () => _listen(b),
                    icon: const Icon(Icons.volume_up_outlined, size: 18),
                    label: Text('落点 ${score.allNotes[b].displayName}'),
                  ),
                  TextButton(
                    onPressed: () => _play(PracticeMode.demo, pair: true),
                    child: const Text('听两音衔接'),
                  ),
                  TextButton(
                    onPressed: () =>
                        _play(PracticeMode.waitForPitch, pair: true),
                    child: const Text('只练这两音'),
                  ),
                ]),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          '整句慢练 · ${(score.tempoBpm * rate / 100).round()} BPM',
          style: _title,
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          children: [
            for (final value in [50, 65, 75, 85, 100])
              ChoiceChip(
                label: Text('$value%'),
                selected: rate == value,
                showCheckmark: false,
                selectedColor: _mint,
                onSelected: (_) => setState(() => rate = value),
              ),
          ],
        ),
        const SizedBox(height: 6),
        FilledButton.icon(
          icon: const Icon(Icons.headphones),
          onPressed: () => _play(PracticeMode.demo),
          label: Text(keys ? '听本句单手' : '听本句示范'),
        ),
        const SizedBox(height: 8),
        _buttonPairs([
          FilledButton.tonal(
            onPressed: () => _play(PracticeMode.waitForPitch),
            child: const Text('逐音练本句'),
          ),
          FilledButton.tonal(
            onPressed: () => _play(PracticeMode.tempoFollow),
            child: const Text('跟拍循环'),
          ),
        ]),
        if (keys) ...[
          const SizedBox(height: 12),
          const Text('双手配合', style: _title),
          Text(_coordination(), style: _body),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => _play(PracticeMode.demo, partner: true),
                child: const Text('听本句合手'),
              ),
              OutlinedButton(
                onPressed: () => _keys(false),
                child: const Text('单手键盘'),
              ),
              OutlinedButton(
                onPressed: () => _keys(true),
                child: const Text('双手键盘'),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        const Text('本句复盘', style: _title),
        Text(switch ((pass, timed.isEmpty)) {
          (null, true) => '麦克风还没有整句记录。可先逐音练，再开跟拍循环，选「本轮结束后看报告」。',
          (_, false) => _summary(timed),
          _ => '逐音练已整句识别，下一步可以试试跟拍循环。',
        }, style: _body),
        if (keys) const Text('麦克风只练单手，键盘练习可用下方自查记录。', style: _body),
        CheckboxListTile(
          value: _done(current),
          onChanged: (v) =>
              history.markReviewed(current.reviewKey(score.id), v == true),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('我能独立完成这句'),
          subtitle: const Text('能连续练两遍，衔接清楚，节拍稳定。'),
        ),
        if (next != null)
          FilledButton.tonalIcon(
            onPressed: () {
              _choose(next);
              final scroll = PrimaryScrollController.maybeOf(context);
              if (scroll != null && scroll.hasClients) scroll.jumpTo(0);
            },
            icon: const Icon(Icons.arrow_forward),
            label: Text('下一句 · ${next.bars}'),
          ),
        OutlinedButton(
          onPressed: () => _play(PracticeMode.tempoFollow, whole: true),
          child: Text(keys ? '单手全曲跟拍' : '全曲原速跟拍'),
        ),
        if (keys)
          OutlinedButton(
            onPressed: () {
              releaseAudio();
              playLessonOnKeys(context, lesson, both: true);
            },
            child: const Text('双手全曲合奏'),
          ),
      ]);
    },
  );

  Widget _buttonPairs(List<Widget> buttons) => Column(
    children: [
      for (int i = 0; i < buttons.length; i += 2)
        Row(
          children: [
            Expanded(child: buttons[i]),
            const SizedBox(width: 8),
            Expanded(child: buttons[i + 1]),
          ],
        ),
    ],
  );

  String _summary(List<PracticeRecord> timed) {
    final r = timed.first;
    final previous = timed.length > 1 ? timed.last : null;
    final weak = r.primaryWeakness;
    final speed = r.tempoBpm == null ? '' : ' · ${r.tempoBpm!.round()} BPM';
    final compare =
        previous != null &&
            previous.tempoBpm == r.tempoBpm &&
            previous.adaptive == r.adaptive &&
            r.tempoBpm != null
        ? '。上次同速达标 ${previous.accuracy}%'
        : '';
    final tip = !r.complete
        ? '先检查拾音，再逐音练完这句。'
        : (weak != null && weak.isNotEmpty)
        ? weak
        : r.accuracy >= 90
        ? '再稳定练一遍，尝试提高一档速度。'
        : '先放慢一档，回听难点再练。';
    return '最近跟拍$speed · 识别 ${r.recognizedNotes}/${r.totalNotes} 音 · 达标 ${r.accuracy}%$compare。\n$tip';
  }
}
