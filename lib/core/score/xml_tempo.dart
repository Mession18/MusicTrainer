part of 'musescore_parser.dart';

// Keep offsets local until a melody is selected. Its actual measures, rather
// than the nominal meter, determine absolute positions after a pickup.
typedef _Rate = ({
  int measure,
  double offset,
  bool fromEnd,
  double bpm,
  bool playback,
});

class _XmlTempo {
  static const _maxMarks = 4096;
  final _marks = <_Rate>[];
  bool _invalid = false, _skipped = false, _overflow = false;
  double? _firstBpm;
  int _measure = 0;
  double _divisions = 1;

  // A temporary location move around a tempo sign does not move an
  // attack. Never accept a move which also displaces a chord or a rest.
  static bool onlyTempoOffsets(XmlElement voice) {
    var offset = 0.0;
    var seen = false;
    for (final e in voice.childElements) {
      if (e.name.local == 'location') {
        if (e.childElements.length != 1) return false;
        final value = _fraction(_text(e, 'fractions') ?? '');
        if (value == null) return false;
        offset += value;
      } else if (offset.abs() > _epsilon) {
        if (e.name.local != 'Tempo') return false;
        seen = true;
      }
    }
    return seen && offset.abs() <= _epsilon;
  }

  _XmlTempo.read(XmlElement part, bool native) {
    if (native
        ? part.findAllElements('Tempo').isEmpty
        : part.findAllElements('sound').isEmpty &&
              part.findAllElements('metronome').isEmpty) {
      return;
    }
    for (final bar in part.childElements) {
      if (_overflow) break;
      // Legacy exports occasionally put the initial tempo beside the
      // first measure. Only a mark before all bars has a reliable onset.
      if (bar.name.local != (native ? 'Measure' : 'measure')) {
        final at = _measure == 0 ? 0.0 : double.nan;
        if (native && bar.name.local == 'Tempo') {
          _nativeMark(bar, at, false);
        } else if (!native &&
            const [
              'direction',
              'metronome',
              'sound',
            ].contains(bar.name.local)) {
          _direction(bar, at);
        }
        continue;
      }
      if (native) {
        if (bar.findAllElements('Tempo').isNotEmpty) {
          _voice(bar);
          for (final voice in bar.findElements('voice')) {
            _voice(voice);
          }
        }
      } else {
        _musicXml(bar);
      }
      _measure++;
    }
  }

  void _add(
    double? bpm,
    double at, {
    bool fromEnd = false,
    bool playback = true,
  }) {
    if (bpm == null || !bpm.isFinite || bpm <= 0) {
      _invalid = true;
      return;
    }
    _firstBpm ??= bpm;
    if (!at.isFinite) {
      _skipped = true;
      return;
    }
    if (_marks.length >= _maxMarks) {
      _overflow = true;
      return;
    }
    _marks.add((
      measure: _measure,
      offset: at,
      fromEnd: fromEnd,
      bpm: bpm,
      playback: playback,
    ));
  }

  void _nativeMark(XmlElement e, double cursor, bool fromEnd) {
    final text = _text(e, 'tempo');
    if (text != null) {
      _add((double.tryParse(text) ?? 0) * 60, cursor, fromEnd: fromEnd);
    } else {
      _skipped = true;
    }
  }

  void _voice(XmlElement voice) {
    var cursor = 0.0;
    var fromEnd = false;
    final group = _Triplets(_measure + 1);
    for (final e in voice.childElements) {
      if (e.name.local == 'Tempo') {
        _nativeMark(e, cursor, fromEnd);
        continue;
      }
      try {
        if (group.marker(e)) continue;
        switch (e.name.local) {
          case 'Chord':
          case 'Rest':
            if (e.childElements.any(
              (n) =>
                  n.name.local.startsWith('grace') ||
                  const ['acciaccatura', 'appoggiatura'].contains(n.name.local),
            )) {
              continue;
            }
            if (_text(e, 'durationType') == 'measure') {
              if (fromEnd) cursor = double.nan;
              fromEnd = true;
            } else {
              cursor += group.native(e, 0).$1;
            }
          case 'location':
            if (e.childElements.length != 1) cursor = double.nan;
            cursor += _fraction(_text(e, 'fractions') ?? '') ?? double.nan;
          case 'tick':
            cursor = double.nan;
        }
      } on FormatException {
        // An unsupported rhythm on the conductor staff may hide the
        // position of a later mark. Do not reject a valid selected staff.
        cursor = double.nan;
      }
    }
  }

