import 'dart:math' as math;
import 'package:flutter/foundation.dart' show mapEquals;
import 'piano_part.dart';
import 'score_model.dart';

enum PianoStyle {
  off('关闭'),
  original('MIDI 原轨'),
  chords('轻柔和弦'),
  broken('分解和弦');

  final String label;
  const PianoStyle(this.label);
}

enum PianoQuality {
  major('大三', '', 4, 7),
  minor('小三', 'm', 3, 7),
  diminished('减三', 'dim', 3, 6),
  augmented('增三', 'aug', 4, 8),
  silent('静音', '', 0, 0);

  final String label, suffix;
  final int third, fifth;
  const PianoQuality(this.label, this.suffix, this.third, this.fifth);
}

class PianoChord {
  final int root;
  final PianoQuality quality;
  const PianoChord(this.root, this.quality) : assert(root >= 0 && root < 12);
  static const names = [
    'C',
    'C#',
    'D',
    'Eb',
    'E',
    'F',
    'F#',
    'G',
    'Ab',
    'A',
    'Bb',
    'B',
  ];
  String get label =>
      quality == PianoQuality.silent ? '静音' : names[root] + quality.suffix;
  List<int> get tones => quality == PianoQuality.silent
      ? const []
      : [root, (root + quality.third) % 12, (root + quality.fifth) % 12];

  @override
  int get hashCode => Object.hash(root, quality);
  @override
  bool operator ==(Object other) =>
      other is PianoChord && other.root == root && other.quality == quality;
}

/// Per practice screen. A preview, the count-in and the subsequent playback
/// must all share one arrangement, even after a range or tempo change.
class PianoArrangement {
  final MusicalScore score;
  PianoArrangement(this.score);
  late final List<PianoPart> tracks = score.pianoSources.available.toList();
  late final List<PianoPart> keyboards = tracks
      .where((p) => p.keyboard)
      .toList();
  late final List<PianoNote> _combined = [
    for (final part in keyboards) ...part.notes,
  ]..sort((a, b) => a.startBeat.compareTo(b.startBeat));
  late final _harmony = _harmonize(score);
  late final _chords = _render(_harmony, false);
  late final _broken = _render(_harmony, true);

  /// Only sounding bars have automatic accompaniment. The keys are actual
  /// score numbers, including pickups, rather than indices in the voice.
  late final Map<int, PianoChord> automatic = Map.unmodifiable({
    for (final bar in _harmony)
      bar.measure.number: PianoChord(
        bar.chord[0],
        (bar.chord[1] - bar.chord[0]) % 12 == 3
            ? PianoQuality.minor
            : PianoQuality.major,
      ),
  });
  Map<int, PianoChord> _lastChanges = const {};
  PianoStyle? _lastStyle;
  List<PianoNote> _edited = const [];

  String? get defaultTrack => keyboards.length > 1
      ? null
      : (keyboards.firstOrNull ?? tracks.firstOrNull)?.key;

  List<PianoNote> notes(
    PianoStyle style, [
    String? track,
    Map<int, PianoChord> changes = const {},
  ]) {
    switch (style) {
      case PianoStyle.off:
        return const [];
      case PianoStyle.chords:
      case PianoStyle.broken:
        final broken = style == PianoStyle.broken;
        if (changes.isEmpty) return broken ? _broken : _chords;
        if (style != _lastStyle || !mapEquals(_lastChanges, changes)) {
          _lastStyle = style;
          _lastChanges = Map.unmodifiable(changes);
          _edited = _render(_harmony, broken, _lastChanges);
        }
        return _edited;
      case PianoStyle.original:
        if (track == null && keyboards.isNotEmpty) return _combined;
        return tracks
                .where((t) => t.key == (track ?? defaultTrack))
                .firstOrNull
                ?.notes ??
            const [];
    }
  }

  static const _major = [0, 2, 4, 5, 7, 9, 11];
  static const _minor = [0, 2, 3, 5, 7, 8, 10];

  static (int, bool) _key(MusicalScore score) {
    final name = score.keySignature
        .trim()
        .replaceAll('♭', 'b')
        .replaceAll('♯', '#');
    final match = RegExp(
      r'^([A-G])([#b]?)(?:\s*(Major|minor|大调|小调|m))?$',
      caseSensitive: false,
    ).firstMatch(name);
    if (match != null) {
      final natural = const {
        'C': 0,
        'D': 2,
        'E': 4,
        'F': 5,
        'G': 7,
        'A': 9,
        'B': 11,
      }[match[1]!.toUpperCase()]!;
      final shift = match[2] == '#'
          ? 1
          : match[2] == 'b'
          ? -1
          : 0;
      return (
        (natural + shift) % 12,
        const ['minor', '小调', 'm'].contains(match[3]?.toLowerCase()),
      );
    }
    // Without a signature, prefer the scale that covers the sustained
    // melody, using the final pitch to break relative-major/minor ties.
    final weights = List.filled(12, 0.0);
    var last = 0;
    for (final n in score.allNotes) {
      if (n.isRest) continue;
      last = n.midi % 12;
      weights[last] += n.durationBeats;
    }
    var best = double.negativeInfinity;
    var result = (0, false);
    for (final minor in [false, true]) {
      for (var root = 0; root < 12; root++) {
        final value =
            (minor ? _minor : _major).fold<double>(
              0,
              (sum, step) => sum + weights[(root + step) % 12],
            ) +
            weights[root] * .15 +
            (last == root ? 1.5 : 0);
        if (value > best) {
          best = value;
          result = (root, minor);
        }
      }
    }
    return result;
  }

