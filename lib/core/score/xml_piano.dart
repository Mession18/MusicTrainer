part of 'musescore_parser.dart';

const _epsilon = 1e-6;

String? _text(XmlElement? element, String tag) =>
    element?.getElement(tag)?.innerText.trim();

double? _fraction(String fraction) {
  final pair = fraction.split('/');
  if (pair.length == 2) {
    final n = int.tryParse(pair.first);
    final d = int.tryParse(pair.last);
    if (n != null && d != null && d > 0) return 4.0 * n / d;
  }
  return null;
}

double? _barLength(XmlElement measure, double expected) {
  final len = measure.getAttribute('len');
  if (len == null) return expected;
  final value = _fraction(len);
  if (value == null || value < 1 / 4096 || value > expected + _epsilon) {
    return null;
  }
  return value;
}

final _pianoName = RegExp(
  r'(?:\b(?:piano|pianoforte|fortepiano|klavier|pno|flügel)\b|钢琴|鋼琴|ピアノ|피아노)',
  caseSensitive: false,
);

// A pair of staves or a polyphonic voice alone does not identify a piano.
// Program 0 is also a common default on unnamed native tracks.
bool _isPiano(XmlElement part, bool native) {
  String? sound(XmlElement instrument) {
    final code = _text(instrument, 'instrumentId');
    return code == null || code.isEmpty ? instrument.getAttribute('id') : code;
  }

  final Iterable<String?> ids = native
      ? part.findElements('Instrument').map(sound)
      : part.findAllElements('instrument-sound').map((e) => e.innerText);
  final codes = ids.nonNulls.where((e) => e.trim().isNotEmpty);
  final otherInstrument = RegExp(
    r'accordion|手风琴|cello|提琴|violin|viola',
    caseSensitive: false,
  );
  if (codes.isNotEmpty) {
    return codes.every(
      (id) => _pianoName.hasMatch(id) && !otherInstrument.hasMatch(id),
    );
  }
  final descriptions = [
    for (final tag
        in native
            ? ['trackName', 'longName', 'shortName']
            : ['instrument-name', 'part-name', 'part-abbreviation'])
      for (final n in part.findAllElements(tag)) n.innerText.trim(),
  ].join(' ');
  if (otherInstrument.hasMatch(descriptions)) return false;
  if (_pianoName.hasMatch(descriptions)) return true;
  // A courtesy/default MIDI program must not relabel a named instrument.
  final generic = RegExp(
    r'^(?:(?:part|instrument|staff|track|p|伴奏|分谱)?[\d\s.\-]*)$',
    caseSensitive: false,
  );
  if (!generic.hasMatch(descriptions.trim())) return false;
  final programs = part
      .findAllElements('midi-program')
      .map((e) => int.tryParse(e.innerText.trim()) ?? 0);
  return !native &&
      programs.isNotEmpty &&
      programs.every((p) => p >= 1 && p <= 6);
}

class _XmlPiano {
  final int index;
  final XmlElement staff;
  final bool native;
  final String label;
  late final int elements = staff.descendants.whereType<XmlElement>().length;

  _XmlPiano(this.index, this.staff, this.native, String? name)
    : label = '分谱 ${index + 1} · ${name == null || name.isEmpty ? '钢琴' : name}';
}

/// Track results, including rejected parts, belong to the entire timeline.
/// The same number of quarter notes can mean different meters (2/2 and 4/4).
class _XmlPianos {
  final List<_XmlPiano> tracks;
  _XmlPianos(this.tracks);

  final _cache = <String, Map<int, (PianoPart?, String?)>>{};
  // A large keyboard should never be expanded 128 times if the other
  // staves disagree on timing. Bound all uncached passes per document.
  int _remainingElements = 1500000;

