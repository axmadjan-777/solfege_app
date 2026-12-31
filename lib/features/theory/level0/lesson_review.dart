import 'dart:math';

import '../../curriculum/models/lesson.dart';
import '../../practice/audio/audio_sequence.dart';
import 'level0_plan.dart';
import 'review_harmony.dart';
import 'review_notation.dart';

/// Проверка урока не меняет зачёты этапов и не содержит объяснений из урока.
Level0Plan lessonReviewPlan(Lesson lesson,
    {required int count,
    required int seed,
    required bool coldReview,
    int guidedCount = 0}) {
  final random = Random(seed);
  final pool = switch (lesson.level) {
    0 => _soundItems(lesson),
    1 => _keyboardItems(lesson.id),
    2 || 3 => notationReviewItems(lesson.id),
    _ => harmonyReviewItems(lesson.id),
  }
    ..shuffle(random);
  if (pool.isEmpty || !lesson.mvpStatus.isMvp) {
    throw StateError('Для урока ${lesson.id} нет проверки');
  }
  // Набираем варианты по кругу, чтобы один ответ не давал зачёта.
  final groups = <String, List<Level0Step>>{};
  for (final step in pool) {
    final answer =
        step.pulse == null ? step.options[step.correctIndex] : 'pulse';
    (groups[answer] ??= []).add(step);
  }
  final items = <Level0Step>[];
  final rounds = groups.values.map((g) => g.length).reduce(max);
  for (var i = 0; items.length < count; i = (i + 1) % rounds) {
    for (final group in groups.values) {
      if (items.length == count) break;
      if (i < group.length) items.add(group[i]);
    }
  }
  items.shuffle(random);
  final steps = <Level0Step>[];
  final positions = <int, int>{};
  for (final step in items) {
    final kind = steps.length < guidedCount ? 'guided' : 'check';
    if (step.pulse != null) {
      steps.add(Level0Step(
          kind: kind,
          body: step.body,
          templateId: step.templateId,
          pulse: step.pulse,
          calibrate: step.calibrate));
      continue;
    }
    final order = List.generate(step.options.length, (i) => i)..shuffle(random);
    final target = order
        .reduce((a, b) => (positions[a] ?? 0) < (positions[b] ?? 0) ? a : b);
    positions[target] = (positions[target] ?? 0) + 1;
    order.remove(step.correctIndex);
    order.insert(target, step.correctIndex);
    steps.add(Level0Step(
      kind: kind,
      templateId: 'T02',
      body: step.body,
      options: [for (final i in order) step.options[i]],
      correctIndex: target,
      keyMidi: step.keyMidi.isEmpty
          ? const []
          : [for (final i in order) step.keyMidi[i]],
      audio: step.audio,
      feedbackCorrect: coldReview
          ? 'Ответ принят'
          : 'Верно! ${step.options[step.correctIndex]}.',
      feedbackError: coldReview
          ? 'Ответ принят'
          : 'Верный ответ — ${step.options[step.correctIndex]}.',
    ));
  }
  return Level0Plan(
      lessonId: lesson.id,
      title:
          '${coldReview ? "Отложенная проверка" : "Тренировка"} · ${lesson.title}',
      primaryCompetency: lesson.primaryCompetency,
      steps: steps,
      freeReplays: (lesson.audio['replays_free'] as int?) ?? 0);
}

Level0Step _choice(String body, List<String> options, int answer,
        {AudioSequence? audio, List<int> keys = const []}) =>
    Level0Step(
        kind: 'check',
        templateId: 'T02',
        body: body,
        options: options,
        correctIndex: answer,
        audio: audio,
        keyMidi: keys);