  void _musicXml(XmlElement measure) {
    var cursor = 0.0;
    for (final e in measure.childElements) {
      final tag = e.name.local;
      switch (tag) {
        case 'attributes':
          if (_text(e, 'divisions') case final value?) {
            _divisions = double.tryParse(value) ?? double.nan;
            if (_divisions <= 0 || !_divisions.isFinite) {
              _divisions = double.nan;
            }
          }
        case 'note':
        case 'forward':
        case 'backup':
          if (e.getElement('chord') != null || e.getElement('grace') != null) {
            continue;
          }
          final duration = double.tryParse(_text(e, 'duration') ?? '') ?? 0;
          if (duration <= 0) cursor = double.nan;
          cursor += (tag == 'backup' ? -duration : duration) / _divisions;
          if (cursor < -_epsilon) cursor = double.nan;
        case 'direction':
        case 'metronome':
        case 'sound':
          _direction(e, cursor);
      }
    }
  }

  void _direction(XmlElement e, double cursor) {
    final sound = e.name.local == 'sound' ? e : e.getElement('sound');
    final tempo = sound?.getAttribute('tempo');
    final offset = e.getElement('offset');
    // MusicXML 4.0: a sound's own offset overrides the direction offset.
    // A direction offset without sound="yes" is visual only.
    double at(XmlElement? delta) => delta == null
        ? cursor
        : cursor +
              (double.tryParse(delta.innerText.trim()) ?? double.nan) /
                  _divisions;
    if (tempo != null) {
      final delta =
          sound?.getElement('offset') ??
          (offset?.getAttribute('sound') == 'yes' ? offset : null);
      final value = double.tryParse(tempo);
      if (value != null && value.isFinite && value > 0) {
        _add(value, at(delta));
        return;
      }
      _invalid = true;
    }
    final printed = e.name.local == 'metronome'
        ? e
        : e.findAllElements('metronome').firstOrNull;
    if (printed == null) return;
    final unit = _values[_text(printed, 'beat-unit')];
    final rate = double.tryParse(_text(printed, 'per-minute') ?? '');
    if (unit == null ||
        rate == null ||
        printed.getElement('beat-unit-tied') != null) {
      _skipped = true;
      return;
    }
    final dots = printed.findElements('beat-unit-dot').length.clamp(0, 3);
    _add(rate * unit * (2 - 1 / (1 << dots)), at(offset), playback: false);
  }

  (double, List<TempoChange>, String?) resolve(
    List<ScoreMeasure> bars,
    _XmlTempo? top,
  ) {
    final sources = [if (top != null && top != this) top, this];
    final invalid = sources.any((s) => s._invalid);
    if (invalid && sources.every((s) => s._marks.isEmpty)) {
      throw const FormatException('乐谱速度无效，请设置有效的 BPM。');
    }
    var skipped = invalid || sources.any((s) => s._skipped);
    var clipped = false;
    final end = bars.last.startBeat + bars.last.actualDurationBeats;
    final points = <int, ({double beat, double bpm, bool playback})>{};
    for (final source in sources) {
      for (final m in source._marks) {
        if (m.measure >= bars.length ||
            (m.measure != 0 &&
                source._measure != bars.length &&
                !source._overflow)) {
          skipped = true;
          continue;
        }
        final bar = bars[m.measure];
        final length = bar.actualDurationBeats;
        final offset = m.offset + (m.fromEnd ? length : 0);
        if (offset < -_epsilon || offset > length + _epsilon) {
          skipped = true;
          continue;
        }
        final beat = bar.startBeat + offset.clamp(0.0, length);
        if (beat >= end - 1e-8) continue;
        // Collapse tiny numerical differences between tuplet-derived and
        // division-based positions. Explicit playback beats printed text,
        // then prefer the selected part at an otherwise identical position.
        final key = (beat * 1e8).round();
        if (!m.playback && points[key]?.playback == true) continue;
        final bpm = m.bpm.clamp(10.0, 300.0);
        if (bpm != m.bpm) clipped = true;
        points[key] = (beat: beat, bpm: bpm, playback: m.playback);
      }
    }
    final ordered = points.values.toList()
      ..sort((a, b) => a.beat.compareTo(b.beat));
    final incomplete = sources.any((s) => s._overflow);
    final fallback = _firstBpm ?? top?._firstBpm ?? 80.0;
    final first = incomplete ? fallback : ordered.firstOrNull?.bpm ?? fallback;
    final base = first.clamp(10.0, 300.0);
    if (first != base) clipped = true;
    final changes = <TempoChange>[];
    var previous = base;
    for (final m in ordered) {
      if ((m.bpm - previous).abs() < 1e-7) continue;
      changes.add(TempoChange(m.beat, m.bpm));
      previous = m.bpm;
    }
    final overflow = changes.length > _maxMarks || incomplete;
    if (overflow) changes.clear();
    final notes = [
      if (changes.isNotEmpty) '已读取 ${changes.length} 处变速',
      if (skipped)
        ordered.isEmpty
            ? '速度标记无法定位，按 ${base.round()} BPM 定速练习'
            : '部分速度标记无效或无法定位，已略过',
      if (clipped) '超出范围的速度已限制在 10–300 BPM',
      if (overflow) '变速标记过密，按开头速度练习',
    ];
    return (
      base,
      List<TempoChange>.unmodifiable(changes),
      notes.isEmpty ? null : notes.join('。'),
    );
  }
}
