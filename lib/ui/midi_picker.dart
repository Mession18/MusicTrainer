import 'dart:async';
import 'package:flutter/material.dart';

import '../core/audio/note_converter.dart';
import '../core/instruments/midi_input.dart';

/// Compact launcher for a settings row or toolbar. The page owns [input].
class MidiPicker extends StatelessWidget {
  const MidiPicker({super.key, required this.input});
  final MidiInput input;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: input,
    builder: (_, _) => TextButton.icon(
      icon: Icon(input.connected ? Icons.usb_rounded : Icons.piano_outlined),
      label: Text(input.connected ? '已连接' : 'MIDI'),
      onPressed: () => showMidiPicker(context, input),
    ),
  );
}

Future<void> showMidiPicker(BuildContext context, MidiInput input) async {
  unawaited(input.refresh());
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: input,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          shrinkWrap: true,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'MIDI 键盘',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: const Color(0xff173f37),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '刷新设备',
                  icon: const Icon(Icons.refresh),
                  onPressed: input.busy ? null : input.refresh,
                ),
              ],
            ),
            if (input.busy) const LinearProgressIndicator(),
            if (input.error case final message?)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  message,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 8),
            const Text('用 USB 数据线连接键盘，选择发送琴键消息的输出端口。只接收按键和延音踏板，不使用麦克风。'),
            const SizedBox(height: 12),
            if (input.ports.isEmpty && !input.busy && input.error == null)
              const Text('暂未发现键盘。请检查供电和 MIDI 模式，或使用屏幕琴键。'),
            for (final port in input.ports)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  input.isSelected(port) ? Icons.check_circle : Icons.usb,
                ),
                title: Text(port.device),
                subtitle: Text(port.description),
                selected: input.isSelected(port),
                onTap: input.busy || input.isSelected(port)
                    ? null
                    : () => input.connect(port),
              ),
            if (input.connected) ...[
              const SizedBox(height: 6),
              StreamBuilder<MidiInputEvent>(
                stream: input.events,
                builder: (context, state) => Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xffe9f3ea),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _activity(state.data),
                    style: const TextStyle(
                      color: Color(0xff173f37),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: input.disconnect,
                child: const Text('断开键盘'),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('完成'),
            ),
          ],
        ),
      ),
    ),
  );
}

String _activity(MidiInputEvent? event) {
  if (event == null || event.type == MidiInputType.reset) {
    return '已连接，按一个键或踩下踏板试试。';
  }
  final message = event.type == MidiInputType.sustain
      ? '延音踏板${event.sustain ? "踩下" : "松开"}'
      : '${event.type == MidiInputType.noteOn ? "按下" : "松开"} '
            '${NoteConverter.noteNames[event.note % 12]}${event.note ~/ 12 - 1} · 力度 ${event.velocity}';
  return '$message · 通道 ${event.channel}';
}
