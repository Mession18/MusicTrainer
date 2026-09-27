import 'package:flutter/foundation.dart';

/// Single practice session record
class PracticeRecord {
  final String id;
  final String scoreId;
  final String scoreTitle;
  final DateTime timestamp;
  final int durationSeconds;
  final int totalNotes;
  final int inTuneNotes;
  final int accuracy;
  final String stageLevel;
  final String? primaryWeakness;

  const PracticeRecord({
    required this.id,
    required this.scoreId,
    required this.scoreTitle,
    required this.timestamp,
    required this.durationSeconds,
    required this.totalNotes,
    required this.inTuneNotes,
    required this.accuracy,
    required this.stageLevel,
    this.primaryWeakness,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'scoreId': scoreId,
        'scoreTitle': scoreTitle,
        'timestamp': timestamp.toIso8601String(),
        'durationSeconds': durationSeconds,
        'totalNotes': totalNotes,
        'inTuneNotes': inTuneNotes,
        'accuracy': accuracy,
        'stageLevel': stageLevel,
        'primaryWeakness': primaryWeakness,
      };

  factory PracticeRecord.fromJson(Map<String, dynamic> json) => PracticeRecord(
        id: json['id'] as String,
        scoreId: json['scoreId'] as String,
        scoreTitle: json['scoreTitle'] as String,
        timestamp: DateTime.parse(json['timestamp'] as String),
        durationSeconds: json['durationSeconds'] as int,
        totalNotes: json['totalNotes'] as int,
        inTuneNotes: json['inTuneNotes'] as int,
        accuracy: json['accuracy'] as int,
        stageLevel: json['stageLevel'] as String? ?? '初级进阶',
        primaryWeakness: json['primaryWeakness'] as String?,
      );
}

/// Achievement Badge Model
class CelloBadge {
  final String id;
  final String title;
  final String description;
  final String iconEmoji;
  final bool isUnlocked;
  final DateTime? unlockedAt;

  const CelloBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.iconEmoji,
    required this.isUnlocked,
    this.unlockedAt,
  });
}

/// Central manager for recording practice history, computing streaks, and unlocking badges.
class PracticeHistoryManager {
  static final PracticeHistoryManager _instance = PracticeHistoryManager._internal();
  factory PracticeHistoryManager() => _instance;
  PracticeHistoryManager._internal() {
    _initDemoHistory();
  }

  final List<PracticeRecord> _records = [];
  List<PracticeRecord> get records => List.unmodifiable(_records);

  final ValueNotifier<int> changeNotifier = ValueNotifier<int>(0);

  void _initDemoHistory() {
    // Provide realistic initial data so history view is immediately inspiring
    final now = DateTime.now();
    _records.addAll([
      PracticeRecord(
        id: 'rec_1',
        scoreId: 'c_major_scale_2oct',
        scoreTitle: 'C 大调两八度基础音阶',
        timestamp: now.subtract(const Duration(days: 2, hours: 3)),
        durationSeconds: 320,
        totalNotes: 28,
        inTuneNotes: 24,
        accuracy: 86,
        stageLevel: '入门启蒙',
        primaryWeakness: '小指(4指)偏低',
      ),
      PracticeRecord(
        id: 'rec_2',
        scoreId: 'twinkle_little_star',
        scoreTitle: '小星星变奏主题 (大提琴入门)',
        timestamp: now.subtract(const Duration(days: 1, hours: 2)),
        durationSeconds: 260,
        totalNotes: 42,
        inTuneNotes: 38,
        accuracy: 90,
        stageLevel: '入门启蒙',
      ),
      PracticeRecord(
        id: 'rec_3',
        scoreId: 'dotzauer_etude_1',
        scoreTitle: '多曹尔：练习曲 No. 1 (Op. 120)',
        timestamp: now.subtract(const Duration(hours: 4)),
        durationSeconds: 410,
        totalNotes: 16,
        inTuneNotes: 13,
        accuracy: 81,
        stageLevel: '初级进阶',
        primaryWeakness: '换弦大臂迟滞',
      ),
    ]);
  }

  void addRecord(PracticeRecord record) {
    _records.insert(0, record);
    changeNotifier.value++;
  }

  int get totalPracticeSeconds =>
      _records.fold(0, (acc, r) => acc + r.durationSeconds);

  int get totalNotesPracticed =>
      _records.fold(0, (acc, r) => acc + r.totalNotes);

  int get averageAccuracy {
    if (_records.isEmpty) return 0;
    final sum = _records.fold(0, (acc, r) => acc + r.accuracy);
    return (sum / _records.length).round();
  }

  int get currentStreakDays {
    if (_records.isEmpty) return 0;
    // Compute consecutive days practiced
    final days = _records
        .map((r) => DateTime(r.timestamp.year, r.timestamp.month, r.timestamp.day))
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a));

    if (days.isEmpty) return 0;
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);

    if (days.first.difference(todayDate).inDays.abs() > 1) {
      return 0; // Streak broken
    }

    int streak = 1;
    for (int i = 0; i < days.length - 1; i++) {
      if (days[i].difference(days[i + 1]).inDays == 1) {
        streak++;
      } else {
        break;
      }
    }
    return streak;
  }

  List<CelloBadge> get allBadges {
    final totalSec = totalPracticeSeconds;
    final avgAcc = averageAccuracy;
    final hasBach = _records.any((r) => r.scoreId.contains('bach'));
    final hasMastery = _records.any((r) => r.accuracy >= 90);

    return [
      CelloBadge(
        id: 'badge_first_note',
        title: '提琴初啼',
        description: '完成首次智能乐谱跟练',
        iconEmoji: '🎻',
        isUnlocked: _records.isNotEmpty,
      ),
      CelloBadge(
        id: 'badge_mastery_90',
        title: '百步穿杨',
        description: '单曲音准准确率达到 90% 以上',
        iconEmoji: '🎯',
        isUnlocked: hasMastery,
      ),
      CelloBadge(
        id: 'badge_streak_3',
        title: '持之以恒',
        description: '连续练习达到 2 天以上',
        iconEmoji: '🔥',
        isUnlocked: currentStreakDays >= 2,
      ),
      CelloBadge(
        id: 'badge_bach_challenger',
        title: '巴赫探索者',
        description: '挑战并完成巴赫无伴奏组曲曲目',
        iconEmoji: '👑',
        isUnlocked: hasBach,
      ),
      CelloBadge(
        id: 'badge_time_15min',
        title: '沉浸琴房',
        description: '累计练琴时长超过 15 分钟',
        iconEmoji: '⏳',
        isUnlocked: totalSec >= 900,
      ),
      CelloBadge(
        id: 'badge_solid_ear',
        title: '黄金音感',
        description: '历史综合平均音准达到 80% 以上',
        iconEmoji: '✨',
        isUnlocked: avgAcc >= 80,
      ),
    ];
  }
}
