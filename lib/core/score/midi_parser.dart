import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'import_part.dart';
import 'piano_part.dart';
import 'score_model.dart';

const _bad = FormatException('MIDI 数据不完整或格式不正确，请重新导出标准 MIDI 文件。');
const _tooLong = FormatException('这份 MIDI 太长，请按曲目或乐章拆分后再导入。');

class _Reader {
  final Uint8List data;
  int position = 0;
  _Reader(this.data);
  int get remaining => data.length - position;
  int byte() {
    if (remaining < 1) throw _bad;
    return data[position++];
  }

  int value() {
    final n = byte();
    if (n >= 128) throw _bad;
    return n;
  }

  int word() => byte() * 256 + byte();
  int size() => word() * 65536 + word();

  Uint8List take(int n) {
    if (n > remaining || n < 0) throw _bad;
    final from = position;
    position += n;
    return Uint8List.sublistView(data, from, position);
  }

  int delta() {
    var result = 0;
    for (int i = 0; i < 4; i++) {
      final b = byte();
      result = result * 128 + (b & 127);
      if (b < 128) return result;
    }
    throw _bad;
  }
}

typedef _Event = ({int start, int end, int pitch, int velocity, bool pedal});
typedef _Meter = ({int top, int bottom});

class _Line {
  final int track, channel;
  final active = <int, Queue<(int, int)>>{};
  final dampers = SplayTreeMap<int, bool>();
  String get key => '$track-$channel';
  final events = <_Event>[];
  int? program;
  _Line(this.track, this.channel);

  void press(int note, int time, int velocity) {
    (active[note] ??= Queue<(int, int)>()).addLast((time, velocity));
  }

  void release(int note, int time, bool pedal) {
    final onsets = active[note];
    if (onsets == null || onsets.isEmpty) return;
    final (start, velocity) = onsets.removeFirst();
    if (time > start) {
      events.add((
        start: start,
        end: time,
        pitch: note,
        velocity: velocity,
        pedal: pedal,
      ));
    }
  }

  // Keep chord members, velocities and damper tails only in the backing
  // track. Re-striking the same key terminates its previous resonance.
  List<PianoNote> backing(int division) {
    final output = <PianoNote>[];
    final next = <int, int>{};
    for (final event in events.reversed) {
      if (event.pitch < 21 || event.pitch > 108) continue;
      var stop = event.end;
      if (event.pedal) {
        stop = dampers.firstKeyAfter(stop - 1) ?? stop;
      }
      stop = math.min(stop, next[event.pitch] ?? stop);
      next[event.pitch] = event.start;
      if (stop > event.start) {
        output.add(
          PianoNote(
            event.pitch,
            event.start / division,
            (stop - event.start) / division,
            velocity: event.velocity / 127,
          ),
        );
      }
    }
    return output.reversed.toList(growable: false);
  }
}

/// Standard MIDI Files (SMF 0/1, PPQN). Format 1 has a common clock.
/// Channel numbers are local to their track for the purpose of choosing
/// a part. Only actual key events contribute to the monophonic melody.
class MidiParser {
  final Map<int, String> _titles = {};
  final _lines = <(int, int), _Line>{};
  final _meters = SplayTreeMap<int, _Meter>();
  final _tempos = SplayTreeMap<int, int>();
  // Type 1 files can have hundreds of tracks sharing a dense conductor
  // timeline. Build it once and share the original immutable points.
  static const _maxChanges = 4096;
  late final _clock = _tempoClock();
  int _remainingChanges = 131072;
  int? _firstAdjustedTick;
  final _keys = SplayTreeMap<int, ({int fifths, bool minor})>();
  int _eventCount = 0, _noteCount = 0;
  late int _division;
  late int _format;
  late String _title;
  final _bends = <(int, int)>{};
  final _backing = <PianoPart>[];
  int _expanded = 0;

  final ScoreRange _range;
  MidiParser._(this._range);

