import 'dart:math';

import '../../curriculum/models/lesson.dart';
import '../../practice/audio/audio_sequence.dart';
import '../../practice/audio/pulse_exercise.dart';
import '../../practice/trainers/degree_dictation.dart';
import '../../practice/trainers/rhythm_dictation.dart';
import '../../practice/trainers/rhythm_trainer.dart';
import '../../practice/trainers/triad_formulas.dart';
import '../../scales/utils/solfege_notes.dart';
import 'lesson_review.dart';
import 'level0_plan.dart';
import 'review_notation.dart';

/// A lesson shares its skill's bank of examples with practice. The final
/// exercise is a separate task with its own stimulus, controls and rubric.
List<Level0Step> courseExercises(Lesson lesson, {required int seed}) {
  final random = Random(seed);
  final standard = lessonReviewPlan(lesson,
          count: lesson.learningItems + lesson.checkItems,
          seed: seed,
          coldReview: false,
          guidedCount: lesson.learningItems)
      .steps;
  return [...standard, ..._finals(lesson, random)];
}

const _names = SolfegeNotes.naturalNames;

const _white = [60, 62, 64, 65, 67, 69, 71, 72];

Level0Step _pick(
    String question, List<String> labels, int answer, Random random,
    {AudioSequence? audio,
    List<int> staff = const [],
    bool bass = false,
    int? replays}) {
  final order = List.generate(labels.length, (i) => i)..shuffle(random);
  return Level0Step(
      kind: 'transfer',
      templateId: 'T02',
      body: question,
      options: [for (final i in order) labels[i]],
      correctIndex: order.indexOf(answer),
      audio: audio,
      staff: staff,
      bass: bass,
      replays: replays,
      feedbackCorrect: 'Верно! ${labels[answer]}.',
      feedbackError: 'Верный ответ — ${labels[answer]}.');
}

Level0Step _order(String question, List<String> options, List<int> answer,
    {AudioSequence? audio,
    List<int> staff = const [],
    bool bass = false,
    int? pianoStart,
    Duration? limit,
    int? replays}) {
  return Level0Step(
      kind: 'transfer',
      templateId: pianoStart == null ? 'T04' : 'T06',
      body: question,
      options: options,
      sequence: answer,
      correctIndex: answer.first,
      audio: audio,
      staff: staff,
      bass: bass,
      timeLimit: limit,
      pianoStart: pianoStart,
      replays: replays,
      feedbackCorrect: 'Верно!',
      feedbackError: answer.length == 1
          ? 'Верный ответ — ${options[answer.first]}.'
          : 'Правильный порядок — ${answer.map((i) => options[i]).join(" · ")}.');
}

Level0Step _keys(String prompt, List<int> notes,
    {int start = 60,
    int top = 72,
    AudioSequence? audio,
    List<int> staff = const [],
    bool bass = false,
    Duration? limit,
    bool letters = false}) {
  while (!SolfegeNotes.naturalPitchClasses.contains(start % 12)) {
    start--;
  }
  while (!SolfegeNotes.naturalPitchClasses.contains(top % 12)) {
    top++;
  }
  final labels = <String>[];
  for (var midi = start; midi <= top; midi++) {
    final name = SolfegeNotes.fromMidi(midi, useFlats: false);
    final pitch = letters
        ? letterForSyllable(name.split('-').first) +
            (name.contains('-') ? '♯' : '')
        : SolfegeNotes.display(name);
    labels.add('$pitch${midi ~/ 12 - 1}');
  }
  return _order(prompt, labels, [for (final note in notes) note - start],
      pianoStart: start, staff: staff, audio: audio, bass: bass, limit: limit);
}

Level0Step _multi(String prompt, List<String> options, Set<int> valid) =>
    Level0Step(
        kind: 'transfer',
        templateId: 'T03',
        body: prompt,
        options: options,
        correctIndexes: valid,
        feedbackCorrect: 'Верно!',
        feedbackError:
            'Подходят варианты: ${valid.map((i) => options[i]).join(" · ")}.');

