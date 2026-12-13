import 'cello_constants.dart';

/// Single item in the 5-minute warm-up routine
class WarmupStepItem {
  final String title;
  final String noteName;
  final int midi;
  final CelloString string;
  final CelloPosition position;
  final String techniqueFocus;
  final int targetHoldSeconds;

  CelloFingering get fingering {
    final semitones = midi - string.openMidi;
    return CelloFingering(
      string: string,
      position: position,
      finger: semitones == 0
          ? CelloFinger.open
          : CelloFinger.values[(semitones - position.shiftFromOpen + 1).clamp(
              1,
              4,
            )],
      semitonesFromNut: semitones,
      description: title,
    );
  }

  const WarmupStepItem({
    required this.title,
    required this.noteName,
    required this.midi,
    required this.string,
    required this.position,
    required this.techniqueFocus,
    this.targetHoldSeconds = 15,
  });
}

/// Represents one of the 3 structured phases of the 5-minute warm-up
class WarmupPhase {
  final int phaseIndex;
  final String title;
  final String subtitle;
  final int totalSeconds;
  final String instruction;
  final List<WarmupStepItem> steps;

  const WarmupPhase({
    required this.phaseIndex,
    required this.title,
    required this.subtitle,
    required this.totalSeconds,
    required this.instruction,
    required this.steps,
  });
}

