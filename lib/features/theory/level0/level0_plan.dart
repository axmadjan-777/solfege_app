import 'dart:math';

import '../../curriculum/models/lesson.dart';
import '../../practice/audio/audio_sequence.dart';
import '../../practice/audio/pulse_exercise.dart';
import '../../practice/progress/attempt.dart';
import '../../scales/utils/solfege_notes.dart';
import 'lesson_exercises.dart';
import 'late_level_plan.dart';
import 'lesson_examples.dart';

/// Потолок урока. `mastered` ставит только отложенная проверка.
CompetencyStatus statusAfterLesson() => CompetencyStatus.provisionallyPassed;

class Level0Step {
  const Level0Step({
    required this.kind,
    required this.body,
    required this.templateId,
    this.options = const [],
    this.correctIndex = 0,
    this.correctIndexes = const {},
    this.pulse,
    this.calibrate = false,
    this.sequence = const [],
    this.staff = const [],
    this.bass = false,
    this.timeLimit,
    this.replays,
    this.pianoStart,
    this.audio,
    this.keyMidi = const [],
    this.sounds = const [],
    this.reveal,
    this.feedbackCorrect = '',
    this.feedbackError = '',
  });

  final String kind;
  final String body;
  final String templateId;
  final List<String> options;
  final int correctIndex;
  final Set<int> correctIndexes;
  final PulseExercise? pulse;
  final bool calibrate;

  /// Ordered option indices, including repeated notes. Checked as one answer.
  final List<int> sequence;
  final List<int> staff;
  final bool bass;
  final Duration? timeLimit;
  final int? replays;
  final int? pianoStart;

  bool acceptsSequence(List<int> response) {
    if (response.isEmpty) return false;
    return sequence.length == response.length &&
        sequence.indexed.every((pair) => response[pair.$1] == pair.$2);
  }

  final AudioSequence? audio;
  final List<int> keyMidi;
  final List<AudioSequence> sounds;
  final String? reveal;
  final String feedbackCorrect;
  final String feedbackError;

  bool get isExplanation => kind == 'explanation';
}

class Level0Plan {
  const Level0Plan({
    required this.lessonId,
    required this.title,
    required this.primaryCompetency,
    required this.steps,
    this.trainPracticeSetIds = const [],
    this.freeReplays = 0,
  });

  final String lessonId;
  final String title;
  final String primaryCompetency;
  final List<Level0Step> steps;
  final List<String> trainPracticeSetIds;
  final int freeReplays;

  factory Level0Plan.fromLesson(Lesson lesson, {int? seed}) {
    return Level0Plan(
      lessonId: lesson.id,
      title: lesson.title,
      primaryCompetency: lesson.primaryCompetency,
      trainPracticeSetIds: lesson.id == 'L04-04' || lesson.id == 'L04-11'
          ? const ['PR-01']
          : lesson.practiceSetIds,
      freeReplays: (lesson.audio['replays_free'] as int?) ?? 0,
      steps: lesson.mvpStatus.isMvp && lesson.level > 0
          ? [
              _explanation(lesson),
              ...courseExercises(lesson,
                  seed: seed ?? Random().nextInt(1 << 30))
            ]
          : lessonExamples(lesson) ??
              lateLevelSteps(lesson) ??
              switch (lesson.id) {
                'L00-01' => _toneAndNoise(lesson),
                'L06-01' ||
                'L06-02' ||
                'L06-03' ||
                'L06-04' ||
                'L06-05' ||
                'L06-06' ||
                'L06-07' ||
                'L06-08' ||
                'L06-09' ||
                'L06-10' ||
                'L06-11' =>
                  _level6(lesson),
                _ => _fromParams(lesson),
              },
    );
  }
}

const toneNoisePool = {
  'piano': ('фортепиано', true, SoundKind.piano),
  'clap': ('хлопок', false, SoundKind.clap),
  'shaker': ('шейкер', false, SoundKind.shaker),
  'voice': ('голос', true, SoundKind.voice),
  'flute': ('флейта', true, SoundKind.flute),
  'table_knock': ('удар по столу', false, SoundKind.tableKnock),
};

const _singable = ['можно спеть', 'нельзя спеть'];

