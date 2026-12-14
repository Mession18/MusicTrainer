import 'package:flutter/material.dart';

import '../core/score/phrase_plan.dart';
import '../core/score/practice_history_manager.dart';

/// Zero selects the entire practice edition. Dismissing keeps the current
/// range, including an A–B selection that doesn't correspond to a phrase.
Future<int?> pickPhrase(
  BuildContext context, {
  required String scoreId,
  required PhrasePlan plan,
  required int? selected,
  bool showBows = true,
  PracticeHistoryManager? profile,
  ValueChanged<bool>? onBowsChanged,
}) {
  final history = profile ?? PracticeHistoryManager();
  final passes = {
    for (final p in plan.phrases) p.number: history.completePass(scoreId, p),
  };
  final covered = passes.values.whereType<PracticeRecord>().length;
  return showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .78,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '分句练习',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('已整句识别 $covered / ${plan.phrases.length} 句 · 只听示范不计入'),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (final p in <PracticePhrase?>[null, ...plan.phrases])
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  color: selected == (p?.number ?? 0)
                      ? const Color(0xffdceee3)
                      : const Color(0xfff6f7f3),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 3,
                    ),
                    leading: Icon(
                      selected == (p?.number ?? 0)
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      size: 21,
                    ),
                    title: Text(
                      p == null ? '全谱' : '第 ${p.number} 句 · ${p.bars}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: p == null
                        ? null
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.cue),
                              if (passes[p.number] case final pass?)
                                Text(
                                  pass.waitForPitch
                                      ? '逐音练已通过'
                                      : '跟节拍已整句识别 · 音准 ${pass.accuracy}%',
                                  style: const TextStyle(
                                    color: Color(0xff185945),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                            ],
                          ),
                    onTap: () => Navigator.pop(context, p?.number ?? 0),
                  ),
                ),
              ),
            if (onBowsChanged != null)
              StatefulBuilder(
                builder: (context, update) => SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  title: const Text('显示建议弓法'),
                  value: showBows,
                  onChanged: (value) {
                    update(() => showBows = value);
                    onBowsChanged(value);
                  },
                ),
              ),
            if (plan.marks.isNotEmpty)
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                  '方拱表示下弓，从弓根到弓尖。V 表示上弓，方向相反。弧线下的音用同一弓拉。弓法供参考，麦克风不判断弓向。',
                  style: TextStyle(color: Color(0xff50685e), height: 1.5),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// A single row remains usable for the long studies and on narrow phones.
class PhraseSelector extends StatelessWidget {
  final PhrasePlan plan;
  final PracticePhrase? phrase;
  final bool custom;
  final VoidCallback onOpen;
  final ValueChanged<PracticePhrase?> onSelect;
  const PhraseSelector({
    super.key,
    required this.plan,
    required this.phrase,
    required this.onOpen,
    required this.onSelect,
    this.custom = false,
  });

  @override
  Widget build(BuildContext context) {
    final i = phrase?.number ?? 0;
    return Material(
      color: const Color(0xffedf3ee),
      borderRadius: BorderRadius.circular(14),
      child: Row(
        children: [
          IconButton(
            tooltip: i == 1 || custom ? '回到全谱' : '上一句',
            onPressed: i == 0 && !custom
                ? null
                : () => onSelect(i <= 1 ? null : plan.phrases[i - 2]),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: onOpen,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    Text(
                      custom
                          ? '自选范围 · 换句'
                          : i == 0
                          ? '全谱 · 分句练习'
                          : '第 $i 句 · ${phrase!.bars}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_down, size: 19),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: i == 0 ? '第一句' : '下一句',
            onPressed: i >= plan.phrases.length
                ? null
                : () => onSelect(plan.phrases[i]),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}
