import 'package:flutter/material.dart';
import '../core/audio/tone_audio_service.dart';
import '../core/cello/bowing_techniques.dart';
import '../core/score/sample_scores.dart';
import 'practice_screen.dart';

class BowingScreen extends StatefulWidget {
  const BowingScreen({super.key});

  @override
  State<BowingScreen> createState() => _BowingScreenState();
}

class _BowingScreenState extends State<BowingScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late final AppLifecycleListener _lifecycle;
  final ToneAudioService _audioService = ToneAudioService();

  // Contact Zone State
  int _selectedZoneIndex = 2; // Default to Zone 3: Ordinario (0-indexed: 2)
  bool _isPlayingZoneTone = false;

  // Bow Segment State
  int _selectedSegmentIndex = 2; // Default to Middle (Metà Arco)

  // Technique Filter State
  String _selectedCategory = '全部';
  String? _currentlyPlayingTechId;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _lifecycle = AppLifecycleListener(onHide: _stopPreview);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _audioService.stop();
    _tabController.dispose();
    super.dispose();
  }

  void _stopPreview() {
    ++_request;
    _audioService.stop();
    if (mounted) {
      setState(() {
        _isPlayingZoneTone = false;
        _currentlyPlayingTechId = null;
      });
    }
  }

  Future<void> _finishPreview(int request, double duration) async {
    if (!mounted || request != _request) return;
    final error = _audioService.lastError;
    if (error == null) {
      await Future<void>.delayed(
        Duration(milliseconds: (duration * 1000).round()),
      );
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
    }
    if (mounted && request == _request) {
      setState(() {
        _isPlayingZoneTone = false;
        _currentlyPlayingTechId = null;
      });
    }
  }

  void _playContactZonePreview(BowingContactZone zone) async {
    final request = ++_request;
    setState(() {
      _currentlyPlayingTechId = null;
      _isPlayingZoneTone = true;
    });
    // Play D3 (146.83Hz) or A3 (220Hz) with the zone's specific harmonic brightness
    await _audioService.playCustomTone(
      frequency: 146.83,
      durationSeconds: 1.2,
      brightness: zone.harmonicBrightness,
      volume: 0.9,
    );
    await _finishPreview(request, 1.2);
  }

  void _playTechniqueDemo(BowingTechnique tech) async {
    if (_currentlyPlayingTechId == tech.id) {
      _stopPreview();
      return;
    }
    final request = ++_request;
    setState(() {
      _isPlayingZoneTone = false;
      _currentlyPlayingTechId = tech.id;
    });
    await _audioService.playBowingPhrase(tech);
    await _finishPreview(
      request,
      tech.phraseNotes.fold<double>(0, (sum, n) => sum + n.durationSeconds),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          '右手运弓工坊',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          labelColor: const Color(0xFF17614F),
          unselectedLabelColor: Colors.grey,
          indicatorColor: const Color(0xFF17614F),
          indicatorWeight: 3,
          tabs: const [
            Tab(icon: Icon(Icons.blur_linear, size: 20), text: '发音点与三要素'),
            Tab(icon: Icon(Icons.straighten, size: 20), text: '弓段力学标尺'),
            Tab(icon: Icon(Icons.auto_stories, size: 20), text: '八大经典弓法'),
            Tab(icon: Icon(Icons.healing, size: 20), text: '通病诊断与纠错'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPillarsAndZonesTab(),
          _buildBowSegmentsTab(),
          _buildTechniquesTab(),
          _buildFaultsTab(),
        ],
      ),
    );
  }

  // ==========================================
  // TAB 1: 物理三要素与发音接触点 (Pillars & Contact Zones)
  // ==========================================
  Widget _buildPillarsAndZonesTab() {
    final zones = CelloBowingPedagogy.contactZones;
    final activeZone = zones[_selectedZoneIndex];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Soul Quote Header
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF173F37), Color(0xFF246352)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(40),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.format_quote, color: Colors.amberAccent, size: 24),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '听一听不同发音点的音色',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8),
              Text(
                '弓速、重量和弓毛接触琴弦的位置都会改变音色。这里用大提琴实录单音模拟不同发音点的明暗变化。',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 5 Contact Zones Interactive Board
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                '五个发音区域',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              tooltip: '试听当前发音点音色',
              icon: Icon(
                _isPlayingZoneTone ? Icons.volume_up : Icons.volume_down,
                color: const Color(0xFF17614F),
              ),
              onPressed: () => _playContactZonePreview(activeZone),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          '选择区域试听，从靠近琴马到靠近指板依次比较。',
          style: TextStyle(fontSize: 14, color: Color(0xff52665d)),
        ),
        const SizedBox(height: 12),

        // Visual String/Bridge Simulator
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
          decoration: BoxDecoration(
            color: Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest.withAlpha(80),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.withAlpha(50)),
          ),
          child: Column(
            children: [
              // Bridge to Fingerboard Labels
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(Icons.rectangle, size: 14, color: Colors.brown),
                      SizedBox(width: 4),
                      Text(
                        '琴马',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  Expanded(child: Divider(indent: 12, endIndent: 12)),
                  Row(
                    children: [
                      Text(
                        '指板',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(Icons.line_weight, size: 14, color: Colors.black87),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 5 Zone Interactive Buttons Strip
              Row(
                children: List.generate(zones.length, (idx) {
                  final z = zones[idx];
                  final isSelected = idx == _selectedZoneIndex;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() => _selectedZoneIndex = idx);
                        _playContactZonePreview(z);
                      },
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF17614F)
                              : Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF17614F)
                                : Colors.grey.withAlpha(70),
                            width: isSelected ? 2 : 1,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: const Color(
                                      0xFF17614F,
                                    ).withAlpha(80),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                        ),
                        child: Column(
                          children: [
                            Text(
                              '${z.zoneNumber}区',
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : Colors.black87,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              idx == 0
                                  ? '靠琴马'
                                  : (idx == 2
                                        ? '黄金点'
                                        : (idx == 4 ? '靠指板' : '过渡')),
                              style: TextStyle(
                                color: isSelected
                                    ? Colors.white70
                                    : Colors.grey,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Active Zone Detail Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF17614F).withAlpha(60)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(20),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      activeZone.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Color(0xFF17614F),
                      ),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _playContactZonePreview(activeZone),
                    icon: const Icon(Icons.volume_up, size: 16),
                    label: const Text('播放音色'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF17614F),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      textStyle: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
              Text(
                '术语: ${activeZone.italianTerm}',
                style: const TextStyle(
                  fontStyle: FontStyle.italic,
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
              const Divider(height: 20),
              _buildDetailRow('音色特质', activeZone.timbreQuality),
              _buildDetailRow('适用力度', activeZone.dynamicLevel),
              _buildDetailRow('建议弓速', activeZone.recommendedSpeed),
              const SizedBox(height: 6),
              Text(
                activeZone.description,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // 3 Physical Pillars Cards
        const Text(
          '运弓发音三要素',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        ...CelloBowingPedagogy.pillars.map(
          (pillar) => _buildPillarCard(pillar),
        ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 70,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Colors.grey,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillarCard(BowingPillar pillar) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 2,
      child: ExpansionTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF17614F).withAlpha(20),
            shape: BoxShape.circle,
          ),
          child: Text(pillar.icon, style: const TextStyle(fontSize: 20)),
        ),
        title: Text(
          pillar.title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        subtitle: Text(
          pillar.summary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue.withAlpha(20),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.science, size: 18, color: Colors.blue),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '物理原理: ${pillar.physicsRule}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.blueGrey,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '大师实操贴士:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
          const SizedBox(height: 6),
          ...pillar.practicalTips.map(
            (tip) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '• ',
                    style: TextStyle(
                      color: Color(0xFF17614F),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      tip,
                      style: const TextStyle(fontSize: 12, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TAB 2: 弓段划分与力学规律 (Bow Segments & Leverage)
  // ==========================================
  Widget _buildBowSegmentsTab() {
    final segments = CelloBowingPedagogy.bowSegments;
    final activeSegment = segments[_selectedSegmentIndex];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Header
        const Text(
          '📏 琴弓四段力学法则',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        const Text(
          '弓杆全长约 71~73 厘米。由于右手支点位于弓根，从弓根到弓尖杠杆力矩急剧拉长。了解不同弓段的重量与弹性特性是精准发力的关键。',
          style: TextStyle(fontSize: 13, color: Colors.grey, height: 1.4),
        ),
        const SizedBox(height: 20),

        // Interactive Bow Stick Ruler Graphic
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest.withAlpha(70),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.withAlpha(60)),
          ),
          child: Column(
            children: [
              // Legend
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '弓根',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  Text(
                    '平衡点',
                    style: TextStyle(fontSize: 12, color: Color(0xff855122)),
                  ),
                  Text(
                    '中弓',
                    style: TextStyle(fontSize: 12, color: Color(0xff52665d)),
                  ),
                  Text(
                    '弓尖',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Visual Bow Stick Bar
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  height: 54,
                  child: Row(
                    children: List.generate(segments.length, (idx) {
                      final seg = segments[idx];
                      final isSelected = idx == _selectedSegmentIndex;
                      final flex = ((seg.endPercent - seg.startPercent) * 100)
                          .round();

                      return Expanded(
                        flex: flex,
                        child: GestureDetector(
                          onTap: () =>
                              setState(() => _selectedSegmentIndex = idx),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFF17614F)
                                  : (idx % 2 == 0
                                        ? const Color(0xFF4CA1AF)
                                        : const Color(0xFF173F37)),
                              border: Border.all(
                                color: isSelected
                                    ? Colors.white
                                    : Colors.transparent,
                                width: isSelected ? 2.5 : 0,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                seg.name.split(' ').first,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '点击上方弓段分区，切换力学解析与右臂运弓姿态',
                style: TextStyle(fontSize: 11, color: Colors.grey),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Segment Detail Box
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFF17614F).withAlpha(80),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(20),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF17614F).withAlpha(30),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      activeSegment.symbol,
                      style: const TextStyle(fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activeSegment.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          '${activeSegment.italianName} (${(activeSegment.startPercent * 100).toInt()}% ~ ${(activeSegment.endPercent * 100).toInt()}%)',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 24),

              // Physics
              const Text(
                '⚙️ 物理力矩特性:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 4),
              Text(
                activeSegment.physicsFeature,
                style: const TextStyle(fontSize: 12, height: 1.4),
              ),
              const SizedBox(height: 12),

              // Arm Mechanics
              const Text(
                '💪 右臂生理力学要求:',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Colors.deepOrange,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                activeSegment.armMechanics,
                style: const TextStyle(fontSize: 12, height: 1.4),
              ),
              const SizedBox(height: 14),

              // Techniques
              const Text(
                '🎯 常驻代表弓法:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: activeSegment.techniquesUsed.map((t) {
                  return Chip(
                    label: Text(t, style: const TextStyle(fontSize: 11)),
                    backgroundColor: const Color(0xFF17614F).withAlpha(20),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // TAB 3: 八大古典弓法大师班 (8 Classical Techniques)
  // ==========================================
  Widget _buildTechniquesTab() {
    final categories = ['全部', '基础发音', '换弦连弓', '跳音顿弓', '高级色彩'];
    final allTechs = CelloBowingPedagogy.techniques;
    final filteredTechs = _selectedCategory == '全部'
        ? allTechs
        : allTechs.where((t) => t.category == _selectedCategory).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          '试听乐句由大提琴实录单音拼接而成，模拟不同弓法的起音和连断。',
          style: TextStyle(color: Color(0xff496657), height: 1.5),
        ),
        const SizedBox(height: 10),
        // Category Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: categories.map((cat) {
              final isSelected = _selectedCategory == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(cat),
                  selected: isSelected,
                  selectedColor: const Color(0xFF17614F),
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : Colors.black87,
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),

        // List of Techniques
        ...filteredTechs.map((tech) => _buildTechniqueCard(tech)),
      ],
    );
  }

  Widget _buildTechniqueCard(BowingTechnique tech) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title & Symbol Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF17614F).withAlpha(25),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          tech.symbol,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Color(0xFF17614F),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tech.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              tech.italianName,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _playTechniqueDemo(tech),
                  icon: Icon(
                    _currentlyPlayingTechId == tech.id
                        ? Icons.volume_up
                        : Icons.play_arrow,
                    size: 16,
                  ),
                  label: Text(
                    _currentlyPlayingTechId == tech.id ? '示范播放中' : '小节试听',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _currentlyPlayingTechId == tech.id
                        ? const Color(0xFFE67E22)
                        : const Color(0xFF17614F),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Short summary
            Text(
              tech.shortDesc,
              style: const TextStyle(
                fontSize: 13,
                height: 1.35,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 10),

            // Masterpiece Excerpt Box
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF17614F).withAlpha(15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF17614F).withAlpha(45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.library_music,
                            size: 16,
                            color: Color(0xFF17614F),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              tech.excerptTitle,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: Color(0xFF17614F),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF17614F).withAlpha(30),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          tech.excerptWork,
                          style: const TextStyle(
                            fontSize: 10,
                            color: Color(0xFF17614F),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.withAlpha(50)),
                    ),
                    child: Text(
                      '旋律音符: ${tech.excerptNotesDisplay}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: Color(0xFF173F37),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tech.excerptDescription,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.black87,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Mechanics
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest.withAlpha(50),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '动作机理: ',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  Expanded(
                    child: Text(
                      tech.mechanics,
                      style: const TextStyle(fontSize: 12, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Practice Steps Expansion
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text(
                '查看科学练习指南与误区警示',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF17614F),
                ),
              ),
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '🎯 推荐练习步骤:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
                const SizedBox(height: 4),
                ...tech.practiceSteps.map(
                  (step) => Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '• ',
                          style: TextStyle(color: Color(0xFF17614F)),
                        ),
                        Expanded(
                          child: Text(
                            step,
                            style: const TextStyle(fontSize: 11, height: 1.3),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '⚠️ 常见误区防范:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.redAccent,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                ...tech.commonPitfalls.map(
                  (pitfall) => Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '✕ ',
                          style: TextStyle(color: Colors.redAccent),
                        ),
                        Expanded(
                          child: Text(
                            pitfall,
                            style: const TextStyle(fontSize: 11, height: 1.3),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TAB 4: 通病诊断与科学纠错 (Fault Diagnosis & Remedies)
  // ==========================================
  Widget _buildFaultsTab() {
    final faults = CelloBowingPedagogy.commonFaults;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF173F37), Color(0xFF246352)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.hearing, color: Colors.white, size: 22),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '运弓问题自查',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 6),
              Text(
                '如果音色粗糙、发虚或断断续续，可先对照下列现象，逐项尝试调整。',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        ...faults.map((fault) => _buildFaultCard(fault)),
        const SizedBox(height: 16),

        // Action card to jump to practical bowing etude
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF17614F).withAlpha(15),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF17614F).withAlpha(60)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.music_note, color: Color(0xFF17614F)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '把动作带入乐曲',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Color(0xFF17614F),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                '慢速练习，听换弦时声音是否连贯。软件只评估音高，运弓动作请自行检查。',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  _stopPreview();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PracticeScreen(
                        initialScore: SampleScores.dotzauerEtudeNo1,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.play_circle_filled, size: 18),
                label: const Text('练习《多曹尔练习曲》'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF17614F),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFaultCard(BowingFault fault) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 2,
      child: ExpansionTile(
        leading: const Icon(
          Icons.warning_amber_rounded,
          color: Colors.amber,
          size: 24,
        ),
        title: Text(
          fault.title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        subtitle: Text(
          fault.symptom,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          _buildFaultDetailRow('常见现象', fault.symptom, const Color(0xff924c1b)),
          const SizedBox(height: 8),
          _buildFaultDetailRow(
            '可能原因',
            fault.rootCause,
            const Color(0xff924c1b),
          ),
          const SizedBox(height: 8),
          _buildFaultDetailRow('自查方法', fault.diagnosticMethod, Colors.blueGrey),
          const SizedBox(height: 12),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '练习建议',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: Color(0xff17614f),
              ),
            ),
          ),
          const SizedBox(height: 4),
          ...fault.solutions.map(
            (sol) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '✓ ',
                    style: TextStyle(
                      color: Colors.green,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      sol,
                      style: const TextStyle(fontSize: 12, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFaultDetailRow(String label, String content, Color labelColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 12,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          content,
          style: const TextStyle(
            fontSize: 12,
            height: 1.35,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }
}
