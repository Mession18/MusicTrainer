/// Times are absolute quarter-note beats in the same timeline as ScoreNote.
/// Velocity is normalized to 0..1. Several notes may sound at once.
class PianoNote {
  final int midi;
  final double startBeat, durationBeats, velocity;
  const PianoNote(
    this.midi,
    this.startBeat,
    this.durationBeats, {
    this.velocity = .7,
  });
}

class PianoPart {
  final String key, label;
  final bool keyboard;
  final List<PianoNote> notes;
  const PianoPart(this.key, this.label, this.notes, {required this.keyboard});
}

/// Share the polyphonic material across variants of one MIDI file. No
/// variant of the selected melody should be fed back as accompaniment.
class PianoSources {
  final List<PianoPart> _parts;
  final String? _melody;
  const PianoSources([this._parts = const [], this._melody]);
  // The original track (including chords) can be practised on keys.
  // Keep it excluded from its own backing tracks.
  PianoPart? get original => _parts.where((p) => p.key == _melody).firstOrNull;
  Iterable<PianoPart> get available => _parts.where((p) => p.key != _melody);
  Iterable<PianoPart> get keyboard => available.where((p) => p.keyboard);
}
