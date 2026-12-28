import 'dart:math';

import '../../curriculum/models/lesson.dart';
import '../../practice/audio/audio_sequence.dart';
import '../../practice/audio/pulse_exercise.dart';
import '../../scales/utils/solfege_notes.dart';
import 'foundation_plan.dart';
import 'level0_plan.dart';

/// Звук и правильный ответ строятся из одних и тех же параметров.
List<Level0Step>? lessonExamples(Lesson lesson) {
  final exercises = switch (lesson.id) {
    'L00-02' => _pitch(lesson),
    'L00-03' => _duration(lesson),
    'L00-04' => _dynamicsAndTimbre(lesson),
    'L00-05' => _contours(lesson),
    'L00-07' => _meters(lesson),
    'L00-08' => _keys(lesson),
    _ => null,
  };
  if (exercises == null) return null;
  return [
    Level0Step(
        kind: 'explanation', body: lesson.plainExplanation, templateId: 'text'),
    ...exercises,
  ];
}

Level0Step _task(
  Lesson lesson, {
  required String kind,
  required String prompt,
  required List<String> options,
  required String answer,
  required String explanation,
  String? hint,
  AudioSequence? audio,
  List<int> keyMidi = const [],
}) {
  assert(options.contains(answer));
  assert(audio != null || keyMidi.length == options.length);
  return Level0Step(
    kind: kind,
    templateId: lesson.interactionTemplate,
    body: prompt,
    options: options,
    correctIndex: options.indexOf(answer),
    audio: audio,
    keyMidi: keyMidi,
    feedbackCorrect: 'Верно! $explanation',
    feedbackError: hint ?? lesson.feedbackFirstError,
  );
}

AudioSequence _spaced(List<SoundEvent> sounds, {int gapMs = 220}) =>
    AudioSequence([
      for (final (index, sound) in sounds.indexed) ...[
        if (index > 0) RestEvent(gapMs),
        sound,
      ],
    ]);

List<Level0Step> _pitch(Lesson lesson) {
  final duration = lesson.audio['note_duration_ms'] as int;
  final first = (lesson.audio['midi_low'] as int) + 12;
  // Первая пара — квинта, затем проверка на унисон.
  return [
    for (final second in [first + 7, first])
      _task(
        lesson,
        kind: first == second ? 'transfer' : 'guided',
        prompt: 'Как звучит второй звук по сравнению с первым?',
        options: const ['выше', 'ниже', 'так же'],
        answer: pitchRelation(first, second),
        explanation: first == second
            ? 'Оба звука одной высоты.'
            : 'Второй звук выше первого.',
        audio: _spaced([
          for (final midi in [first, second])
            SoundEvent(SoundKind.piano, midi: midi, durationMs: duration),
        ]),
      ),
  ];
}

List<Level0Step> _duration(Lesson lesson) {
  final times = (lesson.exerciseParams['durations_ms'] as List).cast<int>();
  final first = times[1];
  return [
    for (final second in [times.first, times.last])
      _task(
        lesson,
        kind: second == times.first ? 'guided' : 'transfer',
        prompt: 'Сравни длительность двух звуков. Второй звучит…',
        options: const ['короче', 'дольше'],
        answer: second < first ? 'короче' : 'дольше',
        explanation: second < first
            ? 'Второй звук закончился быстрее.'
            : 'Второй звук длился дольше.',
        audio: _spaced([
          for (final time in [first, second])
            SoundEvent(SoundKind.piano, durationMs: time),
        ]),
      ),
  ];
}

const _instruments = {
  'acoustic_grand': (SoundKind.piano, 'фортепиано'),
  'guitar': (SoundKind.guitar, 'гитара'),
  'flute': (SoundKind.flute, 'флейта'),
  'electric_piano': (SoundKind.electricPiano, 'электропиано'),
};

List<Level0Step> _dynamicsAndTimbre(Lesson lesson) {
  final instruments = [
    for (final name in lesson.exerciseParams['timbres'] as List)
      _instruments[name]!,
  ];
  final count = lesson.learningItems ~/ 2;
  final low = lesson.audio['midi_low'] as int;
  final options = [for (final item in instruments) item.$2];
  return [
    for (var i = 0; i < count; i++)
      _task(
        lesson,
        kind: 'guided',
        prompt: 'Сравни громкость двух звуков. Второй звучит…',
        hint: 'Одна и та же нота звучит с разной силой. Сравни громкость.',
        options: const ['громче', 'тише'],
        answer: i.isEven ? 'громче' : 'тише',
        explanation: i.isEven
            ? 'Та же нота прозвучала громче.'
            : 'Та же нота прозвучала тише.',
        audio: _spaced([
          const SoundEvent(SoundKind.piano),
          SoundEvent(SoundKind.piano, volume: i.isEven ? .6 : .18),
        ]),
      ),
    for (var i = 0; i < lesson.learningItems - count + lesson.checkItems; i++)
      _task(
        lesson,
        kind: i < lesson.learningItems - count ? 'guided' : 'check',
        prompt: 'Изменился ли тембр второго звука?',
        options: const ['тот же тембр', 'другой тембр'],
        answer: i.isEven ? 'другой тембр' : 'тот же тембр',
        explanation: i.isEven
            ? 'При той же высоте сменился инструмент.'
            : 'Оба звука сыграны на одном инструменте.',
        audio: _spaced([
          SoundEvent(instruments[i % instruments.length].$1),
          SoundEvent(
              instruments[(i + (i.isEven ? 1 : 0)) % instruments.length].$1),
        ]),
      ),
    _task(
      lesson,
      kind: 'transfer',
      prompt: 'Какой инструмент прозвучал дважды?',
      hint: 'Слушай окраску звука. Один инструмент может играть разные ноты.',
      options: options,
      answer: options[0],
      explanation:
          'Первый и третий звуки издал один инструмент — ${options[0]}.',
      audio: _spaced([
        SoundEvent(instruments[0].$1, midi: low),
        SoundEvent(instruments[1].$1, midi: low + 5),
        SoundEvent(instruments[0].$1, midi: low + 9),
        SoundEvent(instruments[2].$1, midi: low + 12),
      ]),
    ),
  ];
}