  PianoSources forMelody(
    int index,
    List<ScoreMeasure> bars,
    List<String> warnings,
  ) {
    if (tracks.isEmpty) return const PianoSources();
    final key = StringBuffer();
    for (final bar in bars) {
      final end = bar.startBeat + bar.actualDurationBeats;
      key.write(
        '${bar.timeSignatureNumerator}/${bar.timeSignatureDenominator}@${(end * 1e6).round()},',
      );
    }
    final grid = _cache.putIfAbsent(key.toString(), () => {});
    final sources = <PianoPart>[];
    for (final track in tracks) {
      if (track.index == index) continue;
      final (part, warning) = grid.putIfAbsent(track.index, () {
        if (track.elements > _remainingElements) {
          return (null, '${track.label} 未用作钢琴伴奏。合奏分谱时值差异过多，请按乐章拆分。');
        }
        _remainingElements -= track.elements;
        try {
          final notes = _PianoReader().read(track.staff, track.native, bars);
          return (
            PianoPart(
              'staff-${track.index}',
              track.label,
              notes,
              keyboard: true,
            ),
            null,
          );
        } on FormatException catch (e) {
          return (null, '${track.label} 未用作钢琴伴奏。${e.message}');
        }
      });
      if (warning != null) warnings.add(warning);
      if (part != null) sources.add(part);
    }
    return PianoSources(sources);
  }
}

typedef _Key = ({
  int pitch,
  double start,
  double duration,
  String staff,
  String voice,
  double? velocity,
  double offset,
  bool tied,
  bool continues,
});

class _PianoReader {
  final _notes = <_Key>[];
  final _marks = <({double at, String? staff, double velocity})>[];
  int _divisions = 1;
  late ScoreMeasure _bar;
  double get _length => _bar.actualDurationBeats;

  Never _bad(String message) =>
      throw FormatException('第 ${_bar.number} 小节$message。');

  List<PianoNote> read(XmlElement part, bool native, List<ScoreMeasure> grid) {
    final measures = part.findElements(native ? 'Measure' : 'measure').toList();
    if (measures.length != grid.length) {
      throw const FormatException('伴奏与旋律的小节数不一致。');
    }
    for (final (i, measure) in measures.indexed) {
      _bar = grid[i];
      final meter = measure
          .findAllElements(native ? 'TimeSig' : 'time')
          .firstOrNull;
      if (meter != null) {
        final top = int.tryParse(_text(meter, native ? 'sigN' : 'beats') ?? '');
        final bottom = int.tryParse(
          _text(meter, native ? 'sigD' : 'beat-type') ?? '',
        );
        if (top != _bar.timeSignatureNumerator ||
            bottom != _bar.timeSignatureDenominator) {
          _bad('伴奏与旋律拍号不符');
        }
      }
      if (native) {
        _native(measure);
      } else {
        _musicXml(measure);
      }
    }
    if (_notes.isEmpty) throw const FormatException('没有可播放的钢琴音符。');
    return _render();
  }

  void _check(double position) {
    if (!position.isFinite ||
        position < -_epsilon ||
        position > _length + _epsilon) {
      _bad('伴奏与旋律时值不符');
    }
  }

  double _duration(XmlElement e) {
    final d = (double.tryParse(_text(e, 'duration') ?? '') ?? 0) / _divisions;
    if (!d.isFinite || d <= 0) _bad('伴奏时值无效');
    return d;
  }

  static double? _dynamic(String? symbol) => const {
    'pppp': .15,
    'ppp': .24,
    'pp': .34,
    'p': .45,
    'mp': .54,
    'mf': .64,
    'f': .75,
    'ff': .85,
    'fff': .95,
    'ffff': 1.0,
  }[symbol];

  double? _percent(String? input) {
    if (input == null) return null;
    final value = double.tryParse(input);
    if (value == null || !value.isFinite || value < 0) _bad('力度无效');
    // MusicXML expresses dynamics as a percentage of MIDI forte (90).
    return (value * .9 / 127).clamp(0.0, 1.0);
  }

