import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../core/audio/score_wave.dart';
import '../core/audio/tone_audio_service.dart';
import '../core/score/import_part.dart';
import '../core/instruments/instrument.dart';
import '../core/score/piano_arrangement.dart';
import '../core/score/practice_history_manager.dart';
import '../core/score/score_import.dart';
import '../core/score/score_model.dart';
import 'sheet_music_painter.dart';

enum ScoreExample {
  forest('ForestTrain.mid', '林间列车', 'MIDI · 16 小节 · 选原轨练双手'),
  dawn('Dawn.musicxml', '晨风', '力度、连奏与跳音 · 12 小节'),
  dusk('Dusk.musicxml', '暮歌', '三拍子连弓与渐强渐弱 · 12 小节'),
  flow('Flow.musicxml', '流光', '变速与五、六、七连音 · 8 小节'),
  willow('Willow.musicxml', '柳岸', '三连音与钢琴伴奏 · 8 小节');

  const ScoreExample(this.file, this.title, this.caption);
  final String file, title, caption;
}

/// Both the music library and the study-book attachment flow go through this
/// preview. Android providers may assign MSCZ/MXL a generic binary MIME type.
Future<MusicalScore?> pickPracticeScore(
  BuildContext context, {
  bool link = false,
  ScoreExample? example,
  Instrument instrument = Instrument.cello,
  ValueChanged<bool>? onPiano,
}) async {
  final source = example == null
      ? await _pickFile(context, instrument)
      : await _example(example, instrument);
  if (!context.mounted || source == null) return null;
  final part = await Navigator.of(context).push<ImportPart>(
    MaterialPageRoute(
      builder: (_) => ImportScoreScreen(
        source: source,
        link: link,
        piano: example != null,
        onPiano: onPiano,
      ),
    ),
  );
  if (!context.mounted || part == null) return null;
  return PracticeHistoryManager.forInstrument(
    instrument,
  ).addImport(source, part);
}

Future<ScoreImport> _example(
  ScoreExample example,
  Instrument instrument,
) async {
  final asset = await rootBundle.load('examples/${example.file}');
  return ScoreImport.read(
    Uint8List.sublistView(asset),
    example.file,
    instrument: instrument,
  );
}

Future<ScoreImport?> _pickFile(
  BuildContext context,
  Instrument instrument,
) async {
  final mobile =
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
  final files = await FilePicker.pickFiles(
    type: mobile ? FileType.any : FileType.custom,
    allowedExtensions: mobile ? null : ScoreImport.extensions,
    dialogTitle: '选择 MuseScore、MusicXML 或 MIDI 文件',
  );
  if (files.isEmpty || !context.mounted) return null;
  final file = files.single;
  if (!ScoreImport.extensions.contains(file.extension?.toLowerCase())) {
    throw const FormatException(
      '请选择 .mscz、.mscx、.musicxml、.mxl、.xml、.mid 或 .midi 乐谱。',
    );
  }
  if ((await file.length() ?? 0) > ScoreImport.maxBytes) {
    throw const FormatException('文件超过 12 MB，请按乐章拆分再试。');
  }
  return ScoreImport.read(
    await file.readAsBytes(),
    file.name,
    instrument: instrument,
  );
}

class ImportScoreScreen extends StatefulWidget {
  final ScoreImport source;
  final bool link;
  final bool piano;
  final ValueChanged<bool>? onPiano;
  const ImportScoreScreen({
    super.key,
    required this.source,
    this.link = false,
    this.piano = false,
    this.onPiano,
  });
  @override
  State<ImportScoreScreen> createState() => _ImportScoreState();
}

class _ImportScoreState extends State<ImportScoreScreen> {
  final tones = ToneAudioService();
  late final AppLifecycleListener life;
  late final List<StreamSubscription<dynamic>> _listeners;
  late ImportPart part = _preferred();
  MusicalScore get score => part.score!;
  late PianoArrangement parts = PianoArrangement(score);
  late bool piano = widget.piano && parts.keyboards.isNotEmpty;
  String _groupSummary() {
    final counts = <String, int>{};
    for (final n in score.allNotes) {
      if (n.tupletIndex == 0) {
        counts.update(n.tupletLabel, (v) => v + 1, ifAbsent: () => 1);
      }
    }
    return counts.entries.map((e) => '${e.value} 组${e.key}').join('、');
  }

  late String groups = _groupSummary();
  late List<(int, double)> segments = _segments();

  // Preview from the note containing the change. A mark inside a held
  // note should be audible without cutting off the attack.
  List<(int, double)> _segments() {
    final notes = score.allNotes;
    if (score.tempoChanges.isEmpty) return [];
    var at = _first;
    final result = [
      (at, score.timeline.bpmAt(notes[at].startBeat, score.tempoBpm)),
    ];
    for (final mark in score.tempoChanges) {
      if (mark.beat <= notes[_first].startBeat + 1e-7) continue;
      while (at + 1 < notes.length &&
          notes[at + 1].startBeat <= mark.beat + 1e-7) {
        at++;
      }
      if (mark.beat >= notes.last.startBeat + notes.last.durationBeats) break;
      if (result.last.$1 != at) result.add((at, mark.bpm));
    }
    return result;
  }

