part of 'musescore_parser.dart';

/// Positions are quarter beats. Use integral keys so tuplets arriving at a
/// downbeat can share a dynamic with the previous bar's wedge stop.
const _ticks = 100000000;
int _tick(double beat) => (beat * _ticks).round();

class _Level {
  final int at;
  double? gain;
  String? mark;
  int slope = 0;
  _Level(this.at);
}

typedef _Wedge = ({int start, int end, int sign});

/// Store expression independently of tempo and only for the chosen staff.
/// Determine the endpoints before touching the notes: malformed pairs must
/// not turn the entire remaining melody into one long slur or crescendo.
class _XmlExpression {
  _XmlExpression(this.native, this.voice, this.staff);
  final bool native;
  final String voice;
  final String? staff;
  final _levels = <int, _Level>{};
  final _starts = <String, ({int start, int sign})>{};
  final _wedges = <_Wedge>[];
  final _slurs = <String, int>{};
  final _edges = <int, int>{};
  final _short = <int>{};
  final _velocities = <int, int>{};
  bool _skipped = false;
  int _count = 0;
  bool _accept() {
    if (++_count <= 32000) return true;
    _skipped = true;
    return false;
  }

  // Only persistent marks, not transients such as sforzando or fp.
  static const _gains = {
    'pppppp': .23,
    'ppppp': .27,
    'pppp': .32,
    'ppp': .40,
    'pp': .51,
    'p': .64,
    'mp': .81,
    'mf': .98,
    'f': 1.14,
    'ff': 1.28,
    'fff': 1.39,
    'ffff': 1.44,
    'fffff': 1.47,
    'ffffff': 1.5,
  };
  static int? _velocity(String? raw, {bool percent = false}) {
    final value = double.tryParse(raw ?? '');
    if (value == null || value < 0 || !value.isFinite) return null;
    // MusicXML sound and note dynamics are percentages of MIDI forte (90).
    return (value * (percent ? .90 : 1.0)).clamp(0, 127).round();
  }

  static bool isHairpin(XmlElement e) =>
      e.name.local == 'Spanner' &&
      e.getAttribute('type')?.toLowerCase() == 'hairpin';

  void _mark(double at, String? name, int? velocity) {
    if (!_accept()) return;
    if (!at.isFinite || at < -_epsilon || at > 1e6) {
      _skipped = true;
      return;
    }
    final printed = _gains[name];
    if (printed == null && velocity == null) {
      _skipped = true;
      return;
    }
    final key = _tick(at);
    final level = _levels.putIfAbsent(key, () => _Level(key));
    if (printed != null) level.mark = name;
    level.gain = velocity == null
        ? printed
        : NoteExpression.velocityGain(velocity);
  }

  void _wedge(String id, double beat, int sign) {
    if (!_accept()) return;
    if (!beat.isFinite || beat < -_epsilon || beat > 1e6) {
      _skipped = true;
      return;
    }
    final at = _tick(beat);
    final first = _starts.remove(id);
    if (sign != 0) {
      if (first != null) _skipped = true;
      _starts[id] = (start: at, sign: sign);
    } else if (first != null && at > first.start) {
      _wedges.add((start: first.start, end: at, sign: first.sign));
    } else {
      _skipped = true;
    }
  }

  static String? _name(XmlElement? group) =>
      group?.childElements.firstOrNull?.name.local;

