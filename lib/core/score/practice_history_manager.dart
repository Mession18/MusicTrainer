import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../instruments/instrument.dart';
import '../instruments/lessons.dart';
import '../instruments/string_scales.dart';
import 'score_import.dart';
import 'import_part.dart';
import 'companion_scores.dart';
import 'phrase_plan.dart';
import 'repertoire_scores.dart';
import 'triplet_editions.dart';
import 'study_scores.dart';
import 'sample_scores.dart';
import 'score_model.dart';
import 'practice_diagnostic_engine.dart';
import '../audio/note_converter.dart';

part 'note_review.dart';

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
  final int? rhythmScore, stabilityScore, gapCount;
  final bool waitForPitch;
  final bool adaptive;
  final int recognizedNotes;
  bool get complete => totalNotes > 0 && recognizedNotes == totalNotes;
  final String stageLevel;
  final String? primaryWeakness;
  final int? reviewStart, reviewEnd;
  // The performed range is independent of the report's suggested drill.
  final int? rangeStart, rangeEnd;
  final bool rangeFinished;
  final double? tempoBpm;
  final NoteReviewSummary? noteReview;

  bool get _valid =>
      recognizedNotes > 0 &&
      recognizedNotes <= totalNotes &&
      inTuneNotes >= 0 &&
      inTuneNotes <= recognizedNotes &&
      durationSeconds >= 0 &&
      accuracy >= 0 &&
      accuracy <= 100;

  /// A recorded range may belong to an older edition. Its number of
  /// sounding notes must still agree with the score before awarding credit.
  bool covers(MusicalScore score, int start, int end) {
    final from = rangeStart, to = rangeEnd;
    if (scoreId != score.id ||
        !complete ||
        !rangeFinished ||
        !_valid ||
        from == null ||
        to == null ||
        from < 0 ||
        from > start ||
        start > end ||
        to < end ||
        to >= score.allNotes.length) {
      return false;
    }
    return score.allNotes
            .getRange(from, to + 1)
            .where((n) => !n.isRest)
            .length ==
        totalNotes;
  }

  const PracticeRecord({
    required this.id,
    required this.scoreId,
    required this.scoreTitle,
    required this.timestamp,
    required this.durationSeconds,
    required this.totalNotes,
    required this.inTuneNotes,
    required this.accuracy,
    this.rhythmScore,
    this.stabilityScore,
    this.gapCount,
    this.waitForPitch = false,
    this.adaptive = false,
    required this.stageLevel,
    this.primaryWeakness,
    this.reviewStart,
    this.reviewEnd,
    this.rangeStart,
    this.rangeEnd,
    this.rangeFinished = true,
    this.tempoBpm,
    this.noteReview,
    int? recognizedNotes,
  }) : recognizedNotes = recognizedNotes ?? totalNotes;

  Map<String, dynamic> toJson() => {
    'id': id,
    'scoreId': scoreId,
    'scoreTitle': scoreTitle,
    'timestamp': timestamp.toIso8601String(),
    'durationSeconds': durationSeconds,
    'totalNotes': totalNotes,
    'recognizedNotes': recognizedNotes,
    'inTuneNotes': inTuneNotes,
    'accuracy': accuracy,
    'rhythmScore': rhythmScore,
    'stabilityScore': stabilityScore,
    'gapCount': gapCount,
    'waitForPitch': waitForPitch,
    'adaptive': adaptive,
    'stageLevel': stageLevel,
    'primaryWeakness': primaryWeakness,
    'reviewStart': reviewStart,
    'reviewEnd': reviewEnd,
    'rangeStart': rangeStart,
    'rangeEnd': rangeEnd,
    'rangeFinished': rangeFinished,
    'tempoBpm': tempoBpm,
    if (noteReview != null) 'noteReview': noteReview!.toJson(),
  };

  factory PracticeRecord.fromJson(Map<String, dynamic> json) => PracticeRecord(
    id: json['id'] as String,
    scoreId: json['scoreId'] as String,
    scoreTitle: json['scoreTitle'] as String,
    timestamp: DateTime.parse(json['timestamp'] as String),
    durationSeconds: json['durationSeconds'] as int,
    totalNotes: json['totalNotes'] as int,
    recognizedNotes: json['recognizedNotes'] as int?,
    inTuneNotes: json['inTuneNotes'] as int,
    accuracy: json['accuracy'] as int,
    rhythmScore: json['rhythmScore'] as int?,
    stabilityScore: json['stabilityScore'] as int?,
    gapCount: json['gapCount'] as int?,
    waitForPitch: json['waitForPitch'] as bool? ?? false,
    adaptive: json['adaptive'] as bool? ?? false,
    stageLevel: json['stageLevel'] as String? ?? '初级进阶',
    primaryWeakness: json['primaryWeakness'] as String?,
    reviewStart: json['reviewStart'] as int?,
    reviewEnd: json['reviewEnd'] as int?,
    rangeStart: json['rangeStart'] as int?,
    rangeEnd: json['rangeEnd'] as int?,
    rangeFinished:
        json['recognizedNotes'] != null && json['rangeFinished'] == true,
    tempoBpm: (json['tempoBpm'] as num?)?.toDouble(),
    noteReview: NoteReviewSummary._read(json['noteReview']),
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
  static final PracticeHistoryManager _instance =
      PracticeHistoryManager._internal();
  final Instrument instrument;
  PracticeHistoryManager._internal() : instrument = Instrument.cello;
  static final _other = <Instrument, PracticeHistoryManager>{};
  static PracticeHistoryManager forInstrument(Instrument kind) =>
      kind == Instrument.cello
      ? _instance
      : (_other[kind] ??= PracticeHistoryManager._scoped(kind));
  PracticeHistoryManager._scoped(this.instrument);
  late final lessons = studioLessons(instrument);
  StudioLesson? lessonFor(String id) =>
      lessons.where((l) => l.score.id == id).firstOrNull;
  factory PracticeHistoryManager() => _instance;

  @visibleForTesting
  PracticeHistoryManager.inDirectory(
    this._directory, {
    this.instrument = Instrument.cello,
  });

  Directory? _directory;
  Future<void>? _loading;
  Future<void> _saving = Future.value();
  final List<PracticeRecord> _records = [];
  final Map<String, MusicalScore> _imports = {};
  final ValueNotifier<int> changeNotifier = ValueNotifier<int>(0);
  String? storageWarning;
  List<PracticeRecord> get records => List.unmodifiable(_records);
  int _reviewVersion = -1;
  late NoteReviewBook _noteReviews;
  NoteReviewBook get noteReviews {
    if (_reviewVersion != changeNotifier.value) {
      _noteReviews = NoteReviewBook.generate(_records, findScore);
      _reviewVersion = changeNotifier.value;
    }
    return _noteReviews;
  }

  List<MusicalScore> get importedScores => List.unmodifiable(_imports.values);
  Future<void> get pendingWrites => _saving;

  late final _builtIns = {
    for (final s in [
      if (instrument != Instrument.cello)
        ...lessons.map((l) => l.score)
      else ...[
        ...SampleScores.allCurriculumScores,
        ...CompanionScores.all,
        ...StudyScores.all,
        ...RepertoireScores.all,
      ],
    ])
      s.id: s,
  };
  Iterable<MusicalScore> get builtIns => _builtIns.values;
  late final _tripletEditions = {
    for (final edition in TripletEdition.values)
      if (_builtIns[edition.baseId] case final MusicalScore base)
        edition.id: edition.build(base),
  };
  late final _scales = {
    for (final scale in stringScales(instrument)) scale.score.id: scale.score,
  };
  Iterable<MusicalScore> get scales => _scales.values;
  MusicalScore? findScore(String id) =>
      _imports[id] ?? _builtIns[id] ?? _tripletEditions[id] ?? _scales[id];

  // Associate each study with a local, content-addressed score. Several
  // studies may use the same drill, so their checklists are keyed separately.
  final _links = <String, String>{};
  final _reviews = <String>{};
  final _phrases = <String, int>{};
  final _editions = <String, String>{};

  String? studyEdition(String key) => _editions[key];
  void chooseEdition(String key, String id) {
    if (_editions[key] == id) return;
    _editions[key] = id;
    _saveStudies();
  }

  PracticePhrase? selectedPhrase(String scoreId, PhrasePlan plan) =>
      plan.phrases.where((p) => p.start == _phrases[scoreId]).firstOrNull;

  void choosePhrase(String scoreId, PracticePhrase? phrase) {
    if (_phrases[scoreId] == phrase?.start) return;
    if (phrase == null) {
      _phrases.remove(scoreId);
    } else {
      _phrases[scoreId] = phrase.start;
    }
    _saveStudies();
  }

  // This describes coverage, not accuracy. A demo, partial pass or a
  // suggested review range from an old report cannot tick off a phrase.
  PracticeRecord? completePass(String scoreId, PracticePhrase phrase) {
    final score = findScore(scoreId);
    if (score == null) return null;
    return _records
        .where(
          (r) =>
              r.rangeStart == phrase.start &&
              r.rangeEnd == phrase.end &&
              r.covers(score, phrase.start, phrase.end),
        )
        .firstOrNull;
  }

  String? lastStudy;
  MusicalScore? linkedScore(String key) => _imports[_links[key]];
  bool reviewed(String key) => _reviews.contains(key);

  void selectStudy(String key) {
    if (lastStudy == key) return;
    lastStudy = key;
    _saveStudies();
  }

  void linkStudy(String key, String? scoreId) {
    if (scoreId == null) {
      final removed = _links.remove(key);
      if (_editions[key] == removed) _editions.remove(key);
    } else {
      if (!_imports.containsKey(scoreId)) throw ArgumentError('请选择已导入的乐谱');
      _links[key] = scoreId;
      _editions[key] = scoreId;
    }
    _saveStudies();
  }

  void markReviewed(String key, bool value) {
    if (value) {
      _reviews.add(key);
    } else {
      _reviews.remove(key);
    }
    _saveStudies();
  }

  void _saveStudies() {
    changeNotifier.value++;
    if (_directory == null) return;
    _saving = _saving.then((_) async {
      try {
        await _write('studies.json', {
          'links': _links,
          'done': _reviews.toList(),
          'last': lastStudy,
          'phrases': _phrases,
          'editions': _editions,
        });
      } on Object {
        storageWarning = '伴学进度暂未写入，请检查可用空间。';
        changeNotifier.value++;
      }
    });
  }

  Future<void> initialize() => _loading ??= _load();

  File _file(String name) => File('${_directory!.path}/$name');

  Future<void> _load() async {
    if (kIsWeb) {
      storageWarning = '网页版仅在本次打开期间保留练习和乐谱。';
      return;
    }
    try {
      _directory ??= Directory(
        '${(await getApplicationSupportDirectory()).path}/${instrument.profile}',
      );
      await _directory!.create(recursive: true);
      final studies = _file('studies.json');
      if (await studies.exists()) {
        try {
          final data = jsonDecode(await studies.readAsString()) as Map;
          final links = Map<String, String>.from(data['links'] as Map);
          final done = List<String>.from(data['done'] as List);
          lastStudy = data['last'] as String?;
          _links.addAll(links);
          _reviews.addAll(done);
          if (data['phrases'] case final Map map) {
            for (final entry in map.entries) {
              if (entry.key is String && entry.value is int) {
                _phrases[entry.key] = entry.value;
              }
            }
          }
          if (data['editions'] case final Map map) {
            for (final entry in map.entries) {
              if (entry.key is String && entry.value is String) {
                _editions[entry.key] = entry.value;
              }
            }
          }
        } on Object {
          await studies.rename(
            _file('studies-${DateTime.now().microsecondsSinceEpoch}.bak').path,
          );
          storageWarning = '伴学进度文件无法读取，原档已备份，请重新关联乐谱。';
        }
      }
      final history = _file('history.json');
      if (await history.exists()) {
        var damaged = false;
        try {
          final items = jsonDecode(await history.readAsString()) as List;
          for (final item in items) {
            try {
              final record = PracticeRecord.fromJson(
                item as Map<String, dynamic>,
              );
              if (record._valid) {
                _records.add(record);
              } else {
                damaged = true;
              }
            } on Object {
              damaged = true;
            }
          }
        } on Object {
          damaged = true;
        }
        if (damaged) {
          // A broken entry must not hide the older rows below it. Keep the
          // original intact until both backup and atomic replacement succeed.
          await history.copy(
            _file('history-${DateTime.now().microsecondsSinceEpoch}.bak').path,
          );
          await _write('history.json', _records);
          storageWarning = '部分历史记录无法读取，原始档案已在本地备份。';
        }
      }
      await for (final entry in _directory!.list(followLinks: false)) {
        if (entry is! File || !entry.path.endsWith('.score')) continue;
        try {
          final data =
              jsonDecode(await entry.readAsString()) as Map<String, dynamic>;
          final bytes = base64Decode(data['content'] as String);
          final source = await ScoreImport.read(
            bytes,
            data['name'] as String,
            instrument: instrument,
            // Legacy bookmarks refer to the original written order.
            expandRepeats: ScoreImport.expanded(data['part'] as String?),
          );
          final selected = source.select(data['part'] as String?);
          final id = source.idFor(selected);
          if (entry.uri.pathSegments.last != '$id.score') {
            throw const FormatException();
          }
          _imports[id] = _withId(selected.score!, id);
        } on Object {
          storageWarning = '部分乐谱无法读取，请重新导入原文件。';
        }
      }
    } on Object {
      _directory = null;
      storageWarning = '本地存储不可用，本次新增的练习和乐谱仅临时保留。';
    }
    changeNotifier.value++;
  }

  MusicalScore _withId(MusicalScore s, String id) => MusicalScore(
    id: id,
    title: s.title,
    instrument: instrument,
    composer: s.composer,
    keySignature: s.keySignature,
    tempoBpm: s.tempoBpm,
    tempoChanges: s.tempoChanges,
    stageLevel: '我的导入',
    difficultyStars: s.difficultyStars,
    tags: s.tags,
    teachingFocus: s.teachingFocus,
    measures: s.measures,
    pianoSources: s.pianoSources,
  );

  Future<MusicalScore> importScore(
    Uint8List bytes,
    String name, {
    String? partKey,
  }) async {
    final source = await ScoreImport.read(bytes, name, instrument: instrument);
    return addImport(source, source.select(partKey));
  }

  Future<MusicalScore> addImport(
    ScoreImport source,
    ImportPart selected,
  ) async {
    await initialize();
    if (selected.score?.instrument != instrument) {
      throw const FormatException('所选乐谱与当前乐器不一致。');
    }
    final id = source.idFor(selected);
    final existing = _imports[id];
    if (existing != null) return existing;
    final score = _withId(selected.score!, id);
    if (_directory != null) {
      await _write('$id.score', {
        'name': source.name,
        'content': base64Encode(source.bytes),
        'part': selected.key,
      });
    }
    _imports[id] = score;
    changeNotifier.value++;
    return score;
  }

  /// Remove this app's local copy only. Retain the stable history and
  /// study links so importing the same part again restores them.
  Future<void> removeImport(String id) async {
    await initialize();
    if (!_imports.containsKey(id)) return;
    if (_directory != null) {
      final file = _file('$id.score');
      if (await file.exists()) await file.delete();
    }
    _imports.remove(id);
    changeNotifier.value++;
  }

  Future<void> _write(String name, Object data) async {
    final temp = _file('$name.part');
    await temp.writeAsString(jsonEncode(data), flush: true);
    await temp.rename(_file(name).path);
  }

  void addRecord(PracticeRecord record) {
    if (!record._valid) return;
    _records.insert(0, record);
    changeNotifier.value++;
    if (_directory == null) return;
    _saving = _saving.then((_) async {
      try {
        await _write('history.json', _records);
      } on Object {
        storageWarning = '写入练习记录失败，请检查可用存储空间。';
        changeNotifier.value++;
      }
    });
  }

  int get totalPracticeSeconds =>
      _records.fold(0, (acc, r) => acc + r.durationSeconds);
  int get totalNotesPracticed =>
      _records.fold(0, (acc, r) => acc + r.recognizedNotes);
  // In step-by-step mode a note advances only after it is in tune.
  // Counting these passes as timed attempts would inflate the average.
  Iterable<PracticeRecord> get _timed => _records.where((r) => !r.waitForPitch);
  bool get hasTimedPractice => _timed.isNotEmpty;
  int get averageAccuracy {
    final heard = _timed.fold<int>(0, (acc, r) => acc + r.recognizedNotes);
    if (heard == 0) return 0;
    final good = _timed.fold<int>(0, (acc, r) => acc + r.inTuneNotes);
    return performancePercent(good, heard);
  }

  int get currentStreakDays {
    if (_records.isEmpty) return 0;
    // Compute consecutive days practiced
    final days =
        _records
            .map((r) => r.timestamp.toLocal())
            .map((time) => DateTime.utc(time.year, time.month, time.day))
            .toSet()
            .toList()
          ..sort((a, b) => b.compareTo(a));

    if (days.isEmpty) return 0;
    final today = DateTime.now();
    final todayDate = DateTime.utc(today.year, today.month, today.day);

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
    final hasBach = _records.any(
      (r) =>
          r.complete &&
          r.rangeFinished &&
          (r.scoreId.startsWith('bach_suite1_') ||
              r.scoreId.startsWith('bach_suite_1_')),
    );
    final hasMastery = _timed.any(
      (r) => r.complete && r.rangeFinished && r.accuracy >= 90,
    );

    return [
      CelloBadge(
        id: 'badge_first_note',
        title: '提琴初啼',
        description: '完成一次乐谱跟练',
        iconEmoji: '🎻',
        isUnlocked: _records.isNotEmpty,
      ),
      CelloBadge(
        id: 'badge_mastery_90',
        title: '百步穿杨',
        description: '全段识别且音准达 90%',
        iconEmoji: '🎯',
        isUnlocked: hasMastery,
      ),
      CelloBadge(
        id: 'badge_streak_3',
        title: '持之以恒',
        description: '连续练习 2 天',
        iconEmoji: '🔥',
        isUnlocked: currentStreakDays >= 2,
      ),
      CelloBadge(
        id: 'badge_bach_challenger',
        title: '巴赫探索者',
        description: '练完巴赫无伴奏组曲选段',
        iconEmoji: '👑',
        isUnlocked: hasBach,
      ),
      CelloBadge(
        id: 'badge_time_15min',
        title: '沉浸琴房',
        description: '累计练琴达到 15 分钟',
        iconEmoji: '⏳',
        isUnlocked: totalSec >= 900,
      ),
      CelloBadge(
        id: 'badge_solid_ear',
        title: '黄金音感',
        description: '累计音准达 80%',
        iconEmoji: '✨',
        isUnlocked: avgAcc >= 80,
      ),
    ];
  }
}
