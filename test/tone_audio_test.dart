import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';

class ToneAudioSynthesizer {
  /// Generates a valid 16-bit PCM WAV file in memory with cello-like warm harmonics and ADSR envelope.
  static Uint8List generateToneWav({
    required double frequency,
    required double durationSeconds,
    int sampleRate = 22050,
    double volume = 0.6,
  }) {
    final int numSamples = math.max(1, (sampleRate * durationSeconds).round());
    final int dataSize = numSamples * 2;
    final int fileSize = 36 + dataSize;

    final ByteData byteData = ByteData(44 + dataSize);

    // RIFF chunk
    byteData.setUint8(0, 0x52); // 'R'
    byteData.setUint8(1, 0x49); // 'I'
    byteData.setUint8(2, 0x46); // 'F'
    byteData.setUint8(3, 0x46); // 'F'
    byteData.setUint32(4, fileSize, Endian.little);
    byteData.setUint8(8, 0x57);  // 'W'
    byteData.setUint8(9, 0x41);  // 'A'
    byteData.setUint8(10, 0x56); // 'V'
    byteData.setUint8(11, 0x45); // 'E'

    // fmt chunk
    byteData.setUint8(12, 0x66); // 'f'
    byteData.setUint8(13, 0x6D); // 'm'
    byteData.setUint8(14, 0x74); // 't'
    byteData.setUint8(15, 0x20); // ' '
    byteData.setUint32(16, 16, Endian.little); // PCM
    byteData.setUint16(20, 1, Endian.little);  // Format = 1
    byteData.setUint16(22, 1, Endian.little);  // Channels = 1 (Mono)
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little); // Byte rate
    byteData.setUint16(32, 2, Endian.little);  // Block align
    byteData.setUint16(34, 16, Endian.little); // Bits per sample

    // data chunk
    byteData.setUint8(36, 0x64); // 'd'
    byteData.setUint8(37, 0x61); // 'a'
    byteData.setUint8(38, 0x74); // 't'
    byteData.setUint8(39, 0x61); // 'a'
    byteData.setUint32(40, dataSize, Endian.little);

    final double attackDuration = math.min(0.03, durationSeconds * 0.15);
    final double releaseDuration = math.min(0.05, durationSeconds * 0.2);
    final int attackSamples = (sampleRate * attackDuration).round();
    final int releaseSamples = (sampleRate * releaseDuration).round();
    final int releaseStart = numSamples - releaseSamples;

    for (int i = 0; i < numSamples; i++) {
      final double t = i / sampleRate;

      // ADSR Envelope
      double env = 1.0;
      if (i < attackSamples && attackSamples > 0) {
        env = i / attackSamples;
      } else if (i >= releaseStart && releaseSamples > 0) {
        env = (numSamples - i) / releaseSamples;
      } else {
        final progress = (i - attackSamples) / math.max(1, (numSamples - attackSamples));
        env = 1.0 - 0.15 * progress;
      }

      // Cello-like harmonic blend: fundamental + 2nd, 3rd, 4th harmonics
      final double s1 = math.sin(2 * math.pi * frequency * t);
      final double s2 = 0.5 * math.sin(4 * math.pi * frequency * t);
      final double s3 = 0.25 * math.sin(6 * math.pi * frequency * t);
      final double s4 = 0.12 * math.sin(8 * math.pi * frequency * t);
      final double wave = (s1 + s2 + s3 + s4) / 1.87 * env * volume;

      final int sampleInt16 = (wave.clamp(-1.0, 1.0) * 32767).round();
      byteData.setInt16(44 + i * 2, sampleInt16, Endian.little);
    }

    return byteData.buffer.asUint8List();
  }
}

void main() {
  test('ToneAudioSynthesizer generates valid WAV byte array', () {
    final bytes = ToneAudioSynthesizer.generateToneWav(
      frequency: 220.0, // A3
      durationSeconds: 0.5,
    );
    expect(bytes.length, greaterThan(44));
    // Verify RIFF header
    expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
    expect(String.fromCharCodes(bytes.sublist(12, 16)), 'fmt ');
    expect(String.fromCharCodes(bytes.sublist(36, 40)), 'data');
  });
}