List<Level0Step> _toneAndNoise(Lesson lesson) {
  final pool = _strings(lesson.exerciseParams['sound_pool']);
  final guided = pool.take(lesson.learningItems);
  final check =
      ['voice', 'table_knock', 'flute', 'clap'].take(lesson.checkItems);
  final transfer = [...pool]..shuffle();
  return [
    _explanation(lesson),
    for (final id in guided) _soundStep(id, 'guided'),
    for (final id in check) _soundStep(id, 'check'),
    Level0Step(
      kind: 'transfer',
      body: lesson.finalTask,
      templateId: 'T03',
      sounds: [
        for (final id in transfer)
          AudioSequence([SoundEvent(toneNoisePool[id]!.$3, midi: 64)]),
      ],
      options: [for (final id in transfer) toneNoisePool[id]!.$1],
      correctIndexes: {
        for (final (i, id) in transfer.indexed)
          if (toneNoisePool[id]!.$2) i,
      },
      feedbackCorrect: 'Верно! У трёх звуков есть ясная высота.',
      feedbackError: 'У фортепиано, голоса и флейты слышна ясная высота.',
    ),
  ];
}

Level0Step _soundStep(String id, String kind) {
  final (title, singable, sound) = toneNoisePool[id]!;
  return Level0Step(
    kind: kind,
    body: 'Можно ли спеть этот звук?',
    templateId: 'T04',
    audio: AudioSequence([SoundEvent(sound, midi: kind == 'guided' ? 60 : 67)]),
    reveal: title,
    options: _singable,
    correctIndex: singable ? 0 : 1,
    feedbackCorrect: singable
        ? 'Верно! Слышна одна ясная высота.'
        : 'Верно! У шума нет одной ясной высоты.',
    feedbackError: singable
        ? 'У этого звука есть высота, которую можно спеть.'
        : 'Это шум. У него нет одной ясной высоты.',
  );
}

List<Level0Step> _level6(Lesson lesson) {
  final (options, answers) = switch (lesson.id) {
    'L06-01' => (
        const [
          ('Третья ступень на 4 полутона', ['мажор', 'минор'], 0),
          ('Третья ступень на 3 полутона', ['мажор', 'минор'], 1),
          (
            'Минорная третья ступень относительно мажорной',
            ['выше', 'ниже'],
            1
          ),
        ],
        true,
      ),
    'L06-02' => (
        const [
          ('Где полутоны натурального минора', ['2–3 и 5–6', '3–4 и 7–8'], 0),
          ('Ля минор на белых клавишах', ['да', 'нет'], 0),
          (
            'Формула от тоники',
            [
              'тон-полутон-тон-тон-полутон-тон-тон',
              'тон-тон-полутон-тон-тон-тон-полутон'
            ],
            0
          ),
        ],
        true,
      ),
    'L06-03' => (
        const [
          ('От ля до до', ['3', '4'], 0),
          (
            'Повышенная VII вместо натуральной',
            ['другая ступень', 'та же ступень'],
            0
          ),
        ],
        true,
      ),
    'L06-04' => (
        const [
          ('Параллель до мажора', ['ля минор', 'до минор'], 0),
          ('Одноимённая к до мажору', ['ля минор', 'до минор'], 1),
        ],
        true,
      ),
    'L06-05' => (
        const [
          (
            'Что повышено в гармоническом миноре',
            ['только VII', 'VI и VII'],
            0
          ),
        ],
        true,
      ),
    'L06-06' => (
        const [
          ('Мелодический минор вверх', ['VI и VII', 'только VII'], 0),
          (
            'Мелодический минор вниз',
            ['натуральный вид', 'повышенные VI и VII'],
            0
          ),
        ],
        true,
      ),
    'L06-07' => (
        const [
          ('Порядок диезов', ['фа-до-соль', 'соль-до-фа'], 0),
          ('Два диеза', ['ре мажор', 'соль мажор'], 0),
        ],
        true,
      ),
    'L06-08' => (
        const [
          ('Квинта вверх от до', ['соль', 'фа'], 0),
          ('Сколько диезов у соль мажора', ['1', '2'], 0),
        ],
        true,
      ),
    'L06-09' => (
        const [
          ('Один диез при ключе', ['соль мажор', 'фа мажор'], 0),
        ],
        true,
      ),
    'L06-10' => (
        const [
          ('Большая секунда вверх от до', ['ре', 'ми'], 0),
        ],
        true,
      ),
    'L06-11' => (
        const [
          ('Ступень 5 после переноса в другую тональность', ['5', '1'], 0),
        ],
        true,
      ),
    _ => (const <(String, List<String>, int)>[], false),
  };
  if (!answers) return _fromParams(lesson);
  return [
    _explanation(lesson),
    for (var i = 0; i < options.length; i++)
      _choice(
        lesson,
        i == options.length - 1 ? 'transfer' : 'guided',
        i == options.length - 1 ? lesson.finalTask : options[i].$1,
        lesson.interactionTemplate,
        options[i].$2,
        options[i].$3,
      ),
  ];
}

