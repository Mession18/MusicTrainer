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
