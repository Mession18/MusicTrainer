import 'sample_scores.dart';
import 'score_model.dart';

/// Targets use the printed bar numbers. Only practice navigation needs the
/// flattened, inclusive note indices, including any pickup.
class CurriculumStep {
  final int stepNumber, startMeasure, endMeasure;
  final String title, prerequisite, objective, listenFor;
  final List<String> biomechanicsTips, commonPitfalls;
  final String passingCriteria;
  final MusicalScore score;

  CurriculumStep({
    required this.stepNumber,
    required this.title,
    required this.prerequisite,
    required this.objective,
    required this.listenFor,
    required this.startMeasure,
    required this.endMeasure,
    required this.biomechanicsTips,
    required this.commonPitfalls,
    required this.passingCriteria,
    required this.score,
  }) : assert(startMeasure <= endMeasure),
       assert(score.measures.any((m) => m.number == startMeasure)),
       assert(score.measures.any((m) => m.number == endMeasure));

  String get school => score.composer;
  int get startIndex =>
      score.allNotes.indexWhere((n) => n.measureNumber == startMeasure);
  int get endIndex =>
      score.allNotes.lastIndexWhere((n) => n.measureNumber == endMeasure);
  String get rangeLabel => startMeasure == endMeasure
      ? '第 $startMeasure 小节'
      : '第 $startMeasure–$endMeasure 小节';

  // Derive the cue directly from the fingering used on the practice screen,
  // including deliberate same-pitch choices on a different string.
  Iterable<ScoreMeasure> get targetMeasures => score.measures.where(
    (bar) => bar.number >= startMeasure && bar.number <= endMeasure,
  );
}

class CelloCourseStage {
  final int levelNumber;
  final String name, shortName, subtitle, targetAudience;
  final String methodologyOverview, schoolPhilosophy;
  final List<String> bowingTechniques, leftHandTechniques;
  final List<String> recommendedBooks, practiceGoals;
  final List<CurriculumStep> steps;
  String get id => 'stage_$levelNumber';
  List<MusicalScore> get scores => steps.map((s) => s.score).toList();

  const CelloCourseStage({
    required this.levelNumber,
    required this.name,
    required this.shortName,
    required this.subtitle,
    required this.targetAudience,
    required this.methodologyOverview,
    required this.schoolPhilosophy,
    required this.bowingTechniques,
    required this.leftHandTechniques,
    required this.recommendedBooks,
    required this.practiceGoals,
    required this.steps,
  });
}