  void _musicXml(XmlElement measure) {
    double cursor = 0;
    ({double start, double duration, String staff, String voice})? chord;
    final groups = <(String, String), _Triplets>{};
    for (final e in measure.childElements) {
      final tag = e.name.local;
      switch (tag) {
        case 'attributes':
          if (e.getElement('transpose') != null) _bad('含移调声部');
          final div = _text(e, 'divisions');
          if (div != null) {
            final value = int.tryParse(div) ?? 0;
            if (value <= 0 || (cursor > _epsilon && value != _divisions)) {
              _bad('伴奏时值单位无法还原');
            }
            _divisions = value;
          }
        case 'backup':
        case 'forward':
          cursor += (tag == 'backup' ? -1 : 1) * _duration(e);
          _check(cursor);
          chord = null;
        case 'direction':
        case 'sound':
          final sound = tag == 'sound' ? e : e.getElement('sound');
          final symbol = e
              .findAllElements('dynamics')
              .firstOrNull
              ?.childElements
              .firstOrNull
              ?.name
              .local;
          final level =
              _percent(sound?.getAttribute('dynamics')) ?? _dynamic(symbol);
          if (level != null) {
            final offset = double.tryParse(
              _text(sound, 'offset') ?? _text(e, 'offset') ?? '0',
            );
            if (offset == null || !offset.isFinite) _bad('力度位置无法还原');
            final at = cursor + offset / _divisions;
            _check(at);
            _marks.add((
              at: _bar.startBeat + at,
              staff: _text(e, 'staff'),
              velocity: level,
            ));
          }
        case 'note':
          if (e.getElement('grace') != null) _bad('含暂不支持的倚音');
          final isChord = e.getElement('chord') != null;
          final d = _duration(e);
          final rest = e.getElement('rest') != null;
          final voice =
              _text(e, 'voice') ?? (isChord ? chord?.voice : null) ?? '1';
          final staff =
              _text(e, 'staff') ?? (isChord ? chord?.staff : null) ?? '1';
          final group = groups.putIfAbsent((
            staff,
            voice,
          ), () => _Triplets(_bar.number));
          group.musicXml(e, d, chord: isChord);
          final double start;
          if (isChord) {
            if (chord == null ||
                rest ||
                d > chord.duration + _epsilon ||
                voice != chord.voice) {
              _bad('和弦缺少有效起点');
            }
            start = chord.start;
          } else {
            start = cursor;
            chord = rest
                ? null
                : (start: start, duration: d, staff: staff, voice: voice);
            cursor += d;
            _check(cursor);
          }
          if (rest) continue;
          final pitch = e.getElement('pitch');
          final natural = const {
            'C': 0,
            'D': 2,
            'E': 4,
            'F': 5,
            'G': 7,
            'A': 9,
            'B': 11,
          }[_text(pitch, 'step')?.toUpperCase()];
          final octave = int.tryParse(_text(pitch, 'octave') ?? '');
          final alter = double.tryParse(_text(pitch, 'alter') ?? '0');
          if (natural == null ||
              octave == null ||
              alter == null ||
              !alter.isFinite ||
              alter != alter.roundToDouble()) {
            _bad('钢琴音高无法识别');
          }
          final key = (octave + 1) * 12 + natural + alter.toInt();
          final ties = {
            for (final t in [
              ...e.findElements('tie'),
              ...e.findAllElements('tied'),
            ])
              t.getAttribute('type'),
          };
          _add((
            pitch: key,
            start: _bar.startBeat + start,
            duration: d,
            staff: staff,
            voice: voice,
            velocity: _percent(e.getAttribute('dynamics')),
            offset: 0.0,
            tied: ties.contains('stop') || ties.contains('continue'),
            continues: ties.contains('start') || ties.contains('continue'),
          ));
      }
    }
    for (final g in groups.values) {
      g.finish();
    }
  }

