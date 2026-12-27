import 'dart:math' as math;
import 'dart:typed_data';

/// Visual feedback only. Never sends pitch, note names or answers to the UI.
abstract final class WavePulse {
  static final _age = Stopwatch();
  static List<double> _levels = const [];
  static bool _success = false;

  static void hit({bool success = false}) {
    _start(const [1, .94, .81, .67, .54, .42, .32, .24, .17, .11, .06, .03, 0],
        success);
  }

  /// Short 16-bit mono PCM clips from ToneGenerator. Use only a smoothed
  /// loudness envelope, independent of the pitch and duration of the animation.
  static void wav(Uint8List bytes) {
    if (bytes.length < 46) return;
    final data = ByteData.sublistView(bytes);
    final rate = data.getUint32(24, Endian.little);
    if (rate < 1000 || data.getUint16(34, Endian.little) != 16) return;
    final step = (rate * .04).round() * 2;
    final levels = <double>[];
    for (int start = 44; start < data.lengthInBytes - 1; start += step) {
      final end = math.min(start + step, data.lengthInBytes);
      var sum = 0.0;
      var count = 0;
      for (int i = start; i + 1 < end; i += 8) {
        final value = data.getInt16(i, Endian.little) / 32768;
        sum += value * value;
        count++;
      }
      levels.add(math.min(1.0, math.sqrt(sum / count) * 4.5));
    }
    _start([...levels, 0], false);
  }

  static void _start(List<double> levels, bool success) {
    _levels = levels;
    _success = success;
    _age
      ..reset()
      ..start();
  }

  static void stop() {
    _levels = const [];
    _success = false;
    _age.stop();
  }

  static bool get success => _success && _age.elapsedMilliseconds < 800;

  static double get energy {
    final t = _age.elapsedMilliseconds / 40;
    final i = t.floor();
    if (i + 1 >= _levels.length) return 0;
    return _levels[i] + (_levels[i + 1] - _levels[i]) * (t - i);
  }
}