  void _previewFrom(int start) {
    _stop();
    setState(() {
      _first = index = start;
      _end = _previewEnd();
    });
    final staff = _staffKey.currentContext;
    if (staff != null) {
      unawaited(
        Scrollable.ensureVisible(
          staff,
          duration: const Duration(milliseconds: 220),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        ),
      );
    }
    unawaited(_listen());
  }

  late int index = _first;
  late int _first = score.allNotes.indexWhere((n) => !n.isRest);
  late int _end = _previewEnd();
  int _revision = 0;
  bool _playing = false;
  String? _warning;
  final scroll = ScrollController();
  final _staffKey = GlobalKey();

  ImportPart _preferred() {
    final available = widget.source.parts.where((p) => p.score != null);
    if (widget.piano) return available.first;
    return available
            .where(
              (p) => RegExp(switch (p.score!.instrument) {
                Instrument.cello => r'大提琴|cello|violoncelle',
                Instrument.violin => r'小提琴|violin(?!cel)',
                Instrument.viola => r'中提琴|viola',
                Instrument.piano => r'钢琴|piano|keyboard',
              }, caseSensitive: false).hasMatch(p.label),
            )
            .firstOrNull ??
        available.first;
  }

  @override
  void initState() {
    super.initState();
    life = AppLifecycleListener(onHide: _stop);
    _listeners = [
      tones.onScorePositionChanged.listen(_move),
      tones.onScorePlayerComplete.listen((_) => _stop()),
      tones.onPlaybackError.listen((msg) {
        if (_playing && mounted) {
          _warning = msg;
          _stop();
        }
      }),
    ];
  }

  @override
  void dispose() {
    life.dispose();
    scroll.dispose();
    for (final sub in _listeners) {
      sub.cancel();
    }
    _revision++;
    if (_playing) unawaited(tones.stop());
    super.dispose();
  }

  void _stop() {
    if (!mounted || !_playing) return;
    _revision++;
    setState(() {
      _playing = false;
      index = _first;
    });
    unawaited(tones.stop());
  }

  int _previewEnd() {
    final notes = score.allNotes, first = _first;
    final until = score.timeline.beatAfter(
      notes[first].startBeat,
      12,
      score.tempoBpm,
    );
    var last = first;
    while (last + 1 < notes.length &&
        notes[last + 1].startBeat + notes[last + 1].durationBeats <= until) {
      last++;
    }
    return last;
  }

  void _move(Duration time) {
    if (!mounted || !_playing) return;
    final notes = score.allNotes;
    final beat = scoreBeatAt(
      time,
      score.tempoBpm,
      0,
      loop: false,
      origin: notes[_first].startBeat,
      timeline: score.timeline,
    );
    var current = index;
    while (current < _end && notes[current + 1].startBeat <= beat) {
      current++;
    }
    if (current != index) setState(() => index = current);
  }

  Future<void> _listen() async {
    if (_playing) {
      _stop();
      return;
    }
    final token = ++_revision;
    setState(() {
      _playing = true;
      _warning = null;
    });
    final ok = await tones.playScore(
      score,
      tempoBpm: score.tempoBpm,
      startIndex: _first,
      endIndex: _end,
      expressive: true,
      piano: piano ? parts.notes(PianoStyle.original) : const [],
      pianoVolume: .7,
      volume: .82,
    );
    if (mounted && token == _revision && !ok) {
      _warning = tones.lastError ?? '试听中断，请重试。';
      _stop();
    }
  }

