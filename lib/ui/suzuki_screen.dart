import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../core/score/phrase_plan.dart';
import '../core/score/practice_history_manager.dart';
import '../core/score/score_model.dart';
import '../core/score/study_books.dart';
import 'phrase_picker.dart';
import 'practice_screen.dart';

const _ink = Color(0xff173f37);
const _light = Color(0xffdceee3);
const _small = TextStyle(fontSize: 13, color: Color(0xff50685e), height: 1.45);
const _heading = TextStyle(
  fontWeight: FontWeight.bold,
  fontSize: 19,
  height: 1.4,
);
final _history = PracticeHistoryManager();

String _kind(MusicalScore score) {
  if (score.id.startsWith('import_')) return '我的谱';
  if (score.tags.contains('独立改编')) return '独立改编';
  if (score.tags.contains('自编练习')) return '技巧预备';
  if (score.id == 'twinkle_little_star' || score.id == 'french_folk_song') {
    return '主题练习';
  }
  return '技巧预备';
}

int _done(StudyBook b) =>
    b.pieces.where((p) => _history.reviewed(p.key)).length;

class SuzukiScreen extends StatefulWidget {
  const SuzukiScreen({super.key});
  @override
  State<SuzukiScreen> createState() => _SuzukiScreenState();
}

class _SuzukiScreenState extends State<SuzukiScreen> {
  late StudyBook book = studyFor(_history.lastStudy)?.book ?? studyBooks.first;
  final _search = TextEditingController();
  final _scroll = ScrollController();
  bool searching = false;

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _top() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _books() async {
    final selected = await showModalBottomSheet<StudyBook>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .72,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 20),
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text('选择册次', style: _heading),
              ),
              for (final b in studyBooks)
                ListTile(
                  selected: b == book,
                  selectedTileColor: _light,
                  leading: Text(
                    '第 ${b.number} 册',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  title: Text(b.theme),
                  trailing: Text(
                    '${_done(b)}/${b.pieces.length}',
                    style: _small,
                  ),
                  onTap: () => Navigator.pop(context, b),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    _top();
    setState(() {
      book = selected;
      searching = false;
      _search.clear();
    });
  }

  Future<void> _open(StudyPiece piece) async {
    FocusScope.of(context).unfocus();
    _history.selectStudy(piece.key);
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => _StudyPage(piece)),
    );
    if (!mounted) return;
    final last = studyFor(_history.lastStudy);
    if (!searching && last != null && book != last.book) {
      _top();
      setState(() => book = last.book);
    }
  }

  void _info() => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('怎样使用伴学'),
      scrollable: true,
      content: const Text(
        '按 Alfred Music 大提琴第 1–10 册的曲目查找。个别乐章单列，版本和序号可能与手边的书不同。\n\n第 1、2 册的内置谱可以点「分句练习」选一句。先听示范、跟唱，再逐音找准指位，最后跟节拍。技巧预备练的是相应动作，旋律可能不同。\n\n可关联自己有权使用的单声部乐谱，文件只保存在本机。复习勾选由你自己确认，和演奏成绩分开记录。\n\n这是独立的伴学工具，未收录出版社教材原页、专属编曲或配套录音。',
        style: TextStyle(height: 1.5),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('知道了')),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('铃木伴学'),
      actions: [
        IconButton(
          tooltip: searching ? '退出搜索' : '搜索十册',
          icon: Icon(searching ? Icons.close : Icons.search),
          onPressed: () {
            _top();
            setState(() {
              searching = !searching;
              _search.clear();
            });
          },
        ),
        IconButton(
          tooltip: '伴学说明',
          icon: const Icon(Icons.info_outline),
          onPressed: _info,
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListenableBuilder(
            listenable: _history.changeNotifier,
            builder: (context, _) {
              final query = _search.text.trim().toLowerCase();
              final entries = searching
                  ? studyBooks
                        .expand((b) => b.pieces)
                        .where(
                          (p) => [
                            p.title,
                            p.credit,
                            p.book.theme,
                            p.play,
                            p.listen,
                            for (final id in p.scores)
                              ...?_history.findScore(id)?.tags,
                            for (final id in p.scores)
                              _history.findScore(id)?.title ?? '',
                            _history.linkedScore(p.key)?.title ?? '',
                          ].any((s) => s.toLowerCase().contains(query)),
                        )
                        .toList()
                  : book.pieces;
              final last = studyFor(_history.lastStudy);
              final done = _done(book);
              return Column(
                children: [
                  if (searching)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                      child: TextField(
                        controller: _search,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        onChanged: (_) {
                          _top();
                          setState(() {});
                        },
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText: '曲名、作者或技巧',
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 0, 12, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '第 ${book.number} 册  /  10',
                              style: _heading,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _books,
                            icon: const Icon(
                              Icons.library_books_outlined,
                              size: 19,
                            ),
                            label: const Text('切换册次'),
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: ListView.builder(
                      controller: _scroll,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 26),
                      itemCount: entries.length + 1,
                      itemBuilder: (context, i) {
                        if (i == 0) {
                          if (searching) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: Text(
                                entries.isEmpty
                                    ? '没找到匹配曲目，试试「换弦」或「小步舞曲」'
                                    : '十册中找到 ${entries.length} 项',
                                style: _small,
                              ),
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(19),
                                decoration: BoxDecoration(
                                  color: _ink,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      book.theme,
                                      style: _heading.copyWith(
                                        color: Colors.white,
                                        fontSize: 22,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      book.introduction,
                                      style: const TextStyle(
                                        color: Color(0xffd7eee2),
                                        height: 1.5,
                                      ),
                                    ),
                                    const SizedBox(height: 15),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: LinearProgressIndicator(
                                            value: done / book.pieces.length,
                                            backgroundColor: const Color(
                                              0xff446a60,
                                            ),
                                            color: const Color(0xffffdfae),
                                            minHeight: 5,
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Text(
                                          '已复习 $done / ${book.pieces.length}',
                                          style: const TextStyle(
                                            color: Color(0xffffdfae),
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (last != null && last.book == book) ...[
                                      const SizedBox(height: 12),
                                      SizedBox(
                                        width: double.infinity,
                                        child: FilledButton.tonal(
                                          onPressed: () => _open(last),
                                          child: Text(
                                            '继续 · ${last.title}',
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 1,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.fromLTRB(4, 14, 4, 14),
                                child: Text(
                                  '按曲目找练习。内置谱为独立改编和技巧预备，可另关联自己的谱。',
                                  style: _small,
                                ),
                              ),
                            ],
                          );
                        }
                        final p = entries[i - 1];
                        final checked = _history.reviewed(p.key);
                        final chosen = _history.studyEdition(p.key);
                        final primary = p.scores.contains(chosen)
                            ? _history.findScore(chosen!)!
                            : _history.linkedScore(p.key) ??
                                  _history.findScore(p.scores.first)!;
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          margin: const EdgeInsets.only(bottom: 9),
                          child: InkWell(
                            onTap: () => _open(p),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 13,
                                vertical: 15,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 39,
                                    height: 42,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(11),
                                      color: checked ? _ink : _light,
                                    ),
                                    child: checked
                                        ? const Icon(
                                            Icons.done_rounded,
                                            color: Colors.white,
                                          )
                                        : FittedBox(
                                            child: Text(
                                              p.number.toString().padLeft(
                                                2,
                                                '0',
                                              ),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16,
                                              ),
                                            ),
                                          ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          p.title,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 17,
                                            height: 1.35,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${searching ? "第 ${p.volume} 册 · " : ""}${p.credit} · ${_kind(primary)}',
                                          style: _small,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right,
                                    color: Color(0xff638076),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _StudyPage extends StatefulWidget {
  final StudyPiece initial;
  const _StudyPage(this.initial);
  @override
  State<_StudyPage> createState() => _StudyPageState();
}

class _StudyPageState extends State<_StudyPage> {
  late StudyPiece piece = widget.initial;
  String? get _choice => _history.studyEdition(piece.key);
  bool _picking = false;

  Future<void> _chooseScore() async {
    if (_picking) return;
    final selected = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .72,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
            children: [
              const Text('关联自己的谱', style: _heading),
              const SizedBox(height: 6),
              const Text(
                '选择有权使用的单声部大提琴谱。支持 MusicXML 和 MuseScore，文件仅保存在本机。',
                style: _small,
              ),
              const SizedBox(height: 14),
              FilledButton.tonalIcon(
                onPressed: () => Navigator.pop(context, 'file'),
                icon: const Icon(Icons.upload_file),
                label: const Text('从文件导入'),
              ),
              if (_history.linkedScore(piece.key) != null)
                TextButton(
                  onPressed: () => Navigator.pop(context, 'unlink'),
                  child: const Text('取消关联，保留曲谱'),
                ),
              if (_history.importedScores.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Text('从我的导入中选择', style: _small),
                ),
                for (final s in _history.importedScores)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.title),
                    subtitle: Text(
                      '${s.measures.length} 小节 · ${s.keySignature}',
                    ),
                    trailing: const Icon(Icons.add_link),
                    onTap: () => Navigator.pop(context, s.id),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
    if (!mounted || selected == null) return;
    setState(() => _picking = true);
    try {
      String? id = selected == 'unlink' ? null : selected;
      if (selected == 'file') {
        final files = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['mscz', 'mscx', 'xml', 'mxl', 'musicxml'],
        );
        if (!mounted || files.isEmpty) return;
        final file = files.first;
        final score = await _history.importScore(
          await file.readAsBytes(),
          file.name,
        );
        if (!mounted) return;
        id = score.id;
      }
      _history.linkStudy(piece.key, id);
    } catch (error) {
      if (!mounted) return;
      final message = error is FormatException
          ? error.message
          : '无法读取或保存曲谱，请检查文件和存储空间。';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _advance(StudyPiece p) {
    _history.selectStudy(p.key);
    setState(() {
      piece = p;
    });
  }

  Future<void> _practice(
    MusicalScore score,
    PracticeMode mode,
    PracticePhrase? phrase,
  ) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PracticeScreen(
          initialScore: score,
          initialMode: mode,
          initialRangeStart: phrase?.start,
          initialRangeEnd: phrase?.end,
          initialIndex: phrase?.start ?? 0,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _selector(MusicalScore s, PhrasePlan plan, PracticePhrase? phrase) {
    void select(PracticePhrase? p) =>
        setState(() => _history.choosePhrase(s.id, p));
    final pass = phrase == null ? null : _history.completePass(s.id, phrase);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PhraseSelector(
          plan: plan,
          phrase: phrase,
          onSelect: select,
          onOpen: () async {
            final n = await pickPhrase(
              context,
              scoreId: s.id,
              plan: plan,
              selected: phrase?.number ?? 0,
            );
            if (mounted && n != null) {
              select(n == 0 ? null : plan.phrases[n - 1]);
            }
          },
        ),
        const SizedBox(height: 10),
        Text(
          phrase?.cue ?? s.teachingFocus,
          style: const TextStyle(height: 1.5),
        ),
        if (pass != null)
          Text(
            pass.waitForPitch ? '逐音练已通过' : '跟节拍已整句识别 · 音准 ${pass.accuracy}%',
            style: _small,
          ),
      ],
    );
  }

  Widget _instruction(String title, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Color(0xff855122),
          ),
        ),
        const SizedBox(height: 5),
        Text(text, style: const TextStyle(fontSize: 16, height: 1.55)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final b = piece.book;
    final next = piece.number < b.pieces.length
        ? b.pieces[piece.number]
        : b.number < studyBooks.length
        ? studyBooks[b.number].pieces.first
        : null;
    final choices = [
      if (_history.linkedScore(piece.key) case final MusicalScore linked)
        linked,
      for (final id in piece.scores) _history.findScore(id)!,
    ];
    final s =
        choices.where((sc) => sc.id == _choice).firstOrNull ?? choices.first;
    final checked = _history.reviewed(piece.key);
    final plan = PhrasePlan.forScore(s);
    final phrase = plan == null ? null : _history.selectedPhrase(s.id, plan);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '第 ${piece.volume} 册  ·  ${piece.number} / ${b.pieces.length}',
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              key: ValueKey(piece.key),
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 26),
              children: [
                Text(piece.title, style: _heading.copyWith(fontSize: 26)),
                const SizedBox(height: 5),
                Text('${piece.credit}   /   ${b.theme}', style: _small),
                const SizedBox(height: 18),
                if (plan == null) ...[
                  _instruction('先听一遍', piece.listen),
                  _instruction('拿起琴试试', piece.play),
                ],
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('练习谱   ·   ${_kind(s)}', style: _small),
                        const SizedBox(height: 8),
                        if (choices.length > 1)
                          for (final item in choices)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 7),
                              child: Material(
                                borderRadius: BorderRadius.circular(12),
                                clipBehavior: Clip.antiAlias,
                                color: item == s
                                    ? _light
                                    : const Color(0xfff6f7f3),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  title: Text(
                                    item.title,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  leading: Icon(
                                    item == s
                                        ? Icons.radio_button_checked
                                        : Icons.radio_button_off,
                                    size: 21,
                                  ),
                                  selected: item == s,
                                  onTap: () => setState(
                                    () => _history.chooseEdition(
                                      piece.key,
                                      item.id,
                                    ),
                                  ),
                                ),
                              ),
                            )
                        else
                          Text(s.title, style: _heading),
                        const SizedBox(height: 6),
                        Text(
                          '${s.measures.length} 小节   ·   ${s.keySignature}   ·   ${s.tempoBpm.round()} BPM',
                          style: _small,
                        ),
                        const SizedBox(height: 10),
                        if (plan != null)
                          _selector(s, plan, phrase)
                        else
                          Text(
                            s.teachingFocus,
                            style: const TextStyle(height: 1.5),
                          ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () =>
                              _practice(s, PracticeMode.demo, phrase),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('听示范'),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            for (final mode in [
                              PracticeMode.waitForPitch,
                              PracticeMode.tempoFollow,
                            ])
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  child: FilledButton.tonal(
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                      ),
                                    ),
                                    onPressed: () => _practice(s, mode, phrase),
                                    child: FittedBox(child: Text(mode.label)),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: _picking ? null : _chooseScore,
                          icon: const Icon(Icons.link),
                          label: Text(
                            _picking
                                ? '正在导入…'
                                : choices.first.id.startsWith('import_')
                                ? '管理关联谱'
                                : '关联自己的谱',
                          ),
                        ),
                        if (_history.storageWarning case final String message)
                          Text(message, style: _small),
                      ],
                    ),
                  ),
                ),
                if (plan != null) ...[
                  const SizedBox(height: 20),
                  _instruction('先听一遍', piece.listen),
                  _instruction('拿起琴试试', piece.play),
                ] else
                  const SizedBox(height: 10),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('已复习这首曲目'),
                  subtitle: const Text('手动记录，不计入演奏成绩', style: _small),
                  value: checked,
                  onChanged: (value) => setState(
                    () => _history.markReviewed(piece.key, value ?? false),
                  ),
                ),
                const SizedBox(height: 8),
                if (next != null)
                  OutlinedButton(
                    onPressed: _picking ? null : () => _advance(next),
                    child: Text(
                      '下一项 · ${next.title}',
                      textAlign: TextAlign.center,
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