  void direction(XmlElement e, double beat, int divisions) {
    if (native) {
      if (e.name.local == 'Dynamic') {
        final velocity = _velocity(_text(e, 'velocity'));
        _mark(beat, _text(e, 'subtype'), velocity == 0 ? null : velocity);
      } else if (isHairpin(e)) {
        final id = e.getAttribute('id') ?? '1';
        if (e.getElement('prev') != null) _wedge(id, beat, 0);
        final pin = e.getElement('HairPin') ?? e.getElement('Hairpin');
        if (pin != null) {
          final type = (_text(pin, 'subtype') ?? '0').toLowerCase();
          final sign = switch (type) {
            '0' || '2' || 'crescendo' || 'crescendo-line' => 1,
            '1' ||
            '3' ||
            'decrescendo' ||
            'diminuendo' ||
            'decrescendo-line' => -1,
            _ => 0,
          };
          if (sign == 0) {
            _skipped = true;
            return;
          }
          _wedge(id, beat, sign);
        }
      }
      return;
    }

    final tag = e.name.local;
    if (tag != 'direction' && tag != 'sound' && tag != 'dynamics') return;
    final requestedVoice = _text(e, 'voice');
    if (requestedVoice != null && requestedVoice != voice) return;
    final requestedStaff = _text(e, 'staff');
    if (requestedStaff != null && staff != null && requestedStaff != staff) {
      return;
    }
    double at(XmlElement? offset) => offset == null
        ? beat
        : beat +
              (double.tryParse(offset.innerText.trim()) ?? double.nan) /
                  divisions;
    final offset = e.getElement('offset');
    final sound = tag == 'sound' ? e : e.getElement('sound');
    final playback = sound?.getAttribute('dynamics');
    final velocity = _velocity(playback, percent: true);
    final group = tag == 'dynamics'
        ? e
        : e.findAllElements('dynamics').firstOrNull;
    if (group != null || playback != null) {
      final delta = velocity == null
          ? offset
          : sound?.getElement('offset') ??
                (offset?.getAttribute('sound') == 'yes' ? offset : null);
      _mark(at(delta), _name(group), velocity);
    }
    for (final element in e.findAllElements('wedge')) {
      final type = element.getAttribute('type');
      if (type == 'continue') continue;
      final id = element.getAttribute('number') ?? '1';
      final sign = switch (type) {
        'crescendo' => 1,
        'diminuendo' => -1,
        'stop' => 0,
        _ => null,
      };
      if (sign == null) {
        _skipped = true;
        continue;
      }
      _wedge(id, at(offset), sign);
    }
  }

  void _slur(String id, int index, bool start) {
    if (!_accept()) return;
    final first = _slurs.remove(id);
    if (start) {
      if (first != null) _skipped = true;
      _slurs[id] = index;
    } else if (first != null && first < index) {
      // Prefix deltas keep even nested and overlapping slurs linear.
      _edges[first] = (_edges[first] ?? 0) + 1;
      _edges[index] = (_edges[index] ?? 0) - 1;
    } else {
      _skipped = true;
    }
  }

  void note(XmlElement e, ScoreNote note) {
    if (note.isRest) return;
    final i = note.id;
    if (native) {
      final member = e.getElement('Note');
      if (_text(member, 'veloType') == 'user') {
        final value = _velocity(_text(member, 'velocity'));
        if (value != null) _velocities[i] = value;
      }
      for (final a in e.findElements('Articulation')) {
        if ((_text(a, 'subtype') ?? '').toLowerCase().contains('staccat')) {
          _short.add(i);
        }
      }
      for (final span in e.findAllElements('Spanner')) {
        if (span.getAttribute('type') != 'Slur') continue;
        final id = span.getAttribute('id') ?? '1';
        if (span.getElement('prev') != null) _slur(id, i, false);
        if (span.getElement('next') != null) _slur(id, i, true);
      }
    } else {
      final velocity = _velocity(e.getAttribute('dynamics'), percent: true);
      if (velocity != null) _velocities[i] = velocity;
      for (final group in e.findElements('notations')) {
        if (group.findAllElements('staccato').isNotEmpty ||
            group.findAllElements('staccatissimo').isNotEmpty) {
          _short.add(i);
        }
        if (group.getElement('dynamics') case final dynamics?) {
          _mark(note.startBeat, _name(dynamics), null);
        }
      }
    }
    for (final arc in e.findAllElements(native ? 'Slur' : 'slur')) {
      final type = arc.getAttribute('type');
      if (type == 'start' || type == 'stop') {
        _slur(
          arc.getAttribute(native ? 'id' : 'number') ?? '1',
          i,
          type == 'start',
        );
      }
    }
  }