  Future<void> _choose() async {
    _stop();
    final result = await showModalBottomSheet<ImportPart>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .74,
          ),
          child: ListView.builder(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
            itemCount: widget.source.parts.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return const Padding(
                  padding: EdgeInsets.fromLTRB(10, 0, 10, 12),
                  child: Text(
                    '选择要练的旋律',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
                  ),
                );
              }
              final item = widget.source.parts[i - 1];
              final s = item.score;
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: part == item
                      ? const Color(0xffdceee3)
                      : const Color(0xfff6f7f3),
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    leading: Icon(
                      s == null
                          ? Icons.block
                          : part == item
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                    ),
                    title: Text(
                      item.label,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      s == null
                          ? item.error!
                          : '${s.totalNotesCount} 音 · ${s.measures.length} 小节 · ${s.tempoBpm.round()} BPM',
                    ),
                    enabled: s != null,
                    onTap: s == null
                        ? null
                        : () => Navigator.pop(context, item),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      part = result;
      parts = PianoArrangement(score);
      piano = false;
      groups = _groupSummary();
      _first = score.allNotes.indexWhere((n) => !n.isRest);
      segments = _segments();
      _end = _previewEnd();
      index = _first;
      _warning = null;
    });
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final choices = widget.source.parts.length;
    final existing =
        PracticeHistoryManager.forInstrument(
          score.instrument,
        ).findScore(widget.source.idFor(part)) !=
        null;
    final notes = score.allNotes;
    final first = notes[_first];
    final meter = score.measures.first;
    final ink = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: AppBar(title: const Text('导入乐谱')),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                    children: [
                      Text(
                        '${score.tags.first}   /   ${widget.source.name}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xff536c61),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        score.title,
                        style: TextStyle(
                          color: ink,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${score.measures.length} 小节   ·   ${score.totalNotesCount} 音   ·   ${meter.timeSignatureNumerator}/${meter.timeSignatureDenominator}   ·   ${score.tempoBpm.round()} BPM',
                      ),
                      const SizedBox(height: 16),
                      Material(
                        borderRadius: BorderRadius.circular(15),
                        clipBehavior: Clip.antiAlias,
                        color: const Color(0xffdceee3),
                        child: ListTile(
                          title: Text(
                            part.label,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: ink,
                            ),
                          ),
                          subtitle: choices == 1
                              ? null
                              : Text('共 $choices 项 · 点击切换旋律'),
                          trailing: choices == 1
                              ? const Icon(Icons.check_circle_outline)
                              : const Icon(Icons.expand_more),
                          onTap: choices == 1 ? null : _choose,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Card(
                        key: _staffKey,
                        margin: EdgeInsets.zero,
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 6, 6, 0),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '第 ${notes[index].measureNumber} 小节',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  Flexible(
                                    child: TextButton.icon(
                                      onPressed: _listen,
                                      icon: Icon(
                                        _playing
                                            ? Icons.stop_rounded
                                            : Icons.play_arrow_rounded,
                                      ),
                                      label: Text(
                                        _playing
                                            ? '停止'
                                            : segments.isNotEmpty &&
                                                  _first != segments.first.$1
                                            ? '试听选段'
                                            : '试听开头',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(
                              height: 190,
                              child: SheetMusicWidget(
                                key: ValueKey(part.key),
                                score: score,
                                activeNoteIndex: index,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (segments.length > 1) ...[
                        const SizedBox(height: 14),
                        const Text(
                          '按原谱变速 · 点选起点试听',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          height: 58,
                          child: ListView.separated(
                            key: const ValueKey('tempo-preview'),
                            scrollDirection: Axis.horizontal,
                            itemCount: segments.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, i) {
                              final (start, bpm) = segments[i];
                              return ChoiceChip(
                                selected: _first == start,
                                showCheckmark: false,
                                label: Text(
                                  '第 ${notes[start].measureNumber} 小节 · ${bpm.round()} BPM',
                                ),
                                onSelected: (_) => _previewFrom(start),
                              );
                            },
                          ),
                        ),
                      ],
                      if (parts.keyboards.isNotEmpty)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('加入原谱钢琴'),
                          subtitle: Text(
                            widget.link ? '仅用于试听' : '试听与本次练习生效，建议戴耳机',
                          ),
                          value: piano,
                          onChanged: (on) {
                            _stop();
                            setState(() => piano = on);
                          },
                        ),
                      if (groups.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text('共 $groups。按括线上的数字均分这段时间，下一拍要落稳。'),
                        ),
                      const SizedBox(height: 14),
                      if (part.notice case final message?)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            message,
                            style: const TextStyle(
                              color: Color(0xff914414),
                              height: 1.5,
                            ),
                          ),
                        ),
                      if (score.instrument.isKeyboard &&
                          score.pianoSources.original != null)
                        const Text('导入后，可在「键盘与 MIDI 跟练」里选择原轨，按原音高练习同时发声的和弦。'),
                      if (score.instrument == Instrument.cello &&
                          notes.any(
                            (n) => !n.isRest && n.recommendedFingering == null,
                          ))
                        const Text('部分音符没有推荐指法，请按谱自行选择把位。'),
                      if (_warning case final warning?) Text(warning),
                      if (existing)
                        const Text('这份旋律已在「我的导入」，可以直接使用。')
                      else
                        Text(
                          '从第 ${first.measureNumber} 小节的 ${first.displayName} 开始试听。导入后可听示范、逐音练或跟节拍，文件仅保存在本机。',
                          style: const TextStyle(
                            height: 1.55,
                            color: Color(0xff475f55),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
                  child: FilledButton.icon(
                    onPressed: () {
                      _stop();
                      widget.onPiano?.call(piano);
                      Navigator.pop(context, part);
                    },
                    icon: Icon(
                      widget.link ? Icons.link : Icons.music_note_rounded,
                    ),
                    label: Text(
                      widget.link
                          ? (existing ? '关联这份谱' : '导入并关联')
                          : (existing ? '打开练习' : '导入并练习'),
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
}