  List<TempoChange> _tempoClock() {
    _tempos.putIfAbsent(0, () => 500000);
    final points = <TempoChange>[];
    for (final e in _tempos.entries) {
      final raw = 60000000 / e.value;
      final bpm = raw.clamp(10.0, 300.0);
      if (bpm != raw) _firstAdjustedTick ??= e.key;
      if (points.isNotEmpty && points.last.bpm == bpm) continue;
      points.add(TempoChange(e.key / _division, bpm));
      if (points.length >= _maxChanges + 2) break;
    }
    return points;
  }

  List<TempoChange> _tempoFor(int endTick, double raw, List<String> notices) {
    final clock = _clock;
    final end = endTick / _division;
    final bpm = raw.clamp(10.0, 300.0);
    if (raw != bpm) {
      notices.add('练习速度已调整为 ${bpm.round()} BPM');
    } else if (_firstAdjustedTick != null && _firstAdjustedTick! < endTick) {
      notices.add('超出范围的速度已限制在 10–300 BPM');
    }
    var lo = 0, hi = clock.length;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (clock[mid].beat < end) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    // The user's baseline remains the rate at the first played note.
    // Explicitly restore the earlier rate when playing from the intro.
    final first = clock.first.bpm == bpm ? 1 : 0;
    if (first == lo) return const [];
    final count = lo - first;
    if (count > _maxChanges || count > _remainingChanges) {
      notices.add('变速标记过密，按入奏速度练习');
      return const [];
    }
    _remainingChanges -= count;
    final result = clock.sublist(first, lo);
    var seconds = 0.0, cursor = 0.0, current = bpm;
    for (final point in result) {
      seconds += (point.beat - cursor) * 60 / current;
      current = point.bpm;
      cursor = point.beat;
    }
    if (seconds + (end - cursor) * 60 / current > 3600) {
      notices.add('跟随变速将超过一小时，按入奏速度练习');
      return const [];
    }
    notices.add('已读取 ${result.length - (first == 0 ? 1 : 0)} 处变速');
    return result;
  }

  static List<ImportPart> parse(
    Uint8List bytes,
    String name, {
    int minMidi = 36,
    int maxMidi = 84,
    ScoreClef defaultClef = ScoreClef.bass,
    // MIDI playback events already encode each performed pass.
    bool expandRepeats = true,
  }) => MidiParser._(
    ScoreRange(minMidi, maxMidi, defaultClef),
  )._read(_Reader(bytes), name);

  List<ImportPart> _read(_Reader input, String name) {
    if (input.size() != 0x4d546864) throw _bad;
    final header = _Reader(input.take(input.size()));
    _format = header.word();
    final count = header.word();
    _division = header.word();
    if (_format > 1 || _division >= 32768) {
      throw const FormatException('请导出标准 MIDI 0 或 1 型，使用每四分音符计时（PPQ）。');
    }
    if (_division == 0 || count == 0 || _format == 0 && count != 1) throw _bad;
    if (count > 256) throw _tooLong;
    for (int i = 0; i < count;) {
      final id = input.size();
      final chunk = input.take(input.size());
      if (id == 0x4d54726b) _readTrack(_Reader(chunk), i++);
    }
    final fallback = name.replaceFirst(
      RegExp(r'\.midi?$', caseSensitive: false),
      '',
    );
    _title = _format == 1 && !_lines.keys.any((k) => k.$1 == 0)
        ? _titles[0] ?? fallback
        : fallback;
    if (_title.isEmpty) _title = 'MIDI 练习';
    _meters.putIfAbsent(0, () => (top: 4, bottom: 4));
    final parts = <ImportPart>[];
    for (final line in _lines.values) {
      if (line.channel == 9) continue;
      final title = _titles[line.track];
      final instrument = switch (line.program) {
        42 => '大提琴',
        40 => '小提琴',
        41 => '中提琴',
        43 => '低音提琴',
        0 || 1 || 2 || 3 => '钢琴',
        _ => null,
      };
      final label = [
        '轨 ${line.track + 1} · 通道 ${line.channel + 1}',
        if (title != null && title != _title) title,
        if (instrument != null && title != instrument) instrument,
      ].join(' · ');
      if (line.active.values.any((q) => q.isNotEmpty)) {
        parts.add(ImportPart.unsupported(label, '有音符缺少结束事件，请重新导出该音轨。'));
        continue;
      }
      final events = line.events;
      if (events.isEmpty) continue;
      events.sort(
        (a, b) => a.start != b.start
            ? a.start.compareTo(b.start)
            : b.pitch.compareTo(a.pitch),
      );
      final accompaniment = line.backing(_division);
      if (accompaniment.isNotEmpty) {
        _backing.add(
          PianoPart(
            line.key,
            label,
            accompaniment,
            keyboard:
                (line.program != null && line.program! <= 7) ||
                RegExp(
                  r'piano|钢琴|klavier|pianoforte',
                  caseSensitive: false,
                ).hasMatch(label),
          ),
        );
      }
      // Tiny overlaps are common when a sequencer humanises note lengths.
      final tolerance = (_division / 32).round();
      final poly = Iterable<int>.generate(events.length - 1, (i) => i + 1).any(
        (i) =>
            events[i].start == events[i - 1].start ||
            events[i - 1].end - events[i].start > tolerance,
      );
      for (final choice in poly ? ['high', 'low'] : ['solo']) {
        final side = switch (choice) {
          'high' => ' · 取高音',
          'low' => ' · 取低音',
          _ => '',
        };
        try {
          parts.add(_render(line, choice, '$label$side'));
        } on FormatException catch (e) {
          if (_expanded > 60000) rethrow;
          parts.add(ImportPart.unsupported('$label$side', e.message));
        }
      }
    }
    if (parts.isEmpty) {
      throw const FormatException('没有找到可练习的旋律。鼓组通道、空轨和纯控制事件不会导入。');
    }
    return parts;
  }

