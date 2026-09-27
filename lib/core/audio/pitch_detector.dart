import 'dart:math' as math;
import 'dart:typed_data';

/// High-performance YIN Pitch Detection Algorithm implementation in Dart.
/// Particularly tuned for cello and string instruments with rich harmonics
/// and wide dynamic range (50 Hz - 1500 Hz).
class YinPitchDetector {
  final double sampleRate;
  final int bufferSize;
  final double threshold;

  late final Float64List _differenceBuffer;
  late final Float64List _cumulativeMeanBuffer;

  YinPitchDetector({
    this.sampleRate = 44100.0,
    this.bufferSize = 2048,
    this.threshold = 0.15,
  }) {
    _differenceBuffer = Float64List(bufferSize ~/ 2);
    _cumulativeMeanBuffer = Float64List(bufferSize ~/ 2);
  }

  /// Calculates root-mean-square (RMS) volume of the audio buffer.
  double calculateRms(Int16List buffer) {
    if (buffer.isEmpty) return 0.0;
    double sum = 0.0;
    for (int i = 0; i < buffer.length; i++) {
      final sample = buffer[i] / 32768.0;
      sum += sample * sample;
    }
    return math.sqrt(sum / buffer.length);
  }

  /// Detects the fundamental frequency (pitch) in Hz from 16-bit PCM audio data.
  /// Returns a [PitchDetectionResult] with frequency and confidence, or null if unvoiced/silent.
  PitchDetectionResult? getPitch(Int16List buffer) {
    if (buffer.length < bufferSize) return null;

    final rms = calculateRms(buffer);
    // Ignore silence / background noise below threshold
    if (rms < 0.015) {
      return null;
    }

    final halfBufferSize = bufferSize ~/ 2;

    // Step 1: Difference function
    _difference(buffer, halfBufferSize);

    // Step 2: Cumulative mean normalized difference function
    _cumulativeMeanNormalizedDifference(halfBufferSize);

    // Step 3: Absolute threshold
    final tau = _absoluteThreshold(halfBufferSize);
    if (tau == -1) {
      return null;
    }

    // Step 4: Parabolic interpolation for sub-sample accuracy
    final betterTau = _parabolicInterpolation(tau, halfBufferSize);

    final pitchInHz = sampleRate / betterTau;

    // Filter out frequencies outside the reasonable cello and string range (50 Hz - 1500 Hz)
    if (pitchInHz < 50.0 || pitchInHz > 1500.0) {
      return null;
    }

    // Confidence / clarity: 1.0 - cumulative mean value at tau (clamped)
    final clarity = (1.0 - _cumulativeMeanBuffer[tau]).clamp(0.0, 1.0);

    return PitchDetectionResult(
      pitch: pitchInHz,
      clarity: clarity,
      rms: rms,
    );
  }

  /// Step 1: Squared difference function
  void _difference(Int16List buffer, int halfSize) {
    for (int tau = 0; tau < halfSize; tau++) {
      double sum = 0.0;
      for (int i = 0; i < halfSize; i++) {
        final delta = (buffer[i] - buffer[i + tau]) / 32768.0;
        sum += delta * delta;
      }
      _differenceBuffer[tau] = sum;
    }
  }

  /// Step 2: Cumulative mean normalized difference function
  void _cumulativeMeanNormalizedDifference(int halfSize) {
    _cumulativeMeanBuffer[0] = 1.0;
    double runningSum = 0.0;

    for (int tau = 1; tau < halfSize; tau++) {
      runningSum += _differenceBuffer[tau];
      if (runningSum > 0.0) {
        _cumulativeMeanBuffer[tau] = _differenceBuffer[tau] * tau / runningSum;
      } else {
        _cumulativeMeanBuffer[tau] = 1.0;
      }
    }
  }

  /// Step 3: Absolute thresholding
  int _absoluteThreshold(int halfSize) {
    int tau = 2;
    // Lower frequency limit (e.g. 50Hz at 44100Hz is tau ~ 882)
    while (tau < halfSize) {
      if (_cumulativeMeanBuffer[tau] < threshold) {
        // Find local minimum
        while (tau + 1 < halfSize &&
            _cumulativeMeanBuffer[tau + 1] < _cumulativeMeanBuffer[tau]) {
          tau++;
        }
        return tau;
      }
      tau++;
    }
    return -1;
  }

  /// Step 4: Parabolic interpolation around local minimum
  double _parabolicInterpolation(int tau, int halfSize) {
    if (tau < 1 || tau >= halfSize - 1) return tau.toDouble();

    final s0 = _cumulativeMeanBuffer[tau - 1];
    final s1 = _cumulativeMeanBuffer[tau];
    final s2 = _cumulativeMeanBuffer[tau + 1];

    final bottom = 2.0 * (2.0 * s1 - s2 - s0);
    if (bottom == 0.0) return tau.toDouble();

    final delta = (s0 - s2) / bottom;
    return tau + delta;
  }
}

class PitchDetectionResult {
  final double pitch;
  final double clarity;
  final double rms;

  const PitchDetectionResult({
    required this.pitch,
    required this.clarity,
    required this.rms,
  });

  @override
  String toString() =>
      'PitchDetectionResult(pitch: ${pitch.toStringAsFixed(2)} Hz, clarity: ${(clarity * 100).toStringAsFixed(1)}%, rms: ${rms.toStringAsFixed(3)})';
}
