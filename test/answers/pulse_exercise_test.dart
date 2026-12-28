import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/features/practice/audio/audio_sequence.dart';
import 'package:solfege_app/features/practice/audio/latency_calibration.dart';
import 'package:solfege_app/features/practice/audio/pulse_exercise.dart';

void main() {
  const task = PulseExercise(bpm: 100, beats: 4, toleranceMs: 120);
  const taps = [2400, 3000, 3600, 4200];

  test('The WAV and clock share one timeline without cumulative rounding', () {
    for (final bpm in [70, 84, 100]) {
      final exercise = PulseExercise(bpm: bpm, beats: 4, toleranceMs: 120);
      var elapsed = 0;
      final clicks = <int>[];
      for (final event in exercise.audio.events) {
        expect(event.durationMs, greaterThan(0));
        if (event is SoundEvent) {
          expect(event.kind, SoundKind.click);
          clicks.add(elapsed);
        }
        elapsed += event.durationMs;
      }
      expect(clicks, List.generate(8, (i) => (i * 60000 / bpm).round()));
      expect(exercise.beatMs(-4), 0);
      expect(exercise.beatMs(0), clicks[4]);
      expect(exercise.endMs, (480000 / bpm).round());
      expect(elapsed, exercise.endMs);
    }
  });

  test('Only four count-in clicks before twelve silent beats', () {
    const exercise =
        PulseExercise(bpm: 84, beats: 12, toleranceMs: 120, silent: true);
    final events = exercise.audio.events;
    expect(events.whereType<SoundEvent>(), hasLength(4));
    expect(events.fold<int>(0, (sum, event) => sum + event.durationMs), 11429);
    expect(exercise.score(List.generate(12, exercise.beatMs)).correct, isTrue);
    expect(exercise.score(List.generate(4, exercise.beatMs)).correct, isFalse);
  });

  test('Eight raw deltas calibrate the next answer, accounting for sign', () {
    const calibration = PulseExercise(bpm: 84, beats: 8, toleranceMs: 120);
    for (final offset in [157, -143]) {
      final raw = List.generate(8, (i) => calibration.beatMs(i) + offset);
      final deltas = calibration.deltas(raw);
      expect(deltas, List.filled(8, offset));
      expect(const LatencyCalibration().offsetMs(deltas), offset);
      expect(
          const LatencyCalibration()
              .offsetMs(calibration.deltas([...raw, raw.last + 8])),
          isNull);
      final shifted = taps.map((t) => t + offset).toList();
      expect(task.score(shifted).correct, isFalse);
      final result = task.score(shifted, offsetMs: offset);
      expect(result.correct, isTrue);
      expect(result.meanErrorMs, 0);
      expect(result.feedback, contains('0 мс'));
    }
  });

  test('Four taps 40 ms apart do not pass, empty or extra taps have no mean',
      () {
    final rush = task.score([2400, 2440, 2480, 2520]);
    expect(rush.correct, isFalse);
    expect(rush.meanErrorMs, 840);
    expect(rush.feedback, contains('840 мс'));
    for (final answer in [
      <int>[],
      taps.take(3).toList(),
      [...taps, 4250]
    ]) {
      final result = task.score(answer);
      expect(result.correct, isFalse);
      expect(result.meanErrorMs, isNull);
    }
  });

  test('Compare the mean absolute error before rounding at the lesson limit',
      () {
    final onEdge = task.score([2280, 3120, 3480, 4320]);
    expect(onEdge.correct, isTrue);
    expect(onEdge.meanErrorMs, 120);
    final over = task.score([2280, 3120, 3480, 4321]);
    expect(over.correct, isFalse);
    expect(over.feedback, contains('120,25 мс'));
    const stricter = PulseExercise(bpm: 100, beats: 4, toleranceMs: 90);
    expect(stricter.score([2500, 3100, 3700, 4300]).correct, isFalse);
    final late = task.score([2580, 3180, 3780, 4380]);
    expect(late.correct, isFalse);
    expect(late.meanErrorMs, 180);
    expect(late.feedback, contains('180 мс'));
  });
}
