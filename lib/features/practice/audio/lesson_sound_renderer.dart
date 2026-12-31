import 'dart:math';
import 'dart:typed_data';

import '../../scales/services/tone_generator.dart';
import 'audio_sequence.dart';

/// Одна временная шкала на весь пример. Паузы и акценты не зависят
/// от задержки запуска каждой отдельной ноты в браузере.
abstract final class LessonSoundRenderer {
  static const _rate = ToneGenerator.sampleRate;

  static Uint8List render(AudioSequence sequence) {
    final events = sequence.events;
    int samples(int ms) => (ms * _rate / 1000).round();
    final duration = events.fold<int>(0, (sum, e) => sum + e.durationMs);
    final pcm = ByteData(samples(duration) * 2);
    var elapsed = 0;
    for (final event in events) {
      final start = samples(elapsed);
      elapsed += event.durationMs;
      final end = samples(elapsed);
      if (event is RestEvent || end == start) continue;
      if (event is SoundEvent) {
        _writeSound(pcm, start, end - start, event);
      } else {
        // Preserve the familiar practice timbre for plain notes and chords.
        final wav = switch (event) {
          NoteEvent(:final midi, :final volume, :final durationMs) =>
            ToneGenerator.wavFromMidi(midi,
                volume: volume, durationMs: durationMs),
          ChordEvent(
            :final midi,
            :final volume,
            :final durationMs,
            :final sustained
          ) =>
            ToneGenerator.wavFromChord(midi,
                volume: volume, durationMs: durationMs, sustained: sustained),
          _ => throw StateError('Unknown audio event'),
        };
        final data = Uint8List.sublistView(wav, 44);
        pcm.buffer
            .asUint8List()
            .setRange(2 * start, min(2 * end, 2 * start + data.length), data);
      }
    }
    return ToneGenerator.wavFromPcm(pcm);
  }

  static void _writeSound(
      ByteData pcm, int start, int count, SoundEvent sound) {
    if (sound.volume <= 0) return;
    final random = Random(53 + sound.kind.index);
    final hz = 440 * pow(2, (sound.midi - 69) / 12).toDouble();
    final partials = sound.kind == SoundKind.voice ? _vowel(hz) : null;
    final string = sound.kind == SoundKind.guitar ? _pluck(hz, random) : null;
    final values = Float32List(count);
    var lastNoise = 0.0;
    var filtered = 0.0;
    var peak = 0.0;
    var energy = 0.0;
    final window = min(count, _rate ~/ 2);
    final release =
        sound.kind == SoundKind.voice || sound.kind == SoundKind.flute
            ? _rate * .12
            : _rate * .025;
    for (var i = 0; i < count; i++) {
      final t = i / _rate;
      final phase = 2 * pi * hz * t;
      final noise = random.nextDouble() * 2 - 1;
      final bright = (noise - lastNoise) * .5;
      lastNoise = noise;
      filtered += .31 * (noise - filtered);
      final value = switch (sound.kind) {
        SoundKind.piano => _piano(t, phase, noise),
        SoundKind.guitar => string!() * exp(-2.2 * t),
        SoundKind.electricPiano =>
          exp(-2.2 * t) * sin(phase + 1.4 * exp(-8 * t) * sin(phase * 3.005)),
        SoundKind.flute => min(1.0, t * 14) *
            (.95 + .05 * sin(2 * pi * 5 * t)) *
            (sin(phase + .23 * sin(2 * pi * 5 * t)) +
                .22 * sin(2 * phase) +
                .074 * sin(3 * phase) +
                (.11 + .35 * exp(-35 * t)) * filtered),
        SoundKind.voice => _sing(t, phase, partials!) + .07 * filtered,
        SoundKind.clap => (filtered + .16 * bright) *
            (t < .033 ? exp(-240 * (t % .008)) : exp(-22 * (t - .033))),
        SoundKind.shaker => bright * _shake(t),
        SoundKind.tableKnock => 1.65 * noise * exp(-185 * t) +
            .76 * sin(2 * pi * 127 * t) * exp(-35 * t) +
            sin(2 * pi * 370 * t) * exp(-58 * t) +
            .47 * sin(2 * pi * 1030 * t) * exp(-100 * t),
        SoundKind.click =>
          (sin(phase * 5) + .42 * sin(phase * 8)) * exp(-95 * t),
      };
      // Smooth both edges, including when a short event cuts a held note.
      final sample =
          value * min(1.0, i / 65) * min(1.0, (count - 1 - i) / release);
      values[i] = sample;
      peak = max(peak, sample.abs());
      if (i < window) energy += sample * sample;
    }
    if (peak == 0) return;
    // Match sustained timbres by RMS and keep impulsive sounds below clipping.
    final gain = sound.volume.clamp(0.0, 1.0) *
        min(.96 / peak, .42 / sqrt(energy / window));
    for (var i = 0; i < count; i++) {
      pcm.setInt16(
          (start + i) * 2, (32767 * gain * values[i]).round(), Endian.little);
    }
  }

  static double _piano(double t, double phase, double noise) {
    final hammer = .21 * noise * exp(-125 * t);
    final strings = .75 * sin(phase) + .25 * sin(phase * 1.002);
    return hammer +
        min(1.0, t * 175) *
            (strings * exp(-1.85 * t) +
                .56 * sin(2.001 * phase) * exp(-3.1 * t) +
                .25 * sin(3.003 * phase) * exp(-5.4 * t) +
                .15 * sin(4.007 * phase) * exp(-8 * t) +
                .12 * sin(6.018 * phase) * exp(-14 * t));
  }

  // The pick excites a noisy string. The feedback loop damps its upper
  // harmonics faster than its fundamental, with a fractional pitch delay.
  static double Function() _pluck(double hz, Random random) {
    final period = max(2.0, _rate / hz);
    final blend = period - period.floor();
    final ring =
        List.generate(period.floor(), (_) => random.nextDouble() * 2 - 1);
    final mean = ring.reduce((a, b) => a + b) / ring.length;
    for (var i = 0; i < ring.length; i++) {
      ring[i] -= mean;
    }
    var cursor = 0;
    var last = 0.0;
    return () {
      final current = ring[cursor];
      ring[cursor] = .996 * (current + blend * (last - current));
      last = current;
      cursor = (cursor + 1) % ring.length;
      return current;
    };
  }

  static double _shake(double t) {
    final stroke = t % .27;
    if (t >= .54 || stroke > .23) return 0;
    return sin(pi * stroke / .23) *
        (.72 + .28 * sin(t * 200)) *
        (t < .27 ? 1 : .65);
  }

  /// Энергия гармоник сосредоточена у формант открытого гласного «а».
  static List<double> _vowel(double hz) {
    double band(double f, double center, double width) =>
        exp(-pow((f - center) / width, 2));
    return [
      for (var n = 1; n <= 16 && n * hz < 4500; n++)
        .42 / n +
            band(n * hz, 800, 155) +
            .7 * band(n * hz, 1200, 180) +
            .14 * band(n * hz, 2650, 260)
    ];
  }

  static double _sing(double t, double phase, List<double> partials) {
    final vibrato = .45 * sin(2 * pi * 5.2 * t) + 4.2 * exp(-22 * t);
    var sum = 0.0;
    for (var i = 0; i < partials.length; i++) {
      sum += partials[i] * sin((i + 1) * (phase + vibrato));
    }
    return min(1.0, t * 16) * (.88 + .12 * sin(2 * pi * 4.5 * t)) * sum;
  }
}
