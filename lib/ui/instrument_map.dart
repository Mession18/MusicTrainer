import 'package:flutter/material.dart';
import '../core/audio/note_converter.dart';
import '../core/instruments/instrument.dart';

const _green = Color(0xff17624f);

String midiLabel(int midi, [Instrument? kind]) =>
    kind == Instrument.viola && midi == 58
    ? 'Bb3'
    : '${NoteConverter.noteNames[midi % 12]}${midi ~/ 12 - 1}';

class InstrumentMap extends StatelessWidget {
  const InstrumentMap({
    super.key,
    required this.kind,
    required this.midi,
    this.onPlay,
    this.writtenName,
    this.preferredString,
    this.position = 1,
    this.onStringPlay,
  });
  final Instrument kind;
  final int? midi;
  final String? writtenName;
  String _name(int pitch) => pitch == midi && writtenName != null
      ? writtenName!
      : midiLabel(pitch, kind);
  final ValueChanged<int>? onPlay;
  final int? preferredString;
  final int position;
  final void Function(int midi, int string)? onStringPlay;

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 158, child: kind.isKeyboard ? _keyboard() : _strings());

  Widget _keyboard() {
    final first = ((midi ?? 60) ~/ 12 * 12).clamp(36, 72);
    const white = [0, 2, 4, 5, 7, 9, 11, 12];
    Widget key(int pitch, bool black) {
      final active = midi == pitch;
      final color = black || active ? Colors.white : _green;
      return Semantics(
        label: _name(pitch),
        selected: active,
        button: onPlay != null,
        child: GestureDetector(
          onTap: onPlay == null ? null : () => onPlay!(pitch),
          child: Container(
            alignment: Alignment.bottomCenter,
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 7),
            decoration: BoxDecoration(
              color: active
                  ? _green
                  : black
                  ? const Color(0xff202c29)
                  : Colors.white,
              border: Border.all(color: const Color(0xffb1bdb5), width: .6),
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(6),
              ),
            ),
            child: FittedBox(
              child: Text(
                _name(pitch),
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth / white.length;
        return Stack(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final semitone in white)
                  Expanded(child: key(first + semitone, false)),
              ],
            ),
            for (final i in [1, 2, 4, 5, 6])
              Positioned(
                left: (i - .33) * w,
                width: w * .66,
                top: 0,
                height: box.maxHeight * .59,
                child: key(first + white[i] - 1, true),
              ),
          ],
        );
      },
    );
  }

  Widget _strings() {
    final pos = midi == null
        ? null
        : kind.placement(
            midi!,
            preferredString: preferredString,
            position: position,
          );
    return Column(
      children: [
        for (int i = 3; i >= 0; i--)
          Expanded(
            child: Row(
              children: [
                if (position == 3)
                  Expanded(
                    child: Center(
                      child: Text(
                        '${midiLabel(kind.openStrings[i])[0]} 弦',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _green,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                for (
                  int step = position == 3 ? 5 : 0;
                  step <= (position == 3 ? 11 : 7);
                  step++
                )
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final pitch = kind.openStrings[i] + step;
                        final hot = pos?.string == i && pos?.offset == step;
                        final play = onStringPlay;
                        return Semantics(
                          key: ValueKey('string-$i-$step'),
                          button: play != null || onPlay != null,
                          selected: hot,
                          label: kind.guide(
                            pitch,
                            preferredString: i,
                            position: position,
                          ),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: play != null
                                ? () => play(pitch, i)
                                : onPlay == null
                                ? null
                                : () => onPlay!(pitch),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                if (step > 0)
                                  Container(
                                    height: 1.1 + (3 - i) * .38,
                                    color: const Color(0xff9eaa9e),
                                  ),
                                Container(
                                  margin: const EdgeInsets.all(1),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: hot
                                        ? _green
                                        : step == 0
                                        ? const Color(0xffe1eae3)
                                        : const Color(0xfffbfcf8),
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: FittedBox(
                                    child: Text(
                                      _name(pitch),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: hot
                                            ? Colors.white
                                            : step == 0
                                            ? _green
                                            : const Color(0xff50635b),
                                        fontWeight: hot || step == 0
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
