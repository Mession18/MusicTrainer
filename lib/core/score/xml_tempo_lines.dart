part of 'musescore_parser.dart';

/// XML directions are local to a bar. A fully paired line still needs a
/// source tempo and a numeric target. Never infer a duration from words.
typedef _At = ({int bar, double offset, bool fromEnd});
typedef _Gradual = ({_At start, _At stop, int sign, double? factor});
typedef _Ramp = ({double start, double stop, int sign, double? factor});

class _TempoLines {
  final _lines = <_Gradual>[];
  final _open = <String, ({_At start, int sign, double? factor})>{};
  bool _skipped = false;
  bool get skipped => _skipped || _open.isNotEmpty;

  static bool native(XmlElement e) =>
      e.name.local == 'Spanner' &&
      e.getAttribute('type') == 'GradualTempoChange';

  static int _sign(String? text) {
    final word = text?.toLowerCase().replaceAll('.', '').trim();
    return switch (word) {
      'rit' ||
      'ritard' ||
      'ritardando' ||
      'rall' ||
      'rallentando' ||
      'ritenuto' ||
      '渐慢' => -1,
      'accel' || 'accelerando' || 'stringendo' || '渐快' => 1,
      _ => 0,
    };
  }

  void _start(String key, _At pos, int sign, double? factor) {
    if (_open.containsKey(key) || _open.length >= 16 || sign == 0) {
      _open.remove(key);
      _skipped = true;
      return;
    }
    _open[key] = (start: pos, sign: sign, factor: factor);
  }

  void _stop(String key, _At pos) {
    final first = _open.remove(key);
    if (first == null || _lines.length >= _XmlTempo._maxMarks) {
      _skipped = true;
      return;
    }
    _lines.add((
      start: first.start,
      stop: pos,
      sign: first.sign,
      factor: first.factor,
    ));
  }

  void spanner(XmlElement e, _At pos) {
    final key = e.getAttribute('id') ?? '1';
    if (e.getElement('prev') != null) _stop(key, pos);
    if (e.getElement('next') != null) {
      final settings = e.getElement('GradualTempoChange');
      final sign = _sign(
        _text(settings, 'tempoChangeType') ?? _text(settings, 'beginText'),
      );
      final value = _text(settings, 'tempoChangeFactor');
      final factor = value == null
          ? null
          : double.tryParse(value) ?? double.nan;
      _start(key, pos, sign, factor);
    }
  }

  void direction(XmlElement e, _At pos) {
    final words = e
        .findAllElements('words')
        .map((w) => _sign(w.innerText))
        .where((s) => s != 0);
    final sign = words.singleOrNull;
    bool paired = false;
    for (final line in e.findAllElements('dashes')) {
      final key = line.getAttribute('number') ?? '1';
      switch (line.getAttribute('type')) {
        case 'start':
          if (sign != null) {
            paired = true;
            _start(key, pos, sign, null);
          }
        case 'stop':
          if (_open.containsKey(key)) _stop(key, pos);
      }
    }
    if (!paired && words.isNotEmpty) _skipped = true;
  }

  Iterable<_Ramp> resolve(
    List<ScoreMeasure> bars,
    int count,
    void Function() skip,
  ) sync* {
    double? at(_At pos) {
      if (count != bars.length ||
          pos.bar >= bars.length ||
          !pos.offset.isFinite) {
        return null;
      }
      final bar = bars[pos.bar];
      final length = bar.actualDurationBeats;
      final offset = pos.offset + (pos.fromEnd ? length : 0);
      if (offset < -_epsilon || offset > length + _epsilon) return null;
      return bar.startBeat + offset.clamp(0.0, length);
    }

    for (final line in _lines) {
      final a = at(line.start), b = at(line.stop);
      if (a == null || b == null || b - a <= _epsilon) {
        skip();
        continue;
      }
      yield (start: a, stop: b, sign: line.sign, factor: line.factor);
    }
  }
}
