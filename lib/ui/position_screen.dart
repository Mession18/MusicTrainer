import 'dart:async';
import 'package:flutter/material.dart';
import '../core/audio/audio_recorder_service.dart';
import '../core/audio/note_converter.dart';
import '../core/audio/tone_audio_service.dart';
import '../core/cello/position_exercises.dart';
import 'fingerboard_widget.dart';

class PositionScreen extends StatefulWidget {
  const PositionScreen({super.key});

  @override
  State<PositionScreen> createState() => _PositionScreenState();
}

class _PositionScreenState extends State<PositionScreen> {
  final AudioRecorderService _audioService = AudioRecorderService();
  StreamSubscription<NoteInfo?>? _pitchSub;

  int _selectedGroupIndex = 0;
  int _activeItemIndex = 0;
  NoteInfo? _detectedNote;
  int _inTuneConsecutiveFrames = 0;

  PositionExerciseGroup get _currentGroup =>
      CelloPositionExercises.allGroups[_selectedGroupIndex];
  PositionExerciseItem get _currentItem =>
      _currentGroup.items[_activeItemIndex];

  @override
  void initState() {
    super.initState();
    _startListening();
  }

  void _startListening() async {
    final ok = await _audioService.start();
    if (mounted && ok) {
      _pitchSub = _audioService.pitchStream.listen(_onPitch);
    }
  }

  void _onPitch(NoteInfo? note) {
    if (!mounted) return;
    setState(() => _detectedNote = note);

    if (note == null || note.frequency < 50) return;

    final targetFreq = NoteConverter.midiToFrequency(_currentItem.midi);
    final cents = NoteConverter.calculateCents(note.frequency, targetFreq);

    if (cents.abs() <= 10) {
      _inTuneConsecutiveFrames++;
      if (_inTuneConsecutiveFrames >= 3) {
        _inTuneConsecutiveFrames = 0;
        // Congratulate & advance
        if (_activeItemIndex + 1 < _currentGroup.items.length) {
          setState(() {
            _activeItemIndex++;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✓ ${_currentItem.title} 音准达标！进入下一音'),
              duration: const Duration(milliseconds: 1200),
              backgroundColor: Colors.green,
            ),
          );
        } else {
          _showGroupCompleteDialog();
        }
      }
    } else {
      _inTuneConsecutiveFrames = 0;
    }
  }

  void _showGroupCompleteDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.emoji_events, color: Colors.amber, size: 28),
            SizedBox(width: 8),
            Text('把位练习通关！'),
          ],
        ),
        content: Text('太棒了！您已完整完成了【${_currentGroup.name}】的全部把位音准练习。'),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _activeItemIndex = 0;
              });
            },
            child: const Text('重练本组'),
          ),
          if (_selectedGroupIndex + 1 < CelloPositionExercises.allGroups.length)
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                setState(() {
                  _selectedGroupIndex++;
                  _activeItemIndex = 0;
                });
              },
              child: const Text('进入下一把位'),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _pitchSub?.cancel();
    _audioService.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = _currentItem;
    final targetFreq = NoteConverter.midiToFrequency(item.midi);
    final cents = _detectedNote != null
        ? NoteConverter.calculateCents(_detectedNote!.frequency, targetFreq)
        : 0.0;

    Color badgeColor = Colors.grey;
    String statusText = '等待拉琴...';
    String guideText = '请拉响琴弦';
    if (_detectedNote != null && _detectedNote!.frequency > 50) {
      if (cents.abs() <= 10) {
        badgeColor = const Color(0xFF2ECC71);
        statusText = '✓ 音准完美！';
        guideText = '保持稳定';
      } else if (cents > 10) {
        badgeColor = const Color(0xFFE67E22);
        statusText = '↑ 偏高 +${cents.toInt()}音分';
        guideText = '指尖向琴枕微调';
      } else {
        badgeColor = const Color(0xFF3498DB);
        statusText = '↓ 偏低 ${cents.toInt()}音分';
        guideText = '指尖向琴身延伸';
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('大提琴把位专项训练', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: Column(
        children: [
          // 1. Group Selector Tabs
          SizedBox(
            height: 50,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: CelloPositionExercises.allGroups.length,
              itemBuilder: (context, idx) {
                final group = CelloPositionExercises.allGroups[idx];
                final isSelected = idx == _selectedGroupIndex;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(group.chipLabel),
                    selected: isSelected,
                    onSelected: (_) {
                      setState(() {
                        _selectedGroupIndex = idx;
                        _activeItemIndex = 0;
                        _inTuneConsecutiveFrames = 0;
                      });
                    },
                  ),
                );
              },
            ),
          ),

          // 2. Current Position Overview Card
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            color: const Color(0xFFF0F4F8),
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _currentGroup.name,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                      ),
                      Text(
                        '进度: ${_activeItemIndex + 1}/${_currentGroup.items.length}',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blueGrey),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(_currentGroup.description, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                ],
              ),
            ),
          ),

          // 3. Target Note & Cents Feedback Banner
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: badgeColor.withAlpha(25),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: badgeColor, width: 1.5),
            ),
            child: Row(
              children: [
                // Big Note Name Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2C3E50),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    item.noteName,
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                // Speaker audition button
                IconButton(
                  icon: const Icon(Icons.volume_up, size: 20, color: Color(0xFF2C3E50)),
                  tooltip: '试听目标音',
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  constraints: const BoxConstraints(),
                  onPressed: () {
                    ToneAudioService().playMidiNote(item.midi, durationSeconds: 0.8);
                  },
                ),
                const SizedBox(width: 6),
                // Fingering & Position Tip
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${item.string.name} · ${item.position.shortName} · ${item.finger.label}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.tip,
                        style: const TextStyle(fontSize: 11, color: Colors.black87),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      statusText,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: badgeColor),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      guideText,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: badgeColor == Colors.grey ? Colors.grey.shade600 : badgeColor.withAlpha(220),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 4. Interactive Cello Fingerboard (Showing where to press finger)
          Expanded(
            child: CelloFingerboardWidget(
              targetMidi: item.midi,
              currentDetectedNote: _detectedNote,
              activePosition: item.position,
            ),
          ),

          // 5. Item Steps Navigator
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                OutlinedButton.icon(
                  onPressed: _activeItemIndex > 0
                      ? () => setState(() => _activeItemIndex--)
                      : null,
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('上一个音'),
                ),
                OutlinedButton.icon(
                  onPressed: _activeItemIndex + 1 < _currentGroup.items.length
                      ? () => setState(() => _activeItemIndex++)
                      : null,
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('下一个音'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
