/// Only deviations from each note's target, never audio. Absolute score
/// indices let a slower excerpt line up with the corresponding full take.
class PitchTrace {
  final Map<int, List<double?>> _notes;
  final bool truncated;

  const PitchTrace._(this._notes, this.truncated);
  const PitchTrace.empty() : this._(const {}, false);

  bool get isEmpty => _notes.isEmpty;
  bool get isNotEmpty => _notes.isNotEmpty;

  /// Each entry is one pitch frame. Keep unvoiced frames, including those
  /// at the start and end, so a late attack doesn't move to the left edge.
  List<double?>? operator [](int index) => _notes[index];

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