  void _readTrack(_Reader r, int index) {
    var tick = 0;
    int? running;
    final programs = <int, int>{};
    final pedals = <int>{};
    while (r.remaining > 0) {
      if (++_eventCount > 250000) throw _tooLong;
      tick += r.delta();
      final first = r.byte();
      final status = first >= 128 ? first : running;
      if (status == null) throw _bad;
      if (status >= 0xf0) {
        running = null;
        if (status == 0xff) {
          final type = r.byte();
          final data = r.take(r.delta());
          if (type == 0x2f) {
            if (data.isNotEmpty) throw _bad;
            break;
          }
          if (type == 3 && data.isNotEmpty) {
            final text = utf8
                .decode(data.take(256).toList(), allowMalformed: true)
                .replaceAll(RegExp(r'[\x00-\x1f]'), ' ')
                .trim();
            if (text.isNotEmpty) _titles[index] = text;
          } else if (type == 0x51) {
            if (data.length != 3) throw _bad;
            final micros = data[0] * 65536 + data[1] * 256 + data[2];
            if (micros == 0) throw _bad;
            _tempos[tick] = micros;
          } else if (type == 0x58) {
            if (data.length < 2 || data[0] < 1 || data[0] > 32 || data[1] > 5) {
              throw const FormatException('该 MIDI 的拍号暂不支持。');
            }
            _meters[tick] = (top: data[0], bottom: 1 << data[1]);
          } else if (type == 0x59 && data.length == 2) {
            _keys[tick] = (fifths: data[0].toSigned(8), minor: data[1] == 1);
          }
        } else if (status == 0xf0 || status == 0xf7) {
          r.take(r.delta());
        } else {
          throw _bad;
        }
        continue;
      }
      running = status;
      final kind = status >> 4, channel = status & 15;
      final a = first >= 128 ? r.value() : first;
      final b = kind == 12 || kind == 13 ? 0 : r.value();
      if (kind == 12) programs[channel] = a;
      if (kind == 14 && (a != 0 || b != 64)) _bends.add((index, channel));
      if (channel == 9) continue;
      final key = (index, channel);
      if (kind == 11 && a == 64) {
        if (b >= 64) {
          pedals.add(channel);
        } else if (pedals.remove(channel)) {
          _lines[key]?.dampers[tick] = true;
        }
      }
      if (kind != 8 && kind != 9) continue;
      if (kind == 9 && b != 0) {
        if (++_noteCount > 50000) throw _tooLong;
        final line = _lines.putIfAbsent(
          key,
          () => _Line(index, channel)..program = programs[channel],
        );
        line.press(a, tick, b);
      } else {
        _lines[key]?.release(a, tick, pedals.contains(channel));
      }
    }
    for (final channel in pedals) {
      _lines[(index, channel)]?.dampers[tick] = true;
    }
  }