  List<_Level> _curve(int end) {
    _levels.removeWhere((t, _) {
      if (t >= 0 && t <= end) return false;
      _skipped = true;
      return true;
    });
    _wedges.sort((a, b) => a.start.compareTo(b.start));
    int last = -1;
    final spans = <int, _Wedge>{};
    for (final w in _wedges) {
      if (w.start < last || w.end > end) {
        _skipped = true;
        continue;
      }
      spans[w.start] = w;
      last = w.end;
      _levels.putIfAbsent(w.start, () => _Level(w.start));
      _levels.putIfAbsent(w.end, () => _Level(w.end));
    }
    final events = _levels.values.toList()
      ..sort((a, b) => a.at.compareTo(b.at));
    double gain = .94;
    _Wedge? active;
    for (final event in events) {
      if (active != null && active.end <= event.at) active = null;
      event.gain ??= gain;
      gain = event.gain!;
      active = spans[event.at] ?? active;
      if (active != null) {
        event.slope = active.sign;
        // A written arrival level takes precedence over an inferred one.
        final endLevel = _levels[active.end]!;
        if (endLevel.mark == null && endLevel.gain == null) {
          endLevel.gain = (gain + .34 * active.sign).clamp(.23, 1.5);
        }
      }
    }
    return events;
  }

  void apply(List<ScoreMeasure> bars, List<String>? notices) {
    if (_starts.isNotEmpty || _slurs.isNotEmpty) _skipped = true;
    final last = bars.last;
    final events = _curve(_tick(last.startBeat + last.actualDurationBeats));
    if (_skipped) notices?.add('部分力度或连弓标记不完整，已略过。');
    if (events.isEmpty &&
        _edges.isEmpty &&
        _short.isEmpty &&
        _velocities.isEmpty) {
      return;
    }
    final all = bars.expand((b) => b.notes).toList();
    int depth = 0, current = -1;
    bool fromPrevious = false;
    for (final bar in bars) {
      for (final (local, n) in bar.notes.indexed) {
        final i = n.id,
            first = _tick(n.startBeat),
            stop = _tick(n.startBeat + n.durationBeats);
        depth += _edges[i] ?? 0;
        final connected =
            depth > 0 &&
            !n.isRest &&
            i + 1 < all.length &&
            !all[i + 1].isRest &&
            !_short.contains(i) &&
            !_short.contains(i + 1);
        final points = <GainPoint>[];
        int hairpin = 0;
        String? mark;
        while (current + 1 < events.length && events[current + 1].at <= first) {
          current++;
        }
        void point(int at, bool ramp) {
          final e = events[current];
          var gain = e.gain!;
          if (e.slope != 0 && at != e.at) {
            final next = events[current + 1];
            gain += (next.gain! - gain) * (at - e.at) / (next.at - e.at);
          }
          points.add((beat: at / _ticks, gain: gain, ramp: ramp));
        }

        if (current >= 0) {
          final e = events[current];
          if (e.at == first) mark = e.mark;
          hairpin = e.slope;
          point(first, false);
        }
        while (current + 1 < events.length && events[current + 1].at < stop) {
          final ramp = current >= 0 && events[current].slope != 0;
          final event = events[++current];
          point(event.at, ramp);
          mark ??= event.mark;
          if (hairpin == 0) hairpin = event.slope;
        }
        if (current >= 0 && events[current].slope != 0) point(stop, true);
        final expression = NoteExpression(
          dynamicMark: mark,
          velocity: _velocities[i],
          levels: List.unmodifiable(points),
          slurToNext: connected,
          slurFromPrevious: fromPrevious,
          staccato: _short.contains(i),
          hairpin: hairpin,
        );
        if (expression.isNotEmpty) {
          bar.notes[local] = n.copyForScore(expression: expression);
        }
        fromPrevious = connected;
      }
    }
  }
}
