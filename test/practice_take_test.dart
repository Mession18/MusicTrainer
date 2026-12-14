import 'dart:typed_data';

import 'package:cello_practice/core/audio/practice_take.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _tone(int samples, int level) {
  final data = ByteData(samples * 2);
  for (int i = 0; i < samples; i++) {
    data.setInt16(i * 2, level, Endian.little);
  }
  return Uint8List.sublistView(data);
}

int _value(Uint8List wav, int i) =>
    ByteData.sublistView(wav).getInt16(44 + i * 2, Endian.little);

void main() {
  test(
    'playhead follows actual frames within a clip and its last boundary',
    () {
      final take = PracticeTake()
        ..add(_tone(4410, 90), noteIndex: 6)
        ..add(_tone(2205, 120), noteIndex: 7)
        ..add(_tone(15435, 120), noteIndex: 7)
        ..add(_tone(8820, 190), noteIndex: 8)
        ..add(_tone(4410, 140), noteIndex: 9);
      final cut = take.clip(7, 8)!;
      TakeCursor? at(int ms, [TakeClip? clip]) =>
          take.cursorAt((clip: clip, elapsed: Duration(milliseconds: ms)));
      expect(take.cursorAt(null), isNull);
      expect(at(-1), isNull);
      expect(at(0), (index: 6, progress: 0.0, syncTrace: true));
      expect(at(100), (index: 7, progress: 0.0, syncTrace: true));
      expect(at(300), (index: 7, progress: .5, syncTrace: true));
      expect(at(300), at(200, cut));
      expect(at(400, cut), (index: 8, progress: 0.0, syncTrace: true));
      expect(at(600, cut), (index: 8, progress: 1.0, syncTrace: true));
      expect(at(615, cut), at(600, cut));
      expect(at(700), (index: 9, progress: 0.0, syncTrace: true));
      take.clear();
      take.add(_tone(44100, 70), noteIndex: 7);
      expect(at(0, cut), isNull);
      expect(at(0)!.index, 7);
    },
  );

  test('earlier visits and interruptions never borrow a later trace', () {
    final take = PracticeTake()
      ..add(_tone(4410, 100), noteIndex: 8)
      ..add(_tone(4410, 120), noteIndex: 9)
      ..interrupt()
      ..add(_tone(4410, 160), noteIndex: 8)
      ..add(_tone(4410, 100), noteIndex: 10);
    TakeCursor at(int ms) =>
        take.cursorAt((clip: null, elapsed: Duration(milliseconds: ms)))!;
    expect(at(50), (index: 8, progress: .5, syncTrace: false));
    expect(at(150), (index: 9, progress: .5, syncTrace: false));
    expect(at(250), (index: 8, progress: .5, syncTrace: true));
    expect(at(350), (index: 10, progress: .5, syncTrace: true));
    expect(take.clip(8, 8)!.from, 17640);
    expect(take.clip(8, 10)!.from, 26460);
    take.interrupt();
    expect(at(350).syncTrace, isFalse);
  });

  test('a selection uses actual sample counts, including across PCM pages', () {
    final take = PracticeTake();
    take.add(_tone(31000, -300), noteIndex: 9);
    final held = _tone(72000, 860);
    take.add(Uint8List.sublistView(held, 0, 3001), noteIndex: 10);
    take.add(Uint8List.sublistView(held, 3001), noteIndex: 10);
    take.add(_tone(16200, 540), noteIndex: 11);
    take.add(_tone(4410, -900), noteIndex: 12);
    final clip = take.clip(10, 11)!;
    expect(clip.duration, const Duration(seconds: 2));
    expect(clip.partial, isFalse);
    final bytes = take.wav(clip);
    expect(bytes.length, 44 + 88200 * 2);
    expect(ByteData.sublistView(bytes).getUint32(40, Endian.little), 176400);
    expect(_value(bytes, 0), 0);
    expect(_value(bytes, 220), 860);
    expect(_value(bytes, 71999), 860);
    expect(_value(bytes, 72000), 540);
    expect(_value(bytes, 88199), 0);
    expect(_value(take.wav(), 31000), 860);
    expect(take.clip(3, 5), isNull);
    expect(take.clip(12, 11), isNull);
  });

  test(
    'pause and re-entering a note picks just the latest contiguous visit',
    () {
      final take = PracticeTake()
        ..add(_tone(4410, 600), noteIndex: 4)
        ..add(_tone(4410, 400), noteIndex: 5)
        ..interrupt();
      expect(take.clip(4, 5)!.partial, isTrue);
      take.add(_tone(8820, 200), noteIndex: 5);
      take.add(_tone(22050, 700), noteIndex: 6);
      final part = take.clip(4, 5)!;
      expect(part.partial, isTrue);
      expect(part.duration, const Duration(milliseconds: 200));
      expect(_value(take.wav(part), 300), 200);
      final full = take.wav();
      expect(_value(full, 8819), 0);
      expect(_value(full, 8820), 0);
      take.interrupt();
      take.add(_tone(4410, 100), noteIndex: 4);
      take.add(_tone(4410, 300), noteIndex: 5);
      final finalPass = take.clip(4, 5)!;
      expect(finalPass.partial, isFalse);
      expect(_value(take.wav(finalPass), 300), 100);
      expect(_value(take.wav(finalPass), 6000), 300);
    },
  );

  test(
    'seeks do not include dropped or intervening notes, even within a bar',
    () {
      final take = PracticeTake()
        ..add(_tone(4410, 200), noteIndex: 1)
        ..add(_tone(4410, 100), noteIndex: 3)
        ..add(_tone(4410, 900), noteIndex: 4);
      final part = take.clip(1, 4)!;
      expect(part.partial, isTrue);
      expect(part.duration, const Duration(milliseconds: 200));
      expect(_value(take.wav(part), 300), 100);
      take.add(_tone(1000, 600), noteIndex: 2);
      expect(take.clip(1, 4), isNull);
    },
  );

  test(
    'a full buffer can only serve captured bytes and cannot cross rounds',
    () async {
      final take = PracticeTake()
        ..add(Uint8List(PracticeTake.maxBytes - 8820), noteIndex: 1)
        ..add(_tone(8820, 133), noteIndex: 2)
        ..add(_tone(8820, 300), noteIndex: 3);
      expect(take.atLimit, isTrue);
      final part = take.clip(2, 2)!;
      expect(part.partial, isTrue);
      expect(part.duration, const Duration(milliseconds: 100));
      expect(_value(take.wav(part), 300), 133);
      expect(take.clip(3, 3), isNull);
      expect(
        take.cursorAt((clip: part, elapsed: const Duration(milliseconds: 50))),
        (index: 2, progress: .5, syncTrace: false),
      );
      expect(take.clip(1, 1), isNotNull);
      take.interrupt();
      take.add(_tone(4410, 222), noteIndex: 1);
      expect(take.clip(1, 1), isNull);
      expect(take.clip(1, 2)!.from, part.from);
      expect(take.cursorAt((clip: null, elapsed: Duration.zero)), (
        index: 1,
        progress: 0.0,
        syncTrace: false,
      ));
      take.clear();
      expect(take.atLimit, isFalse);
      expect(take.clip(2, 2), isNull);
      take.add(Uint8List(PracticeTake.maxBytes), noteIndex: 1);
      expect(() => take.wav(part), throwsStateError);
      await take.replay(part);
      expect(take.position.value, isNull);
    },
  );
}
