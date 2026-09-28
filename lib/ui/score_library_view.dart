import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../core/score/cello_curriculum.dart';
import '../core/score/musescore_parser.dart';
import '../core/score/sample_scores.dart';
import '../core/score/score_model.dart';
import 'practice_screen.dart';

class ScoreLibraryView extends StatefulWidget {
  const ScoreLibraryView({super.key});

  @override
  State<ScoreLibraryView> createState() => _ScoreLibraryViewState();
}

class _ScoreLibraryViewState extends State<ScoreLibraryView> {
  final List<MusicalScore> _customScores = [];
  bool _isImporting = false;
  String _selectedStage = '全部曲目';

  void _importMuseScoreFile() async {
    setState(() => _isImporting = true);

    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mscz', 'mscx', 'musicxml', 'xml', 'mxl'],
      );

      if (files.isNotEmpty) {
        final file = files.first;
        final bytes = await file.readAsBytes();

        final parsed = await MuseScoreParser.parseFromBytes(bytes, file.name);
        if (parsed != null && parsed.allNotes.isNotEmpty) {
          setState(() {
            _customScores.insert(0, parsed);
          });
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('成功导入乐谱：《${parsed.title}》 (${parsed.allNotes.length} 个音符)'),
                backgroundColor: Colors.green,
              ),
            );
            _openPracticeScreen(parsed);
          }
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('无法解析该乐谱文件，请确认是否为有效的 MuseScore / MusicXML 格式')),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('File pick error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('导入出错: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isImporting = false);
    }
  }

  void _openPracticeScreen(MusicalScore score) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PracticeScreen(initialScore: score),
      ),
    );
  }

  Color _getStageColor(String stageLevel) {
    if (stageLevel.contains('入门')) return const Color(0xFF2ECC71); // 绿
    if (stageLevel.contains('初级')) return const Color(0xFF3498DB); // 蓝
    if (stageLevel.contains('拓展')) return const Color(0xFF00CEC9); // 青
    if (stageLevel.contains('中级') || stageLevel.contains('跨越')) return const Color(0xFFE67E22); // 橙
    if (stageLevel.contains('换把') || stageLevel.contains('穿梭')) return const Color(0xFF9B59B6); // 紫
    if (stageLevel.contains('大师') || stageLevel.contains('名作')) return const Color(0xFFE74C3C); // 红
    return const Color(0xFF6C5CE7);
  }

  @override
  Widget build(BuildContext context) {
    final allScores = SampleScores.allCurriculumScores;
    final filteredScores = _selectedStage == '全部曲目'
        ? allScores
        : allScores.where((s) => s.stageLevel.contains(_selectedStage)).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('乐谱库与 MuseScore 导入', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Import Card Banner
          _buildImportBanner(),
          const SizedBox(height: 20),

          // 2. Custom Imported Scores section (if any)
          if (_customScores.isNotEmpty) ...[
            const Text(
              '我的导入曲目',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
            ),
            const SizedBox(height: 10),
            ..._customScores.map((s) => _buildScoreItem(s, isCustom: true)),
            const SizedBox(height: 20),
          ],

          // 3. Built-in Cello Master Repertoire Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '经典体系化练琴曲库',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
              ),
              Text(
                '共 ${filteredScores.length} 首',
                style: const TextStyle(fontSize: 12, color: Colors.grey, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Stage Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: CelloCurriculumManager.stageFilters.map((stage) {
                final isSelected = _selectedStage == stage;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(stage),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _selectedStage = stage),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),

          ...filteredScores.map((s) => _buildScoreItem(s, isCustom: false)),
        ],
      ),
    );
  }

  Widget _buildImportBanner() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF6C5CE7), Color(0xFFA29BFE)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6C5CE7).withAlpha(80),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.file_upload, color: Colors.white, size: 26),
              SizedBox(width: 8),
              Text(
                '导入外部乐谱文件',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '支持 MuseScore 官方工程 (.mscz / .mscx) 以及标准数字乐谱 (.musicxml / .mxl / .xml)。导入后可直接进行等音与跟练评测！',
            style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.3),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: _isImporting ? null : _importMuseScoreFile,
            icon: _isImporting
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.add, color: Color(0xFF6C5CE7)),
            label: Text(_isImporting ? '正在解析...' : '选择文件导入'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF6C5CE7),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreItem(MusicalScore score, {required bool isCustom}) {
    final stageColor = isCustom ? const Color(0xFF9B59B6) : _getStageColor(score.stageLevel);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: stageColor.withAlpha(25),
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text(
            '𝄢',
            style: TextStyle(
              fontSize: 28,
              color: stageColor,
            ),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                score.title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: stageColor.withAlpha(20),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                score.stageLevel,
                style: TextStyle(fontSize: 10, color: stageColor, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Text(
              '${score.composer} · ${score.measures.length} 小节 · ${score.totalNotesCount} 音符 · ${score.tempoBpm.toInt()} BPM',
              style: const TextStyle(fontSize: 11.5, color: Colors.grey),
            ),
            const SizedBox(height: 4),
            Text(
              score.teachingFocus,
              style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        trailing: FilledButton.tonal(
          onPressed: () => _openPracticeScreen(score),
          child: const Text('去练琴'),
        ),
      ),
    );
  }
}