  void _native(XmlElement measure) {
    final len = _barLength(measure, _bar.durationBeats);
    if (len == null ||
        measure.getAttribute('len') != null &&
            (len - _length).abs() > _epsilon) {
      _bad('伴奏与旋律小节长度不符');
    }
    final voices = measure.findElements('voice').toList();
    if (voices.isEmpty) voices.add(measure);
    for (final (i, voice) in voices.indexed) {
      final group = _Triplets(_bar.number);
      double cursor = 0;
      for (final event in voice.childElements) {
        if (group.marker(event)) continue;
        switch (event.name.local) {
          case 'location':
            final shift = _fraction(_text(event, 'fractions') ?? '');
            if (shift == null) _bad('小节内的时间位置无法识别');
            cursor += shift;
            _check(cursor);
          case 'Dynamic':
            final value = int.tryParse(_text(event, 'velocity') ?? '') ?? 0;
            final level = value > 0
                ? (value / 127).clamp(0.0, 1.0)
                : _dynamic(_text(event, 'subtype'));
            if (level != null) {
              _marks.add((
                at: _bar.startBeat + cursor,
                staff: null,
                velocity: level,
              ));
            }
          case 'Chord':
          case 'Rest':
            final (d, _) = group.native(event, _length);
            _check(cursor + d);
            if (event.name.local == 'Chord') {
              if (event.childElements.any(
                (n) =>
                    n.name.local.startsWith('grace') ||
                    const [
                      'acciaccatura',
                      'appoggiatura',
                    ].contains(n.name.local),
              )) {
                _bad('含暂不支持的倚音');
              }
              final members = event.findElements('Note');
              if (members.isEmpty) _bad('含空和弦');
              for (final n in members) {
                final pitch = int.tryParse(_text(n, 'pitch') ?? '') ?? -1;
                final spanners = n
                    .findElements('Spanner')
                    .where((s) => s.getAttribute('type') == 'Tie');
                final user = _text(n, 'veloType') == 'user';
                final level = double.tryParse(_text(n, 'velocity') ?? '');
                if (level != null && !level.isFinite) _bad('力度无效');
                _add((
                  pitch: pitch,
                  start: _bar.startBeat + cursor,
                  duration: d,
                  staff: '1',
                  voice: '$i',
                  velocity: user && level != null ? level / 127 : null,
                  offset: user ? 0.0 : (level ?? 0) / 100,
                  tied: spanners.any((s) => s.getElement('prev') != null),
                  continues:
                      n.getElement('Tie') != null ||
                      spanners.any((s) => s.getElement('next') != null),
                ));
              }
            }
            cursor += d;
          case 'MeasureRepeat':
          case 'RepeatMeasure':
            _bad('含未展开的小节重复记号');
        }
      }
      group.finish();
    }
  }

  void _add(_Key key) {
    if (key.pitch < 21 || key.pitch > 108) _bad('含钢琴音域 A0–C8 以外的音符');
    if (_notes.length >= 60000) _bad('之后音符过多，请按乐章拆分');
    _notes.add(key);
  }

  List<PianoNote> _render() {
    // A backup can place a second voice before a dynamic in the first voice.
    // Apply markings in performance order, not in XML serialization order.
    _notes.sort((a, b) => a.start.compareTo(b.start));
    _marks.sort((a, b) => a.at.compareTo(b.at));
    final levels = <String, double>{};
    var level = .63;
    var pointer = 0;
    final previous = <(String, String, int), ({int index, bool continues})>{};
    final result = <PianoNote>[];
    for (final n in _notes) {
      while (pointer < _marks.length &&
          _marks[pointer].at <= n.start + _epsilon) {
        final m = _marks[pointer++];
        if (m.staff == null) {
          levels.clear();
          level = m.velocity;
        } else {
          levels[m.staff!] = m.velocity;
        }
      }
      final key = (n.staff, n.voice, n.pitch);
      final prev = previous[key];
      if (prev != null && (n.tied || prev.continues)) {
        final onset = result[prev.index];
        if ((onset.startBeat + onset.durationBeats - n.start).abs() <
            _epsilon) {
          result[prev.index] = PianoNote(
            n.pitch,
            onset.startBeat,
            n.start + n.duration - onset.startBeat,
            velocity: onset.velocity,
          );
          previous[key] = (index: prev.index, continues: n.continues);
          continue;
        }
      }
      final velocity =
          (n.velocity ?? levels[n.staff] ?? level) * (1 + n.offset);
      previous[key] = (index: result.length, continues: n.continues);
      result.add(
        PianoNote(
          n.pitch,
          n.start,
          n.duration,
          velocity: velocity.clamp(0.0, 1.0),
        ),
      );
    }
    return List.unmodifiable(result);
  }
}
