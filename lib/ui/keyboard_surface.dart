import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/instruments/keyboard_study.dart';
import 'instrument_map.dart';
import 'sheet_music_painter.dart';

const keyGreen = Color(0xff14634f), keyGold = Color(0xff9a501e);
bool blackKey(int midi) => const [1, 3, 6, 8, 10].contains(midi % 12);
Color handColor(KeyAttack a, int key) =>
    a.fingers[key]?.startsWith('左') == true ||
        (!a.fingers.containsKey(key) && key < 60)
    ? keyGold
    : keyGreen;

class PlayableKeys extends StatelessWidget {
  final int low, high;
  final Set<int> pressed;
  final KeyAttack? target;
  final Map<int, String> writtenNames;
  final bool reveal;
  final void Function(int id, int pitch) down;
  final ValueChanged<int> up;
  const PlayableKeys({
    super.key,
    required this.low,
    required this.high,
    required this.pressed,
    required this.target,
    this.writtenNames = const {},
    required this.reveal,
    required this.down,
    required this.up,
  });

  Widget _key(int pitch, bool black) {
    final on = pressed.contains(pitch);
    final highlight = target?.keys.contains(pitch) == true;
    final color = highlight && reveal ? handColor(target!, pitch) : null;
    final ink = black || color != null || on
        ? Colors.white
        : const Color(0xff36584e);
    return Semantics(
      label: writtenNames[pitch] ?? midiLabel(pitch),
      button: true,
      selected: on,
      excludeSemantics: true,
      onTap: () {
        down(-pitch, pitch);
        up(-pitch);
      },
      child: Listener(
        key: ValueKey('key-$pitch'),
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) => down(e.pointer, pitch),
        onPointerUp: (e) => up(e.pointer),
        onPointerCancel: (e) => up(e.pointer),
        child: Container(
          alignment: Alignment.bottomCenter,
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
          decoration: BoxDecoration(
            color: on
                ? const Color(0xff337aa4)
                : color ?? (black ? const Color(0xff202c29) : Colors.white),
            border: Border.all(
              color: black ? Colors.black54 : const Color(0xffaabbb5),
              width: .6,
            ),
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(5),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              writtenNames[pitch] ?? midiLabel(pitch),
              style: TextStyle(
                color: ink,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(List<int> white) => LayoutBuilder(
    builder: (_, size) {
      final w = size.maxWidth / white.length;
      return Stack(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final p in white) Expanded(child: _key(p, false))],
          ),
          for (int i = 1; i < white.length; i++)
            if (white[i] - white[i - 1] == 2)
              Positioned(
                left: (i - .335) * w,
                width: w * .67,
                top: 0,
                height: size.maxHeight * .58,
                child: _key(white[i] - 1, true),
              ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final a = low - (blackKey(low) ? 1 : 0);
    final b = high + (blackKey(high) ? 1 : 0);
    final whites = [
      for (int p = a; p <= b; p++)
        if (!blackKey(p)) p,
    ];
    // Always split between E/F or B/C. Never lose a black key at a seam.
    return LayoutBuilder(
      builder: (_, box) {
        if (whites.length > 11 &&
            box.maxWidth / whites.length < 31 &&
            box.maxHeight >= 164) {
          final split = List.generate(whites.length - 1, (i) => i + 1)
              .where((i) => whites[i] == whites[i - 1] + 1)
              .reduce(
                (i, j) =>
                    (i - whites.length / 2).abs() <=
                        (j - whites.length / 2).abs()
                    ? i
                    : j,
              );
          return Column(
            children: [
              Expanded(child: _row(whites.sublist(split))),
              const SizedBox(height: 6),
              Expanded(child: _row(whites.sublist(0, split))),
            ],
          );
        }
        return _row(whites);
      },
    );
  }
}

class KeyboardScore extends StatelessWidget {
  const KeyboardScore({super.key, required this.study, required this.index});
  final KeyboardStudy study;
  final int index;
  @override
  Widget build(BuildContext context) {
    final attack = study.attacks[index];
    if (study.hands.isNotEmpty) {
      return Semantics(
        label:
            '第 ${attack.bar} 小节 · ${attack.keys.map((p) => study.writtenNames[p] ?? midiLabel(p)).join("、")}',
        child: CustomPaint(
          painter: _TwoStaves(study, attack),
          size: Size.infinite,
        ),
      );
    }
    // Imported chord tracks may not have written hands. Show onset groups
    // directly rather than assigning invented fingers or rhythms.
    final count = math.min(study.attacks.length, 4);
    final first = (index - 1).clamp(0, study.attacks.length - count);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = first; i < first + count; i++)
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: index == i
                    ? const Color(0xffd3eee1)
                    : const Color(0xfff2f5f0),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    Text(
                      '${study.attacks[i].bar} 小节',
                      style: const TextStyle(fontSize: 11),
                    ),
                    const SizedBox(height: 6),
                    for (final p
                        in (study.attacks[i].keys.toList()
                          ..sort((x, y) => y.compareTo(x))))
                      Text(
                        study.writtenNames[p] ?? midiLabel(p),
                        style: TextStyle(
                          color: handColor(study.attacks[i], p),
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _TwoStaves extends CustomPainter {
  final KeyboardStudy study;
  final KeyAttack attack;
  _TwoStaves(this.study, this.attack);
  @override
  void paint(Canvas canvas, Size size) {
    final count = study.hands.length;
    // Leave room for the finger number above the left hand's E4 ledger lines.
    const row = 144.0;
    final scale = math.min(size.height / (count * row), size.width / 420);
    final width = size.width / scale - 20;
    canvas.save();
    canvas.translate(10 * scale, (size.height - count * row * scale) / 2);
    canvas.scale(scale);
    for (final (i, hand) in study.hands.indexed) {
      final s = hand.score;
      final bar = s.measures[attack.bar - 1];
      final active = bar.notes
          .where((n) => n.startBeat == attack.beat)
          .firstOrNull;
      final painter = ScoreCanvasPainter(
        score: s,
        activeNoteIndex: active?.id ?? -1,
      );
      canvas.save();
      canvas.translate(0, i * row + 54 - ScoreCanvasPainter.staffTop);
      painter.drawHandBar(canvas, bar, width);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TwoStaves old) =>
      old.study != study || old.attack != attack;
}