  List<_Event> _melody(_Line line, String choice) {
    final output = <_Event>[];
    for (final event in line.events) {
      if (output.isNotEmpty) {
        final previous = output.last;
        final gap = event.start - previous.end;
        final lessImportant = choice == 'high'
            ? event.pitch < previous.pitch
            : event.pitch > previous.pitch;
        if (event.start == previous.start) {
          if (lessImportant ||
              (event.pitch == previous.pitch && previous.end >= event.end)) {
            continue;
          }
          output.removeLast();
        } else if (gap < -(_division / 32).round() &&
            lessImportant &&
            choice != 'solo') {
          continue;
        } else if (gap < 0 ||
            (gap > 0 &&
                gap <= _division / 16 &&
                gap * 4 <= previous.end - previous.start)) {
          // Retain the attack grid, remove short release gaps, and truncate
          // the previous pitch when the new melodic attack takes precedence.
          output.last = (
            start: previous.start,
            end: event.start,
            pitch: previous.pitch,
            velocity: previous.velocity,
            pedal: previous.pedal,
          );
        }
      }
      output.add(event);
    }
    return output;
  }

  // MIDI has no printed tuplet brackets. Require the original key lengths
  // and attacks to match exactly, before gap closing or overlap trimming.
  bool _triplet(
    List<_Event> raw,
    List<_Event> melody,
    int index,
    double barStart,
    double barEnd,
  ) {
    if (index + 2 >= melody.length) return false;
    final onset = melody[index].start;
    final ticks = melody[index].end - onset;
    // Equal 16ths, eighths, quarters or halves in the time of two.
    if (ticks * 6 % _division != 0 ||
        !const {1, 2, 4, 8}.contains(ticks * 6 ~/ _division)) {
      return false;
    }
    final group = ticks * 3;
    final offset = (onset - barStart * _division) / group;
    if (offset < -1e-8 ||
        (offset - offset.round()).abs() > 1e-8 ||
        onset + group > barEnd * _division + 1e-8) {
      return false;
    }
    for (var i = 0; i < 3; i++) {
      final e = melody[index + i];
      if (raw[index + i] != e ||
          e.pedal ||
          e.start != onset + i * ticks ||
          e.end - e.start != ticks) {
        return false;
      }
    }
    return true;
  }