List<Level0Step> _soundItems(Lesson lesson) {
  AudioSequence notes(List<int> midis) => AudioSequence([
        for (final (i, note) in midis.indexed) ...[
          if (i > 0) const RestEvent(150),
          SoundEvent(SoundKind.piano, midi: note, durationMs: 600),
        ]
      ]);
  const singable = ['можно спеть', 'нельзя спеть'];
  const contour = ['вверх', 'вниз', 'на месте', 'с поворотом'];
  return switch (lesson.id) {
    'L00-01' => [
        for (final item in toneNoisePool.values)
          _choice('Можно ли спеть этот звук?', singable, item.$2 ? 0 : 1,
              audio: AudioSequence([SoundEvent(item.$3, midi: 65)]))
      ],
    'L00-02' => [
        for (final (base, delta) in [
          (60, 3),
          (64, -4),
          (63, 0),
          (67, -2),
          (69, 0),
          (62, 5)
        ])
          _choice(
              'Сравни высоту. Второй звук…',
              const ['выше', 'ниже', 'так же'],
              delta == 0
                  ? 2
                  : delta > 0
                      ? 0
                      : 1,
              audio: notes([base, base + delta]))
      ],
    'L00-03' => [
        for (final (first, last) in [
          (800, 400),
          (400, 800),
          (400, 1200),
          (1200, 400),
          (600, 900),
          (900, 600)
        ])
          _choice('Сравни длительность. Второй звук…',
              const ['дольше', 'короче'], first < last ? 0 : 1,
              audio: AudioSequence([
                SoundEvent(SoundKind.piano, durationMs: first),
                const RestEvent(230),
                SoundEvent(SoundKind.piano, durationMs: last)
              ]))
      ],
    'L00-05' => [
        for (final (pattern, answer) in [
          ([60, 63, 67], 0),
          ([67, 64, 62], 1),
          ([65, 65, 65], 2),
          ([64, 67, 62], 3),
          ([65, 67, 69], 0),
          ([66, 63, 60], 1),
          ([60, 60, 60], 2),
          ([65, 60, 62], 3)
        ])
          _choice('Как движется мелодия?', contour, answer,
              audio: notes(pattern))
      ],
    'L00-08' => [
        for (final (prompt, index) in [
          ('Слева от пары чёрных клавиш', 0),
          ('Между двумя чёрными в паре', 1),
          ('Справа от пары чёрных', 2),
          ('Слева от группы из трёх чёрных', 3),
          ('Между первой и второй чёрной в тройке', 4),
          ('Между второй и третьей чёрной в тройке', 5),
          ('Справа от трёх чёрных', 6)
        ])
          _choice(
              'Какая белая клавиша находится здесь?\n$prompt.', _white, index,
              keys: _whiteMidi)
      ],
    'L00-04' || 'L00-06' || 'L00-07' => Level0Plan.fromLesson(lesson)
        .steps
        .where((s) => !s.isExplanation)
        .toList(),
    _ => [],
  };
}

const _white = ['до', 'ре', 'ми', 'фа', 'соль', 'ля', 'си'];
const _letters = ['C', 'D', 'E', 'F', 'G', 'A', 'B'];
const _whiteMidi = [60, 62, 64, 65, 67, 69, 71];

List<Level0Step> _keyboardItems(String id) => switch (id) {
      'L01-01' => [
          for (final (label, index) in [
            ('слева от ре', 0),
            ('между до и ми', 1),
            ('справа от ре', 2),
            ('слева от ми', 1),
            ('слева от пары чёрных', 0),
            ('справа от пары чёрных', 2)
          ])
            _choice('Какая белая клавиша $label?', _white.sublist(0, 3), index,
                keys: _whiteMidi.sublist(0, 3))
        ],
      'L01-02' => [
          for (final i in [3, 4, 5, 6])
            _choice('Какая белая клавиша идёт сразу после ${_white[i - 1]}?',
                _white.sublist(3), i - 3,
                keys: _whiteMidi.sublist(3))
        ],
      'L01-03' => [
          for (final i in [0, 1, 2, 3, 4, 5, 6])
            i.isEven
                ? _choice(
                    'Какой буквой обозначают ноту ${_white[i]}?', _letters, i)
                : _choice('Как называется нота ${_letters[i]}?', _white, i)
        ],
      'L01-04' => [
          for (final (from, up, answer) in [
            ('C3', true, 1),
            ('C4', true, 2),
            ('C4', false, 0),
            ('C5', false, 1),
            ('C6', false, 2),
            ('C2', true, 0)
          ])
            _choice('Выбери до на октаву ${up ? "выше" : "ниже"} $from.',
                const ['C3', 'C4', 'C5'], answer,
                keys: const [48, 60, 72])
        ],
      'L01-05' => [
          for (final (from, up, answer) in [
            ('ми', true, 0),
            ('фа', false, 1),
            ('си', true, 2),
            ('до', false, 3)
          ])
            _choice('Полутон ${up ? "вверх" : "вниз"} от $from',
                const ['фа', 'ми', 'до', 'си'], answer,
                keys: const [65, 64, 72, 59])
        ],
      'L01-06' => [
          for (final (from, up, answer) in [
            ('до', true, 0),
            ('ре', true, 1),
            ('соль', false, 2),
            ('си', false, 3)
          ])
            _choice('Тон ${up ? "вверх" : "вниз"} от $from',
                const ['ре', 'ми', 'фа', 'ля'], answer,
                keys: const [62, 64, 65, 69])
        ],
      'L01-07' => [
          for (final (name, answer) in [
            ('до-диез', 0),
            ('ре-диез', 1),
            ('фа-диез', 2),
            ('соль-диез', 3),
            ('ля-диез', 4)
          ])
            _choice(
                'Как ещё называется клавиша $name?',
                const [
                  'ре-бемоль',
                  'ми-бемоль',
                  'соль-бемоль',
                  'ля-бемоль',
                  'си-бемоль'
                ],
                answer,
                keys: const [61, 63, 66, 68, 70])
        ],
      _ => [],
    };
