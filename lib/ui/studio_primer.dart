part of 'studio_workshop.dart';

/// Self-checks and a touchscreen orientation task, separate from any
/// assessment on an acoustic instrument or MIDI keyboard.
class StudioPrimer extends StatefulWidget {
  final Instrument kind;
  final Widget Function() firstLesson;
  const StudioPrimer({
    super.key,
    required this.kind,
    required this.firstLesson,
  });
  @override
  State<StudioPrimer> createState() => _StudioPrimerState();
}

class _StudioPrimerState extends State<StudioPrimer>
    with AudioPage<StudioPrimer> {
  Instrument get kind => widget.kind;
  late final history = PracticeHistoryManager.forInstrument(kind);
  bool get keys => kind.isKeyboard;
  int step = 0;
  String? feedback;
  late final targets = keys
      ? [60, 62, 64, 62, 60]
      : [...kind.openStrings, ...kind.openStrings.reversed.skip(1)];
  @override
  void onPitch(NoteInfo? value) {}
  @override
  void onInterrupted() => releaseAudio();

  List<(String, String)> get steps => keys
      ? const [
          ('调整琴凳', '对准键盘中间，坐在琴凳前半部，双脚有支撑。两臂自然下垂，再抬起前臂，让肘部接近琴键高度。'),
          ('找到两组 C', '找靠近键盘中央的一对黑键。紧挨它们左侧的白键是中央 C。向左找下一组两黑键，听低八度的 C。'),
          (
            '用五指落键',
            '左右手都从拇指数到小指，分别是 1 到 5 指。右手 1 指放中央 C，左手 5 指放低八度的 C。手指自然弯曲，先不用踏板。',
          ),
          (
            '听清松键',
            '右手用 1、2、3、2、1 指弹 C、D、E、D、C。先一拍一个音，再让上个键在新音响起时松开。听有没有叠音或断开。',
          ),
        ]
      : [
          ('架好${kind.label}', '琴放左侧锁骨附近，肩膀放松，头轻轻靠在腮托上。左手托住琴颈，手腕自然伸直，别用拇指夹紧。'),
          (
            '找到四根空弦',
            kind == Instrument.viola
                ? '中提琴从低到高是 C、G、D、A。先拨最低的粗弦 C，再按顺序拨到 A。中音谱号第三线是中央 C。'
                : '小提琴从低到高是 G、D、A、E。先拨最低的粗弦 G，再按顺序拨到 E。高音谱号第二线是 G4。',
          ),
          ('握弓与落弓', '右手拇指微弯，中指从另一侧自然围住弓杆，小指弯曲轻放在杆上。先把弓中段放在 D 弦上，位置在琴码和指板之间。'),
          ('第一弓只拉一根弦', '弓毛接触 D 弦后，慢数四拍拉向弓尖，再用四拍返回。对镜检查弓与琴码大致平行。听到邻弦时先调整右臂高度。'),
        ];

  void _tap(int midi, {int? string}) {
    preview(midi, instrument: kind);
    if (step >= targets.length) return;
    final target = targets[step];
    final correct =
        target == midi && (string == null || kind.openStrings[string] == midi);
    setState(() {
      if (correct) {
        step++;
        feedback = step == targets.length
            ? '找音完成。换到自己的琴上，再按这个顺序试一次。'
            : '找对了，继续听下一个音。';
      } else if (string != null && target == midi) {
        feedback = '音高相同，这次请找左侧的空弦。';
      } else {
        feedback =
            '刚才是 ${midiLabel(midi, kind)}。${keys ? "从两黑键左侧开始数白键。" : "找最左列的空弦，最下方是最低音。"}';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final complete = step == targets.length;
    final current = targets[complete ? step - 1 : step];
    return _page('${kind.label} · 课前准备', [
      const Text('上琴前的四件事', style: _title),
      const Text('逐项试一遍，自己勾选。下次打开可继续。', style: _body),
      for (final (i, item) in steps.indexed)
        CheckboxListTile(
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: const EdgeInsets.symmetric(vertical: 6),
          value: history.reviewed('primer/$i'),
          onChanged: (v) =>
              setState(() => history.markReviewed('primer/$i', v == true)),
          title: Text(
            '${i + 1}  ${item.$1}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Text(item.$2, style: _body),
        ),
      const Divider(height: 24),
      Text(
        '${keys ? "白键" : "空弦"}找音 · $step / ${targets.length}',
        style: _title,
      ),
      const SizedBox(height: 8),
      Text(
        complete
            ? '可以自由点按试听'
            : '听参考音，点出 ${midiLabel(current, kind)}${keys ? "" : " 空弦"}',
        style: _body,
      ),
      const SizedBox(height: 8),
      InstrumentMap(
        kind: kind,
        midi: null,
        onPlay: (midi) => _tap(midi),
        onStringPlay: (midi, string) => _tap(midi, string: string),
      ),
      if (feedback != null) Text(feedback!, style: _body),
      Wrap(
        spacing: 6,
        children: [
          if (!complete)
            TextButton.icon(
              onPressed: () => preview(current, instrument: kind),
              icon: const Icon(Icons.volume_up_outlined),
              label: const Text('听参考音'),
            ),
          TextButton(
            onPressed: () => setState(() {
              step = 0;
              feedback = null;
            }),
            child: const Text('重新找音'),
          ),
        ],
      ),
      FilledButton(
        onPressed: () {
          releaseAudio();
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(builder: (_) => widget.firstLesson()),
          );
        },
        child: const Text('进入第 1 课'),
      ),
    ]);
  }
}