  ImportPart _render(_Line line, String choice, String label) {
    final events = _melody(line, choice);
    final low = events.map((e) => e.pitch).reduce(math.min);
    final high = events.map((e) => e.pitch).reduce(math.max);
    final minOct = ((_range.minMidi - low) / 12).ceil(),
        maxOct = ((_range.maxMidi - high) / 12).floor();
    if (minOct > maxOct) {
      throw FormatException('这条旋律的音域无法整体移入 ${_range.label}，请缩小音域或另选分轨。');
    }
    final octave = 0.clamp(minOct, maxOct);
    final atEntry = _tempos.lastKeyBefore(events.first.start + 1);
    final tempo = atEntry == null ? 500000 : _tempos[atEntry]!;
    final raw = 60000000 / tempo;
    final bpm = raw.clamp(10.0, 300.0);
    if (events.last.end * 60 / (_division * bpm) > 3600) throw _tooLong;
    final notices = <String>[
      if (choice != 'solo')
        '有重叠音，单声部预览取${choice == 'high' ? '高' : '低'}音旋律，请听示范核对',
      if (octave != 0)
        '已整体${octave > 0 ? '升' : '降'} ${octave.abs()} 个八度以适应 ${_range.label} 音域',
      if (_bends.contains((line.track, line.channel))) '忽略弯音',
    ];
    const sharp = [
      'C',
      'C#',
      'D',
      'D#',
      'E',
      'F',
      'F#',
      'G',
      'G#',
      'A',
      'A#',
      'B',
    ];
    const flat = [
      'C',
      'Db',
      'D',
      'Eb',
      'E',
      'F',
      'Gb',
      'G',
      'Ab',
      'A',
      'Bb',
      'B',
    ];
    final signature = _keys.entries
        .where((e) => e.key <= events.first.start)
        .lastOrNull
        ?.value;
    final pitches = (signature?.fifths ?? 0) < 0 ? flat : sharp;
    final bars = <ScoreMeasure>[];
    final changes = _meters.entries.toList();
    int serial = 0, at = 0, meterIndex = 0;
    double start = 0;
    final finish = events.last.end / _division;
    while (start < finish - 1e-8) {
      if (bars.length >= 4096) throw _tooLong;
      while (meterIndex + 1 < changes.length &&
          changes[meterIndex + 1].key / _division <= start + 1e-8) {
        meterIndex++;
      }
      final meter = changes[meterIndex].value;
      final barEnd = start + meter.top * 4 / meter.bottom;
      final limit = math.min(
        finish,
        meterIndex + 1 < changes.length
            ? math.min(barEnd, changes[meterIndex + 1].key / _division)
            : barEnd,
      );
      final bar = bars.length + 1;
      final notes = <ScoreNote>[];
      var cursor = start;
      void emit(
        double end,
        int? pitch, {
        bool tie = false,
        int? tripletIndex,
        int? velocity,
      }) {
        if (end <= cursor + 1e-8) return;
        if (end - cursor < 1 / 4096) {
          throw const FormatException('这条旋律有过短的音符或休止，请先在制谱软件中量化。');
        }
        if (++_expanded > 60000 || ++serial > 16000) throw _tooLong;
        final midi = pitch == null ? 0 : pitch + octave * 12;
        notes.add(
          ScoreNote(
            id: serial,
            clef: _range.defaultClef,
            midi: midi,
            noteName: pitch == null ? 'R' : pitches[midi % 12],
            octave: pitch == null ? 0 : midi ~/ 12 - 1,
            isRest: pitch == null,
            tiedFromPrevious: tie,
            expression: velocity == null
                ? const NoteExpression()
                : NoteExpression(velocity: velocity),
            tripletIndex: tripletIndex,
            durationBeats: end - cursor,
            startBeat: cursor,
            measureNumber: bar,
          ),
        );
        cursor = end;
      }

      int triplet = -3;
      while (at < events.length) {
        final e = events[at];
        final t = e.start / _division, end = e.end / _division;
        if (t >= limit - 1e-8) break;
        emit(t, null);
        if (choice == 'solo' &&
            at >= triplet + 3 &&
            _triplet(line.events, events, at, start, limit)) {
          triplet = at;
        }
        emit(
          math.min(end, limit),
          e.pitch,
          tie: t < start - 1e-8,
          velocity: e.velocity,
          tripletIndex: at < triplet + 3 ? at - triplet : null,
        );
        if (end > limit + 1e-8) break;
        at++;
      }
      emit(limit, null);
      bars.add(
        ScoreMeasure(
          number: bar,
          clef: _range.defaultClef,
          notes: notes,
          timeSignatureNumerator: meter.top,
          timeSignatureDenominator: meter.bottom,
        ),
      );
      start = limit;
    }
    final partKey = 'midi-${line.track}-${line.channel}-$choice';
    final speeds = _tempoFor(events.last.end, raw, notices);
    final notice = notices.isEmpty ? null : notices.join('。');
    final title = _titles[line.track];
    return ImportPart(
      partKey,
      label,
      MusicalScore(
        id: partKey,
        title: _title,
        composer: label,
        tempoBpm: bpm,
        tempoChanges: speeds,
        keySignature: signature == null
            ? '未标调号'
            : signatureName(signature.fifths, signature.minor) ?? '未标调号',
        measures: bars,
        pianoSources: PianoSources(_backing, line.key),
        tags: ['MIDI', ?title],
        teachingFocus: notice ?? '先听音轨旋律，再按小节跟练。弧线连接的同音请保持琴声。',
      ),
      notice: notice,
    );
  }
}
