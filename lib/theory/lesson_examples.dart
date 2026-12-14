import '../core/score/piano_part.dart';
import 'theory_audio.dart';
import 'theory_content.dart';
import 'theory_path.dart';

/// Each cell is one evenly spaced subdivision. A plus joins simultaneous
/// pitches, '_' sustains the previous onset, and '.' is a rest.
class LessonExample {
  final String listen, tryIt, skill;
  final LabTrack track;
  final int level, ms, pulse, beats;
  final bool flat, detached, crescendo;
  final String sequence;
  const LessonExample(
    this.track,
    this.skill,
    this.level,
    this.listen,
    this.sequence,
    this.tryIt, {
    this.ms = 560,
    this.pulse = 0,
    this.beats = 4,
    this.flat = false,
    this.detached = false,
    this.crescendo = false,
  });
  List<String> get cells => sequence.split(' ');
  List<int> pitches(String token) => token == '_' || token == '.'
      ? []
      : token.split('+').map(int.parse).toList();
  String name(String cell) => cell == '_'
      ? '延'
      : cell == '.'
      ? '休'
      : pitches(cell).map((p) => pitchLabel(p, flat: flat)).join(' + ');
  TheoryClip clip({bool slow = false}) {
    final slots = cells;
    final unit = slow ? (ms * 4 / 3).round() : ms;
    final notes = <PianoNote>[];
    for (int i = 0; i < slots.length; i++) {
      var end = i + 1;
      while (end < slots.length && slots[end] == '_') {
        end++;
      }
      for (final pitch in pitches(slots[i])) {
        notes.add(
          PianoNote(
            pitch,
            (i * unit).toDouble(),
            (end - i) * unit * (detached ? .28 : .92),
            velocity: crescendo ? .32 + .58 * i / (slots.length - 1) : .71,
          ),
        );
      }
    }
    return TheoryClip(unit * slots.length + 240, notes, [
      if (pulse > 0)
        for (int i = 0; i < slots.length; i += pulse)
          (at: i * unit, strong: i % (pulse * beats) == 0),
    ]);
  }
}

