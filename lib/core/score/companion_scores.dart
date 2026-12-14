import '../cello/cello_constants.dart';
import 'score_model.dart';
import 'study_notation.dart';

/// Independent arrangements and original short studies, grouped by practice
/// level. The composer, arrangement scope and stable ID travel with the score.
/// Each caller gets fresh notes because evaluation is mutable.
abstract final class CompanionScores {
  static List<MusicalScore> get all => [
    StudyNotation.score(
      1,
      'star',
      '小星星 · 两种节奏变奏',
      'D Major',
      72,
      '前四小节先长后短。第 5 小节换成成对的八分音符，回到主题时把最后的 D 留足两拍。',
      'D3. D3e A3. A3e | B3. B3e A3h | G3. G3e F#3. F#3e | E3. E3e D3h |'
          'A3e A3e A3 G3e G3e G3 | F#3e F#3e F#3 E3h | A3 A3e A3e G3 G3e G3e | F#3 F#3e F#3e E3h |'
          'D3e D3e D3 A3. A3e | B3e B3e B3 A3h | G3. G3e F#3e F#3e F#3 | E3 E3 D3h',
      composer: '法国传统曲调',
      alias: 'Twinkle, Twinkle, Little Star',
    ),
    StudyNotation.score(
      1,
      'row',
      '轻舟荡漾 · 问答句',
      'D Major',
      80,
      '听第一句的 A 到升 F，再唱第二句的 G 到 E。用同样的短弓答句，收尾给长音多留些弓。',
      'A3 F#3 F#3h | G3 E3 E3h | D3 E3 F#3 G3 | A3 A3 A3h |'
          'A3 F#3 F#3 F#3 | G3 E3 E3 E3 | D3 F#3 A3 A3 | D3h. R |'
          'E3 E3 E3 E3 | E3 F#3 G3h | F#3 F#3 F#3 F#3 | F#3 G3 A3h |'
          'A3 F#3 F#3 F#3 | G3 E3 E3 E3 | D3 F#3 A3 A3 | D3w',
      composer: '德国传统曲调',
      alias: 'Lightly Row',
    ),
    StudyNotation.score(
      1,
      'wind',
      '风之歌 · 跳进与停弓',
      'D Major',
      72,
      '第 3 小节从 G 跳到高音 D，先慢练两个四指的位置。A 弦停弓一拍，下一句再起弓。',
      'D3 E3 F#3 G3 | A3 A3 A3 A3 | B3 G3 D4 B3 | A3h. R |'
          'B3 G3 D4 B3 | A3h. A3 | G3e G3e G3e G3e F#3e F#3e F#3e F#3e | E3 E3 F#3 A3 |'
          'G3e G3e G3e G3e F#3e F#3e F#3e F#3e | E3 E3 D3h',
      composer: '德国传统曲调',
      alias: 'Song of the Wind',
    ),
    StudyNotation.score(
      1,
      'rhody',
      '告诉罗蒂阿姨 · 句尾留白',
      'D Major',
      76,
      '首句从升 F 走向 D，再回到 E。对照第 4、8 小节，听两次结尾有什么不同。',
      'F#3h F#3 E3 | D3 D3 E3h | E3h E3 G3 | F#3h. R |'
          'F#3 F#3 F#3 E3 | D3 D3 E3 E3 | A3 A3 F#3 E3 | D3h. R',
      composer: '传统民歌',
      alias: 'Go Tell Aunt Rhody',
    ),
    StudyNotation.score(
      1,
      'children',
      '孩子们快来 · 圣诞歌',
      'G Major',
      72,
      '从弱拍的 D 起弓，下一拍落回 D。先数清第 5 小节的半拍停顿，再接第二句。',
      'D3e | D3 B2e D3e | D3 B2e D3e | C3 A2e A2e | B2 Re D3e |'
          'D3 B2e D3e | D3 B2e D3e | C3 A2e A2e | B2 Re B2e |'
          'A2 A2e A2e | C3 C3e C3e | B2 B2e B2e | E3 Re E3e |'
          'D3 D3e D3e | B2 D3e B2e | C3 A2e A2e | G2h',
      meter: 2,
      composer: 'J. A. P. 舒尔茨',
      alias: 'O Come, Little Children',
    ),
    StudyNotation.score(
      1,
      'may',
      '五月之歌 · 附点问答',
      'D Major',
      76,
      '把开头每拍再分为两格。D 占三格，升 F 只占一格，A 准时落在第三拍。',
      'D3. F#3e A3 D4 | B3. D4e A3h | G3 A3 F#3 D3 | E3h D3h |'
          'A3 A3 G3 G3 | F#3. G3e A3h | A3 A3 G3 G3 | F#3. G3e A3h |'
          'D3. F#3e A3 D4 | B3. D4e A3h | G3 A3 F#3 D3 | E3h D3h',
      composer: '德国传统曲调',
      alias: 'May Song',
    ),
    StudyNotation.score(
      1,
      'ago',
      '很久很久以前 · D 大调',
      'D Major',
      70,
      '从第二拍的两个短音开始唱。第 9 小节落到低音 A 时换到 G 弦，先慢练这处往返。',
      'D3 D3e E3e F#3 F#3e G3e | A3 B3e A3e F#3h | A3 G3e F#3e E3h | G3 F#3e E3e D3h |'
          'D3 D3e E3e F#3 F#3e G3e | A3 B3e A3e F#3h | A3 G3e F#3e E3 F#3e E3e | D3h. R |'
          'A3 G3e F#3e E3 A2e A2e | G3 F#3e E3e D3h | A3 G3e F#3e E3 A2e A2e | G3 F#3e E3e D3h |'
          'D3 D3e E3e F#3 F#3e G3e | A3 B3e A3e F#3h | A3 G3e F#3e E3 F#3e E3e | D3w',
      composer: 'T. H. 贝利',
      alias: 'Long, Long Ago',
    ),
    StudyNotation.score(
      1,
      'farmer',
      '快乐的农夫 · 开头主题简编',
      'C Major',
      72,
      '把弱起的 G 轻轻带向 C。第 3 小节从 F、A 到高音 C，先用短弓分清三音，再回到长拍。',
      'G2e | C3. E3e G3. C3e | F3e A3e C4e A3e G3. E3e | F3e D3e G2e F3e E3e C3e G2e E3e | B2 A2 G2 Re G2e |'
          'C3. E3e G3. C3e | F3e A3e C4e A3e G3. E3e | F3 D3 G3 B2 | C3h. R',
      composer: '舒曼 · Op. 68 No. 10',
      alias: 'The Happy Farmer',
    ),

    StudyNotation.score(
      1,
      'pulse',
      '一拍一停 · 轻落再起',
      'D Major',
      68,
      '空弦短弓后停一拍，弓毛留在弦上。第 5 小节将停顿缩到半拍，弓速保持均匀。',
      'D3 R A3 R | D3 R E3 R | F#3 R G3 R | A3h Rh |'
          'A3e Re B3e Re A3 R | G3e Re F#3e Re E3 R | D3e Re E3e Re F#3 E3 | D3h Rh',
    ),
    StudyNotation.score(
      1,
      'run_d',
      'D 大调 · 交替分弓',
      'D Major',
      60,
      '每拍拉两个音。先把每小节第一音拉稳，再在升 F、G 和空弦 A 之间匀速换弦。',
      'D3e E3e F#3e G3e | A3e B3e A3e G3e | F#3e A3e G3e E3e | D3e E3e D3 |'
          'F#3e G3e A3e B3e | D4e C#4e B3e A3e | G3e F#3e E3e F#3e | D3h',
      meter: 2,
    ),
    StudyNotation.score(
      1,
      'run_g',
      'G 大调 · 两弦接力',
      'G Major',
      66,
      'G 弦四指按 C，先回到三指 B 再接 D 空弦。第二句把升 F 拉准，再慢慢落回 G 弦。',
      'G2e B2e A2e C3e | B2e D3e C3e E3e | D3e F#3e E3e G3e | F#3e E3e D3 |'
          'G3e D3e F#3e D3e | E3e C3e D3e B2e | C3e A2e B2e A2e | G2h',
      meter: 2,
    ),
    StudyNotation.score(
      1,
      'steps',
      '圆舞步 · 三拍子短弓',
      'G Major',
      88,
      '第一拍用稍长的弓，第二、三拍轻轻收回。第 5 小节从高音区重复相同的重音。',
      'G2 B2 D3 | C3 A2 A2 | D3 F#3 A3 | G3h R |'
          'G3 B3 D4 | C4 A3 F#3 | E3 A3 F#3 | G3h.',
      meter: 3,
    ),
    StudyNotation.score(
      1,
      'song',
      '一句一呼吸 · 长短弓',
      'D Major',
      64,
      '第一拍先留一点弓，到第三拍再把长音送出去。第 4 小节休止时无声回弓。',
      'D3 E3 F#3h | E3 D3 A3h | B3 A3 G3 F#3 | E3h. R |'
          'A3 G3 F#3h | G3 E3 D3h | F#3 A3 G3 E3 | D3w',
    ),
    StudyNotation.score(
      1,
      'reach',
      '手指接力 · 交替落指',
      'D Major',
      64,
      'D 弦一指 E 和四指 G 交替，拇指放松。到 A 弦重复同样的指序，最后接回空弦。',
      'D3 E3 G3 E3 | F#3 E3 G3 E3 | D3 G3 F#3 E3 | D3h A3h |'
          'A3 B3 D4 B3 | C#4 B3 D4 B3 | A3 G3 F#3 E3 | D3w',
    ),

    StudyNotation.score(
      2,
      'ago_g',
      '很久很久以前 · G 大调回声变奏',
      'G Major',
      76,
      '先唱低声部开头，再听第 5 小节的高八度回声。相同旋律换弦后，保持每句重音的位置。',
      'G2 G2e A2e B2 B2e C3e | D3 E3e D3e B2h | D3 C3e B2e A2h | C3 B2e A2e G2h |'
          'G3 G3e A3e B3 B3e C4e | D4 E4e D4e B3h | D4 C4e B3e A3 B3e A3e | G3h. R |'
          'G2e G2e G2e A2e B2e B2e B2e C3e | D3e D3e E3e D3e B2h | D3 C3e B2e A2 B2e A2e | G2w',
      composer: 'T. H. 贝利',
      alias: 'Long, Long Ago',
    ),
    StudyNotation.score(
      2,
      'spring',
      '渴望春天 · 开头两句',
      'C Major',
      80,
      '弱起的 G 轻轻带进 C。每小节数两组，每组三个八分音符，比较两个乐句不同的落音。',
      'G2e | C3 E3e G3 C4e | G3. G3e E3e C3e | F3 F3e F3e G3e F3e | E3. R C3e |'
          'C3 E3e G3 C4e | G3. G3e E3e C3e | D3 D3e D3e E3e D3e | C3h.',
      composer: '莫扎特 · K. 596',
      alias: 'May Time',
      meter: 6,
    ),
    StudyNotation.score(
      2,
      'victory',
      '凯旋合唱 · 主题选段',
      'G Major',
      76,
      '第一小节的 B 拉满一拍半。第 3 小节用均匀的短弓把四个上行音带到高处。',
      'D3h B2. C3e | D3h G2h | A2e B2e C3e D3e C3 B2 | B2h A2h |'
          'B2e C3e D3e E3e D3 D3 | G3h D3h | B2e A2e G2e A2e B2 A2 | G2w',
      composer: '亨德尔 ·《犹大·马加比》',
      alias: 'Chorus from Judas Maccabaeus',
    ),
    StudyNotation.score(
      2,
      'moon',
      '荒城之月 · A 小调',
      'A Minor',
      64,
      '两次从 E 跳到 A，比较句尾的 E 与 A。第三句从高音 C 起弓，收在 E 上，休止时听余音。',
      'E3 E3 A3 B3 | C4 B3 A3h | F3 F3 E3 D3 | E3h. R |'
          'E3 E3 A3 B3 | C4 B3 A3h | F3 D3 E3. E3e | A3h. R |'
          'C4 C4 B3 A3 | F3 F3 E3h | D3 E3 F3. F3e | E3h. R |'
          'E3 E3 A3 B3 | C4 B3 A3h | F3 D3 E3. E3e | A3w',
      composer: '泷廉太郎',
      alias: 'The Moon over the Ruined Castle',
    ),
    StudyNotation.score(
      2,
      'march',
      '行进的脚步 · 附点与重拍',
      'D Major',
      78,
      '开头两组长短交替，短音只占半拍。第 5 小节把重音交给低音弦，保持步速。',
      'D3. E3e F#3. G3e | A3 A3 D4h | B3. A3e G3. F#3e | E3h A3 R |'
          'A2. B2e C#3. D3e | E3e F#3e G3e A3e B3 A3 | G3. A3e F#3 E3 | D3h D3 R',
    ),
    StudyNotation.score(
      2,
      'bounce',
      '舞会开场 · 弱起与轻落',
      'C Major',
      84,
      '两次弱起都占一拍。上弓连 G、B，下弓落到 C。第 5 小节先把 G 拉足两拍，再上弓连 D、E，下弓落到 F。',
      'G2e B2e | C3 E3 G3e E3e | F3 D3 B2e D3e | E3e F3e G3 A3 | G3h D3e E3e |'
          'F3 A3 C4e A3e | G3 E3 D3e F3e | E3 D3 G2 | C3h.',
      meter: 3,
    ),

    StudyNotation.score(
      3,
      'lullaby',
      '舒伯特摇篮曲 · 旋律简编',
      'C Major',
      58,
      '先唱出 E、G、D 的起伏。第 2 小节第二个 E 后移到 G 弦二把，四指按 D，四个短音一弓，回到 D 再换弓。',
      'E3 G3 D3e. E3s F3 | E3e E3e D3s C3s B2s C3s D3 G2 |'
          'E3 G3 D3e. E3s F3 | E3e E3e D3s E3s F3s D3s C3 R |'
          'D3. D3e E3e. D3s C3 | G3 F3e E3e D3 G2 |'
          'E3 G3 D3e. E3s F3 | E3e E3e D3s E3s F3s D3s C3h',
      composer: '舒伯特 · D 498',
      alias: 'Wiegenlied · Berceuse',
      notePositions: const {
        // Keep D–C–B–C and the following D on G, then release to open G.
        (2, 3): CelloPosition.second,
        (2, 4): CelloPosition.second,
        (2, 5): CelloPosition.second,
        (2, 6): CelloPosition.second,
        (2, 7): CelloPosition.second,
      },
    ),
    StudyNotation.score(
      3,
      'shift',
      '沿弦找音 · 一指换把',
      'D Major',
      58,
      '一指轻触弦，拇指随手移动。D 弦从 E 到升 F 移一个全音，再到 G 移半音。换到 A 弦，以相同距离找 B、升 C、D。',
      'E3h F#3h | G3h F#3h | E3 F#3 G3 F#3 | E3h D3h |'
          'B3h C#4h | D4h C#4h | B3 C#4 D4 C#4 | B3h A3h',
      positions: const {
        54: CelloPosition.second,
        55: CelloPosition.third,
        61: CelloPosition.second,
        62: CelloPosition.third,
      },
    ),
    StudyNotation.score(
      3,
      'skip',
      '起落之间 · 跳进与换弦',
      'G Major',
      76,
      '先分弓练空弦 G、D，再让三指 B 跳向四指 G。第 4 小节休止半拍，最后的空弦 D 上弓带到高音 G。',
      'G2e D3e B2e G3e | A2e E3e C3e A3e | B2e G3e C3e E3e | D3 Re D3e |'
          'G3e B2e A3e C3e | B3e D3e C4e E3e | D4e B3e A3e D3e | G3h',
      meter: 2,
    ),

    StudyNotation.score(
      4,
      'sonata',
      '古典奏鸣曲准备 · 和弦展开',
      'C Major',
      76,
      '先只拉第一、三拍，听 C 到高音 C、D 到高音 D。加回第二拍的两个短音时，第三拍仍要准时到。第 3 小节从高音 C 换弓到三把，三指 E、一指 D 分弓，再回一把一指 B。',
      'C3 E3e G3e C4 G3 | D3 F3e A3e D4 A3 | E3e G3e C4e E4e D4e B3e G3e F3e | E3 D3 G2h |'
          'C4e G3e E3e C3e A2 C3 | F3e A3e C4e A3e D3 F3 | G3e F3e E3e D3e C3 B2 | C3h. R',
      notePositions: const {
        (3, 4): CelloPosition.third,
        (3, 5): CelloPosition.third,
      },
    ),
    StudyNotation.score(
      4,
      'answer',
      '两种色彩 · 大调与小调',
      'G Major',
      66,
      '两个四小节都以下弓起，前两拍一弓。先比较 G 弦三指 B 与二指降 B，再比较 D 弦三指升 F 与二指 F。听到第四小节的休止，先默数一拍再起。',
      'G2 B2 D3 | G3 F#3 D3 | C3 A2 B2 | G2h R |'
          'G2 Bb2 D3 | G3 F3 D3 | Eb3 D3 Bb2 | G2h.',
      meter: 3,
    ),
    StudyNotation.score(
      5,
      'minor',
      'E 小调 · 宽广与流动',
      'E Minor',
      70,
      '先拍稳四拍。开头两拍一弓，第 4 小节第四拍停弓，心里继续数。第 5 小节开始一拍两音。听第 3、7 小节结尾的升 D 怎样走半音到 E。',
      'E3h B3h | C4 B3 A3 G3 | F#3h D#3h | E3h. R |'
          'E3e F#3e G3e A3e B3e C4e B3e A3e | G3e E3e F#3e D#3e E3e G3e B3e E4e |'
          'D#4e B3e C4e A3e G3e E3e F#3e D#3e | E3w',
      notePositions: const {
        // Resolve D sharp to E with 1–2 in half position both times.
        (3, 1): CelloPosition.half,
        (4, 1): CelloPosition.half,
        (6, 3): CelloPosition.half,
        (6, 8): CelloPosition.third,
        (7, 1): CelloPosition.third,
        (7, 7): CelloPosition.half,
        (8, 1): CelloPosition.half,
      },
    ),
    StudyNotation.score(
      5,
      'line',
      '长线条 · 四小节的呼吸',
      'F Major',
      56,
      '把四小节哼成一句。开头的 F 拉两拍，再移到 D 弦三把拉 G、A、降 B、A，附点降 B 占一拍半。第 5 小节用空弦 A 接半把一指降 B，比较同一对音在两根弦上的音色。',
      'F3h G3 A3 | Bb3. A3e G3 F3 | A3 C4 D4h | C4h. R |'
          'C4h A3 Bb3 | G3. A3e F3 D3 | G3 Bb3 A3 G3 | F3w',
      notePositions: const {
        (1, 2): CelloPosition.third,
        (1, 3): CelloPosition.third,
        (2, 1): CelloPosition.third,
        (2, 2): CelloPosition.third,
        // Keep all four quarter notes on D before dropping back to F.
        (7, 1): CelloPosition.third,
        (7, 2): CelloPosition.third,
        (7, 3): CelloPosition.third,
        (7, 4): CelloPosition.third,
      },
    ),
    StudyNotation.score(
      6,
      'six',
      '六拍舞步 · 每组三个短音',
      'D Minor',
      84,
      '每小节数两组，每组三个八分音符。第 4 小节拉空弦 A 时准备三把。下一小节在 A 弦用一、三、四指拉 D、E、F，换弓移到二把，用四、二、一指拉 E、D、升 C。',
      'D3e F3e A3e D4e C4e A3e | Bb3e A3e G3e F3e E3e D3e |'
          'E3e G3e Bb3e A3e G3e E3e | F3. A3. |'
          'D4e E4e F4e E4e D4e C#4e | D4e A3e F3e Bb3e G3e E3e |'
          'A3e F3e D3e G3e E3e C#3e | D3h.',
      meter: 6,
      notePositions: const {
        // On D, slide the first finger E–G and back in the second group.
        (3, 2): CelloPosition.third,
        (3, 3): CelloPosition.third,
        (3, 4): CelloPosition.third,
        (3, 5): CelloPosition.third,
        // Move the fourth finger F–E on the change of bow, then keep
        // the second finger ready for the resolution C sharp–D.
        (5, 1): CelloPosition.third,
        (5, 2): CelloPosition.third,
        (5, 3): CelloPosition.third,
        (5, 4): CelloPosition.second,
        (5, 5): CelloPosition.second,
        (5, 6): CelloPosition.second,
        (6, 1): CelloPosition.second,
        (6, 4): CelloPosition.third,
        (6, 5): CelloPosition.third,
      },
    ),
    StudyNotation.score(
      6,
      'echo',
      '轮流应答 · 两个声部',
      'G Minor',
      78,
      '前四小节由低音提问，高音在上方八度回答。第 5 小节起交换顺序。短音每拍两音一弓，长音换弓。答句少用一点弓长，拍子不变。',
      'G2e A2e Bb2e D3e C3 Bb2 | G3e A3e Bb3e D4e C4 Bb3 |'
          'A2 D3e C3e Bb2 G2 | A3 D4e C4e Bb3 G3 |'
          'D4e C4e Bb3e A3e G3 Bb3 | D3e C3e Bb2e A2e G2 Bb2 |'
          'A2e D3e F#3e A3e C4 A3 | G3h G2h',
      notePositions: const {
        // Prepare third position during open A. Cross D to A on 4–1.
        (2, 3): CelloPosition.third,
        (2, 4): CelloPosition.third,
        (2, 5): CelloPosition.half,
        (3, 2): CelloPosition.second,
        (3, 3): CelloPosition.second,
        (5, 5): CelloPosition.third,
        (5, 6): CelloPosition.third,
        (6, 1): CelloPosition.second,
        (6, 2): CelloPosition.second,
        (7, 3): CelloPosition.second,
        (7, 4): CelloPosition.second,
      },
    ),
    StudyNotation.score(
      7,
      'dance',
      '布列舞步 · 一拍弱起',
      'C Major',
      94,
      '用手轻拍第一拍和第三拍。上弓连 G、B，下弓落到四指 C。第 5 小节休止一拍后，上弓连 E、G，下弓落到高八度的 C。末尾低音 C 留足四拍。',
      'G2e B2e | C3 E3 G3 C4e B3e | A3 F3 D3 F3e E3e | D3 G3e F3e E3 D3 | C3h R E3e G3e |'
          'C4e D4e E4 C4 A3 | D4e C4e B3 G3 F3 | E3e F3e G3e E3e D3 G2 | C3w',
      notePositions: const {(6, 3): CelloPosition.second},
    ),
    StudyNotation.score(
      7,
      'sway',
      '西西里舞步 · 摇曳的附点',
      'G Minor',
      68,
      '每个大拍一弓，心里数六个十六分音符。第 5 小节下弓拉 D、降 E、F，依次占三格、一格、两格。上弓拉降 E、D，分四格、两格。两弓用时相同。',
      'G3e. A3s Bb3e D4 C4e | Bb3e. A3s G3e F#3 D3e | Eb3e. F3s G3e A3e C4e Bb3e | A3. D3. |'
          'D4e. Eb4s F4e Eb4 D4e | C4e. Bb3s A3e Bb3 G3e | A3e. G3s F#3e D3e F#3e A3e | G3h.',
      meter: 6,
      notePositions: const {
        (3, 2): CelloPosition.half,
        (3, 5): CelloPosition.half,
        // Use open D at the end of bar 4 to prepare A-string third.
        (5, 1): CelloPosition.third,
        (5, 2): CelloPosition.third,
        (5, 3): CelloPosition.third,
        (5, 4): CelloPosition.third,
        (5, 5): CelloPosition.third,
        (6, 1): CelloPosition.half,
        (6, 4): CelloPosition.third,
        (6, 5): CelloPosition.third,
        // Close on the D string, with A stopped on the fourth finger.
        (7, 1): CelloPosition.second,
        (7, 2): CelloPosition.second,
        (7, 3): CelloPosition.second,
        (7, 5): CelloPosition.second,
        (7, 6): CelloPosition.second,
        (8, 1): CelloPosition.second,
      },
    ),
    StudyNotation.score(
      8,
      'drive',
      '快速模进 · 四音移位',
      'G Major',
      66,
      '每拍四个十六分音符。先听第 2、5 小节相同的两拍，下一小节分别向上和向下发展。上行时借第 2 小节末的 D 弦四指 C 进入拇指把位，先只练 C 到 D。',
      'G3s A3s B3s G3s A3s B3s C4s A3s | B3s C4s D4s B3s C4s D4s E4s C4s |'
          'D4s E4s F#4s D4s E4s F#4s G4s E4s | F#4e E4e D4 |'
          'B3s C4s D4s B3s C4s D4s E4s C4s | D4s C4s B3s D4s C4s B3s A3s C4s |'
          'B3s A3s G3s B3s A3s G3s F#3s A3s | G3h',
      meter: 2,
      notePositions: const {
        // E on A, C on D. Switch to the octave frame for the rising
        // sequence but return to first when the pattern turns downward.
        (2, 7): CelloPosition.fourth,
        (2, 8): CelloPosition.fourth,
        (3, 1): CelloPosition.thumb,
        (3, 2): CelloPosition.thumb,
        (3, 3): CelloPosition.thumb,
        (3, 4): CelloPosition.thumb,
        (3, 5): CelloPosition.thumb,
        (3, 6): CelloPosition.thumb,
        (3, 7): CelloPosition.thumb,
        (3, 8): CelloPosition.thumb,
        (4, 1): CelloPosition.thumb,
        (4, 2): CelloPosition.thumb,
        (4, 3): CelloPosition.thumb,
        (5, 7): CelloPosition.fourth,
        (5, 8): CelloPosition.fourth,
        (7, 5): CelloPosition.second,
        (7, 6): CelloPosition.second,
        (7, 7): CelloPosition.second,
        (7, 8): CelloPosition.second,
      },
    ),
    StudyNotation.score(
      8,
      'elegy',
      'C 小调 · 挽歌式低音',
      'C Minor',
      54,
      '第 4 小节让低音 C 响满三拍，第四拍换气。第 5、6 小节把开头升高八度。高音降 E 到 D 用三把二、一指，下一弓移回半把，三指 C 连一指降 B。',
      'C3h G2 C3 | Eb3. D3e C3 Bb2 | Ab2 G2 F2 G2 | C2h. R |'
          'C4h G3 C4 | Eb4. D4e C4 Bb3 | Ab3 G3 D3 B2 | C3w',
      notePositions: const {
        (6, 1): CelloPosition.third,
        (6, 2): CelloPosition.third,
        (6, 3): CelloPosition.half,
        (7, 1): CelloPosition.third,
        (7, 2): CelloPosition.third,
      },
    ),
    StudyNotation.score(
      9,
      'c_concerto',
      'C 大调协奏曲准备 · 跨弦琶音',
      'C Major',
      80,
      '先找出第 5 小节三个不同八度的 C，再从低到高每拍添上第二个音。第三拍转入拇指把位，D 弦三指 G 换到 A 弦二指 C，第四拍回到 D 弦。',
      'C2e G2e C3e E3e G3 C4 | B3e G3e D3e B2e G2 D3 |'
          'A2e C3e F3e A3e C4e A3e F3e C3e | G2e D3e G3e B3e D4h |'
          'C3e G3e C4e E4e G4e C5e G4e E4e | C4e G3e E3e C3e D3e G3e B3e D4e |'
          'E4e D4e C4e B3e A3e G3e F3e D3e | C3h C2h',
      notePositions: const {
        (5, 3): CelloPosition.fourth,
        (5, 4): CelloPosition.fourth,
        (5, 5): CelloPosition.thumb,
        (5, 6): CelloPosition.thumb,
        (5, 7): CelloPosition.thumb,
        (5, 8): CelloPosition.thumb,
        (7, 1): CelloPosition.third,
        (7, 2): CelloPosition.third,
      },
    ),
    StudyNotation.score(
      9,
      'c_cantabile',
      '慢乐章 · 高音区连线',
      'F Major',
      60,
      '第 1 小节在 A 弦四把拉 F、G。第 2 小节移到拇指把位，拇指 A 连 D 弦三指 G。再听一次两个 G，换弦后要保留同一音高。',
      'F4h G4 | A4. G4e F4 | E4 G4 C4 | D4h C4 |'
          'A4h Bb4 | G4. F4e E4 | D4 C4 G3 | F3h.',
      meter: 3,
      notePositions: const {
        // The G after A is stopped on D, unlike the first G on A.
        (2, 1): CelloPosition.thumb,
        (2, 2): CelloPosition.thumb,
        (2, 3): CelloPosition.thumb,
        (3, 1): CelloPosition.thumb,
        (3, 2): CelloPosition.thumb,
        (3, 3): CelloPosition.fourth,
        (5, 1): CelloPosition.thumb,
        (5, 2): CelloPosition.thumb,
        (6, 1): CelloPosition.thumb,
        (6, 2): CelloPosition.thumb,
        (6, 3): CelloPosition.thumb,
        (7, 1): CelloPosition.thumb,
      },
    ),
    StudyNotation.score(
      10,
      'bb_concerto',
      '降 B 大调协奏曲准备 · 八度与三度',
      'Bb Major',
      76,
      '前两小节先唱低、高两组八度。第 5 小节听三把转到拇指把位后的降 B，用一指向拇指 A 靠近。第 6 小节同一位置改用二指拉高音 C。',
      'Bb2 Bb3 D3 F3 | Eb3 Eb4 G3 Bb3 | D3 D4 F3 A3 | Bb3h F3h |'
          'Bb3e D4e F4e Bb4e A4e F4e D4e Bb3e | C4e Eb4e G4e C5e Bb4e G4e Eb4e C4e |'
          'D4e F4e Bb4e F4e Eb4e C4e A3e F3e | Bb3h Bb2h',
      notePositions: const {
        (1, 2): CelloPosition.third,
        (2, 2): CelloPosition.third,
        (2, 3): CelloPosition.third,
        (2, 4): CelloPosition.third,
        (4, 1): CelloPosition.third,
        // The upper semitone at the crest falls on A, with the octave
        // frame allowing a return to F on D without shifting.
        (5, 1): CelloPosition.third,
        (5, 2): CelloPosition.third,
        (5, 3): CelloPosition.thumb,
        (5, 4): CelloPosition.thumb,
        (5, 5): CelloPosition.thumb,
        (5, 6): CelloPosition.thumb,
        (5, 7): CelloPosition.third,
        (5, 8): CelloPosition.third,
        (6, 1): CelloPosition.fourth,
        (6, 2): CelloPosition.thumb,
        (6, 3): CelloPosition.thumb,
        (6, 4): CelloPosition.thumb,
        (6, 5): CelloPosition.thumb,
        (6, 6): CelloPosition.thumb,
        (6, 7): CelloPosition.thumb,
        (6, 8): CelloPosition.fourth,
        (7, 1): CelloPosition.third,
        (7, 2): CelloPosition.third,
        (7, 3): CelloPosition.thumb,
        (7, 4): CelloPosition.thumb,
        (7, 5): CelloPosition.thumb,
        (7, 6): CelloPosition.fourth,
        (8, 1): CelloPosition.third,
      },
    ),
    StudyNotation.score(
      10,
      'bb_rondo',
      '降 B 大调回旋练习 · 主题再现',
      'Bb Major',
      88,
      '第 1、9 小节都用三把下弓连降 B、D，上弓连 F、D。比较第 3 小节和第 11 小节的第二个音。再从插句末的高音 F 直接接回主题，不添休止。',
      'Bb3e D4e F4e D4e | C4e Eb4e G4e Eb4e | D4e Bb3e C4e A3e | Bb3 R |'
          'G3e A3e Bb3e C4e | D4e C4e Bb3e A3e | G3e D4e F#4e D4e | G4 F4 |'
          'Bb3e D4e F4e D4e | C4e Eb4e G4e Eb4e | D4e F4e C4e A3e | Bb3h',
      meter: 2,
      notePositions: const {
        (1, 1): CelloPosition.third,
        (1, 2): CelloPosition.third,
        (1, 3): CelloPosition.third,
        (1, 4): CelloPosition.third,
        (2, 1): CelloPosition.fourth,
        (2, 2): CelloPosition.thumb,
        (2, 3): CelloPosition.thumb,
        (2, 4): CelloPosition.thumb,
        (3, 1): CelloPosition.third,
        (3, 2): CelloPosition.third,
        (3, 3): CelloPosition.half,
        (5, 1): CelloPosition.third,
        (5, 2): CelloPosition.third,
        (5, 4): CelloPosition.half,
        (7, 1): CelloPosition.third,
        (7, 2): CelloPosition.third,
        (7, 3): CelloPosition.thumb,
        (7, 4): CelloPosition.thumb,
        (8, 1): CelloPosition.thumb,
        (8, 2): CelloPosition.thumb,
        (9, 1): CelloPosition.third,
        (9, 2): CelloPosition.third,
        (9, 3): CelloPosition.third,
        (9, 4): CelloPosition.third,
        (10, 1): CelloPosition.fourth,
        (10, 2): CelloPosition.thumb,
        (10, 3): CelloPosition.thumb,
        (10, 4): CelloPosition.thumb,
        (11, 1): CelloPosition.third,
        (11, 2): CelloPosition.third,
        (11, 3): CelloPosition.half,
      },
    ),
  ];
}
