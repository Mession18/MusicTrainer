part of 'musescore_parser.dart';

/// A run contains uninterrupted written bars [first, end). Only the edges
/// can cut a tie or a phrase, even when several sections share a barline.
typedef _Run = ({int first, int end});
typedef _Slice = ({double start, double end, double shift});

class _RepeatPlan {
  final _runs = <_Run>[];
  final _pianos = <PianoPart, PianoPart>{};
  String? _reason;
  int _bars = 0;

  _RepeatPlan.read(List<XmlElement> staves, bool native) {
    try {
      for (final staff in staves) {
        _readStaff(staff, native);
      }
    } on FormatException catch (e) {
      _reason = e.message;
    }
  }

  static Never _ambiguous() => throw const FormatException('反复起止或次数不明确');

  void _readStaff(XmlElement staff, bool native) {
    final bars = staff.findElements(native ? 'Measure' : 'measure');
    bool jump(XmlElement e) {
      if (native) {
        return e.name.local == 'Jump' ||
            e.name.local == 'Volta' ||
            (e.name.local == 'Spanner' && e.getAttribute('type') == 'Volta');
      }
      return e.name.local == 'ending' ||
          (e.name.local == 'sound' &&
              [
                'dacapo',
                'dalsegno',
                'tocoda',
                'fine',
              ].any((name) => e.getAttribute(name) != null)) ||
          e.getAttribute('time-only') != null;
    }

    final runs = <_Run>[];
    int? forward;
    int next = 0, runStart = 0, count = 0;
    for (final bar in bars) {
      final i = count++;
      if (bar.descendants.whereType<XmlElement>().any(jump)) {
        throw const FormatException('含多结尾或跳转记号');
      }
      void start() {
        if (forward != null) _ambiguous();
        forward = i;
      }

      void stop(String? value) {
        final times = value == null ? 2 : int.tryParse(value);
        if (times == null || times < 2 || times > 8 || i < next) _ambiguous();
        // A backward repeat may refer to the beginning of the piece.
        // After that require a printed start to avoid implicit nesting.
        if (forward == null && next != 0) _ambiguous();
        final first = forward ?? 0;
        next = i + 1;
        for (var pass = 1; pass < times; pass++) {
          runs.add((first: runStart, end: next));
          runStart = first;
        }
        forward = null;
      }

      if (native) {
        if (bar.getElement('startRepeat') != null) start();
        if (_text(bar, 'endRepeat') case final n?) stop(n.isEmpty ? null : n);
      } else {
        for (final line in bar.findElements('barline')) {
          final side = line.getAttribute('location');
          for (final repeat in line.findElements('repeat')) {
            switch (repeat.getAttribute('direction')) {
              case 'forward' when side == null || side == 'left':
                start();
              case 'backward' when side == null || side == 'right':
                stop(repeat.getAttribute('times'));
              default:
                _ambiguous();
            }
          }
        }
      }
    }
    if (forward != null) _ambiguous();
    // Some programs print the signs on only the conductor staff.
    if (runs.isEmpty) return;
    runs.add((first: runStart, end: count));
    if (_runs.isEmpty) {
      _bars = count;
      _runs.addAll(runs);
    } else if (_runs.length != runs.length ||
        runs.indexed.any((r) => _runs[r.$1] != r.$2)) {
      throw const FormatException('各分谱的反复记号不一致');
    }
  }

  MusicalScore project(MusicalScore score, List<String> notices) {
    try {
      if (_reason case final reason?) throw FormatException(reason);
      if (_runs.isEmpty) return score;
      if (score.measures.length != _bars) {
        throw const FormatException('反复记号与分谱小节数不一致');
      }
      final result = _project(score);
      notices.add('已按反复记号展开为 ${result.measures.length} 小节，小节按演奏顺序编号。');
      return result;
    } on FormatException catch (e) {
      notices.add('${e.message}，未展开反复，按书面顺序练习。');
      return score;
    }
  }

  static Never _tooLong() => throw const FormatException('展开后乐谱过长');
  static Never _crosses() => throw const FormatException('反复边界跨越延音、连弓或变速');

