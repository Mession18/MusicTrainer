import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../core/audio/note_converter.dart';
import '../core/audio/audio_recorder_service.dart';
import '../core/audio/tone_audio_service.dart';
import '../core/audio/latency_calibration.dart';
import '../core/audio/practice_take.dart';
import '../core/audio/score_wave.dart';
import '../core/score/note_evidence.dart';
import '../core/score/phrase_plan.dart';
import '../core/score/piano_arrangement.dart';
import '../core/score/piano_part.dart';
import '../core/score/pitch_trace.dart';
import '../core/score/tempo_follower.dart';
import '../core/score/practice_bookmark.dart';
import '../core/score/practice_diagnostic_engine.dart';
import '../core/score/practice_history_manager.dart';
import '../core/score/score_model.dart';
import '../core/instruments/instrument.dart';
import '../theory/theory_screen.dart';
import 'instrument_map.dart';
import 'audio_page.dart';
import 'fingerboard_widget.dart';
import 'phrase_picker.dart';
import 'piano_controls.dart';
import 'practice_report_dialog.dart';
import 'practice_settings.dart';
import 'sheet_music_painter.dart';

enum PracticeMode {
  demo('听示范'),
  tempoFollow('跟节拍'),
  waitForPitch('逐音练');

  final String label;
  const PracticeMode(this.label);
}