List<Level0Step> _finals(Lesson lesson, Random random) {
  final params = lesson.exerciseParams;
  switch (lesson.id) {
    case 'L01-01':
      final notes = [60, 62, 64]..shuffle(random);
      return [
        _keys('Послушайте три ноты и повторите их на клавиатуре.', notes,
            top: 64,
            audio: AudioSequence(
                [for (final n in notes) NoteEvent(n, durationMs: 520)]))
      ];
    case 'L01-02':
      return [
        _order('Соберите звукоряд от ля до следующей ля.', _names,
            [5, 6, 0, 1, 2, 3, 4, 5])
      ];
    case 'L01-03':
      return [
        _keys('Нажмите основной звук аккорда Am.', [69], letters: true, top: 71)
      ];
    case 'L01-04':
      final octave = 3 + random.nextInt(3);
      return [
        _pick(
            'Сначала звучит до первой октавы (C4), затем соль. В какой октаве звучит соль?',
            ['G3', 'G4', 'G5'],
            octave - 3,
            random,
            audio: AudioSequence([
              const NoteEvent(60),
              const RestEvent(250),
              NoteEvent(12 * (octave + 1) + 7)
            ]))
      ];
    case 'L01-05':
      return [
        _keys(
            'Начните с До4 и дойдите до До5 полутонами. Нажмите обе крайние клавиши.',
            List.generate(13, (i) => 60 + i))
      ];
    case 'L01-06':
      return [
        _keys('Нажмите до, затем пройдите вверх тон, тон и полутон.',
            [60, 62, 64, 65]),
        _keys('Нажмите клавишу на тон выше ми.', [66]),
        _keys('Нажмите клавишу на тон выше си.', [73], top: 74)
      ];
    case 'L01-07':
      final pairs = [
        (61, 'ре-бемоль'),
        (63, 'ми-бемоль'),
        (66, 'соль-бемоль'),
        (68, 'ля-бемоль'),
        (70, 'си-бемоль')
      ]..shuffle(random);
      return [
        _keys('Нажмите по очереди: ${pairs.map((e) => e.$2).join(", ")}.',
            [for (final p in pairs) p.$1])
      ];
    case 'L02-01':
    case 'L02-05':
    case 'L02-06':
      final tempo = (params['tempo_bpm'] as List?)?.first as int? ??
          (lesson.audio['tempo_bpm'] as int? ?? 80);
      final pulse = PulseExercise(
          bpm: tempo,
          beats: lesson.id == 'L02-01' ? 16 : 8,
          silentFrom: lesson.id == 'L02-01' ? 4 : null,
          toleranceMs: params['tolerance_ms'] as int,
          tapEighths: switch (lesson.id) {
            'L02-05' => const [0, 2, 3, 4, 6, 8, 10, 11, 12, 14],
            'L02-06' => const [0, 2, 6, 8, 12, 14],
            _ => null
          });
      return [
        Level0Step(
            kind: 'transfer',
            templateId: 'T09',
            calibrate: true,
            pulse: pulse,
            body: switch (lesson.id) {
              'L02-01' =>
                'После отсчёта нажмите 16 раз в такт. Первые четыре доли звучат, дальше продолжайте в тишине.',
              'L02-05' =>
                'После отсчёта простучите два такта 4/4. В каждом такте четверть, две восьмые, четверть, четверть.',
              _ =>
                'После отсчёта сыграйте восемь долей. На 3-й и 6-й выдержите паузу.',
            })
      ];
    case 'L02-02':
    case 'L02-03':
      return lessonReviewPlan(lesson,
              count: 4, seed: random.nextInt(1 << 30), coldReview: false)
          .steps;
    case 'L02-08':
      final pool = notationReviewItems(lesson.id)..shuffle(random);
      final examples = [
        for (final answer in [0, 1])
          ...pool.where((item) => item.correctIndex == answer).take(2)
      ]..shuffle(random);
      return [
        Level0Step(
          kind: 'transfer',
          templateId: 'T03',
          body:
              'Размер 3/4. Отметьте два фрагмента, которые начинаются с затакта. Начало такта отмечено акцентом.',
          sounds: [for (final example in examples) example.audio!],
          options: [
            for (final example in examples)
              example.options[example.correctIndex]
          ],
          correctIndexes: {
            for (final (i, example) in examples.indexed)
              if (example.correctIndex == 0) i
          },
          feedbackCorrect:
              'Верно! Оба фрагмента начинаются до первой сильной доли.',
          feedbackError: 'Слушайте, есть ли звуки до первого акцента.',
        )
      ];
    case 'L02-04':
      return [
        _multi('Какие три записи заполняют такт 4/4?', [
          'Две половинные',
          'Половинная и четверть',
          'Четыре четверти',
          'Одна целая',
          'Три четверти'
        ], {
          0,
          2,
          3
        })
      ];
    case 'L02-07':
      return [
        _multi('Выберите две записи длительностью три четверти.', [
          'Половинная с точкой',
          'Четверть с точкой',
          'Половинная и четверть под лигой',
          'Две четверти под лигой'
        ], {
          0,
          2
        })
      ];
    case 'L03-01':
      final notes = (_white.sublist(1)..shuffle(random)).take(4).toList();
      final order = List.generate(4, (i) => i)
        ..sort((a, b) => notes[a].compareTo(notes[b]));
      return [
        _order(
            'Ноты 1–4 идут слева направо. Выберите номера от самой низкой ноты до самой высокой.',
            ['1', '2', '3', '4'],
            order,
            staff: notes)
      ];
    case 'L03-02':
      return [
        _keys('Сыграйте ноту со стана в правильной октаве.', [67],
            staff: [67], top: 83)
      ];
    case 'L03-03':
      final notes = [60, 67, 72]..shuffle(random);
      return [
        _keys('Сыграйте три опорные ноты по порядку за 15 секунд.', notes,
            staff: notes, limit: const Duration(seconds: 15))
      ];
    case 'L03-04':
    case 'L03-05':
    case 'L03-08':
    case 'L03-09':
      return _reading(lesson, random);
    case 'L03-06':
      return [
        _multi(
            'В такте 4/4 записаны пять четвертей. У первой ноты ниже средней линии штиль вниз, у пятой выше средней линии — вверх. Найдите три ошибки.',
            [
              'Направление первого штиля',
              'Размер не указан',
              'Лишняя четверть',
              'Направление последнего штиля'
            ],
            {
              0,
              2,
              3
            })
      ];
    case 'L03-07':
      return [
        for (final bass in [true, false, true])
          _pick(
              'Какая нота показана?',
              ['Фа малой октавы', 'Соль первой октавы', 'До первой октавы'],
              bass ? 0 : 1,
              random,
              staff: [bass ? 53 : 67],
              bass: bass)
      ];
    case 'L03-10':
      return _readRhythm(lesson, random);
    case 'L04-01':
      return [
        _multi(
            'Между какими ступенями До мажора расстояние в полутон?',
            ['до–ре', 'ре–ми', 'ми–фа', 'фа–соль', 'соль–ля', 'ля–си', 'си–до'],
            {2, 6})
      ];
    case 'L04-02':
      return [
        _keys('Сыграйте такт в указанном порядке: фа♯, си♭, фа♮, си♭.',
            [66, 70, 65, 70])
      ];
    case 'L04-03':
      return [
        for (final pair in [
          ('ре-бемоль', 61),
          ('ми-дубль-бемоль', 62),
          ('фа-дубль-диез', 67)
        ])
          _keys('Найдите клавишу «${pair.$1}».', [pair.$2])
      ];
    case 'L04-04':
      return [
        _pick('После каденции звучит фраза. Закончилась ли она на тонике?',
            ['Да', 'Нет'], 1, random,
            audio: _degrees([4, 2, 0, -1])),
        _keys(
            'Фраза в До мажоре остановилась на си. Завершите её движением вверх к тонике.',
            [72])
      ];
    case 'L04-05':
      final wrong = random.nextInt(3);
      return [
        _pick('В какой из трёх гамм нарушена формула мажора?',
            ['В первой', 'Во второй', 'В третьей'], wrong, random,
            audio: AudioSequence([
              for (int i = 0; i < 3; i++) ...[
                if (i > 0) const RestEvent(800),
                for (final n in _white)
                  NoteEvent(n == 64 && i == wrong ? 63 : n, durationMs: 340),
              ]
            ]))
      ];
    case 'L04-06':
      final notes = [..._white, ..._white.reversed.skip(1)];
      return [
        _keys(
            'Сыграйте До мажор вверх и обратно. Верхнюю тонику нажмите один раз.',
            notes,
            staff: _white)
      ];
    case 'L04-07':
      return [
        _keys('Сыграйте I, IV и V ступени Соль мажора от Соль4.', [67, 72, 74],
            start: 67, top: 79)
      ];
    case 'L04-08':
      return [
        for (final root in [60, 67, 65])
          _triad(root, TriadFormulas.major, 'тоническое', tonic: true)
      ];
    case 'L04-09':
      final steps = [2, 4, 6, 7]..shuffle(random);
      const target = {2: 0, 4: 1, 6: 2, 7: 0};
      return [
        _order('Куда разрешатся ступени ${steps.join(", ")}? Ведите II вниз.',
            ['I', 'III', 'V'], [for (final i in steps) target[i]!])
      ];
    case 'L04-10':
      return [
        _keys('Сыграйте Фа мажор вверх от Фа4, учитывая ключевой знак.',
            [65, 67, 69, 70, 72, 74, 76, 77],
            start: 65, top: 77)
      ];
    case 'L04-11':
      final degrees = [0, 1, 2, random.nextInt(3), random.nextInt(3)]
        ..shuffle(random);
      return [
        _order('После одной каденции определите пять ступеней по порядку.',
            ['I', 'III', 'V'], degrees,
            audio: _degrees([for (final i in degrees) TriadFormulas.major[i]]),
            replays: 0)
      ];
    case 'L05-01':
      return lessonReviewPlan(lesson,
              count: 6, seed: random.nextInt(1 << 30), coldReview: false)
          .steps;
    case 'L05-02':
      return [
        for (final root in [55, 57, 60, 64])
          _keys(
              'От ${_pitch(root)} сыграйте сначала верхнюю чистую квинту, затем нижнюю чистую кварту.',
              [root + 7, root - 5],
              start: root - 5,
              top: root + 7)
      ];
    case 'L05-03':
      return [
        _multi(
            'Выберите все малые секунды вверх.',
            ['ми–фа', 'до–ре', 'си–до', 'ля–си', 'ре–ми♭', 'фа–соль'],
            {0, 2, 4})
      ];
    case 'L05-04':
      return [
        for (final root in [57, 58, 60, 61])
          _keys(
              'От ${_pitch(root)} сыграйте верхние терции: сначала большую, затем малую.',
              [root + 4, root + 3],
              start: 55,
              top: 67)
      ];
    case 'L08-01':
      return [
        for (final root in [60, 62, 65])
          _triad(root, TriadFormulas.major, 'большое')
      ];
    case 'L08-02':
      return [
        _keys(
            'Постройте большое трезвучие от Ми♭4. Сыграйте его по звукам вверх и вниз без повторения вершины.',
            [63, 67, 70, 67, 63])
      ];
    case 'L08-03':
      return [
        for (final root in [57, 60, 62, 66])
          _triad(root, TriadFormulas.minor, 'малое')
      ];
    case 'L08-04':
    case 'L08-07':
      return _hearChords(lesson, random);
    case 'L08-05':
      return [
        for (final root in [59, 64, 66])
          _triad(root, TriadFormulas.diminished, 'уменьшённое')
      ];
    case 'L08-06':
      return [
        for (final root in [60, 65, 56, 64])
          _triad(root, TriadFormulas.augmented, 'увеличенное')
      ];
    case 'L10-05':
      final fragments = [
        [0],
        [0],
        [1, 1],
        [2]
      ]..shuffle(random);
      final order = fragments.expand((f) => f).toList();
      const choices = ['четверть', 'восьмая', 'четвертная пауза', 'половинная'];
      return [
        _order(
            'После отсчёта запишите такт 4/4 по длительностям. Всего три прослушивания.',
            choices,
            order,
            replays: 2,
            audio: AudioSequence([
              ...metronomeClicks(bpm: 80).events,
              for (final i in order)
                if (i == 2)
                  const RestEvent(750)
                else
                  NoteEvent(64,
                      durationMs:
                          (750 * RhythmDictation.beats[choices[i]]!).round()),
            ]))
      ];
    default:
      throw StateError('Нет итогового упражнения для ${lesson.id}');
  }
}

