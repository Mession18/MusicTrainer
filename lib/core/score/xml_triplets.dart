part of 'musescore_parser.dart';

const _values = {
  'whole': 4.0,
  'half': 2.0,
  'quarter': 1.0,
  'eighth': .5,
  '16th': .25,
  '32nd': .125,
  '64th': .0625,
};

/// MusicXML duration is already in sounding time. MuseScore writes each
/// duration at face value between Tuplet and endTuplet markers instead.
class _Triplets {
  final int bar;
  _Triplets(this.bar);
  int _index = 0;
  int size = 3, normal = 2;

  void _ratio(String? actual, String? usual) {
    final count = int.tryParse(actual ?? '');
    final slots = int.tryParse(usual ?? '');
    if (count == null ||
        slots == null ||
        !(count == 3 && slots == 2 ||
            (count >= 5 && count <= 7 && slots == 4)) ||
        (_index != 0 && (size != count || normal != slots))) {
      _invalid();
    }
    size = count;
    normal = slots;
  }

  double? _unit;
  double _total = 0;
  bool _open = false;
  String? _bracket;

  Never _invalid() => throw FormatException(
    '第 $bar 小节的连音组无法还原。支持同小节内的三连音（3:2）、五连音（5:4）、六连音（6:4）和七连音（7:4）。混合时值请标明起止或统一的单位时值。',
  );

  void _add(double face) {
    if (!face.isFinite || face <= 0) _invalid();
    _total += face;
    if (_unit != null && _total > size * _unit! + _epsilon) _invalid();
  }

  void _close() {
    final unit = _unit ?? _total / size;
    if (_index < 2 ||
        (_unit == null &&
            !_values.values.any((v) => (unit - v).abs() < _epsilon)) ||
        (_total - unit * size).abs() > _epsilon) {
      _invalid();
    }
    _index = 0;
    _unit = null;
    _total = 0;
    _open = false;
    _bracket = null;
  }

  bool marker(XmlElement element) {
    switch (element.name.local) {
      case 'Tuplet':
        if (_open) _invalid();
        _ratio(_text(element, 'actualNotes'), _text(element, 'normalNotes'));
        final base = _text(element, 'baseNote');
        if (base != null && !_values.containsKey(base)) _invalid();
        _open = true;
        _unit = _values[base];
        return true;
      case 'endTuplet':
        if (!_open) _invalid();
        _close();
        return true;
    }
    return false;
  }

  (double, int?) native(XmlElement event, double measureLength) {
    if (event.getElement('Tuplet') != null) _invalid();
    final value = MuseScoreParser._nativeDuration(event, measureLength);
    if (!_open) return (value, null);
    if (_text(event, 'durationType') == 'measure') _invalid();
    _add(value);
    return (value * normal / size, _index++);
  }

  double _dot(int n) => switch (n) {
    0 => 1,
    1 => 1.5,
    2 => 1.75,
    _ => _invalid(),
  };

  int? musicXml(XmlElement event, double duration, {bool chord = false}) {
    final mod = event.getElement('time-modification');
    final brackets = event.findAllElements('tuplet');
    if (mod == null) {
      if (brackets.isNotEmpty || (!chord && _index != 0)) _invalid();
      return null;
    }
    _ratio(_text(mod, 'actual-notes'), _text(mod, 'normal-notes'));
    if (event.findElements('time-modification').length != 1 ||
        brackets.length > 1) {
      _invalid();
    }
    final face = duration * size / normal;
    final undotted = face / _dot(event.findElements('dot').length);
    final type = _text(event, 'type');
    if (!_values.values.any((v) => (v - undotted).abs() < _epsilon) ||
        (type != null && ((_values[type] ?? 0) - undotted).abs() > _epsilon)) {
      _invalid();
    }
    if (chord) return null;
    if (_text(mod, 'normal-type') case final base?) {
      final unit =
          (_values[base] ?? 0) * _dot(mod.findElements('normal-dot').length);
      if (unit == 0 || (_unit != null && (_unit! - unit).abs() > _epsilon)) {
        _invalid();
      }
      _unit = unit;
    } else if (mod.getElement('normal-dot') != null) {
      _invalid();
    }
    bool end = false;
    if (brackets.firstOrNull case final marker?) {
      final number = marker.getAttribute('number') ?? '1';
      switch (marker.getAttribute('type')) {
        case 'start' when _index == 0:
          _bracket = number;
        case 'stop' when _bracket == number:
          end = true;
        default:
          _invalid();
      }
    }
    // Without a bracket or declared base, accept only the traditional
    // equal-value group. A quarter followed by an eighth may share one
    // triplet bracket, but could also start separate groups.
    if (_bracket == null && _unit == null) {
      _unit = face;
      _equalOnly = true;
    }
    if (_equalOnly && (_unit! - face).abs() > _epsilon) _invalid();
    _add(face);
    final result = _index++;
    if (end ||
        (_bracket == null && (_total - size * _unit!).abs() < _epsilon)) {
      _close();
      _equalOnly = false;
    }
    return result;
  }

  bool _equalOnly = false;

  void finish([List<ScoreNote>? notes]) {
    if (_open || _index != 0) _invalid();
    if (notes == null) return;
    for (int i = 0; i < notes.length; i++) {
      if (notes[i].tupletIndex != 0) continue;
      int end = i + 1;
      while (end < notes.length && notes[end].tupletIndex == end - i) {
        end++;
      }
      if (end - i != notes[i].tupletSize) {
        for (int j = i; j < end; j++) {
          notes[j] = notes[j].copyForScore(tupletCount: end - i);
        }
      }
      i = end - 1;
    }
  }
}