class CelloCurriculumManager {
  static final List<CelloCourseStage> stages = [
    CelloCourseStage(
      levelNumber: 1,
      shortName: '入门启蒙',
      name: '长弓与第一把位',
      subtitle: '空弦起步，听懂全音和半音。',
      targetAudience: '第一次接触大提琴，或希望重新检查基本音准。',
      methodologyOverview: '每天挑一个短乐句，先听一次再唱一次。可以从一根弦开始，逐渐加上左手。',
      schoolPhilosophy: '先能听出差别，再决定手指需要移动多少。',
      bowingTechniques: ['空弦长弓、同音换弓、相邻弦过渡。'],
      leftHandTechniques: ['用空弦作参照，在第一把位找出 1、2、3、4 指。'],
      recommendedBooks: ['铃木大提琴教程 · 第 1 册'],
      practiceGoals: ['能在四根弦上保持四拍长音，并拉出一段第一把位的旋律。'],
      steps: [
        CurriculumStep(
          stepNumber: 1,
          title: '四根空弦各拉四拍',
          score: SampleScores.openStringsWarmup,
          startMeasure: 1,
          endMeasure: 4,
          prerequisite: '先调好 C、G、D、A 四根弦，能跟着节拍数到四。',
          objective: '让每根空弦从第一拍响到第四拍末，再换到相邻的弦。',
          listenFor: '听四次起弓，各数四拍。留意声音是提前消失，还是一直延续到下一拍。',
          biomechanicsTips: [
            '先在 D 空弦试一弓，默数四拍，第二拍结束时检查还剩多少弓长。',
            '按 C、G、D、A 的顺序拉。换弦前让右臂靠近下一根弦的高度，第一拍再发声。',
          ],
          commonPitfalls: ['第四拍没声音时，试着把前两拍的弓速放慢。若总是同一根空弦偏音，先回调音器检查。'],
          passingCriteria: '连续两轮每根弦都拉足四拍，回听时每次换弦只听见一个清晰的新起音。',
        ),
        CurriculumStep(
          stepNumber: 2,
          title: '在 D 弦和 A 弦找准第一把位',
          score: SampleScores.twinkleLittleStar,
          startMeasure: 1,
          endMeasure: 4,
          prerequisite: '能把 D、A 两根空弦分开拉响，换弦时跟得上拍子。',
          objective: '用 A 弦 1 指找到 B3，再用 D 弦 4 指找到 G3。',
          listenFor: '先唱出第 2 小节 B、B、A，再唱第 3 小节 G、G、升 F、升 F，听清每次同音换弓。',
          biomechanicsTips: [
            '空弦 A 拉两拍，再把 1 指落在 A 弦拉 B。回到 A，听两次空弦是否一致。',
            '第 3 小节换到 D 弦，先放好 4 指拉 G，再抬起 4 指用 3 指拉升 F。重复音各换一次弓。',
          ],
          commonPitfalls: ['如果 G 偏低，先单独听一次示范，再将落指点略向琴码移。若同音卡住，短暂停弓后重新发音。'],
          passingCriteria: '逐音练能连续通过 B、A、G、升 F，跟拍时第 2 和第 4 小节的尾音都能拉满两拍。',
        ),
        CurriculumStep(
          stepNumber: 3,
          title: '辨认半音和全音',
          score: SampleScores.odeToJoyCello,
          startMeasure: 1,
          endMeasure: 2,
          prerequisite: '能在 D 弦找到 E3 和 G3。',
          objective: '听出 E 到 F 的半音和 F 到 G 的全音。',
          listenFor: '先唱 E、E、F、G，再接 G、F、E、D。比较上行和下行时半音的位置。',
          biomechanicsTips: [
            'D 弦 1 指拉 E、2 指拉 F、4 指拉 G，按音高调整相邻手指的距离。',
            '返回时先抬起 4 指，再回到 1 指。',
          ],
          commonPitfalls: ['F 如果常常偏高，单独交替拉 E 和 F，再接 G。'],
          passingCriteria: '不看屏幕也能唱对这两组音，按谱拉两遍，F 都能拉准。',
        ),
        CurriculumStep(
          stepNumber: 4,
          title: '从音阶转入琶音',
          score: SampleScores.cMajorTwoOctaveScale,
          startMeasure: 7,
          endMeasure: 10,
          prerequisite: '能拉出四根空弦和第一把位的自然音。',
          objective: '拉完下行音阶，接着用 C、E、G 向上拉出琶音。',
          listenFor: '听第 8 小节长 C 后音高如何再次从低 C 起步。',
          biomechanicsTips: [
            '先拉第 7、8 小节，C 持续三拍。',
            '下一小节重新起弓，把 C、E、G、C 四音平均分成四拍。',
          ],
          commonPitfalls: ['琶音误拉成音阶时，先唱一遍 C、E、G，再看指板。'],
          passingCriteria: '能从下行音阶接入上行琶音，低 C 两次起弓清楚。',
        ),
      ],
    ),
    CelloCourseStage(
      levelNumber: 2,
      shortName: '初级进阶',
      name: '换弦与节奏',
      subtitle: '从三拍子换弦到四音连弓。',
      targetAudience: '能在第一把位找到常用音，想让换弦更连贯。',
      methodologyOverview: '先用空弦模拟节奏，再加入按指。一次只改一个动作，听同一句有什么变化。',
      schoolPhilosophy: '示范用于对照音高和节奏。具体弓法请结合动作提示自行尝试。',
      bowingTechniques: ['相邻弦转换、清晰分弓、两音与四音连弓。'],
      leftHandTechniques: ['换弦前想好下一根弦上第一个手指的位置。'],
      recommendedBooks: ['铃木大提琴教程 · 第 1、2 册'],
      practiceGoals: ['换弦时保持节拍，能用不同弓法表达同一组音。'],
      steps: [
        CurriculumStep(
          stepNumber: 5,
          title: '三拍子里从 A 弦换到 D 弦',
          score: SampleScores.frenchFolkSong,
          startMeasure: 2,
          endMeasure: 4,
          prerequisite: '能找到 A 弦 1 指的 B 和 D 弦 4 指的 G。',
          objective: '把第 2 小节末的空弦 A 接到下一小节第一拍的 G。',
          listenFor: '跟着唱 B、A，听 B 占两拍、A 只占一拍。接着唱 G、升 F、E 和三拍的 D。',
          biomechanicsTips: [
            '先练空弦 A 接空弦 D，让右臂找到两根弦的高度差。',
            '再拉 A 时提前准备 D 弦 4 指，换到 G 后依次用 3、1 指，最后拉 D 空弦。',
          ],
          commonPitfalls: ['换弦抢拍时先用脚轻点三拍。若听见两根弦一起响，放慢速度，找到 D 弦后再起弓。'],
          passingCriteria: '连续拉两次，G 都落在第一拍，最后的空弦 D 都能保持三个整拍。',
        ),
        CurriculumStep(
          stepNumber: 6,
          title: '把每次起弓拉清楚',
          score: SampleScores.dotzauerEtudeNo1,
          startMeasure: 1,
          endMeasure: 2,
          prerequisite: '能在 G、D 两弦找到 C、E 和 G。',
          objective: '把两个相似的分解和弦拉出不同的收尾。',
          listenFor: '第一小节四个短音，第二小节最后一个音延长，听出差别。',
          biomechanicsTips: [
            '先在中弓拉四个分弓，每个音之前有明确的准备。',
            '第二次到 G 后放慢弓速，让这个音多延续一拍。',
          ],
          commonPitfalls: ['起音有刮擦声时，先减轻接触，慢一点把弓带起来。'],
          passingCriteria: '第一小节四音均匀，第二小节的 G 持续两拍，起音没有多余撞击。',
        ),
        CurriculumStep(
          stepNumber: 7,
          title: '四个八分音符分配一弓',
          score: SampleScores.sebastianLeeEtude,
          startMeasure: 1,
          endMeasure: 2,
          prerequisite: '能分弓拉出第一小节的四个音。',
          objective: '在两个拍子里均匀拉出四个音。',
          listenFor: '把前四音听成两对，听后面节奏何时变宽。',
          biomechanicsTips: ['先两音一弓，每拍换弓。', '再试四音一弓，拉完第二个音时留下一半可用弓长。'],
          commonPitfalls: ['如果最后一个音特别轻，先减少前两个音用掉的弓长。'],
          passingCriteria: '用相同速度分别拉两音一弓和四音一弓，四个音都能清楚听见。',
        ),
        CurriculumStep(
          stepNumber: 8,
          title: '小步舞曲的强弱与分弓',
          score: SampleScores.bachMinuet1,
          startMeasure: 1,
          endMeasure: 2,
          prerequisite: '能在一拍内平均拉出两个音。',
          objective: '让舞曲的第一拍清楚，后两拍保持轻巧。',
          listenFor: '先听一个长音接四个短音，再听第二小节的三个等长音。',
          biomechanicsTips: ['跟着拍手，第一小节数一、二和、三和。', '短音用小一点的弓段，下一小节仍按三拍走。'],
          commonPitfalls: ['短音一快就抢拍时，先只唱出第一个音和下一小节第一个音。'],
          passingCriteria: '两小节各数三拍，第二小节最后两个 G 都重新起弓。',
        ),
      ],
    ),
    CelloCourseStage(
      levelNumber: 3,
      shortName: '把位拓展',
      name: '低把位之间的移动',
      subtitle: '找准半把位，慢练第二、第三把位。',
      targetAudience: '能在第一把位稳定拉出音阶，准备尝试换把。',
      methodologyOverview: '单独找准起点和终点，再把两个音慢慢连起来。往返各一次，比较回到原音时的音高。',
      schoolPhilosophy: '同一个音可能有多种指法。本课指法服务于指定的换把练习。',
      bowingTechniques: ['留足弓长，注意换把前后有没有无意的重音。'],
      leftHandTechniques: ['半把位、第二把位和第三把位的定位与返回。'],
      recommendedBooks: ['费亚尔大提琴每日练习'],
      practiceGoals: ['能在换把后找准目标音，再按原来的速度返回。'],
      steps: [
        CurriculumStep(
          stepNumber: 9,
          title: '半把位找降 B',
          score: SampleScores.bachMinuet2,
          startMeasure: 1,
          endMeasure: 2,
          prerequisite: '能分辨 A 空弦和第一把位的 B。',
          objective: '听准降 B 与 A 空弦之间的半音。',
          listenFor: '先听降 B 往下到 A，再对照下一小节的 G 到升 F。',
          biomechanicsTips: [
            '在 A 弦上用半把位 1 指按降 B，拉两拍后抬指听空弦。',
            '回到 D 弦时放回第一把位，比较两个下行半音。',
          ],
          commonPitfalls: ['降 B 拉成 B 时，先回空弦，再让 1 指靠近弦枕一点。'],
          passingCriteria: '每次都能从降 B 回到空弦 A，再拉清 G 和升 F。',
        ),
        CurriculumStep(
          stepNumber: 10,
          title: '从弱起进入换把',
          score: SampleScores.greensleeves,
          startMeasure: 1,
          endMeasure: 3,
          prerequisite: '能读三拍子和附点四分音符。',
          objective: '在弱起之后准时落到第二把位的 C。',
          listenFor: '第一小节只有一拍，听到 C 才是下一小节的第一拍。',
          biomechanicsTips: [
            '先在 G 弦拉 A，接着找第二把位的 C，保持两拍。',
            '换到第三把位找 D，再按下一小节的长短节奏拉。',
          ],
          commonPitfalls: ['开头容易多等两拍时，先数一、二，在三上唱 A。'],
          passingCriteria: '弱起进入后，C 落在强拍，第三拍的 D 不挤占下一小节。',
        ),
        CurriculumStep(
          stepNumber: 11,
          title: '连起两根弦上的半音',
          score: SampleScores.tchaikovskyOldFrenchSong,
          startMeasure: 1,
          endMeasure: 3,
          prerequisite: '能分别找到第三把位和半把位。',
          objective: '从 D 弦上的 A 平稳接到 A 弦的降 B。',
          listenFor: '听 G、A、降 B 的上行，注意后两个音比前两个音更近。',
          biomechanicsTips: [
            '先单练 D 弦第三把位的 G 和 A。',
            '换弦前先想好降 B 的音高，再移到 A 弦的半把位。',
          ],
          commonPitfalls: ['如果换弦时有明显停顿，先只拉 A 和降 B，用两拍准备每个音。'],
          passingCriteria: '上行与回落时降 B 的音高一致，两次换弦都没有多加一拍。',
        ),
        CurriculumStep(
          stepNumber: 12,
          title: '在音阶顶端换把',
          score: SampleScores.feuillardPositionStudy,
          startMeasure: 2,
          endMeasure: 3,
          prerequisite: '能在 A 弦找到第一把位的升 C。',
          objective: '从升 C 换到第三把位的 D、E，再回到原位置。',
          listenFor: '听两小节交界处的升 C、D、E、D 四个音。',
          biomechanicsTips: [
            '先只拉升 C 和 D，换把时让手轻松跟随。',
            '把 E 加上后原路返回，回到升 C 时和开头比较。',
          ],
          commonPitfalls: ['如果回程升 C 偏高，把回到第一把位的动作单独放慢。'],
          passingCriteria: '两次升 C 音高接近，顶端 E 前后没有额外停顿。',
        ),
      ],
    ),
    CelloCourseStage(
      levelNumber: 4,
      shortName: '中级跨越',
      name: '高音区长句',
      subtitle: '进入第四把位，把握高音和长音。',
      targetAudience: '已熟悉低把位之间的移动，想练习高音区的音准。',
      methodologyOverview: '先练到达高音的那一步，再补前后音。拉稳直音后再尝试改变音色。',
      schoolPhilosophy: '录音回听适合比较音色。音高数据可以帮助定位需要复练的地方。',
      bowingTechniques: ['控制长音的尾部，分配长短音的用弓。'],
      leftHandTechniques: ['第四把位定位、高音回落和揉弦准备。'],
      recommendedBooks: ['费亚尔大提琴每日练习'],
      practiceGoals: ['能在保持节拍的同时拉出稳定的高音长句。'],
      steps: [
        CurriculumStep(
          stepNumber: 13,
          title: '让高音 G 保持三拍',
          score: SampleScores.theSwanTheme,
          startMeasure: 2,
          endMeasure: 4,
          prerequisite: '能在 A 弦用第四把位找到 E4。',
          objective: '跨过 D4 后找到 G4，并将声音延续三拍。',
          listenFor: '跟唱 B、D、高音 G，听高音 G 如何回到升 F 与 E。',
          biomechanicsTips: [
            '先在第四把位单练 G、升 F、E，再从前一小节的 D 接入。',
            '为高音预留一整段弓，观察第三拍的音量。',
          ],
          commonPitfalls: ['如果高音开头总有滑动声，放慢速度，先在心里听到 G 再落指。'],
          passingCriteria: '连续拉两遍，高音 G 都能直接拉准，并在第三拍结束后换音。',
        ),
        CurriculumStep(
          stepNumber: 14,
          title: '从短音换到长音',
          score: SampleScores.brahmsLullaby,
          startMeasure: 1,
          endMeasure: 2,
          prerequisite: '能在 D 弦分别找到 G3 和第四把位 B3。',
          objective: '在两个短 G 后准时换到长 B。',
          listenFor: '听短、短、长的组合，第二遍在相同位置换音。',
          biomechanicsTips: [
            'D 弦上的两个 G 各占半拍，分开起弓。',
            '换到第四把位拉 B 时让弓速变慢，维持剩余两拍。',
          ],
          commonPitfalls: ['如果第二个 G 消失，先按半速把两个起音分开。'],
          passingCriteria: '两遍的 B 都从第二拍开始，起音清楚且持续两拍。',
        ),
        CurriculumStep(
          stepNumber: 15,
          title: '先稳住长音再试揉弦',
          score: SampleScores.schumannTraumerei,
          startMeasure: 5,
          endMeasure: 7,
          prerequisite: '能在 A 弦上独立找准第四把位的 E、F。',
          objective: '用直音拉准两个高音，再比较轻微揉弦前后的音色。',
          listenFor: '先听平稳示范里的 C、F，再听自然演奏里同一对长音。',
          biomechanicsTips: [
            '先直音拉第 6 小节，两个音各两拍。',
            '高音稳定后可尝试轻微揉弦，用回听比较音高中心是否移动。',
          ],
          commonPitfalls: ['如果加入揉弦后音高明显变化，先缩小幅度，回到稳定的长音。'],
          passingCriteria: '直音的 F 能保持两拍，能用听觉辨别两种长音的区别。',
        ),
        CurriculumStep(
          stepNumber: 16,
          title: '琶音上行后平稳回落',
          score: SampleScores.goltermannEtude,
          startMeasure: 1,
          endMeasure: 2,
          prerequisite: '能分开找到高音 G4 和 A4。',
          objective: '在最高音处转向，保持前后短音等长。',
          listenFor: '听每小节第四个短音的最高点，再听回落后的长音。',
          biomechanicsTips: ['先单练上行四音，确定最高音落在哪个位置。', '把最高音和随后三个音连起来，最后一个音占一拍。'],
          commonPitfalls: ['下行容易加速时，在最高音后轻数下一拍。'],
          passingCriteria: '每小节最后的整拍都能保留，下一组在第一拍开始。',
        ),
      ],
    ),
    CelloCourseStage(
      levelNumber: 5,
      shortName: '换把穿梭',
      name: '跨音区与复拍子',
      subtitle: '三八度音阶、双音预备与六八拍。',
      targetAudience: '已有高把位基础，能在慢速中平稳换弦。',
      methodologyOverview: '先减慢速度、分开音区，再将不同音区连起来。六八拍可以从每组三个短音开始数。',
      schoolPhilosophy: '本阶段的双音预备把两个声音分开练，软件只评估单音。',
      bowingTechniques: ['跨弦音量平衡、六八拍分组和长短节奏。'],
      leftHandTechniques: ['上行与下行使用清晰的定位音，复核拇指把位。'],
      recommendedBooks: ['克伦格尔大提琴音阶练习'],
      practiceGoals: ['能在不同音区维持同一速度，并听出每组三个短音的重心。'],
      steps: [
        CurriculumStep(
          stepNumber: 17,
          title: '跨过三八度音阶的顶点',
          score: SampleScores.klengelScaleStudy,
          startMeasure: 4,
          endMeasure: 7,
          prerequisite: '熟悉 A 弦高音区，能单独找到拇指把位。',
          objective: '保持上行速度，到 C5 停足三个八分音符再返回。',
          listenFor: '听 B4 到 C5 的半音，数清 C5 的时值。',
          biomechanicsTips: ['先在高把位上单练 A、B、C 的上行和回落。', '再接回第四小节，双手保持相同的分组。'],
          commonPitfalls: ['如果把高 C 拉成整小节，改用八分音符数一、二、三、四，在二上进入 C。'],
          passingCriteria: '顶音的进入与离开都在预定拍点，下行四个短音均匀。',
        ),
        CurriculumStep(
          stepNumber: 18,
          title: '先分开听两根弦',
          score: SampleScores.bachDoubleStopChorale,
          startMeasure: 1,
          endMeasure: 3,
          prerequisite: '能单独拉准 D、A 弦上的第一把位音。',
          objective: '用单音比较两根弦交替时的音量。',
          listenFor: '听升 F 到空弦 A 的音色变化，再听 A 回到 G。',
          biomechanicsTips: [
            '先逐个拉 D、升 F、A，每个音只让一根弦发声。',
            '再连上 B 和 A，保持两根弦之间的响度接近。',
          ],
          commonPitfalls: ['若总有另一根弦混入，先回到两根空弦之间慢换弦。'],
          passingCriteria: '回听时能清楚区分两根弦上的单音。本课不练同时发声的双音。',
        ),
        CurriculumStep(
          stepNumber: 19,
          title: '把六个八分音符分成两组',
          score: SampleScores.bachSuite1Gigue,
          startMeasure: 1,
          endMeasure: 2,
          prerequisite: '能保持连续八分音符等长。',
          objective: '在两种节奏中都听到每小节两个大拍。',
          listenFor: '第一小节听成三加三，第二小节听成长短、长短。',
          biomechanicsTips: [
            '先每三个八分音符轻点一次，注意第一个和第四个位置。',
            '第二小节每组先拉两个单位的长音，再拉一个单位的短音。',
          ],
          commonPitfalls: ['短音提前时，先不换音，在同一根空弦上做出两组节奏。'],
          passingCriteria: '两小节的每组一样长，第二小节没有因为音符少而提前结束。',
        ),
        CurriculumStep(
          stepNumber: 20,
          title: '复拍子里的长短变化',
          score: SampleScores.faureSicilienne,
          startMeasure: 1,
          endMeasure: 2,
          prerequisite: '能把六个八分音符稳定分成两组。',
          objective: '在两组长短音之后，保持一个完整的大拍。',
          listenFor: '听第 2 小节的 D 比第 1 小节的 G 多出多长。',
          biomechanicsTips: ['用八分音符计数，第一小节两次拉二加一。', '第二小节先给 D 三个单位，再拉降 B 和 G。'],
          commonPitfalls: ['如果 D 拉短了，先用嘴数三个单位，再用弓模仿。'],
          passingCriteria: '连续两遍保持同一大拍，第 2 小节的降 B 都在第四个八分音符上出现。',
        ),
      ],
    ),
    CelloCourseStage(
      levelNumber: 6,
      shortName: '大师名作',
      name: '舞曲与快速音群',
      subtitle: '用前奏曲、慢舞曲和琶音训练不同的分组。',
      targetAudience: '能在高把位稳定换弦，有快速音阶练习经验。',
      methodologyOverview: '把密集音符分成短组，先拉每组的第一个音，再补中间音。到目标速度后再从头连起来。',
      schoolPhilosophy: '选用短谱和风格练习，重点是组织音群与乐句。',
      bowingTechniques: ['快速换弦、附点节奏与连续短音的分配。'],
      leftHandTechniques: ['高音区转向、跨音区琶音。'],
      recommendedBooks: ['巴赫无伴奏大提琴组曲 · 第一组曲'],
      practiceGoals: ['能分辨旋律重心，在不同速度下保持音群的清晰度。'],
      steps: [
        CurriculumStep(
          stepNumber: 21,
          title: '在快速音群里听低音',
          score: SampleScores.bachSuiteNo1Prelude,
          startMeasure: 1,
          endMeasure: 2,
          prerequisite: '能慢速保持每拍四个音。',
          objective: '在连续十六分音符中准确找到反复出现的低 G。',
          listenFor: '只跟着低 G 轻点，每小节能听见两次。',
          biomechanicsTips: [
            '先练前八个音，以四音为一拍，下一组从低 G 重新开始。',
            '进入第 2 小节时确认内声从 D、B 变为 E、C。',
          ],
          commonPitfalls: ['如果换小节后节奏散开，先减半速度，单独练前后各一拍。'],
          passingCriteria: '每小节第一、三拍的低 G 都落在拍点，右手没有为换弦额外停顿。',
        ),
        CurriculumStep(
          stepNumber: 22,
          title: '把第二拍唱出来',
          score: SampleScores.bachSuite1Sarabande,
          startMeasure: 1,
          endMeasure: 3,
          prerequisite: '能分辨附点四分音符与八分音符。',
          objective: '让第二拍开始的长音跨过第三拍前半。',
          listenFor: '先听第 1、3 小节结尾的短音，再比较第 2 小节拉满的长音。',
          biomechanicsTips: [
            '把每拍分成两个单位，第 1 小节按二、三、一分配。',
            '第 2 小节把剩余两拍连成长音，下一小节再回到前一组节奏。',
          ],
          commonPitfalls: ['如果短音提早出现，先在空弦上数完五个单位再换音。'],
          passingCriteria: '第 1、3 小节末尾的短音都只占最后半拍。',
        ),
        CurriculumStep(
          stepNumber: 23,
          title: '快速音阶的转向',
          score: SampleScores.duportEtude7,
          startMeasure: 1,
          endMeasure: 2,
          prerequisite: '能在 A 弦上稳定经过第四把位。',
          objective: '让两小节交界处的 G、A、G 按相同速度前进。',
          listenFor: '听最高音 A 落在第二小节第一拍，随后旋律立即回落。',
          biomechanicsTips: [
            '先只练跨小节的四个音，从升 F 到 G，再到 A 和 G。',
            '接回两小节，每拍两音，换把前后都维持原来的弓段。',
          ],
          commonPitfalls: ['若高音出现停顿，先单独定位 A4，再加入前后音。'],
          passingCriteria: '到最高音时没有额外延长，回落到 A3 时仍能跟上节拍。',
        ),
        CurriculumStep(
          stepNumber: 24,
          title: '跨弦琶音的往返',
          score: SampleScores.popperEtude1,
          startMeasure: 1,
          endMeasure: 2,
          prerequisite: '能慢速经过拇指把位并找到高 C。',
          objective: '从 C3 经 C4 到 C5，再沿分解和弦返回。',
          listenFor: '听三个不同音区的 C，注意最高音后旋律马上下行。',
          biomechanicsTips: [
            '先把上行分成 C、E、G 两组，每组三音从不同音区开始。',
            '接上高 C，沿相同音高路线返回，第二小节末两音各占一整拍。',
          ],
          commonPitfalls: ['若上行最后两音抢拍，单独把 E4、G4、C5、G4 四音放慢。'],
          passingCriteria: '三个音区的 C 都清楚，高音回落后仍留够最后两拍。',
        ),
      ],
    ),
  ];

  static List<CurriculumStep> get allSteps =>
      stages.expand((stage) => stage.steps).toList();

  static CurriculumStep? getStepForScore(String scoreId) =>
      allSteps.where((step) => step.score.id == scoreId).firstOrNull;

  static List<String> get stageFilters => [
    '全部曲目',
    for (final stage in stages) stage.shortName,
  ];
}