/// Central definition for the Daily 5-Minute Cello Warm-Up Routine
class DailyWarmupRoutine {
  static const List<WarmupPhase> phases = [
    // Phase 1: 60s Open Strings Long Bows
    WarmupPhase(
      phaseIndex: 1,
      title: '第一阶段 · 长弓空弦慢练 (60秒)',
      subtitle: '唤醒发音点与右臂自然重力',
      totalSeconds: 60,
      instruction: '用全弓平稳拉奏每一根空弦（下弓从弓根拉至弓尖，上弓平稳推回）。感受手臂自然下沉重力，避免下压。',
      steps: [
        WarmupStepItem(
          title: 'IV弦 (C弦) 空弦长音',
          noteName: 'C2',
          midi: 36,
          string: CelloString.stringIV,
          position: CelloPosition.open,
          techniqueFocus: '最低音弦：右臂自然下垂，弓毛深沉咬弦，给足粗弦起振时间',
          targetHoldSeconds: 15,
        ),
        WarmupStepItem(
          title: 'III弦 (G弦) 空弦长音',
          noteName: 'G2',
          midi: 43,
          string: CelloString.stringIII,
          position: CelloPosition.open,
          techniqueFocus: '饱满发音：运弓平面微调，保持运弓直线垂直于琴弦',
          targetHoldSeconds: 15,
        ),
        WarmupStepItem(
          title: 'II弦 (D弦) 空弦长音',
          noteName: 'D3',
          midi: 50,
          string: CelloString.stringII,
          position: CelloPosition.open,
          techniqueFocus: '中音过渡：大臂高度与中音弦平齐，弓速匀速连绵',
          targetHoldSeconds: 15,
        ),
        WarmupStepItem(
          title: 'I弦 (A弦) 空弦长音',
          noteName: 'A3',
          midi: 57,
          string: CelloString.stringI,
          position: CelloPosition.open,
          techniqueFocus: '明亮歌唱：右肘自然下沉，发音点靠近指板末端',
          targetHoldSeconds: 15,
        ),
      ],
    ),

    // Phase 2: 120s 1st Position Scale Intonation
    WarmupPhase(
      phaseIndex: 2,
      title: '第二阶段 · 1把位音阶手架激活 (120秒)',
      subtitle: '舒展手指关节 · 校准全音半音手型',
      totalSeconds: 120,
      instruction: '四指圆弧垂直站立。牢记：1-2指半音紧贴、2-4指全音自然扩张。大拇指保持通透中空。',
      steps: [
        WarmupStepItem(
          title: 'D弦 1指 E3',
          noteName: 'E3',
          midi: 52,
          string: CelloString.stringII,
          position: CelloPosition.first,
          techniqueFocus: '距琴枕大二度开音，左手大拇指轻贴琴颈后侧',
          targetHoldSeconds: 20,
        ),
        WarmupStepItem(
          title: 'D弦 2指 F3 (半音)',
          noteName: 'F3',
          midi: 53,
          string: CelloString.stringII,
          position: CelloPosition.first,
          techniqueFocus: '小二度半音：2指紧贴1指，体会手指贴合触感',
          targetHoldSeconds: 20,
        ),
        WarmupStepItem(
          title: 'D弦 4指 G3 (全音)',
          noteName: 'G3',
          midi: 55,
          string: CelloString.stringII,
          position: CelloPosition.first,
          techniqueFocus: '小指垂直站立，指尖垂直落弦，与G空弦八度共鸣',
          targetHoldSeconds: 20,
        ),
        WarmupStepItem(
          title: 'A弦 1指 B3',
          noteName: 'B3',
          midi: 59,
          string: CelloString.stringI,
          position: CelloPosition.first,
          techniqueFocus: 'A弦1指标准开音，手腕平直不塌陷',
          targetHoldSeconds: 20,
        ),
        WarmupStepItem(
          title: 'A弦 2指 C4 (中央C)',
          noteName: 'C4',
          midi: 60,
          string: CelloString.stringI,
          position: CelloPosition.first,
          techniqueFocus: '紧贴1指半音，手型集中',
          targetHoldSeconds: 20,
        ),
        WarmupStepItem(
          title: 'A弦 4指 D4',
          noteName: 'D4',
          midi: 62,
          string: CelloString.stringI,
          position: CelloPosition.first,
          techniqueFocus: '高音D，拉响时感受D弦空弦纯八度强烈共振',
          targetHoldSeconds: 20,
        ),
      ],
    ),

    // Phase 3: 120s 1st to 4th Position Shifting
    WarmupPhase(
      phaseIndex: 3,
      title: '第三阶段 · 1把位 ↔ 4把位滑移 (120秒)',
      subtitle: '大臂引导同指滑移 · 激活中枢结合部',
      totalSeconds: 120,
      instruction: '大提琴换把核心：严禁用手指单抓高音，必须由左大臂带动手腕平滑滑移，拇指自然滑入琴颈接缝拐角。',
      steps: [
        WarmupStepItem(
          title: 'A弦 1把位 1指 B3 起步',
          noteName: 'B3',
          midi: 59,
          string: CelloString.stringI,
          position: CelloPosition.first,
          techniqueFocus: '起点基准：1把位标准手架',
          targetHoldSeconds: 20,
        ),
        WarmupStepItem(
          title: 'A弦 4把位 1指 E4 目标',
          noteName: 'E4',
          midi: 64,
          string: CelloString.stringI,
          position: CelloPosition.fourth,
          techniqueFocus: '大臂带动手腕滑移到位，大拇指卡在琴颈结合处拐角',
          targetHoldSeconds: 20,
        ),
        WarmupStepItem(
          title: 'A弦 4把位 4指 G4 巅峰',
          noteName: 'G4',
          midi: 67,
          string: CelloString.stringI,
          position: CelloPosition.fourth,
          techniqueFocus: '高音G4，感受琴身整体振动与G弦双八度共振',
          targetHoldSeconds: 20,
        ),
        WarmupStepItem(
          title: 'A弦 4把位 1指 E4 回落',
          noteName: 'E4',
          midi: 64,
          string: CelloString.stringI,
          position: CelloPosition.fourth,
          techniqueFocus: '松开小指，复核一指落点，准备同指回移',
          targetHoldSeconds: 20,
        ),
        WarmupStepItem(
          title: 'A弦 1把位 1指 B3 回移',
          noteName: 'B3',
          midi: 59,
          string: CelloString.stringI,
          position: CelloPosition.first,
          techniqueFocus: '减轻指压，沿弦回到起始音，听音高校准落点',
          targetHoldSeconds: 20,
        ),
        WarmupStepItem(
          title: 'A弦 4把位 1指 E4 复核',
          noteName: 'E4',
          midi: 64,
          string: CelloString.stringI,
          position: CelloPosition.fourth,
          techniqueFocus: '再做一次同指换把，换弓时保持手腕放松',
          targetHoldSeconds: 20,
        ),
      ],
    ),
  ];
}