const _e = LabTrack.ear, _s = LabTrack.sight, _r = LabTrack.rhythm;
const lessonExamples = <String, LessonExample>{
  'anchors': LessonExample(
    _s,
    '快速认音',
    1,
    '从中央 C 出发，分别听低音谱表的 F3、高音谱表的 G4，再回到中央 C。',
    '60 53 67 60',
    '在三张谱表上各找一次中央 C。换谱号时位置会变，实际音高相同。',
    ms: 850,
  ),
  'steps': LessonExample(
    _s,
    '看谱找键',
    1,
    '前三音从线到间再到线，后两音跳过中间的音名。',
    '64 65 67 71 67',
    '从高音谱表第一线出发。先沿线间走到 G，再直接读下一条线。',
  ),
  'alter': LessonExample(
    _s,
    '临时记号',
    1,
    '先听 F，再把它升高半音，最后回到 F。',
    '65 66 65',
    '在键盘三颗相邻黑键的左边找到 F。黑键升 F 是右边紧邻的键。',
    ms: 800,
  ),
  'meter': LessonExample(
    _r,
    '看谱点拍',
    1,
    '每三拍一个重音，两小节共六拍。听木鱼的第一声怎样标出重拍。',
    '60 64 67 60 64 67',
    '唱出一二三，手指只点每个「一」，再试着每拍都点。',
    pulse: 1,
    beats: 3,
    ms: 680,
  ),
  'rests': LessonExample(
    _r,
    '节奏听写',
    1,
    '每两格一拍。第一个音持续三格，第四格才响第二个音。第三拍休止。',
    '60 _ _ 64 . . 67 _',
    '从一数到八，只在第一、四、七格敲一下。延长的音不用再按。',
    ms: 420,
    pulse: 2,
  ),
  'tap': LessonExample(
    _r,
    '听后模拍',
    1,
    '每拍两格，第一拍的前半拍空出来。先听木鱼，再找钢琴进来的位置。',
    '. 60 64 _ . 67 64 _',
    '匀速念「一和二和三和四和」，在第一、三拍的「和」上落指。',
    pulse: 2,
    ms: 410,
  ),
  'height': LessonExample(
    _e,
    '高低方向',
    1,
    '第一组 C 到 D 相隔全音，第二组 E 到 F 只差半音。',
    '60 62 . 64 65',
    '哼唱最后一组，留意两个相邻白键之间没有黑键。',
  ),
  'interval': LessonExample(
    _e,
    '旋律音程',
    1,
    '起点都在 C。比较大三度、纯五度、纯八度逐渐拉开的距离。',
    '60 64 . 60 67 . 60 72',
    '唱住第一个 C，听完后用自己的声音补出最后一个高音。',
  ),
  'scales': LessonExample(
    _e,
    '音阶调式',
    1,
    'G 大调走到第七级要用升 F，距上方主音只差半音。',
    '55 57 59 60 62 64 66 67',
    '试着把升 F 降回 F，比较回到 G 时的感觉。',
  ),
  'triads': LessonExample(
    _e,
    '三和弦',
    1,
    '相同的 C 与 G 之间，E 降低半音，就从大三和弦变成小三和弦。',
    '60 64 67 60+64+67 _ . 60 63 67 60+63+67 _',
    '听齐奏时找中间的声音，先哼 E，再哼降 E。',
    flat: true,
  ),
  'cadence': LessonExample(
    _e,
    '终止式',
    1,
    'C 大调里从主和弦出发，经过下属、属，最后回主。',
    '48+52+55 53+57+60 55+59+62 48+52+55',
    '先跟低音唱 C、F、G、C。再想象停在倒数第二个和弦，有没有未结束的感觉？',
    ms: 1250,
  ),
  'write': LessonExample(
    _e,
    '旋律复弹',
    1,
    '先记住两小节的起点 C 与 G。每小节四拍，每拍一音。',
    '60 62 64 67 67 65 62 60',
    '遮住音名，听完哼第一小节，再把第二小节补上。',
    ms: 660,
    pulse: 1,
  ),
  'adv-duration': LessonExample(
    _r,
    '看谱点拍',
    2,
    '一拍四格。前四格是附点八分音符接十六分音符，后四格是两个八分音符。',
    '60 _ _ 62 64 _ 65 _',
    '点第一、四、五、七格，听最后半拍怎样保持均匀。',
    pulse: 4,
    beats: 2,
    ms: 240,
  ),
  'adv-syncopation': LessonExample(
    _r,
    '听后模拍',
    2,
    '在第一拍后半拍进入并延续到第二拍。第二拍的木鱼响时不用重新起音。',
    '. 60 _ 64 _ 67 _ 64',
    '脚踩整数拍，手敲后半拍。两者轮流，避免脚跟着手走。',
    pulse: 2,
    ms: 365,
  ),
  'adv-compound': LessonExample(
    _r,
    '看谱点拍',
    3,
    '六个八分音符分成两组。听每三个音一次的重拍。',
    '60 62 64 67 65 64',
    '再用同样的六个音，试着把重心换到第 1、3、5 音，变成三拍。',
    pulse: 3,
    beats: 2,
    ms: 345,
  ),
  'adv-tuplets': LessonExample(
    _r,
    '听后模拍',
    3,
    '每一声木鱼之间放进三个长度相同的钢琴音。这次按四个四分音符拍数连续三连音。',
    '60 64 67 62 65 69 64 67 71 65 69 72',
    '拍手数四拍，连续说四遍「一啦哩」。专项用复拍子的每大拍三等分来练同样的均分感。',
    pulse: 3,
    ms: 270,
  ),
  'adv-fifths': LessonExample(
    _e,
    '旋律音程',
    2,
    '从 C 连走三个上行纯五度，依次经过 G、D 到 A。',
    '48 55 62 69',
    '每到一个新大调，依次加入升 F、升 C、升 G。写下 D 和 A 大调的调号。',
    ms: 850,
  ),
  'adv-relative': LessonExample(
    _e,
    '音阶调式',
    1,
    '只用白键，前句停在 C，后句停在 A。留意主音和三度的关系。',
    '60 64 67 60 _ . 57 60 64 57 _',
    '唱后一段时把 A 当成落点，找出与 C 大调共享的七个音。',
  ),
  'adv-minors': LessonExample(
    _e,
    '音阶调式',
    2,
    '听 A 小调上行最后四音。自然小调用 F、G，和声小调升 G，旋律小调上行再升 F。',
    '64 65 67 69 . 64 65 68 69 . 64 66 68 69',
    '先只唱每组最后两音，再唱完整四音。比较第二组增二度与第三组大二度。',
    ms: 440,
  ),
  'adv-degrees': LessonExample(
    _e,
    '音阶调式',
    3,
    '从 D 出发，只用白键走到高八度的 D。注意第三级 F 和第六级 B。',
    '62 64 65 67 69 71 72 74',
    '这条多利亚调式音阶的第六级是 B。把它改为降 B，再听 D 自然小调。',
    ms: 480,
  ),
  'adv-distance': LessonExample(
    _s,
    '音程视读',
    2,
    'C 到 E 与 D 到 F 都跨三个音名，但前者四个半音、后者三个半音。',
    '60 64 . 62 65',
    '说出每组音程的级数，再数包含黑键在内的相邻半音数。',
  ),
  'adv-quality': LessonExample(
    _e,
    '和声音程',
    3,
    'C 与 F 相隔纯四度。把上面音升高半音得到增四度，再升半音听到纯五度。',
    '60+65 60+66 60+67',
    '先听两端，再唱出中间紧张的三全音。',
    ms: 1330,
  ),
  'adv-invert': LessonExample(
    _e,
    '和声音程',
    2,
    'C 与 E 构成大三度。把低音 C 移高八度，E 与高音 C 构成小六度。',
    '60 64 60+64 _ . 64 72 64+72 _',
    '先写 3 + 6 = 9，再说出转位前后的性质。',
  ),
  'adv-spelling': LessonExample(
    _s,
    '临时记号',
    3,
    '升 F 与降 G 在十二平均律钢琴上共用一个键。两组先向上解决到 G，再向下解决到 F。',
    '66 67 . 66 65',
    '示范统一标为升 F。把第二组首音改写成降 G，判断与 F 的音程度数。',
  ),
  'adv-triad-bass': LessonExample(
    _e,
    '和弦转位',
    2,
    '三个音名保持 C、E、G，低音从 C 变为 E，最后变为 G。',
    '60+64+67 64+67+72 67+72+76',
    '找出根音，再按最低音区分原位、第一转位和第二转位。',
    ms: 1380,
  ),
  'adv-functions': LessonExample(
    _s,
    '和弦视读',
    2,
    '先听旋律 E、F、D、C，再听它们分别配主、下属、属、主和弦。',
    '64 65 62 60 . 48+55+64 53+57+65 55+59+62 48+52+60',
    '只听最高音，检查每个音都属于下面配的和弦。',
    ms: 860,
  ),
  'adv-dominant-seventh': LessonExample(
    _e,
    '七和弦',
    2,
    '在 G、B、D 上加 F，得到 C 大调的属七和弦。最后回到主和弦。',
    '55 59 62 65 55+59+62+65 _ 48+60+64+67 _',
    '从属七和弦单独找出 B 与 F。分别向 C 和 E 唱过去。',
    ms: 630,
  ),
  'adv-cadences': LessonExample(
    _e,
    '终止式',
    3,
    '同一个属和弦，先回主和弦，再转向六级小和弦。',
    '55+59+62 48+52+55 . 55+59+62 57+60+64',
    '先唱低音 G 到 C，再唱 G 到 A。哪一次结束时仍期待后续？',
    ms: 1180,
  ),
  'adv-clefs': LessonExample(
    _s,
    '快速认音',
    3,
    '中央 C 在高音谱表下加一线，在低音谱表上加一线。这里连续奏四次同一个音。',
    '60 60 60 60',
    '换到读谱专项选择中音或次中音谱号，分别从第三线和第四线找到中央 C。',
    ms: 880,
  ),
  'adv-octaves': LessonExample(
    _s,
    '加线认读',
    2,
    '低音区的 C、D、E 整体上移两个八度，旋律的形状不变。',
    '48 50 52 . 72 74 76',
    '先在低音谱表写出第一组，再用高音谱表写第二组，数各自的加线。',
  ),
  'adv-transpose': LessonExample(
    _s,
    '短句视奏',
    2,
    '把 C 大调的 C、D、E、G 向上移大二度，走进 D 大调。',
    '60 62 64 67 . 62 64 66 69',
    '第三音必须是升 F。检查两句的相邻距离是否同为 2、2、3 个半音。',
  ),
  'adv-concert': LessonExample(
    _e,
    '听音找键',
    3,
    '先用钢琴演奏谱上 C、D、E，再用钢琴模拟降 B 调单簧管读这三个音时的实音。',
    '60 62 64 . 58 60 62',
    '如果要和钢琴同奏中央 C，降 B 调单簧管谱上应该写 D。再试推算钢琴的 G。',
    flat: true,
  ),
  'adv-expression': LessonExample(
    _e,
    '高低方向',
    2,
    '音高保持不变，触键由弱渐强。用慢速再听一次，区分响度和速度。',
    '60 60 60 60 60 60',
    '跟着每次起音匀速拍手。力度增强时保持节拍稳定。',
    crescendo: true,
  ),
  'adv-articulation': LessonExample(
    _r,
    '看谱点拍',
    2,
    '听短促的断奏。琴声提前消失，下一音仍在原拍点进入。',
    '60 62 64 65 67 65 64 60',
    '保持同样的起音速度，改成连贯的长音。别因为提前收音而抢拍。',
    pulse: 1,
    detached: true,
  ),
  'adv-orchestra': LessonExample(
    _s,
    '和弦视读',
    3,
    '用钢琴分别模拟低声部和高声部，再把两条线合起来。听两个声部反向靠近。',
    '48 50 52 . 72 71 69 . 48+72 50+71 52+69',
    '想象大提琴负责下方的旋律，小提琴负责上方。先哼高音，再跟低音。',
  ),
  'adv-form': LessonExample(
    _e,
    '旋律复弹',
    3,
    '听三组短句。第一组与第三组相同，中间一组改变音区与方向。',
    '60 62 64 60 . 67 65 62 67 . 60 62 64 60',
    '用 A、B、A 标出再现。换掉最后一个音，想想它更像重复还是变化再现。',
    ms: 440,
  ),
};
