import 'package:flutter/material.dart';
import 'ear_lab.dart';
import 'sight_lab.dart';
import 'sight_cards.dart' show SightClef;
import 'pulse_pattern.dart';
import 'rhythm_lab.dart';
import 'theory_path.dart';
import 'theory_progress.dart';

const _head = TextStyle(
  color: Color(0xff173f37),
  fontSize: 19,
  fontWeight: FontWeight.bold,
);
const _sub = TextStyle(color: Color(0xff51655e), height: 1.5);
const labSkills = {
  LabTrack.ear: earSkills,
  LabTrack.sight: sightSkills,
  LabTrack.rhythm: rhythmSkills,
};
const _levels = ['入门', '进阶', '挑战'];
const _icons = [
  Icons.headphones_rounded,
  Icons.music_note_rounded,
  Icons.graphic_eq,
];
const _fills = [Color(0xffdcefe5), Color(0xffffe9c7), Color(0xffe0e8f8)];

void openLab(
  BuildContext context,
  TheoryProgress p,
  LabTrack track, {
  String? skill,
  int level = 1,
  SightClef clef = SightClef.treble,
}) {
  void finish(String name, int difficulty, int correct, int total) =>
      p.recordWorkout(track, name, difficulty, correct, total);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => switch (track) {
        LabTrack.ear => EarLab(
          onFinish: finish,
          initialSkill: skill,
          initialLevel: level,
        ),
        LabTrack.sight => SightLab(
          initialClef: clef,
          onFinish: finish,
          initialSkill: skill,
          initialLevel: level,
        ),
        LabTrack.rhythm => RhythmLab(
          onFinish: finish,
          initialSkill: skill,
          initialLevel: level,
        ),
      },
    ),
  );
}

/// Rotate through untouched skills. A weak round is prioritised next time,
/// with at most one grade step at a time and no compulsory locks.
LabTarget labSuggestion(TheoryProgress p, LabTrack track) {
  final skills = labSkills[track]!;
  final latest = <String, LabResult>{};
  for (final entry in p.workouts) {
    if (entry.track == track && skills.contains(entry.skill)) {
      latest.putIfAbsent(entry.skill, () => entry);
    }
  }
  final weak = latest.values.where((e) => e.accuracy < .8).firstOrNull;
  if (weak != null) return (track: track, skill: weak.skill, level: weak.level);
  final newSkill = skills.where((s) => !latest.containsKey(s)).firstOrNull;
  if (newSkill != null) return (track: track, skill: newSkill, level: 1);
  final prior = latest.values.last;
  return (
    track: track,
    skill: prior.skill,
    level: (prior.level + 1).clamp(1, 3),
  );
}

class LabShortcuts extends StatelessWidget {
  final TheoryProgress progress;
  const LabShortcuts(this.progress, {super.key});
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (final track in LabTrack.values) ...[
        if (track.index > 0) const SizedBox(width: 8),
        Expanded(
          child: Material(
            color: _fills[track.index],
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              key: ValueKey('lab-${track.name}'),
              onTap: () => openLab(context, progress, track),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 4,
                ),
                child: Column(
                  children: [
                    Icon(
                      _icons[track.index],
                      size: 26,
                      color: const Color(0xff173f37),
                    ),
                    const SizedBox(height: 5),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${track.label}训练',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xff173f37),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ],
  );
}

List<Widget> workshopPlan(BuildContext context, TheoryProgress p) {
  final done = p.workouts
      .where((r) => r.day == p.today)
      .map((r) => r.track)
      .toSet();
  return [
    Text('今日专项  ${done.length} / 3', style: _head),
    const SizedBox(height: 6),
    const Text('听音、读谱和节奏各完成一轮。低于 80% 的专项会优先推荐重练。', style: _sub),
    const SizedBox(height: 12),
    for (final track in LabTrack.values)
      Builder(
        builder: (context) {
          final target = labSuggestion(p, track);
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 5,
              ),
              leading: CircleAvatar(
                backgroundColor: _fills[track.index],
                child: Icon(
                  done.contains(track) ? Icons.check : _icons[track.index],
                  color: const Color(0xff173f37),
                ),
              ),
              title: Text(
                '${track.label} · ${target.skill}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                '${_levels[target.level - 1]} · ${done.contains(track) ? "今日已练，可继续" : "今日推荐"}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openLab(
                context,
                p,
                track,
                skill: target.skill,
                level: target.level,
              ),
            ),
          );
        },
      ),
    const SizedBox(height: 18),
    const Text('全部专项', style: _head),
    for (final track in LabTrack.values) ...[
      const SizedBox(height: 12),
      Text('${track.label}训练   ·   ${labSkills[track]!.length} 项', style: _sub),
      Wrap(
        spacing: 7,
        children: [
          for (final skill in labSkills[track]!)
            ActionChip(
              label: Text(skill),
              onPressed: () => openLab(context, p, track, skill: skill),
            ),
        ],
      ),
    ],
  ];
}

List<Widget> workshopLog(BuildContext context, TheoryProgress p) {
  final history = p.workouts;
  return [
    const Text('专项训练记录', style: _head),
    Text(
      history.isEmpty
          ? '完成整轮训练后，这里会保留成绩。'
          : '最近 ${history.length} 轮 · 最多保留 120 轮，点记录可再练同一项。',
      style: _sub,
    ),
    if (history.isNotEmpty)
      for (final track in LabTrack.values)
        Builder(
          builder: (_) {
            final all = history.where((r) => r.track == track);
            final answered = all.fold(0, (n, r) => n + r.total);
            final hits = all.fold(0, (n, r) => n + r.correct);
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  SizedBox(width: 64, child: Text(track.label)),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: answered == 0 ? 0 : hits / answered,
                      minHeight: 7,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Text('$hits / $answered'),
                ],
              ),
            );
          },
        ),
    for (final r in history)
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(_icons[r.track.index]),
        title: Text('${r.skill} · ${_levels[r.level - 1]}'),
        subtitle: Text(
          r.day == p.today
              ? '今天'
              : DateTime.utc(
                  2000,
                ).add(Duration(days: r.day)).toIso8601String().substring(0, 10),
        ),
        trailing: Text(
          '${r.correct} / ${r.total}',
          style: TextStyle(
            color: r.accuracy >= .8
                ? const Color(0xff11654d)
                : const Color(0xff984220),
            fontWeight: FontWeight.bold,
          ),
        ),
        onTap: () =>
            openLab(context, p, r.track, skill: r.skill, level: r.level),
      ),
  ];
}
