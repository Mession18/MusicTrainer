import 'dart:math' as math;

/// A conservative description of one sustained sound, in cents. These
/// are observations, not grades or guesses about the player's technique.
class PitchProfile {
  final _Window _middle;
  final int? driftCents;
  const PitchProfile._(this._middle, this.driftCents);

  int get centerCents => _middle.median.round();

  /// Compare distance to the target, including a change of sign. Small
  /// differences and overlapping central ranges aren't convincing changes.
  int? improvementFrom(PitchProfile? previous) {
    if (previous == null) return null;
    final before = previous._middle;
    final gain = before.median.abs() - _middle.median.abs();
    if (gain.abs() < 6) return null;
    final separation = gain > 0
        ? before.nearest - _middle.farthest
        : _middle.nearest - before.farthest;
    return separation >= 3 ? gain.round() : null;
  }

  static PitchProfile? _read(List<double?> frames) {
    // At 1024 samples/frame, require at least ~0.74 s. Ignore initial
    // attack and release, but never squeeze silent gaps out of the beat.
    final n = frames.length;
    if (n < 32 || frames.whereType<double>().length < n * .8) return null;
    final trim = (n * .1).round(), side = (n * .35).round();
    var gap = 0;
    for (int i = trim; i < n - trim; i++) {
      gap = frames[i] == null ? gap + 1 : 0;
      if (gap >= 3) return null;
    }
    final head = _Window.read(frames, trim, side);
    final middle = _Window.read(frames, side, n - side);
    final tail = _Window.read(frames, n - side, n - trim);
    if (head == null || middle == null || tail == null) return null;
    final delta = tail.median - head.median;
    final low = delta > 0 ? head : tail;
    final high = delta > 0 ? tail : head;
    final directional =
        delta.abs() >= 10 &&
        high.lower - low.upper >= 5 &&
        middle.median >= low.median - 3 &&
        middle.median <= high.median + 3;
    return PitchProfile._(middle, directional ? delta.round() : null);
  }
}

class _Window {
  final double lower, median, upper;
  const _Window(this.lower, this.median, this.upper);

  double get nearest =>
      lower <= 0 && upper >= 0 ? 0 : math.min(lower.abs(), upper.abs());
  double get farthest => math.max(lower.abs(), upper.abs());

  static _Window? read(List<double?> frames, int from, int to) {
    final values = frames.getRange(from, to).whereType<double>().toList();
    final n = values.length;
    if (n < 6 || n < (to - from) * .8) return null;
    values.sort();
    final median = (values[(n - 1) ~/ 2] + values[n ~/ 2]) / 2;
    final low = values[(n - 1) ~/ 4], high = values[n - 1 - (n - 1) ~/ 4];
    // Suppress ambiguous pitch jumps and broad oscillation. A single
    // outlying detection shouldn't decide the direction of a sustained note.
    if (median.abs() > 60 ||
        high - low > 14 ||
        values.where((v) => (v - median).abs() <= 14).length < n * .8) {
      return null;
    }
    return _Window(low, median, high);
  }
}

/// Only deviations from each note's target, never audio. Absolute score
/// indices let a slower excerpt line up with the corresponding full take.
class PitchTrace {
  final Map<int, List<double?>> _notes;
  final bool truncated;

  final Map<int, PitchProfile> _profiles;

  const PitchTrace._(this._notes, this.truncated, [this._profiles = const {}]);
  const PitchTrace.empty() : this._(const {}, false);

  bool get isEmpty => _notes.isEmpty;
  bool get isNotEmpty => _notes.isNotEmpty;

  /// Each entry is one pitch frame. Keep unvoiced frames, including those
  /// at the start and end, so a late attack doesn't move to the left edge.
  List<double?>? operator [](int index) => _notes[index];

  /// Consult the finished pass before the live score is reset. A paused
  /// fragment can have many frames, but it must never become a baseline.
  PitchTrace withCompleteNotes(bool Function(int) complete) {
    if (isEmpty) return this;
    final profiles = <int, PitchProfile>{};
    for (final entry in _notes.entries) {
      if (!complete(entry.key)) continue;
      final profile = PitchProfile._read(entry.value);
      if (profile != null) profiles[entry.key] = profile;
    }
    return PitchTrace._(_notes, truncated, profiles);
  }

  PitchProfile? profile(int index) => _profiles[index];

  bool hasData(int start, int end) =>
      _notes.keys.any((i) => i >= start && i <= end);
}

/// Companion to NoteEvidence for timed practice. Never modifies a score.
/// At 44.1 kHz and 1024 samples/frame this holds about 12.7 minutes.
class PitchTraceBuilder {
  static const maxFrames = 32768;
  static const maxNoteFrames = 4096;
  final _notes = <int, List<double?>?>{};
  int _count = 0;
  bool _full = false;

  void add(int index, double? cents) {
    if (index < 0) return;
    if (!_notes.containsKey(index)) {
      if (_count == maxFrames || _notes.length == maxFrames) {
        _full = true;
        return;
      }
      _notes[index] = <double?>[];
    }
    final frames = _notes[index];
    if (frames == null) return;
    if (_count == maxFrames || frames.length == maxNoteFrames) {
      // Never stretch the beginning of a truncated note over its full
      // duration. Ignore any further frames until the note is restarted.
      _count -= frames.length;
      _notes[index] = null;
      return;
    }
    frames.add(cents != null && cents.isFinite ? cents : null);
    _count++;
  }

  void restart(int index) {
    _count -= _notes.remove(index)?.length ?? 0;
  }

  void clear() {
    _notes.clear();
    _count = 0;
    _full = false;
  }

  PitchTrace snapshot() {
    final notes = <int, List<double?>>{};
    var truncated = _full;
    for (final entry in _notes.entries) {
      final frames = entry.value;
      if (frames == null) {
        truncated = true;
      } else if (frames.any((v) => v != null)) {
        notes[entry.key] = List.unmodifiable(frames);
      }
    }
    return PitchTrace._(notes, truncated);
  }
}
