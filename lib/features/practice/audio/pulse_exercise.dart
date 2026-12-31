import 'audio_sequence.dart';

/// Отсчёт и оцениваемые доли отсчитываются от начала одного WAV.
class PulseExercise {
  const PulseExercise({
    required this.bpm,
    required this.beats,
    required this.toleranceMs,
    this.silent = false,
    this.silentFrom,
    this.tapEighths,
  })  : assert(bpm > 0),
        assert(beats > 0),
        assert(toleranceMs >= 0);

  final int bpm;
  final int beats;
  final int toleranceMs;
  final bool silent;
  final int? silentFrom;
  bool isSilent(int beat) =>
      beat >= 0 && (silent || (silentFrom != null && beat >= silentFrom!));

  /// Позиции ожидаемых касаний в восьмых от начала такта после отсчёта.
  /// Без рисунка ожидается по одному касанию на каждую долю.
  final List<int>? tapEighths;
  int get expectedTaps => tapEighths?.length ?? beats;

  static const countIn = 4;

  /// -4…-1 — отсчёт, 0 — первое ожидаемое касание. Округляем только
  /// абсолютные метки, иначе, например, на 84 BPM накапливается ошибка.
  int beatMs(int index) => ((index + countIn) * 60000 / bpm).round();

  int get endMs => beatMs(beats);

  AudioSequence get audio {
    const click = SoundEvent(SoundKind.click, durationMs: 65);
    return AudioSequence([
      for (var i = -countIn; i < beats; i++)
        if (isSilent(i))
          RestEvent(beatMs(i + 1) - beatMs(i))
        else ...[
          click,
          RestEvent(beatMs(i + 1) - beatMs(i) - click.durationMs),
        ],
    ]);
  }

  int _targetMs(int index) {
    final offsets = tapEighths;
    if (offsets == null || index >= offsets.length) return beatMs(index);
    return ((countIn * 2 + offsets[index]) * 30000 / bpm).round();
  }

  /// Знак нужен для калибровки. Лишние касания тоже должны попасть в неё.
  List<int> deltas(List<int> tapsMs) =>
      List.generate(tapsMs.length, (i) => tapsMs[i] - _targetMs(i));

  PulseScore score(List<int> tapsMs, {int offsetMs = 0}) {
    if (tapsMs.length != expectedTaps) {
      final hint = tapsMs.length < expectedTaps
          ? 'Не хватило касаний.'
          : 'Есть лишние касания.';
      return PulseScore(
        correct: false,
        feedback: '$hint Нужно $expectedTaps, получено ${tapsMs.length}.',
      );
    }

    final errors = deltas(tapsMs).map((delta) => (delta - offsetMs).abs());
    final total = errors.fold<int>(0, (sum, error) => sum + error);
    if (tapEighths != null && errors.any((error) => error > toleranceMs)) {
      return PulseScore(
          correct: false,
          feedback:
              'Проверь рисунок. Каждое касание должно попадать в допуск $toleranceMs мс.');
    }
    final correct = total <= toleranceMs * expectedTaps;
    final mean = total / expectedTaps;
    // У пограничной ошибки 120,25 мс надпись «120 мс» противоречит оценке.
    final shown = !correct && mean.round() == toleranceMs
        ? mean.toStringAsFixed(2).replaceFirst('.', ',')
        : mean.round().toString();
    final hint = correct ? 'Ты в пульсе!' : 'Старайся попадать в долю.';
    return PulseScore(
      correct: correct,
      meanErrorMs: mean.round(),
      feedback: '$hint Среднее отклонение — $shown мс.',
    );
  }
}

class PulseScore {
  const PulseScore({
    required this.correct,
    required this.feedback,
    this.meanErrorMs,
  });

  final bool correct;
  final String feedback;
  final int? meanErrorMs;
}
