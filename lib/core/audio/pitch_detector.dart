import 'dart:math' as math;
import 'dart:typed_data';

/// High-performance YIN Pitch Detection Algorithm implementation in Dart.
/// Particularly tuned for cello and string instruments with rich harmonics
/// and wide dynamic range (50 Hz - 1500 Hz).
class YinPitchDetector {
  final double sampleRate;
  final int bufferSize;
  final double threshold;

  late final Float64List _cumulativeMeanBuffer;

  YinPitchDetector({
    this.sampleRate = 44100.0,
    this.bufferSize = 2048,
    this.threshold = 0.15,
  }) {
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

    final tau = _findPeriod(buffer, halfBufferSize);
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

    return PitchDetectionResult(pitch: pitchInHz, clarity: clarity, rms: rms);
  }

  /// Compute the normalized difference as each lag becomes available.
  /// Once the first dip below the YIN threshold has a right neighbour,
  /// no later lag is needed. The common PCM scale cancels in the ratio.
  int _findPeriod(Int16List buffer, int halfSize) {
    _cumulativeMeanBuffer[0] = 1.0;
    double runningSum = 0.0;
    bool inDip = false;
    for (int tau = 1; tau < halfSize; tau++) {
      int sum = 0;
      for (int i = 0; i < halfSize; i++) {
        final delta = buffer[i] - buffer[i + tau];
        sum += delta * delta;
      }
      runningSum += sum;
      final normalized = runningSum > 0 ? sum * tau / runningSum : 1.0;
      _cumulativeMeanBuffer[tau] = normalized;
      if (inDip && normalized >= _cumulativeMeanBuffer[tau - 1]) {
        return tau - 1;
      }
      inDip = tau >= 2 && normalized < threshold;
    }
    return inDip ? halfSize - 1 : -1;
  }

  /// Step 4: Parabolic interpolation around local minimum
  double _parabolicInterpolation(int tau, int halfSize) {
    if (tau < 1 || tau >= halfSize - 1) return tau.toDouble();

    final s0 = _cumulativeMeanBuffer[tau - 1];
    final s1 = _cumulativeMeanBuffer[tau];
    final s2 = _cumulativeMeanBuffer[tau + 1];

    // Vertex of the parabola through samples at -1, 0 and +1.
    // A lower right neighbour must move the estimated period to the right.
    final curvature = s0 - 2.0 * s1 + s2;
    if (curvature <= 0) return tau.toDouble();
    final delta = (s0 - s2) / (2.0 * curvature);
    return tau + delta.clamp(-0.5, 0.5);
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