class PracticeScreen extends StatefulWidget {
  final MusicalScore initialScore;
  final PracticeMode? initialMode;
  final int initialIndex;
  final int? initialRangeStart, initialRangeEnd;
  final bool initialLoop;
  final bool initialPiano;
  final bool resumeStepByStep;
  final double? initialTempo;
  final AudioRecorderService? recorder;
  final ToneAudioService? audio;
  const PracticeScreen({
    super.key,
    required this.initialScore,
    this.initialMode,
    this.initialIndex = 0,
    this.initialRangeStart,
    this.initialRangeEnd,
    this.initialLoop = false,
    this.initialPiano = false,
    this.resumeStepByStep = false,
    this.initialTempo,
    this.recorder,
    this.audio,
  });
  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

enum _Phase { ready, preparing, countIn, playing, paused, demoEnded }

class _PracticeScreenState extends State<PracticeScreen>
    with AudioPage<PracticeScreen> {
  @override
  AudioRecorderService get inputService =>
      widget.recorder ?? super.inputService;
  @override
  ToneAudioService get toneService => widget.audio ?? super.toneService;

  late final MusicalScore score = widget.initialScore;
  late final List<ScoreNote> notes = score.allNotes;
  Instrument get kind => score.instrument;
  bool get keys => kind.isKeyboard;
  late final _history = PracticeHistoryManager.forInstrument(kind);
  late final _lesson = _history.lessonFor(score.id);
  String get _boardTitle =>
      keys ? (board ? '收起键盘' : '查看键盘') : (board ? '收起指板' : '查看指板');
  late final Map<int, ScoreMeasure> bars = {
    for (final m in score.measures) m.number: m,
  };
  late PracticeMode mode =
      widget.initialMode ??
      (widget.resumeStepByStep
          ? PracticeMode.waitForPitch
          : PracticeMode.tempoFollow);
  late final int _first = (widget.initialRangeStart ?? 0).clamp(
    0,
    notes.length - 1,
  );
  late PracticeOptions options = PracticeOptions(
    bpm: widget.initialTempo ?? score.tempoBpm,
    start: _first,
    end: (widget.initialRangeEnd ?? notes.length - 1).clamp(
      _first,
      notes.length - 1,
    ),
    loop: widget.initialLoop,
    piano: widget.initialPiano && score.pianoSources.keyboard.isNotEmpty
        ? const PianoMix(style: PianoStyle.original)
        : const PianoMix(),
  );
  late int index = widget.initialIndex.clamp(options.start, options.end);
  PracticeDiagnosticReport? _previousReport, _returnReport;
  PracticeOptions? _returnOptions;
  PracticeDrill? _drill;
  late final _piano = PianoArrangement(score);
  List<PianoNote> get piano => wait
      ? const []
      : _piano.notes(
          options.piano.style,
          options.piano.track,
          options.piano.changes,
        );
  TempoFollower? _follower;
  double _rate = 1, _attackRate = 1;
  bool _changingRate = false;
  bool get adaptive =>
      !demo && !wait && options.adaptive && !options.track.melody;

  void _resetFollower() {
    _changingRate = false;
    _rate = 1;
    _attackRate = _rate;
    _follower = adaptive
        ? TempoFollower(
            notes,
            options.start,
            options.end,
            options.bpm,
            timeline: score.timeline,
          )
        : null;
  }

  Future<void> _adjustRate(double next) async {
    final follower = _follower;
    final ticket = revision;
    _changingRate = true;
    final ok = await tones.setScoreRate(next);
    if (!mounted || revision != ticket || !live || follower != _follower) {
      return;
    }
    _changingRate = false;
    if (ok) {
      setState(() => _rate = next);
    } else {
      setState(() {
        _rate = 1;
        _follower = null;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('设备暂时无法跟速，本轮按基准速度继续。')));
    }
  }

  late final PhrasePlan? _plan = _lesson == null
      ? PhrasePlan.forScore(score)
      : PhrasePlan.forStudio(score);
  PracticePhrase? get _phrase => _plan?.match(options.start, options.end);
  bool get _whole => options.start == 0 && options.end == notes.length - 1;
  bool _showBows = true;
  int? _markedStart;
  List<BowMark>? _cachedMarks;
  List<BowMark>? get _marks {
    if (!_showBows || _plan == null || _plan.marks.isEmpty) return null;
    if (_markedStart != options.start) {
      _cachedMarks = _plan.startingAt(options.start);
      _markedStart = options.start;
    }
    return _cachedMarks;
  }

  bool _finishLoop = false;
  late double beat = target.startBeat;
  final evidence = NoteEvidence();
  final watch = Stopwatch();
  final _aligned = AlignedScoreClock();
  int get _offset => (demo || wait) ? 0 : LatencySettings.instance.delayMs;
  final take = PracticeTake();
  final _trace = PitchTraceBuilder();
  final points = <PitchTrajectoryPoint>[];
  final candles = <int, NotePitchCandle>{};
  NoteInfo? heard;
  StreamSubscription<Duration>? positions;
  StreamSubscription<void>? completion;
  StreamSubscription<String>? playbackErrors;
  Timer? rest, _pulse;
  Completer<void>? _endPulse;
  _Phase phase = _Phase.ready;
  int revision = 0, countdown = 0, round = 1;
  int partialMs = 0;
  bool board = false;
  String? playerError;
  bool get demo => mode == PracticeMode.demo;
  bool get wait => mode == PracticeMode.waitForPitch;
  bool get live => phase == _Phase.playing;
  bool get busy => live || phase == _Phase.preparing || phase == _Phase.countIn;
  ScoreNote get target => notes[index];
  ScoreMeasure get measure => bars[target.measureNumber]!;
  bool get melody => demo || options.track.melody;
  bool get click => !demo && options.track.metronome;
  int get beatNumber => measure.beatNumberAt(beat);
  double get origin => notes[options.start].startBeat;
  double get currentBpm => score.timeline.bpmAt(beat, options.bpm);
  double get durationMs =>
      score.timeline.secondsBetween(
        target.startBeat,
        target.startBeat + target.durationBeats,
        options.bpm,
      ) *
      1000;
  int get offsetMs =>
      (score.timeline.secondsBetween(origin, target.startBeat, options.bpm) *
              1000)
          .round();
  bool valid(int ticket) => mounted && revision == ticket;

  @override
  void initState() {
    super.initState();
    score.resetAllEvaluations();
    playbackErrors = tones.onPlaybackError.listen((message) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      _pause();
      setState(() => playerError = message);
    });
    if (widget.initialMode != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !busy && ModalRoute.of(context)?.isCurrent == true) {
          _start();
        }
      });
    }
  }

  @override
  void dispose() {
    _stop();
    playbackErrors?.cancel();
    take.clear();
    super.dispose();
  }

  void _stop() {
    revision++;
    _aligned.clear();
    watch.stop();
    positions?.cancel();
    completion?.cancel();
    positions = null;
    completion = null;
    rest?.cancel();
    rest = null;
    _pulse?.cancel();
    _pulse = null;
    if (_endPulse case final pulse? when !pulse.isCompleted) pulse.complete();
    _endPulse = null;
    heard = null;
    _follower = null;
    _rate = 1;
    releaseAudio();
  }

  @override
  void onInterrupted() {
    take.stop();
    if (busy) {
      _pause();
    } else {
      releaseAudio();
    }
  }

  void _bookmark() {
    if (!demo) {
      PracticeBookmark(
        score.id,
        index,
        options.bpm,
        start: options.start,
        end: options.end,
        loop: options.loop,
        waitForPitch: wait,
      ).save(instrument: kind);
    }
  }

  void _pause() {
    if (live) {
      _finalizeNote(complete: false);
      _bookmark();
    }
    _stop();
    setState(() => phase = _Phase.paused);
  }

  void _clearRound({bool repeat = false}) {
    if (!repeat) {
      partialMs = 0;
      _finishLoop = false;
    }
    evidence.reset(keepHeld: repeat && wait);
    watch
      ..stop()
      ..reset();
    score.resetAllEvaluations();
    _trace.clear();
    points.clear();
    candles.clear();
    take.clear();
    heard = null;
    round = repeat ? round + 1 : 1;
  }

  void _reset({int? resume}) {
    _stop();
    _clearRound();
    setState(() {
      index = resume ?? options.start;
      beat = target.startBeat;
      phase = _Phase.ready;
      playerError = audioError = null;
    });
  }

  Future<void> _start({bool withCount = true}) async {
    if (busy) return;
    final ticket = ++revision;
    setState(() {
      phase = _Phase.preparing;
      _resetFollower();
      audioError = playerError = null;
      beat = target.startBeat;
      evidence.reset();
      heard = null;
    });
    await tones.stop();
    if (!valid(ticket)) return;
    if (!wait) {
      try {
        // Finish rendering before the first click. Cold-loading a piano
        // track for a long import can outlast a four-beat count-in.
        await tones.prepareScore(
          score,
          tempoBpm: options.bpm,
          startIndex: options.start,
          endIndex: options.end,
          loop: options.loop,
          expressive: demo && options.expressive,
          includeMelody: melody,
          includeMetronome: click,
          piano: piano,
          pianoVolume: options.piano.volume,
        );
      } catch (e) {
        if (valid(ticket)) {
          _pause();
          setState(() => playerError = '伴音准备失败，请检查曲谱和可用空间后重试。');
        }
        return;
      }
      if (!valid(ticket)) return;
    }
    // Wait for the score file before opening the microphone. Rendering a long
    // import can otherwise keep a live recorder idle while the user cancels.
    if (!demo) {
      final ok = await startMic(
        keyboard: keys,
        onPcm: (bytes) {
          if (live && _aligned.accepting && options.replay && !previewing) {
            take.add(bytes, noteIndex: index);
          }
        },
      );
      if (!valid(ticket)) return;
      if (!ok) {
        setState(() => phase = _Phase.ready);
        return;
      }
    }
    if (!wait) {
      if (!demo && withCount) await _countIn(ticket);
      if (!valid(ticket)) return;
      setState(() => phase = _Phase.preparing);
      positions = tones.onScorePositionChanged.listen((pos) {
        if (valid(ticket) && live) _aligned.schedule(() => _position(pos));
      });
      completion = tones.onScorePlayerComplete.listen((_) {
        if (valid(ticket) && live) _aligned.schedule(() => _end());
      });
      final ok = await _playFromHere();
      if (!valid(ticket)) return;
      if (!ok) {
        _pause();
        setState(() => playerError = tones.lastError ?? '播放中断，请重试');
        return;
      }
    }
    _aligned.begin(_offset);
    if (!demo) {
      _trace.restart(index);
      watch.start();
      _bookmark();
    }
    setState(() => phase = _Phase.playing);
    if (wait) _handleRest(ticket);
  }

  Future<bool> _playFromHere() => tones.playScore(
    score,
    tempoBpm: options.bpm,
    startIndex: options.start,
    endIndex: options.end,
    loop: options.loop,
    expressive: demo && options.expressive,
    startPositionMs: offsetMs,
    includeMelody: melody,
    includeMetronome: click,
    piano: piano,
    pianoVolume: options.piano.volume,
    volume: (melody || click || piano.isNotEmpty) ? .82 : 0,
  );

  Future<void> _countIn(int ticket) async {
    for (int n = 4; n > 0; n--) {
      if (!valid(ticket)) return;
      setState(() {
        phase = _Phase.countIn;
        countdown = n;
      });
      final pulse = measure.countInBefore(target.startBeat, n);
      if (click) unawaited(tones.playClick(isDownbeat: pulse.number == 1));
      final done = _endPulse = Completer<void>();
      _pulse = Timer(
        Duration(milliseconds: (60000 * pulse.duration / currentBpm).round()),
        done.complete,
      );
      await done.future;
    }
    if (valid(ticket)) setState(() => phase = _Phase.preparing);
  }

  void _finalizeNote({bool complete = true}) {
    if (!demo) {
      if (!complete) take.interrupt();
      evidence.finish(
        target,
        durationMs / ((_attackRate + _rate) / 2),
        wait: wait,
        complete: complete,
        keyboard: keys,
      );
    }
  }

  void _move(int i, {bool keepHeld = false}) {
    final old = target;
    index = i;
    if (live) _trace.restart(i);
    _attackRate = _rate;
    beat = target.startBeat;
    evidence.reset(
      keepHeld: keepHeld && (target.isRest || evidence.holds(target.midi)),
    );
    heard = null;
    if (old.measureNumber != target.measureNumber) _bookmark();
  }

  void _position(Duration position) {
    final last = notes[options.end];
    final length = last.startBeat + last.durationBeats - origin;
    final previousTempo = currentBpm;
    final at = scoreBeatAt(
      position,
      options.bpm,
      length,
      loop: options.loop,
      origin: origin,
      timeline: score.timeline,
    );
    if (at + .00001 < beat) {
      // A repeat wraps the playback clock. Only update the UI and
      // evaluation here. A second seek would interrupt the new downbeat.
      if (!options.loop || beat - at < length * .5) return;
      if (_finishLoop) {
        _end();
        return;
      }
      _finalizeNote();
      if (!demo) _recordRound();
      _clearRound(repeat: true);
      _follower?.reset();
      _move(options.start);
      if (!demo) watch.start();
      setState(() {});
    }
    final previousBeat = beatNumber, previousIndex = index;
    while (at >= target.startBeat + target.durationBeats - 1e-7) {
      if (index == options.end) {
        // The file's drain silence does not belong to the last note.
        if (!options.loop && (!demo || index < notes.length - 1)) _end();
        return;
      }
      _finalizeNote();
      _move(index + 1);
    }
    beat = at;
    if (index != previousIndex ||
        beatNumber != previousBeat ||
        currentBpm != previousTempo) {
      setState(() {});
    }
  }

  void _handleRest(int ticket) {
    rest?.cancel();
    if (!target.isRest) return;
    rest = Timer(Duration(milliseconds: durationMs.round()), () {
      if (valid(ticket) && live) _advance();
    });
  }

  void _advance() {
    if (index >= options.end) {
      _end();
      return;
    }
    _finalizeNote();
    setState(
      () => _move(index + 1, keepHeld: !notes[index + 1].tiedFromPrevious),
    );
    _handleRest(revision);
  }

  @override
  void onPitch(NoteInfo? note) {
    if (!live || demo || !_aligned.accepting) return;
    final nextRate = _follower?.observe(
      pitch: note,
      index: index,
      beat: beat,
      elapsedMs: watch.elapsedMicroseconds / 1000,
      rate: _rate,
    );
    if (nextRate != null && !_changingRate && tones.scorePlaying) {
      unawaited(_adjustRate(nextRate));
    }
    if (target.isRest) {
      if (wait) evidence.observeRest(note?.midiNote);
      return;
    }
    final value = note == null
        ? null
        : NoteConverter.evaluateAgainstTarget(note.frequency, target.midi);
    if (!wait) _trace.add(index, value?.cents);
    final advance = evidence.add(target.midi, value?.cents, wait: wait);
    if (value != null && options.trajectory) {
      final progress = ((beat - target.startBeat) / target.durationBeats).clamp(
        0,
        .95,
      );
      final x = 85 + index * ScoreCanvasPainter.noteSpacing;
      final y = ScoreCanvasPainter.getYForNote(target);
      points.add(
        PitchTrajectoryPoint(
          x: x + progress * (ScoreCanvasPainter.noteSpacing - 14),
          y: y - value.cents.clamp(-150, 150) * .25,
          cents: value.cents,
          status: value.status,
          noteIndex: index,
        ),
      );
      if (points.length > 250) points.removeAt(0);
      candles
          .putIfAbsent(
            index,
            () => NotePitchCandle(noteIndex: index, openCents: value.cents),
          )
          .addSample(value.cents);
    }
    if (advance) {
      _advance();
      return;
    }
    if (value == null && heard == null) return;
    setState(() => heard = value);
  }

  // Seek only the backing track. A–B repeats and taps on the score must not
  // tear down Android's input session or send a second permission request.
  Future<void> _jump(int i, {bool repeat = false}) async {
    if (i < options.start || i > options.end) return;
    if (busy && !live) return;
    final ticket = revision;
    if (live && !repeat) _finalizeNote(complete: false);
    setState(() {
      if (repeat) _clearRound(repeat: true);
      if (phase == _Phase.demoEnded) phase = _Phase.ready;
      _move(i, keepHeld: repeat && wait);
    });
    _bookmark();
    if (!live) return;
    if (wait) {
      watch.start();
      _handleRest(ticket);
      return;
    }
    _aligned.clear();
    watch.stop();
    setState(() => phase = _Phase.preparing);
    if (_follower != null) {
      _follower!.reset();
      if (_changingRate || _rate != 1) {
        final ok = await tones.setScoreRate(1);
        if (!valid(ticket)) return;
        if (!ok) _follower = null;
        _changingRate = false;
        _attackRate = _rate = 1;
      }
    }
    if (tones.scorePlaying) {
      await tones.seekScore(Duration(milliseconds: offsetMs));
      if (!valid(ticket)) return;
    }
    // If Android already completed the WAV, resume from the cached source.
    if (!tones.scorePlaying) {
      final ok = await _playFromHere();
      if (!valid(ticket)) return;
      if (!ok) {
        _pause();
        setState(() => playerError = tones.lastError ?? '播放中断，请重试');
        return;
      }
    }
    _aligned.begin(_offset);
    if (!demo) watch.start();
    setState(() => phase = _Phase.playing);
  }

  void _end({bool manual = false}) {
    if (!manual && !live) return;
    if (live) _finalizeNote();
    if (!manual && options.loop && !_finishLoop) {
      if (!demo) _recordRound();
      _jump(options.start, repeat: true);
      return;
    }
    _stop();
    _finishLoop = false;
    setState(() => phase = demo ? _Phase.demoEnded : _Phase.ready);
    if (!manual) {
      index = options.start;
      beat = target.startBeat;
      _bookmark();
    }
    if (demo) {
      _clearRound();
      return;
    }
    final report = _recordRound();
    _showReport(report, resume: manual ? index : null);
  }

  PracticeDiagnosticReport _recordRound() {
    final report = PracticeDiagnosticEngine.analyze(
      score,
      inTuneCount: 0,
      sharpCount: 0,
      flatCount: 0,
      missedCount: 0,
      startIndex: options.start,
      endIndex: options.end,
      waitForPitch: wait,
      adaptive: adaptive,
      tempoBpm: options.bpm,
      previous: _previousReport,
      trace: _trace.snapshot(),
    );
    if (report.hasEvidence) {
      _previousReport = report;
      final now = DateTime.now();
      final elapsedMs = watch.elapsedMilliseconds + partialMs;
      partialMs = elapsedMs % 1000;
      _history.addRecord(
        PracticeRecord(
          id: 'rec_${now.microsecondsSinceEpoch}',
          scoreId: score.id,
          scoreTitle: score.title,
          timestamp: now,
          durationSeconds: elapsedMs ~/ 1000,
          totalNotes: report.totalNotes,
          inTuneNotes: report.inTuneCount,
          recognizedNotes: report.recognizedCount,
          accuracy: report.overallScore,
          rhythmScore: report.rhythmScore,
          stabilityScore: report.stabilityScore,
          gapCount: report.gapCount,
          waitForPitch: wait,
          adaptive: adaptive,
          stageLevel: score.stageLevel,
          primaryWeakness: report.focusText,
          noteReview: NoteReviewSummary.fromReport(report),
          reviewStart: report.suggestedStartIndex,
          reviewEnd: report.suggestedEndIndex,
          rangeStart: options.start,
          rangeEnd: options.end,
          rangeFinished: notes
              .getRange(options.start, options.end + 1)
              .every((n) => n.isRest || n.isEvaluated),
          tempoBpm: options.bpm,
        ),
      );
    }
    return report;
  }

  void _showReport(PracticeDiagnosticReport report, {int? resume}) {
    final recorded = options.replay && take.available;
    PracticeReportDialog.show(
      context,
      report: report,
      waitForPitch: wait,
      onRetry: () {
        _reset();
        _start();
      },
      onPracticeTransition: (a, b) => _practiceSegment(report, a, b),
      onPracticeDrill: (drill) =>
          _practiceSegment(report, drill.start, drill.end, drill),
      onReturnToPhrase: _returnReport == null
          ? null
          : () => _restoreSegment(play: true),
      onPracticeRange: (a, b) {
        _returnReport = null;
        options = options.section(a, b, score.tempoBpm * .75, repeat: true);
        mode = PracticeMode.tempoFollow;
        _reset();
        _start();
      },
      onRetestRange: (a, b) {
        _returnReport = null;
        options = options.section(a, b, score.tempoBpm);
        mode = PracticeMode.tempoFollow;
        _reset();
        _start();
      },
      take: recorded ? take : null,
      onReplay: recorded ? take.replay : null,
      onStopReplay: recorded ? take.stop : null,
    ).then((_) {
      if (mounted && phase == _Phase.ready) _reset(resume: resume);
    });
  }

  void _practiceSegment(
    PracticeDiagnosticReport report,
    int a,
    int b, [
    PracticeDrill? drill,
  ]) {
    _returnReport = report;
    _returnOptions = options;
    _drill = drill;
    options = options.section(a, b, options.bpm);
    mode = PracticeMode.waitForPitch;
    _reset();
    _start();
  }

  void _restoreSegment({bool play = false}) {
    final previous = _returnReport!;
    _previousReport = previous;
    _returnReport = null;
    options = (_returnOptions ?? options).section(
      previous.startIndex,
      previous.endIndex,
      previous.tempoBpm,
    );
    mode = PracticeMode.tempoFollow;
    _reset();
    if (play) _start();
  }

  void _selectPhrase(PracticePhrase? phrase) {
    final start = phrase?.start ?? 0;
    final end = phrase?.end ?? notes.length - 1;
    _history.choosePhrase(score.id, phrase);
    if (_returnReport == null && options.start == start && options.end == end) {
      return;
    }
    _returnReport = null;
    options = options.section(start, end, options.bpm, repeat: options.loop);
    _reset();
  }

  Future<void> _pickPhrase() async {
    if (busy) _pause();
    final plan = _plan!;
    final n = await pickPhrase(
      context,
      scoreId: score.id,
      plan: plan,
      selected: _whole ? 0 : _phrase?.number,
      showBows: _showBows,
      profile: _history,
      onBowsChanged: plan.marks.isEmpty
          ? null
          : (value) {
              if (mounted) setState(() => _showBows = value);
            },
    );
    if (mounted && n != null) {
      _selectPhrase(n == 0 ? null : plan.phrases[n - 1]);
    }
  }

  Widget _rangeControl() {
    if (_returnReport != null) {
      final drill = _drill;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton.icon(
            onPressed: _restoreSegment,
            icon: const Icon(Icons.undo),
            label: Text(drill == null ? '两音拆练 · 返回原段' : '专项练习 · 返回原段'),
          ),
          if (drill != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '${drill.focus.location} · ${drill.focus.noteName} · ${drill.tip}',
                style: const TextStyle(
                  color: Color(0xff824619),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      );
    }
    return PhraseSelector(
      plan: _plan!,
      phrase: _phrase,
      custom: !_whole && _phrase == null,
      onSelect: _selectPhrase,
      onOpen: _pickPhrase,
    );
  }

  void _changeMode(PracticeMode next) {
    if (mode == next) return;
    _stop();
    _clearRound();
    setState(() {
      mode = next;
      phase = _Phase.ready;
      playerError = audioError = null;
    });
  }

  Future<void> _settings({bool pianoFirst = false}) async {
    final resume = live;
    final oldDelay = _offset;
    final oldRoute = LatencySettings.instance.active;
    if (busy) _pause();
    final result = await editPractice(
      context,
      score,
      options,
      index,
      canRecord: !demo,
      withTempo: !wait,
      withTracks: mode == PracticeMode.tempoFollow,
      pianoFirst: pianoFirst,
    );
    if (!mounted) return;
    if (result != null) {
      final reset = result.start != options.start || result.end != options.end;
      final changedSpeed =
          result.bpm != options.bpm || result.adaptive != options.adaptive;
      if (result.replay != options.replay) take.clear();
      setState(() {
        options = result;
        if (!options.loop) _finishLoop = false;
      });
      if (reset) {
        _returnReport = null;
        _reset();
      }
      if (!reset && changedSpeed && !demo) _clearRound();
    }
    if (_offset != oldDelay || oldRoute != LatencySettings.instance.active) {
      setState(() => _clearRound());
    }
    if (resume) _start(withCount: false);
  }

  Widget _header(bool wide) {
    final title = Text(
      score.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
    );
    return Row(
      children: [
        const BackButton(),
        Expanded(child: title),
        if (wide) SizedBox(width: 272, child: _modes()),
        if (!wait)
          IconButton(
            tooltip: '钢琴伴奏',
            isSelected: options.piano.enabled,
            style: IconButton.styleFrom(
              backgroundColor: options.piano.enabled
                  ? const Color(0xffdceee3)
                  : null,
            ),
            icon: const Icon(Icons.piano_outlined),
            selectedIcon: const Icon(Icons.piano),
            onPressed: () => _settings(pianoFirst: true),
          ),
        if (!wide)
          IconButton(
            tooltip: _boardTitle,
            onPressed: () => setState(() => board = !board),
            icon: Icon(board ? Icons.back_hand : Icons.back_hand_outlined),
          ),
        IconButton(
          tooltip: '速度、伴音与 A–B 循环',
          onPressed: _settings,
          icon: Icon(options.loop ? Icons.repeat_on : Icons.tune),
        ),
      ],
    );
  }

  Widget _modes() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    child: Row(
      children: [
        for (final item in PracticeMode.values)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: mode == item
                      ? const Color(0xffdceee3)
                      : Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: const Size(0, 44),
                ),
                onPressed: () => _changeMode(item),
                child: FittedBox(
                  child: Text(
                    item.label,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _staff() => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 1),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '第 ${target.measureNumber} 小节 · ${measure.timeSignatureNumerator}/${measure.timeSignatureDenominator}${options.loop ? '　↻ $round' : ''}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Flexible(
                child: FittedBox(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      measure.timeSignatureNumerator.clamp(1, 16),
                      (i) {
                        final active = phase == _Phase.countIn
                            ? i + 1 ==
                                  measure
                                      .countInBefore(
                                        target.startBeat,
                                        countdown,
                                      )
                                      .number
                            : i + 1 == beatNumber;
                        return Container(
                          margin: const EdgeInsets.only(left: 5),
                          alignment: Alignment.center,
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: active
                                ? const Color(0xff185949)
                                : const Color(0xffeef2ef),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${i + 1}',
                            style: TextStyle(
                              color: active
                                  ? Colors.white
                                  : const Color(0xff39584d),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: RepaintBoundary(
              child: SheetMusicWidget(
                score: score,
                activeNoteIndex: index,
                bowMarks: _marks,
                rangeStart: options.start,
                rangeEnd: options.end,
                onNoteTapped: _jump,
                currentDetectedNote: heard,
                pitchTrajectory: options.trajectory ? points : const [],
                pitchCandles: options.trajectory
                    ? candles.values.toList()
                    : const [],
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _target() {
    final f = target.recommendedFingering;
    final ex = target.expression;
    ScoreNote? previous;
    if (target.isStoppedOn(kind)) {
      for (int i = index - 1; i >= options.start; i--) {
        if (notes[i].isStoppedOn(kind)) {
          previous = notes[i];
          break;
        }
      }
    }
    final marks = [
      if (previous != null && previous.shiftsTo(target, kind))
        target.studioPosition == 3 ? '换到三把位' : '回到一把位',
      if (ex.dynamicMark != null) ex.dynamicMark!,
      if (ex.hairpin != 0) ex.hairpin > 0 ? '渐强' : '渐弱',
      if (ex.slurFromPrevious || ex.slurToNext) keys ? '连奏' : '连弓',
      if (ex.staccato) '断奏',
      if (ex.velocity != null) '力度 ${ex.velocity}',
    ];
    final stroke = marks.isNotEmpty
        ? marks.join(' · ')
        : switch (_marks?[index]) {
            BowMark.down => '建议下弓',
            BowMark.up => '建议上弓',
            BowMark.carry => '连弓 · 不换向',
            BowMark.rest => '停弓',
            null when target.tiedFromPrevious && index > options.start =>
              '延音 · 保持琴声',
            null when target.tupletIndex != null =>
              '${target.tupletLabel} · ${target.tupletIndex! + 1}/${target.tupletCount}',
            null => score.keySignature,
          };
    final location = kind != Instrument.cello && !target.isRest
        ? _lesson?.fingering(target) ??
              kind.guide(
                target.midi,
                preferredString: target.studioString,
                position: target.studioPosition,
              )
        : f == null
        ? (target.isRest ? '按谱休止' : '对照乐谱')
        : '${stringName(f.string.name)} · ${f.finger.number == 0
              ? '空弦'
              : f.finger.number < 0
              ? '拇指'
              : f.finger.label.split(' ').first}';
    return Row(
      children: [
        Flexible(
          fit: FlexFit.tight,
          child: FittedBox(
            alignment: Alignment.centerLeft,
            fit: BoxFit.scaleDown,
            child: Text(
              target.displayName,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 40),
            ),
          ),
        ),
        if (!target.isRest)
          IconButton(
            tooltip: '试听当前音',
            onPressed: () {
              if (busy && !wait) _pause();
              if (live && wait) take.interrupt();
              preview(target.midi, instrument: kind);
            },
            icon: const Icon(Icons.volume_up_outlined),
          ),
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  location,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${f != null && f.finger.number != 0 ? '${f.position.shortName} · ' : ''}$stroke',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _feedback() {
    if (audioError != null) return errorNotice();
    final cents = heard?.cents;
    final warning = (cents?.abs() ?? 0) > 10;
    final (title, hint) = switch (phase) {
      _Phase.preparing => ('准备中…', '正在准备音频'),
      _Phase.countIn => (
        '预备　$countdown',
        (target.startBeat - measure.startBeat + measure.pickupOffset) %
                    measure.beatStep >
                1e-7
            ? (keys ? '弱拍进入，听最后一拍的细分' : '弱拍起弓，听最后一拍的细分')
            : (keys ? '从第 $beatNumber 拍落键' : '从第 $beatNumber 拍起弓'),
      ),
      _Phase.paused => ('已暂停', '继续时从当前音开始'),
      _Phase.demoEnded => ('示范结束', '跟练会开启麦克风。逐音练达标后前进，跟节拍有四拍预备。'),
      _Phase.ready when playerError != null => ('播放中断', playerError!),
      _Phase.ready when demo => (
        '听示范',
        '${options.expressive ? "自然演奏" : "平稳示范"}${options.piano.enabled ? " · ${options.piano.label}" : ""} · 不开启麦克风',
      ),
      _Phase.ready when wait => ('逐音练', '${keys ? "弹" : "拉"}准后前进，同音之间稍停顿'),
      _Phase.ready => (
        '准备跟练',
        '四拍预备 · ${options.track.output(options.piano.enabled, kind)}${adaptive ? " · 智能跟速" : ""}${_offset > 0 ? " · ${LatencySettings.instance.active.label}补偿 $_offset ms" : ""}',
      ),
      _Phase.playing when demo => ('示范播放中', '听音高，跟着光标读谱'),
      _Phase.playing when target.isRest => ('休止', '准备下一个音'),
      _Phase.playing when wait && evidence.waitingForRelease => (
        keys ? '再弹一次' : '再拉一次',
        keys ? '先松键，再重新落键' : '短暂停弓后重新起音',
      ),
      _Phase.playing when cents != null => (
        pitchLabel(cents),
        keys
            ? (warning ? '核对琴键位置和音名，留意相邻半音' : '保持节拍，再准备下个音')
            : pitchHint(
                cents,
                open:
                    target.recommendedFingering?.finger.number == 0 ||
                    kind
                            .placement(
                              target.midi,
                              preferredString: target.studioString,
                              position: target.studioPosition,
                            )
                            ?.offset ==
                        0,
              ),
      ),
      _Phase.playing => ('等待琴声', options.replay ? '正在拾音 · 已开启回听' : '正在拾音'),
    };
    final color = warning ? const Color(0xff92401d) : const Color(0xff185945);
    return Container(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
      decoration: BoxDecoration(
        color: warning ? const Color(0xfff9e7d9) : const Color(0xffdeeee4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              playerError != null ? '播放中断' : title,
              style: TextStyle(
                color: color,
                fontSize: 24,
                fontWeight: FontWeight.bold,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            playerError ?? hint,
            style: TextStyle(color: color, height: 1.3, fontSize: 15),
          ),
          if (live && !demo && options.loop)
            TextButton.icon(
              onPressed: () => setState(() => _finishLoop = !_finishLoop),
              icon: Icon(
                _finishLoop ? Icons.repeat : Icons.fact_check_outlined,
              ),
              label: Text(_finishLoop ? '取消结束，继续循环' : '本轮结束后看报告'),
            ),
          if (phase == _Phase.demoEnded)
            Wrap(
              children: [
                for (final next in [
                  PracticeMode.waitForPitch,
                  PracticeMode.tempoFollow,
                ])
                  TextButton.icon(
                    onPressed: () {
                      _changeMode(next);
                      _start();
                    },
                    icon: const Icon(Icons.mic_none_rounded),
                    label: Text(
                      next == PracticeMode.waitForPitch
                          ? (keys ? '逐音跟弹' : '逐音跟拉')
                          : '开始跟节拍',
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _board() => kind != Instrument.cello
      ? InstrumentMap(
          kind: kind,
          midi: target.isRest ? null : target.midi,
          writtenName: target.isRest ? null : target.displayName,
          preferredString: target.studioString,
          position: target.studioPosition,
          onPlay: busy ? null : (midi) => preview(midi, instrument: kind),
        )
      : CelloFingerboardWidget(
          targetMidi: target.isRest ? null : target.midi,
          targetFingering: target.recommendedFingering,
          currentDetectedNote: heard,
          showHandFrame: options.hand,
        );

  Widget _controls() {
    final label = busy
        ? (live ? '暂停' : '取消')
        : phase == _Phase.paused
        ? '继续'
        : phase == _Phase.demoEnded
        ? '再听一遍'
        : demo
        ? '播放'
        : '开始';
    return Row(
      children: [
        IconButton(
          tooltip: '从头练习',
          onPressed: _reset,
          icon: const Icon(Icons.replay_rounded),
        ),
        Expanded(
          child: TextButton(
            onPressed: _settings,
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            child: FittedBox(
              child: Text(
                wait
                    ? '设置'
                    : adaptive && (live ? _follower != null : true)
                    ? '${live && !_follower!.tracking(index) ? "等换音" : "跟速"} ${(currentBpm * _rate).round()} BPM'
                    : '${tempoLabel(currentBpm)} BPM',
              ),
            ),
          ),
        ),
        if (!demo && phase == _Phase.paused)
          IconButton(
            tooltip: '查看本轮报告',
            icon: const Icon(Icons.fact_check_outlined),
            onPressed: () => _end(manual: true),
          ),
        const SizedBox(width: 6),
        Expanded(
          flex: 2,
          child: FilledButton(
            onPressed: busy ? _pause : _start,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6),
            ),
            child: FittedBox(
              child: Row(
                children: [
                  Icon(busy ? Icons.pause_rounded : Icons.play_arrow_rounded),
                  Text(label),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PopScope<void>(
    onPopInvokedWithResult: (popped, _) {
      if (!popped) return;
      // Stop before the route animates away. Preserve a mid-bar cursor,
      // but never overwrite a real take from a demo or a cancelled count-in.
      if (live) _bookmark();
      _stop();
    },
    child: _layout(context),
  );

  Widget _layout(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, size) {
            final wide = size.maxWidth >= 540 && size.maxWidth > size.maxHeight;
            final tall = size.maxHeight > 670;
            final largeText = MediaQuery.textScalerOf(context).scale(16) > 19;
            if (wide) {
              return Column(
                children: [
                  _header(true),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                      child: Row(
                        children: [
                          Expanded(child: _staff()),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: math.min(310, size.maxWidth * .42),
                            child: Column(
                              children: [
                                Expanded(
                                  child: ListView(
                                    padding: EdgeInsets.zero,
                                    children: [
                                      if (_plan != null ||
                                          _returnReport != null)
                                        _rangeControl(),
                                      _target(),
                                      const SizedBox(height: 6),
                                      _feedback(),
                                      TextButton.icon(
                                        onPressed: () =>
                                            setState(() => board = !board),
                                        icon: const Icon(
                                          Icons.back_hand_outlined,
                                        ),
                                        label: Text(_boardTitle),
                                      ),
                                      if (board) _board(),
                                    ],
                                  ),
                                ),
                                _controls(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }
            final inline = board && tall && !largeText;
            return Column(
              children: [
                _header(false),
                _modes(),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                    child: LayoutBuilder(
                      builder: (context, area) {
                        final available = area.maxHeight;
                        final staffHeight = (available - (inline ? 370 : 210))
                            .clamp(158.0, 265.0);
                        return ListView(
                          padding: EdgeInsets.zero,
                          children: [
                            if (_plan != null || _returnReport != null)
                              _rangeControl(),
                            _target(),
                            const SizedBox(height: 8),
                            SizedBox(height: staffHeight, child: _staff()),
                            const SizedBox(height: 12),
                            _feedback(),
                            if (board) ...[
                              const SizedBox(height: 4),
                              SizedBox(
                                height: inline ? 162 : 185,
                                child: _board(),
                              ),
                            ] else if (tall || _lesson != null) ...[
                              const SizedBox(height: 18),
                              Text(
                                '练习重点',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                (_returnReport != null && _drill != null
                                        ? _drill!.title
                                        : null) ??
                                    _returnReport?.transition?.tip ??
                                    _plan?.containing(index).cue ??
                                    score.teachingFocus,
                                style: const TextStyle(height: 1.55),
                              ),
                              if (!busy)
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    onPressed: () {
                                      releaseAudio();
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute<void>(
                                          builder: (_) => TheoryScreen(
                                            initialStage:
                                                _lesson?.theory ??
                                                (target.tupletIndex != null
                                                    ? 2
                                                    : 1),
                                          ),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.school_outlined),
                                    label: const Text('学习相关乐理'),
                                  ),
                                ),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 14, 12),
                  child: _controls(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