List<Level0Step> _fromParams(Lesson lesson) {
  if (lesson.id == 'L00-06') return _pulse(lesson);
  final options = _optionsFor(lesson);
  return [
    _explanation(lesson),
    for (var i = 0; i < lesson.learningItems; i++)
      _choice(lesson, 'guided', '${lesson.userAction} ${i + 1}',
          lesson.interactionTemplate, options, i % options.length),
    for (var i = 0; i < lesson.checkItems; i++)
      _choice(lesson, 'check', 'Проверка ${i + 1}', lesson.interactionTemplate,
          options, 0),
    _choice(lesson, 'transfer', lesson.finalTask, lesson.interactionTemplate,
        options, 0),
  ];
}

List<Level0Step> _pulse(Lesson lesson) {
  final tempos = _ints(lesson.exerciseParams['tempo_bpm']);
  final tolerance = lesson.exerciseParams['tolerance_ms'] as int;
  final count = lesson.learningItems + lesson.checkItems;
  return [
    _explanation(lesson),
    for (var i = 0; i <= count; i++)
      Level0Step(
        kind: i == count
            ? 'transfer'
            : i < lesson.learningItems
                ? 'guided'
                : 'check',
        body: i == count
            ? lesson.finalTask
            : 'После четырёх щелчков нажимай в такт метроному.',
        templateId: 'T09',
        calibrate:
            lesson.exerciseParams['requires_latency_calibration'] == true,
        pulse: PulseExercise(
          bpm: i == count
              ? lesson.audio['tempo_bpm'] as int
              : tempos[i % tempos.length],
          beats: i == count ? 12 : 4,
          toleranceMs: tolerance,
          silent: i == count,
        ),
      ),
  ];
}

Level0Step _explanation(Lesson lesson) => Level0Step(
      kind: 'explanation',
      body: lesson.plainExplanation,
      templateId: 'text',
    );

Level0Step _choice(
  Lesson lesson,
  String kind,
  String body,
  String templateId,
  List<String> options,
  int correctIndex,
) {
  return Level0Step(
    kind: kind,
    body: body,
    templateId: templateId,
    options: options,
    correctIndex: correctIndex,
    feedbackCorrect: lesson.feedbackCorrect,
    feedbackError: lesson.feedbackFirstError,
  );
}

List<String> _optionsFor(Lesson lesson) {
  return switch (lesson.id) {
    'L00-02' => const ['выше', 'ниже', 'так же'],
    'L00-03' => const ['короче', 'дольше'],
    'L00-05' => const ['вверх', 'вниз', 'на месте', 'с поворотом'],
    'L00-08' => const ['до', 'ре', 'ми'],
    _ => const ['да', 'нет'],
  };
}

/// Слог → буква. Си = B, буква H не используется.
String letterForSyllable(String syllable) {
  const letters = ['C', 'D', 'E', 'F', 'G', 'A', 'B'];
  final index = SolfegeNotes.naturalNames.indexOf(syllable);
  if (index < 0) {
    throw ArgumentError.value(syllable, 'syllable', 'Неизвестное слоговое имя');
  }
  return letters[index];
}

List<String> _strings(Object? raw) =>
    [for (final value in raw as List? ?? const []) value.toString()];

List<int> _ints(Object? raw) =>
    [for (final value in raw as List? ?? const []) (value as num).toInt()];