String _pitch(int midi) =>
    '${SolfegeNotes.display(SolfegeNotes.fromMidi(midi, useFlats: false))}${midi ~/ 12 - 1}';

Level0Step _triad(int root, List<int> steps, String kind,
    {bool tonic = false}) {
  final low = root - root % 12;
  final name = _pitch(root);
  return _keys(
      tonic
          ? 'Сыграйте $kind трезвучие в мажоре от $name вверх.'
          : 'Сыграйте $kind трезвучие от $name вверх.',
      [for (final i in steps) root + i],
      start: low,
      top: low + (root % 12 + steps.last > 12 ? 19 : 12));
}

AudioSequence _degrees(List<int> steps) => AudioSequence([
      ...DegreeDictation.prompt(tonicMidi: 60, noteMidi: 60).events.take(5),
      for (final step in steps) NoteEvent(60 + step, durationMs: 620),
    ]);

List<Level0Step> _hearChords(Lesson lesson, Random random) {
  final all = lesson.id == 'L08-07';
  final labels = [
    'большое',
    'малое',
    if (all) ...['уменьшённое', 'увеличенное']
  ];
  const types = [
    TriadFormulas.major,
    TriadFormulas.minor,
    TriadFormulas.diminished,
    TriadFormulas.augmented
  ];
  final count =
      all ? lesson.learningItems : lesson.exerciseParams['aural_items'] as int;
  final order = List.generate(count, (i) => i % labels.length)..shuffle(random);
  return [
    for (final (i, kind) in order.indexed)
      _pick('Трезвучие ${i + 1} из $count. Какой вид вы слышите?', labels, kind,
          random,
          replays: 0,
          audio: AudioSequence([
            ChordEvent([
              for (final n in types[kind]) [48, 55, 52, 60, 57, 62][i % 6] + n
            ], durationMs: 1250, sustained: all && i.isOdd)
          ]))
  ];
}