  MusicalScore _project(MusicalScore s) {
    final bars = <ScoreMeasure>[];
    final slices = <_Slice>[];
    final changes = <TempoChange>[];
    double cursor = 0, bpm = s.tempoBpm;
    int id = 0;
    void addTempo(double beat, double speed, {double? from, double? target}) {
      if (from == null && (speed - bpm).abs() < 1e-7) return;
      if (changes.length >= _XmlTempo._maxMarks) _tooLong();
      // A reset at the repeat sign can coincide with a ramp's endpoint.
      if (changes.isNotEmpty && (beat - changes.last.beat).abs() < _epsilon) {
        final last = changes.removeLast();
        from ??= last.rampStartBeat;
        target ??= last.rampEndBpm;
      }
      changes.add(
        TempoChange(beat, speed, rampStartBeat: from, rampEndBpm: target),
      );
      bpm = speed;
    }

    for (final run in _runs) {
      final first = s.measures[run.first], last = s.measures[run.end - 1];
      final start = first.startBeat;
      final end = last.startBeat + last.actualDurationBeats;
      final shift = cursor - start;
      if (first.notes.first.tiedFromPrevious ||
          first.notes.first.expression.slurFromPrevious ||
          last.notes.last.expression.slurToNext ||
          (run.end < _bars &&
              s.measures[run.end].notes.first.tiedFromPrevious)) {
        _crosses();
      }
      slices.add((start: start, end: end, shift: shift));
      addTempo(cursor, s.timeline.bpmAt(start, s.tempoBpm));
      int index = _lowerBound(s.tempoChanges, start + _epsilon, (c) => c.beat);
      for (; index < s.tempoChanges.length; index++) {
        final mark = s.tempoChanges[index];
        final from = mark.rampStartBeat;
        if (from != null &&
            from < end - _epsilon &&
            (from < start - _epsilon || mark.beat > end + _epsilon)) {
          _crosses();
        }
        if (mark.beat >= end - _epsilon) {
          if (from != null && (mark.beat - end).abs() <= _epsilon) {
            addTempo(
              end + shift,
              mark.bpm,
              from: from <= start ? cursor : from + shift,
              target: mark.rampEndBpm,
            );
          }
          break;
        }
        addTempo(
          mark.beat + shift,
          mark.bpm,
          from: from == null
              ? null
              : from <= start
              ? cursor
              : from + shift,
          target: mark.rampEndBpm,
        );
      }
      for (final bar in s.measures.getRange(run.first, run.end)) {
        final number = bars.length + 1;
        if (id + bar.notes.length > 16000) _tooLong();
        bars.add(
          ScoreMeasure(
            number: number,
            clef: bar.clef,
            timeSignatureNumerator: bar.timeSignatureNumerator,
            timeSignatureDenominator: bar.timeSignatureDenominator,
            isPickup: bar.isPickup,
            notes: [
              for (final n in bar.notes)
                n.copyForScore(
                  id: id++,
                  measureNumber: number,
                  startBeat: n.startBeat + shift,
                  expression: n.expression.shifted(shift),
                ),
            ],
          ),
        );
      }
      cursor = end + shift;
    }
    final keyboards = [
      for (final part in s.pianoSources.available)
        _pianos.putIfAbsent(part, () => _piano(part, slices)),
    ];
    return MusicalScore(
      id: s.id,
      instrument: s.instrument,
      title: '${s.title} · 反复展开',
      composer: s.composer,
      keySignature: s.keySignature,
      tempoBpm: s.tempoBpm,
      tempoChanges: changes,
      tags: s.tags,
      stageLevel: s.stageLevel,
      difficultyStars: s.difficultyStars,
      teachingFocus: s.teachingFocus,
      measures: bars,
      pianoSources: PianoSources(keyboards),
    );
  }

  static int _lowerBound<T>(
    List<T> events,
    double start,
    double Function(T) at,
  ) {
    int lo = 0, hi = events.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (at(events[mid]) < start) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  static PianoPart _piano(PianoPart part, List<_Slice> slices) {
    final result = <PianoNote>[];
    final notes = part.notes;
    final cuts = slices.skip(1).map((s) => s.start).toSet().toList()..sort();
    for (final slice in slices) {
      int i = _lowerBound(notes, slice.start - _epsilon, (n) => n.startBeat);
      for (; i < notes.length; i++) {
        final n = notes[i];
        if (n.startBeat >= slice.end - _epsilon) break;
        final end = n.startBeat + n.durationBeats;
        // Ties in the accompaniment have already been merged into
        // sustained piano notes, possibly overlapping other voices.
        final cut = _lowerBound(cuts, n.startBeat + _epsilon, (t) => t);
        if (end > slice.end + _epsilon ||
            (cut < cuts.length && end > cuts[cut] + _epsilon)) {
          _crosses();
        }
        if (result.length >= 60000) _tooLong();
        result.add(
          PianoNote(
            n.midi,
            n.startBeat + slice.shift,
            n.durationBeats,
            velocity: n.velocity,
          ),
        );
      }
    }
    return PianoPart(
      part.key,
      part.label,
      List.unmodifiable(result),
      keyboard: part.keyboard,
    );
  }
}
