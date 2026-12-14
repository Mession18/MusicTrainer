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
  bool _open = false;
  String? _bracket;

  Never _invalid() => throw FormatException(
    '第 $bar 小节的连音组无法还原。支持同小节等时值的三连音（3:2）、五连音（5:4）、六连音（6:4）和七连音（7:4）。',
  );

  bool marker(XmlElement element) {
    switch (element.name.local) {
      case 'Tuplet':
        if (_open) _invalid();
        _ratio(
          element.getElement('actualNotes')?.innerText.trim(),
          element.getElement('normalNotes')?.innerText.trim(),
        );
        final base = element.getElement('baseNote')?.innerText.trim();
        if (base != null && !_values.containsKey(base)) _invalid();
        _open = true;
        _unit = _values[base];
        return true;
      case 'endTuplet':
        if (!_open || _index != size) _invalid();
        _index = 0;
        _unit = null;
        _open = false;
        return true;
    }
    return false;
  }

  (double, int?) native(XmlElement event, double measureLength) {
    if (event.getElement('Tuplet') != null) _invalid();
    final value = MuseScoreParser._nativeDuration(event, measureLength);
    if (!_open) return (value, null);
    if (_index >= size ||
        !_values.containsValue(value) ||
        event.getElement('durationType')?.innerText.trim() == 'measure') {
      _invalid();
    }
    _unit ??= value;
    if (_unit != value) _invalid();
    return (value * normal / size, _index++);
  }

  int? musicXml(XmlElement event, double duration, {bool chord = false}) {
    final mod = event.getElement('time-modification');
    final brackets = event.findAllElements('tuplet');
    if (mod == null) {
      if (brackets.isNotEmpty || (!chord && _index != 0)) _invalid();
      return null;
    }
    _ratio(
      mod.getElement('actual-notes')?.innerText.trim(),
      mod.getElement('normal-notes')?.innerText.trim(),
    );
    if (event.findElements('time-modification').length != 1 ||
        mod.getElement('normal-dot') != null ||
        event.getElement('dot') != null ||
        brackets.length > 1) {
      _invalid();
    }
    final face = duration * size / this.normal;
    final type = event.getElement('type')?.innerText.trim();
    final normal = mod.getElement('normal-type')?.innerText.trim();
    if (!_values.values.any((v) => (v - face).abs() < 1e-6) ||
        (type != null && ((_values[type] ?? 0) - face).abs() > 1e-6) ||
        (normal != null && ((_values[normal] ?? 0) - face).abs() > 1e-6)) {
      _invalid();
    }
    if (chord) return null;
    _unit ??= duration;
    if ((duration - _unit!).abs() > 1e-6) _invalid();
    if (brackets.firstOrNull case final marker?) {
      final number = marker.getAttribute('number') ?? '1';
      switch (marker.getAttribute('type')) {
        case 'start' when _index == 0:
          _bracket = number;
        case 'stop' when _index == size - 1 && _bracket == number:
          _bracket = null;
        default:
          _invalid();
      }
    }
    final result = _index++;
    if (_index == size) {
      if (_bracket != null) _invalid();
      _unit = null;
      _index = 0;
    }
    return result;
  }

  void finish() {
    if (_open || _index != 0) _invalid();
  }
}