List<Level0Step> _reading(Lesson lesson, Random random) {
  final mixed = lesson.id == 'L03-09';
  final bass = lesson.id == 'L03-08';
  final speed = lesson.id == 'L03-05';
  if (mixed) {
    return [for (int i = 0; i < 10; i++) _staffQuestion(random, i.isEven)];
  }
  final candidates = bass
      ? [48, 50, 52, 53, 55, 57, 59, 60]
      : speed
          ? [57, 59, ..._white, 74, 76, 77, 79]
          : _white.take(5).toList();
  final count = speed ? 12 : 8;
  final notes = <int>[];
  while (notes.length < count) {
    notes.addAll([...candidates]..shuffle(random));
  }
  final line = notes.take(count).toList();
  return [
    if (!bass && !speed)
      _keys('Сыграйте все восемь нот по записи.', line, staff: line, top: 67)
    else
      _order(
          speed
              ? 'Назовите 12 нот за 40 секунд.'
              : 'Назовите восемь нот по порядку.',
          _names,
          [
            for (final n in line)
              _names.indexOf(SolfegeNotes.fromMidi(n, useFlats: false))
          ],
          staff: line,
          bass: bass,
          limit: speed ? const Duration(seconds: 40) : null)
  ];
}

Level0Step _staffQuestion(Random random, bool bass) {
  final note = _white[random.nextInt(8)] - (bass ? 12 : 0);
  return _pick('Назовите ноту на стане.', _names,
      _names.indexOf(SolfegeNotes.fromMidi(note, useFlats: false)), random,
      staff: [note], bass: bass);
}

List<Level0Step> _readRhythm(Lesson lesson, Random random) {
  final tempo = (lesson.exerciseParams['tempo_bpm'] as List).first as int;
  return [
    for (var i = 0; i < 8; i++) ...[
      _staffQuestion(random, false),
      Level0Step(
          kind: 'transfer',
          templateId: 'T09',
          calibrate: true,
          body:
              'После отсчёта сыграйте такт 3/4. Две восьмые, четверть и четверть.',
          pulse: PulseExercise(
              bpm: tempo,
              beats: 3,
              toleranceMs: lesson.exerciseParams['tolerance_ms'] as int,
              tapEighths: const [0, 1, 2, 4])),
    ]
  ];
}
