import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../core/score/cello_curriculum.dart';
import '../core/score/practice_history_manager.dart';
import '../core/score/score_model.dart';
import 'practice_screen.dart';

class ScoreLibraryView extends StatefulWidget {
  const ScoreLibraryView({super.key});
  @override
  State<ScoreLibraryView> createState() => _ScoreLibraryViewState();
}

class _ScoreLibraryViewState extends State<ScoreLibraryView> {
  final _history = PracticeHistoryManager();
  final _search = TextEditingController();
  bool _isImporting = false;
  String _stage = '全部曲目';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    setState(() => _isImporting = true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mscz', 'mscx', 'musicxml', 'xml', 'mxl'],
      );
      if (!mounted || files.isEmpty) return;
      final file = files.first;
      final score = await _history.importScore(
        await file.readAsBytes(),
        file.name,
      );
      if (!mounted) return;
      _search.clear();
      _stage = '我的导入';
      _open(score);
    } catch (error) {
      if (!mounted) return;
      final detail = error is FormatException
          ? error.message
          : '无法读取或保存文件，请检查文件及存储空间。';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(detail)));
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  void _open(MusicalScore score) {
    FocusScope.of(context).unfocus();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PracticeScreen(initialScore: score),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _history.changeNotifier,
    builder: (context, _) {
      final query = _search.text.trim().toLowerCase();
      final filtered = [..._history.importedScores, ..._history.builtIns].where(
        (score) {
          if (_stage != '全部曲目' &&
              !score.stageLevel.contains(_stage) &&
              !score.tags.contains(_stage)) {
            return false;
          }
          return [
            score.title,
            score.composer,
            score.teachingFocus,
            score.keySignature,
            ...score.tags,
          ].any((value) => value.toLowerCase().contains(query));
        },
      ).toList();
      return Scaffold(
        appBar: AppBar(
          title: const Text('曲谱库'),
          actions: [
            TextButton.icon(
              onPressed: _isImporting ? null : _import,
              icon: const Icon(Icons.file_upload_outlined),
              label: Text(_isImporting ? '导入中…' : '导入'),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: ListView.builder(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: filtered.length + 1,
            itemBuilder: (context, index) {
              if (index != 0) return _item(filtered[index - 1]);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      hintText: '搜索曲名、作曲家或练习技巧',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: '清空搜索',
                              icon: const Icon(Icons.clear),
                              onPressed: () => setState(_search.clear),
                            ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final stage in [
                          '全部曲目',
                          '铃木伴学',
                          '自编练习',
                          '独立改编',
                          '我的导入',
                          ...CelloCurriculumManager.stageFilters.skip(1),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(stage),
                              selected: _stage == stage,
                              onSelected: (_) => setState(() => _stage = stage),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_history.storageWarning case final String warning)
                    Text(
                      warning,
                      style: const TextStyle(color: Color(0xff924c1b)),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      '$_stage  ·  ${filtered.length} 首',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (filtered.isEmpty) ...[
                    const SizedBox(height: 30),
                    const Icon(
                      Icons.library_music_outlined,
                      size: 42,
                      color: Color(0xff486858),
                    ),
                    const SizedBox(height: 12),
                    if (_stage == '我的导入' &&
                        _history.importedScores.isEmpty) ...[
                      const Text(
                        '可导入 MuseScore 或 MusicXML 乐谱',
                        textAlign: TextAlign.center,
                      ),
                      const Text(
                        'MSCZ · MSCX · MusicXML · MXL · XML',
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: _isImporting ? null : _import,
                        child: const Text('选择乐谱文件'),
                      ),
                    ] else ...[
                      const Text('没有找到匹配的乐谱', textAlign: TextAlign.center),
                      TextButton(
                        onPressed: () => setState(() {
                          _stage = '全部曲目';
                          _search.clear();
                        }),
                        child: const Text('查看全部曲目'),
                      ),
                    ],
                  ],
                ],
              );
            },
          ),
        ),
      );
    },
  );

  Widget _item(MusicalScore s) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    color: Colors.white,
    elevation: 0,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => _open(s),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${s.stageLevel}   ·   ${s.measures.length} 小节   ·   ${s.tempoBpm.round()} BPM',
                    style: const TextStyle(
                      color: Color(0xff476758),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.title,
                    style: const TextStyle(
                      color: Color(0xff173f37),
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.composer == 'Unknown' ? s.teachingFocus : s.composer,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            const Icon(
              Icons.play_circle_outline,
              color: Color(0xff173f37),
              size: 30,
            ),
          ],
        ),
      ),
    ),
  );
}
