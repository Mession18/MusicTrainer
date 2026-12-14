import 'dart:math' as math;
import 'dart:typed_data';

/// High-performance YIN Pitch Detection Algorithm implementation in Dart.
/// Particularly tuned for cello and string instruments with rich harmonics
/// and wide dynamic range (50 Hz - 1500 Hz).
class YinPitchDetector {
  final double sampleRate;
  final int bufferSize;
  final double threshold;
  final bool keyboard;

  late final Float64List _cumulativeMeanBuffer;
  late final _filtered = Float64List(bufferSize);
  late final _firstPass = Float64List(bufferSize);

  YinPitchDetector({
    this.sampleRate = 44100.0,
    this.bufferSize = 2048,
    this.threshold = 0.15,
    this.keyboard = false,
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

    final first = _parabolicInterpolation(tau, halfBufferSize);
    final corrected = _resolveHarmonics(buffer, first, tau);
    final betterTau = keyboard ? _refine(buffer, corrected) : corrected;

    final pitchInHz = sampleRate / betterTau;

    // Filter out frequencies outside the reasonable cello and string range (50 Hz - 1500 Hz)
    if (pitchInHz < 50.0 || pitchInHz > 1500.0) {
      return null;
    }

    // Confidence / clarity: 1.0 - cumulative mean value at tau (clamped)
    final clarity = (1.0 - _cumulativeMeanBuffer[tau]).clamp(0.0, 1.0);

    return PitchDetectionResult(pitch: pitchInHz, clarity: clarity, rms: rms);
  }

  // When the second or third partial dominates the recording, the first
  // acceptable dip may be at 1/2, 1/3 or 2/3 of the true period. Compare the
  // waveform itself at those few candidate lags. A genuine high note will
  // repeat just as well at its original period and must not be transposed.
  double _resolveHarmonics(Int16List x, double first, int tau) {
    if (_cumulativeMeanBuffer[tau] < .035) return first;
    final n = bufferSize ~/ 2;
    int diff(int lag) {
      int d = 0;
      for (int i = 0; i < n; i++) {
        final e = x[i] - x[i + lag];
        d += e * e;
      }
      return d;
    }

    if (tau + 1 >= n) return first;
    // Compare against the interpolated first minimum. At very high pitches
    // one lag sample is a substantial fraction of the true period.
    final reference =
        diff(tau) + (diff(tau + 1) - diff(tau - 1)) * (first - tau) * .25;
    for (final ratio in const [1.5, 2.0, 3.0]) {
      final center = (first * ratio).round();
      if (center >= n || center > sampleRate / 50) break;
      final radius = math.max(2, (center * .014).round());
      int best = center, error = reference.round();
      for (int i = center - radius; i <= center + radius && i < n; i++) {
        final d = diff(i);
        if (d < error) {
          best = i;
          error = d;
        }
      }
      if (error < reference * .40 && best + 1 < n) {
        final a = diff(best - 1), c = diff(best + 1);
        final curvature = a + c - 2 * error;
        if (curvature > 0 && error <= a && error <= c) {
          return best + .5 * (a - c) / curvature;
        }
      }
    }
    return first;
  }

  // A piano's high partials run slightly sharp. Once the period is known,
  // two short moving averages suppress their influence on the local fit.
  // A weak fundamental or unstable attack falls back to the original YIN.
  double _refine(Int16List x, double period) {
    // Smooth over about one sixth of a period, limited to 0.8 ms for
    // bass notes, whose fundamental may be weaker than the harmonics.
    final center = period.round(),
        width = math.min((sampleRate * .0008).round(), (period / 6).round());
    final n = bufferSize ~/ 2;
    if (width < 2 || center + 2 >= n) return period;
    final y = _filtered;
    final length = n + center + 2;
    double sum = 0, energy = 0, smooth = 0;
    for (int i = 0; i < length; i++) {
      final sample = x[i];
      sum += sample;
      if (i >= width) sum -= x[i - width];
      _firstPass[i] = sum;
      energy += sample * sample;
    }
    sum = 0;
    for (int i = 0; i < length; i++) {
      sum += _firstPass[i];
      if (i >= width) sum -= _firstPass[i - width];
      y[i] = sum;
      smooth += sum * sum;
    }
    if (smooth < .10 * energy * width * width * width * width) return period;
    double d0 = 0, dm = 0, dp = 0;
    for (int i = 2 * width - 2; i < n; i++) {
      final r = y[i];
      final a = r - y[i + center - 1],
          b = r - y[i + center],
          c = r - y[i + center + 1];
      dm += a * a;
      d0 += b * b;
      dp += c * c;
    }
    final curve = dm + dp - 2 * d0;
    if (curve <= 0) return period;
    final fit = center + .5 * (dm - dp) / curve;
    return (fit - period).abs() < .010 * period ? fit : period;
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