  /// One harmony per sounding measure. Reward long and metrically strong
  /// chord tones. Dynamic programming favors common tones, cadences and
  /// fifth motion without letting individual passing notes steer every beat.
  static List<_Bar> _harmonize(MusicalScore score) {
    final (tonic, minor) = _key(score);
    final degrees = minor ? _minor : _major;
    final chords = <List<int>>[
      for (final degree in [0, 3, 4, 5, 1, 2, 6])
        if (degree != (minor ? 1 : 6))
          [
            for (final step in [0, 2, 4])
              (tonic + degrees[(degree + step) % 7]) % 12,
          ],
      if (minor) [(tonic + 7) % 12, (tonic + 11) % 12, (tonic + 2) % 12],
    ];
    final bars = score.measures
        .where((b) => b.notes.any((n) => !n.isRest))
        .toList();
    final history = <List<int>>[];
    var best = List.filled(chords.length, 0.0);
    for (final (i, bar) in bars.indexed) {
      final w = List.filled(12, 0.0);
      for (final n in bar.notes) {
        if (n.isRest) continue;
        final accent = n.startBeat == bar.startBeat && !bar.isPickup
            ? 1.45
            : 1.0;
        w[n.midi % 12] += accent * n.durationBeats / bar.actualDurationBeats;
      }
      final next = <double>[];
      final links = <int>[];
      for (final (j, chord) in chords.indexed) {
        final root = chord.first;
        var quality =
            chord.fold<double>(0, (s, k) => s + w[k]) * 4 + w[root] * .45;
        if (root == tonic) {
          quality += i == bars.length - 1
              ? .85
              : i == 0
              ? .45
              : .08;
        }
        if (minor &&
            root == (tonic + 7) % 12 &&
            chord[1] == (tonic + 11) % 12) {
          quality += .07;
        }
        double high = double.negativeInfinity;
        int link = 0;
        for (final (k, previous) in chords.indexed) {
          final step = (root - previous.first) % 12;
          final flow = step == 5
              ? .3
              : (step == 7 || step == 2)
              ? .13
              : 0.0;
          final common = previous.where(chord.contains).length;
          final weight =
              best[k] +
              (i == 0 ? 0.0 : flow + common * .06 - (k == j ? .24 : 0));
          if (weight > high) {
            high = weight;
            link = k;
          }
        }
        links.add(link);
        next.add(quality + high);
      }
      history.add(links);
      best = next;
    }
    var cursor = best.indexOf(best.reduce(math.max));
    final result = <_Bar>[];
    for (var i = bars.length - 1; i >= 0; i--) {
      result.add(_Bar(bars[i], chords[cursor]));
      cursor = history[i][cursor];
    }
    return result.reversed.toList();
  }

  static List<PianoNote> _render(
    List<_Bar> bars,
    bool broken, [
    Map<int, PianoChord> changes = const {},
  ]) {
    final result = <PianoNote>[];
    for (final (i, bar) in bars.indexed) {
      final b = bar.measure;
      final chord = changes[b.number]?.tones ?? bar.chord;
      if (chord.isEmpty) continue;
      final start = b.notes.firstWhere((n) => !n.isRest).startBeat;
      final end = b.startBeat + b.actualDurationBeats;
      final length = end - start;
      final bass = 36 + chord.first;
      final hand = [for (final n in chord) 53 + (n - 53) % 12]..sort();
      // Limit density, even for unusual meters and very short pickups.
      final pulses = (length / b.beatStep).round().clamp(1, 8);
      final step = length / pulses;
      void sound(int midi, double at, double duration, double velocity) {
        result.add(
          PianoNote(midi, at, math.min(duration, end - at), velocity: velocity),
        );
      }

      sound(bass, start, length * .86, .63);
      if (!broken || pulses == 1 || i == bars.length - 1 && length >= 2) {
        for (final (k, n) in hand.indexed) {
          sound(n, start, length * .89, .48 + k * .045);
        }
      } else {
        final figure = i.isEven ? [0, 1, 2, 1] : [0, 2, 1, 2];
        for (var p = 0; p < pulses; p++) {
          sound(
            hand[figure[p % 4]],
            start + p * step,
            step * 1.34,
            p == 0 ? .59 : .51,
          );
        }
      }
    }
    return List.unmodifiable(result);
  }
}

class _Bar {
  final ScoreMeasure measure;
  final List<int> chord;
  const _Bar(this.measure, this.chord);
}
