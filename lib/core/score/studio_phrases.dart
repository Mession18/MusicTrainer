part of 'phrase_plan.dart';

/// Break short studies into two-bar units, longer pieces into groups of
/// four. Keep every rest and avoid breaking a written slur at a bar line.
PhrasePlan _studioPhrases(MusicalScore score) {
  final measures = score.measures, notes = score.allNotes;
  final phrases = <PracticePhrase>[];
  final width = measures.length < 8 ? 2 : 4;
  int start = 0, end = -1, bars = 0;
  final lastSound = notes.lastIndexWhere((n) => !n.isRest);
  for (final (i, measure) in measures.indexed) {
    end += measure.notes.length;
    bars++;
    if (i + 1 < measures.length &&
        (bars < width ||
            end >= lastSound ||
            notes[end].expression.slurToNext ||
            notes[end + 1].tiedFromPrevious ||
            !notes.getRange(start, end + 1).any((n) => !n.isRest))) {
      continue;
    }
    final (a, b, tip) = _connection(score, start, end);
    final first = notes[a].measureNumber, last = notes[b].measureNumber;
    final location = first == last ? '$last' : '$first–$last';
    phrases.add(
      PracticePhrase(
        phrases.length + 1,
        start,
        end,
        notes[start].measureNumber,
        measure.number,
        '第 $location 小节 · ${notes[a].displayName} → ${notes[b].displayName}。$tip',
        connection: (a, b),
      ),
    );
    bars = 0;
    start = end + 1;
  }
  return PhrasePlan._(List.unmodifiable(phrases), const []);
}

/// Isolate one playable transition per phrase. A rest between the two
/// attacks is part of the exercise, including its written duration.
(int, int, String) _connection(MusicalScore score, int start, int end) {
  final notes = score.allNotes, kind = score.instrument;
  int? previous;
  var priority = -1;
  late (int, int, String) result;
  for (int i = start; i <= end; i++) {
    final b = notes[i];
    if (b.isRest || b.tiedFromPrevious) continue;
    final j = previous;
    previous = i;
    if (j == null) {
      result = (i, i, '先唱起音，再把声音保持到音符结束。');
      continue;
    }
    final a = notes[j];
    final rest = i > j + 1 && notes.getRange(j + 1, i).any((n) => n.isRest);
    final gap = (b.midi - a.midi).abs();
    void suggest(int weight, String text) {
      if (weight <= priority) return;
      priority = weight;
      result = (j, i, text);
    }

    if (!kind.isKeyboard) {
      final from = kind.placement(
        a.midi,
        preferredString: a.studioString,
        position: a.studioPosition,
      )!;
      final to = kind.placement(
        b.midi,
        preferredString: b.studioString,
        position: b.studioPosition,
      )!;
      if (a.shiftsTo(b, kind)) {
        final direction = b.studioPosition == 3 ? '向琴身移到三把位' : '向弦枕回到一把位';
        final lead = rest ? '在休止里换把' : '先减轻指压';
        suggest(
          10,
          '$lead，拇指随手一起$direction。${gap == 0 ? "换指后音高保持不变。" : "先唱落点，再用${to.finger}落稳。"}',
        );
      }
      if (from.string != to.string) {
        final landing = kind.guide(
          b.midi,
          preferredString: to.string,
          position: b.studioPosition,
        );
        if (gap == 0) {
          final finger = from.offset == 0 ? to.finger : from.finger;
          final attack = a.expression.staccato || b.expression.staccato
              ? '按谱留出断奏的空隙。'
              : '再按原节奏接起来。';
          suggest(9, '换弦时用空弦校准$finger。先听两音是否一样高，$attack');
        }
        suggest(4, '先单独找准$landing。换弦前预备右臂高度，弓毛稳稳接触下一根弦。');
      } else if (gap == 1) {
        String finger(String label) => label.replaceAll(RegExp(r'高|低'), '');
        final action = to.offset == 0
            ? '松开一指，听清空弦。'
            : from.offset == 0
            ? '先听空弦，再靠近弦枕落下一指。'
            : finger(from.finger) == finger(to.finger)
            ? '用同一根手指移动半音，手型保持稳定。'
            : '先唱小步，再慢慢换指。';
        suggest(4, '${from.finger}到${to.finger}只差半音。$action');
      }
    } else {
      final left = b.clef == ScoreClef.bass;
      final fingers =
          '${left ? "左" : "右"}手 ${a.pianoFinger} 指换 ${b.pianoFinger} 指';
      final up = b.midi > a.midi;
      final turn =
          (up != left && b.pianoFinger == 1 && a.pianoFinger != 1) ||
          (up == left && a.pianoFinger == 1 && b.pianoFinger != 1);
      if (turn && gap > 0 && gap <= 2 && !rest) {
        suggest(
          9,
          '$fingers。${b.pianoFinger == 1 ? "拇指提前向掌下移动" : "手指从拇指上方越过"}，不要在换指时加重。',
        );
      }
      if (gap >= 5) {
        suggest(
          4,
          '先看目标键 ${b.displayName}，再移动前臂。用${b.pianoFinger}指无声触键一次，再按节拍落下。',
        );
      }
      if (gap == 0) {
        suggest(3, '同音再弹要先松键。让第二声清楚，按谱数好时值。');
      }
      if (a.pianoFinger != b.pianoFinger) {
        suggest(1, '$fingers。先无声落指，再弹出音量均匀的两个音。');
      }
    }
    if (rest) {
      suggest(
        6,
        kind.isKeyboard ? '按谱离键，休止时不用踏板，数完空拍再弹。' : '按谱停弓，空拍中提前准备下个音，数够时值再起弓。',
      );
    } else if (a.durationBeats == 3 * b.durationBeats) {
      final bar = score.measures[a.measureNumber - 1];
      final compound =
          bar.timeSignatureNumerator == 6 &&
          bar.timeSignatureDenominator == 8 &&
          a.durationBeats == 1.5;
      suggest(
        7,
        compound
            ? '每小节数两大拍。长音数满三个八分音符，短音落在下一大拍的开头。'
            : '均分成四小格，长音占前三格，短音在第四格进入。先拍手，再按谱练。',
      );
    }
    if (a.expression.slurToNext) {
      suggest(
        5,
        kind.isKeyboard
            ? '按连线弹奏。后一个键落下时松开前一个键，听两音之间有没有缝隙。'
            : '两音用同一弓，按各自的时值分配弓长，换音不换弓。',
      );
    }
    if (a.expression.staccato) {
      suggest(
        5,
        kind.isKeyboard ? '第一音弹完迅速松键，保留空隙，第二音按时进入。' : '第一音短而清楚，弓毛留在弦上，第二音按时进入。',
      );
    }
    if (b.expression.dynamicMark case final mark?) {
      suggest(3, '后一个音有力度记号 $mark。先听变化，再试着保持速度只改变音量。');
    }
    suggest(
      0,
      kind.isKeyboard ? '先找准两个键的位置，不用踏板弹出清楚的起音。' : '先唱出两个音，第二音起弓前听清第一个音的尾音。',
    );
  }
  return result;
}
