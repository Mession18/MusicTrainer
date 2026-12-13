import 'score_model.dart';
import 'study_notation.dart';

/// Short melody lines for listening and imitation. These are independent
/// arrangements of historical works. See docs/repertoire-sources.md for
/// source editions, transpositions, omissions and rhythmic simplifications.
abstract final class RepertoireScores {
  static List<MusicalScore> get all => [
    StudyNotation.score(
      1,
      'rig',
      '里戈东舞曲 · 键盘旋律',
      'C Major',
      84,
      '前八小节每四小节一问一答。第 9 小节把两个短音和一个长音连成一组，换弦时保持同样的拍速。',
      'C3 C3 B2 A2 | G2h. G2 | A2 A2 B2 G2 | C3h G2h |'
          'C3 C3 B2 A2 | G2h. G2 | A2 A2 B2 G2 | C3w |'
          'E3e F3e G3 E3e F3e G3 | F3 E3 D3 G2 | C3h D3h | E3h. D3 |'
          'E3e F3e G3 E3e F3e G3 | F3 E3 D3 G2 | A2h B2h | C3w',
      composer: '珀塞尔（传）· Z. 653',
      alias: 'Rigadoon',
      prefix: 'rep',
    ),
    StudyNotation.score(
      1,
      '841',
      'C 大调小步舞曲 · 第一段',
      'C Major',
      76,
      '开头三个 G 分三弓，不要越拉越快。第 3 小节先唱 E、D、E、F 的转折，再用一拍放进短音。',
      'G3 G3 G3 | G3 C4e B3e C4 | E3 D3e E3s F3s E3e D3e | E3 D3e E3e C3 |'
          'A3 A3 A3 | A3 G3e F3e E3e D3e | G3 F3e E3e D3e E3e | C3h.',
      composer: '巴赫（传）· BWV 841',
      alias: 'Minuet in C',
      prefix: 'rep',
      meter: 3,
    ),
    StudyNotation.score(
      2,
      '822',
      'G 大调小步舞曲 · 组曲选段',
      'G Major',
      80,
      '第 2 小节中间的一拍分成两个短音。第 10 小节找准升 C，第 17 小节听开头节奏怎样改变。',
      'D3 D3 D3 | B2 A2e B2e G2 | A2 D3 C3 | B2h A2 |'
          'D3 C3e B2e A2e G2e | E3 C3e B2e A2e G2e | F#2 E2e D2e F#2 | G2h. |'
          'B2 E3h | C#3 B2e C#3e A2 | D3 E3 F#3 | E3e D3e C#3e B2e A2 |'
          'A3 G3e F#3e E3e D3e | B3 G3e F#3e E3e D3e | C#3 A2 C#3 | D3h. |'
          'D3 C3e B2e A2 | B2 A2e B2e G2 | C3h C3e B2e | A2h. |'
          'D3 C3e B2e A2e G2e | E3 C3e B2e A2e G2e | F#2 E2e D2e F#2 | G2h.',
      composer: '巴赫 · BWV 822',
      alias: 'Menuet III',
      prefix: 'rep',
      meter: 3,
    ),
    StudyNotation.score(
      2,
      'hunt',
      '猎人合唱 · 号角主题',
      'D Major',
      62,
      '用短促的 A 带出强拍 D。四个十六分音符只占一拍，先在空弦上均匀拉出四下，再加入左手。',
      'A2e | D3 D3s E3s F#3s G3s | A3 F#3e F#3e | E3e A3e E3e A3e | F#3s G3s F#3s E3s D3e A2e |'
          'D3 D3s E3s F#3s G3s | A3 F#3e F#3e | E3e A3e C#4e B3e | A3 Re',
      composer: '韦伯 ·《自由射手》',
      alias: "Hunters’ Chorus",
      prefix: 'rep',
      meter: 2,
    ),
    StudyNotation.score(
      2,
      '808',
      'G 大调风笛舞曲 · 第二加沃特',
      'G Major',
      84,
      '先在心里唱一个持续的低音 G，再从弱拍的 D 进入。第 13 小节听到熟悉的起音时，放轻弓再接主题。',
      'D3 E3e C3e | D3 G3e A3e B3 A3e F#3e | G3 D3 G3 A3e F#3e |'
          'G3e A3e B3e C4e D4e B3e C4e A3e | B3h D4 E4e C4e |'
          'D4 C4e A3e B3e G3e A3e F#3e | G3 D3 E3e D3e G3e D3e |'
          'E3e D3e G3e D3e E3e D3e A3 | A3h A3 B3e G3e |'
          'C4 B3e G3e E4e C4e D4e B3e | C4e B3e A3e G3e A3e B3e C4e B3e |'
          'A3e G3e F#3e G3e A3e G3e F#3e E3e | D3h D3 E3e C3e |'
          'D3 G3e A3e B3 A3e F#3e | G3 D3 B3e F#3e G3e D3e |'
          'D4e F#3e G3e D3e B3e F#3e G3e D3e | G3h',
      composer: '巴赫 · BWV 808',
      alias: 'Gavotte II ou la Musette',
      prefix: 'rep',
      meter: 2,
      cutTime: true,
    ),
    StudyNotation.score(
      2,
      'march',
      'G 大调进行曲 · 终曲合唱选段',
      'G Major',
      88,
      '先在每个二分音符上走一步。第 4 和第 8 小节停弓时脚下继续走，第 9 小节从 B 开始，听每组高音怎样逐步下行。',
      'B3h A3h | G3 F#3e E3e D3 E3e F#3e | G3 A3e B3e C4 B3 | B3 A3 Rh |'
          'C4h A3h | D3 D3e E3e F#3 F#3e G3e | A3 B3e C4e D4 C4 | C4 B3 Rh |'
          'B3h B3h | B3 A3 Rh | A3h A3h | A3 G3 Rh |'
          'G3h G3h | G3 F#3e E3e A3 G3 | F#3h E3h | D3h Rh',
      composer: '巴赫 · BWV 207',
      alias: 'Kortte lebe, Kortte blühe',
      prefix: 'rep',
      meter: 2,
      cutTime: true,
    ),
    StudyNotation.score(
      2,
      'witch',
      '女巫之舞 · 主题八小节',
      'D Major',
      60,
      '开头轻拉升 F，把短休止也数进去。第 7 小节的三连音已改为一长两短，先把两个 A 的八度落点找准。',
      'F#3e Rs E3s D3e Rs C#3s | D3e Re A2 | G3e Rs F#3s E3e Rs D#3s | E3e Re A2 |'
          'F#3e Rs E3s D3e Rs C#3s | B2e Re E3 | A2e C#3s E3s A3e E3s C#3s | A2 R',
      composer: '帕格尼尼 · Op. 8',
      alias: 'Le streghe',
      prefix: 'rep',
      meter: 2,
    ),
    StudyNotation.score(
      2,
      'gren',
      '两个掷弹兵 · 声乐开头简编',
      'A Minor',
      64,
      '按稳定的步速数过休止。第 4 小节让升 G 先回到升 F，再听 E 落稳。原作三连音在这里改为均分节奏。',
      'E3 | A3 A3e B3e C4e C4s C4s B3e. B3s | A3 Rh C4 |'
          'B3 A3e A3e G#3 F#3e. F#3s | E3 E3 R E3 |'
          'A3. B3e C4e C4s C4s B3e B3s B3s | A3 Rh C4 | B3 A3e A3e G#3. F#3e | E3 E3 R',
      composer: '舒曼 · Op. 49 No. 1',
      alias: 'Die beiden Grenadiere',
      prefix: 'rep',
    ),
    StudyNotation.score(
      2,
      'gav',
      '加沃特舞曲 · 开头八小节',
      'D Major',
      68,
      '用小弓段拉开头的八个短音。第 2 小节先在两根弦上找出相隔八度的两个 D，再练高低往返。',
      'A3e B3e A3e F#3e G3e A3e G3e E3e | D3 D4 D3 R |'
          'G3e A3e G3e E3e F#3e G3e F#3e D3e | E3 A3 A2 R |'
          'A3e B3e A3e F#3e G3e A3e G3e E3e | D3 D4 D3 R |'
          'F#3 D3e B2e D3 B2e G#2e | A2 A3 A2 R',
      composer: '戈塞克 ·《罗西娜》',
      alias: 'Gavotte',
      prefix: 'rep',
    ),
    StudyNotation.score(
      2,
      'bour',
      '布列舞曲 · 长笛奏鸣曲选段',
      'G Major',
      76,
      '弱起和下一小节都是 D，第二个更有分量。第 6 小节先把升 C 和空弦 D 唱准，再连起八个短音。',
      'D3 | D3 B2 C3e B2e A2e G2e | E3 G3h F#3e E3e |'
          'D3 C3e B2e A2e B2e C3e A2e | B2 G2h A2 |'
          'B2e C#3e D3e B2e C#3e D3e E3e C#3e | D3e E3e F#3e D3e E3e F#3e G3e E3e |'
          'F#3e G3e A3 A2 C#3 | D3h.',
      composer: '亨德尔 · HWV 363b',
      alias: 'Bourrée',
      prefix: 'rep',
    ),
  ];
}