List<Level0Step> _contours(Lesson lesson) {
  final low = lesson.audio['midi_low'] as int;
  final high = low + 7;
  final middle = low + 4;
  // В L00-05 указан темп 80 BPM. Короткая пауза отделяет соседние ноты.
  const beat = 60000 ~/ 80;
  const gap = 45;
  return [
    for (final notes in [
      [low, middle, high],
      [high, low, middle]
    ])
      _task(
        lesson,
        kind: notes.first == low ? 'guided' : 'transfer',
        prompt: 'Как движется мелодия?',
        options: const ['вверх', 'вниз', 'на месте', 'с поворотом'],
        answer: contourOf(notes),
        explanation: notes.first == low
            ? 'Каждая следующая нота выше предыдущей.'
            : 'Сначала мелодия спускается, затем поднимается.',
        audio: _spaced([
          for (final midi in notes)
            SoundEvent(SoundKind.piano, midi: midi, durationMs: beat - gap),
        ], gapMs: gap),
      ),
  ];
}

List<Level0Step> _meters(Lesson lesson) {
  final beat = (60000 / (lesson.audio['tempo_bpm'] as int)).round();
  final count = lesson.learningItems + lesson.checkItems;
  const sounds = [SoundKind.piano, SoundKind.guitar, SoundKind.tableKnock];
  return [
    for (var i = 0; i <= count; i++)
      _meter(
        lesson,
        kind: i == count
            ? 'transfer'
            : i < lesson.learningItems
                ? 'guided'
                : 'check',
        beat: beat,
        meter: i == count || i.isEven ? 3 : 2,
        instrument: i == count ? SoundKind.piano : sounds[i % sounds.length],
      ),
  ];
}

Level0Step _meter(
  Lesson lesson, {
  required String kind,
  required int beat,
  required int meter,
  required SoundKind instrument,
}) {
  return _task(
    lesson,
    kind: kind,
    prompt: 'После отсчёта посчитай доли от одного акцента до следующего',
    options: const ['на два', 'на три'],
    answer: meter == 2 ? 'на два' : 'на три',
    explanation: meter == 2
        ? 'Сильная доля повторяется через каждые две доли.'
        : 'Сильная доля повторяется через каждые три доли.',
    audio: AudioSequence([
      // Один такт отсчёта и четыре группы с акцентом в начале каждой.
      for (var i = 0; i < meter; i++) ...[
        const SoundEvent(SoundKind.click, durationMs: 65),
        RestEvent(beat - 65),
      ],
      for (var i = 0; i < meter * 4; i++) ...[
        SoundEvent(instrument,
            durationMs: beat ~/ 2, volume: i % meter == 0 ? .55 : .18),
        RestEvent(beat - beat ~/ 2),
      ],
    ]),
  );
}

List<Level0Step> _keys(Lesson lesson) {
  final first = (lesson.audio['midi_low'] as int) + 12;
  final keys = [first, first + 2];
  final options = SolfegeNotes.fromMidiList(keys, useFlats: false);
  return [
    _task(
      lesson,
      kind: 'guided',
      prompt: 'Какая белая клавиша слева от двух чёрных?',
      options: options,
      answer: whiteLeftOfTwoBlacks(),
      explanation: 'До находится слева от группы из двух чёрных клавиш.',
      keyMidi: keys,
    ),
    _task(
      lesson,
      kind: 'transfer',
      prompt: 'Какая белая клавиша идёт сразу после до?',
      options: options,
      answer: options[1],
      explanation: 'Справа от до находится ре.',
      keyMidi: keys,
    ),
  ];
}

/// Альтернатива при нестабильной калибровке. Сдвигаем только один
/// щелчок, сохраняя общую длительность двух примеров одинаковой.
Level0Step pulseListeningExample(PulseExercise exercise) {
  final regular = Random().nextInt(2);
  final beat = (60000 / exercise.bpm).round();
  return Level0Step(
    kind: 'guided',
    templateId: 'T02',
    body: 'В каком из двух примеров пульс ровный?',
    options: const ['В первом', 'Во втором'],
    correctIndex: regular,
    audio: AudioSequence([
      for (var i = 0; i < 2; i++) ...[
        if (i == 1) const RestEvent(900),
        for (final offset in [
          0,
          i == regular ? 0 : 240,
          i == regular ? 0 : -240,
          0
        ]) ...[
          const SoundEvent(SoundKind.click, durationMs: 65),
          RestEvent(beat - 65 + offset),
        ],
      ],
    ]),
    feedbackCorrect: 'Верно! Все промежутки между щелчками равны.',
    feedbackError:
        'В ${regular == 0 ? 'первом' : 'втором'} примере интервалы между щелчками равны.',
  );
}
