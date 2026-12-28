import '../../practice/audio/audio_sequence.dart';
import '../../practice/audio/pulse_exercise.dart';
import '../../scales/utils/solfege_notes.dart';
import 'level0_plan.dart';

Level0Step _ask(String body, List<String> options, int correct,
        {AudioSequence? audio}) =>
    Level0Step(
      kind: 'check',
      templateId: 'T02',
      body: body,
      options: options,
      correctIndex: correct,
      audio: audio,
    );

List<AudioEvent> _clicks(int bpm) => [
      for (var i = 0; i < 4; i++)
        SoundEvent(SoundKind.click, durationMs: (60000 / bpm).round()),
    ];

Level0Step _meter(int beats, int bpm, SoundKind timbre, {bool four = false}) {
  final options = four ? const ['2/4', '3/4', '4/4'] : const ['2/4', '3/4'];
  return _ask(
    'Один звук равен четверти. Какой размер задают сильные доли?',
    options,
    beats - 2,
    audio: AudioSequence([
      for (var i = 0; i < 12; i++)
        SoundEvent(timbre,
            durationMs: (60000 / bpm).round(),
            volume: i % beats == 0
                ? .55
                : beats == 4 && i % beats == 2
                    ? .29
                    : .14),
    ]),
  );
}

Level0Step _pickup(int beats, int lead, SoundKind timbre) => _ask(
      'Размер $beats/4. Начинается ли фрагмент с затакта? '
      'Самый громкий звук отмечает начало такта.',
      const ['с затакта', 'с первой доли'],
      lead > 0 ? 0 : 1,
      audio: AudioSequence([
        for (var i = 0; i < beats * 3; i++)
          SoundEvent(timbre,
              durationMs: (60000 / 88).round(),
              volume: (i - lead) % beats == 0 ? .55 : .13),
      ]),
    );

const _treble = 'Скрипичный ключ';
const _bass = 'Басовый ключ';
const _firstBelow = 'на первой добавочной снизу';
const _firstAbove = 'на первой добавочной сверху';
const _anchors = ['до первой октавы', 'соль первой октавы', 'до второй октавы'];
const _lines = ['первая', 'вторая', 'третья', 'четвёртая', 'пятая'];
const _steps = ['1', '2', '3', '4'];

List<Level0Step> _readNotes(String clef, Map<String, int> positions) => [
      for (final entry in positions.entries)
        _ask('$clef. Какая нота ${entry.key}?', SolfegeNotes.naturalNames,
            entry.value),
    ];

List<Level0Step> notationReviewItems(String lessonId) => switch (lessonId) {
      'L02-01' => [
          for (final bpm in [60, 80, 100, 120])
            Level0Step(
              kind: 'check',
              templateId: 'T09',
              body: 'После четырёх щелчков нажимай в такт метроному.',
              calibrate: true,
              pulse: PulseExercise(bpm: bpm, beats: 4, toleranceMs: 110),
            ),
        ],
      'L02-02' => [
          for (final sound in [SoundKind.piano, SoundKind.guitar])
            for (final size in [2, 3]) _meter(size, 92, sound),
        ],
      'L02-03' => [
          for (final sound in [SoundKind.piano, SoundKind.tableKnock])
            for (final size in [2, 3, 4]) _meter(size, 88, sound, four: true),
        ],
      'L02-04' => [
          for (final (i, beats) in [1, 2, 4].indexed)
            _ask(
                'После четырёх щелчков прозвучит флейта. '
                'Каждый щелчок задаёт четверть. Какую ноту играет флейта?',
                const ['четверть', 'половинную', 'целую'],
                i,
                audio: AudioSequence([
                  ..._clicks(80),
                  SoundEvent(SoundKind.flute, durationMs: 750 * beats),
                ])),
          _ask('Сколько четвертей занимает половинная нота?', _steps, 1),
          _ask('Сколько долей в 4/4 занимает целая нота?', _steps, 3),
          _ask('Сколько долей в 3/4 остаётся после одной половинной?', _steps,
              0),
        ],
      'L02-05' || 'L02-06' => [
          for (var target = 0; target < 4; target++)
            Level0Step(
              kind: 'check',
              templateId: 'T09',
              calibrate: true,
              body:
                  'После четырёх щелчков сыграй такт 4/4. На каждой доле нажми один раз. '
                  '${lessonId == "L02-05" ? "На доле № ${target + 1} сыграй две ровные восьмые." : "На доле № ${target + 1} выдержи паузу."}',
              pulse: PulseExercise(
                  bpm: 80,
                  beats: 4,
                  toleranceMs: 110,
                  tapEighths: [
                    for (var beat = 0; beat < 4; beat++)
                      if (beat != target)
                        beat * 2
                      else if (lessonId == "L02-05") ...[beat * 2, beat * 2 + 1]
                  ]),
            )
        ],
      'L02-07' => [
          _ask('Сколько долей в 3/4 длится половинная с точкой?', _steps, 2),
          _ask('Сколько восьмых длится четверть с точкой?', _steps, 2),
          _ask(
              'Две четверти одной высоты соединены лигой. Сколько раз нажать клавишу?',
              _steps,
              0),
          _ask(
              'Две половинные одной высоты соединены лигой. Сколько четвертей держать ноту?',
              _steps,
              3),
        ],
      'L02-08' => [
          for (final sound in [
            SoundKind.piano,
            SoundKind.guitar,
            SoundKind.electricPiano
          ]) ...[
            _pickup(3, 0, sound),
            _pickup(3, sound == SoundKind.guitar ? 2 : 1, sound),
          ],
        ],
      'L03-01' => [
          _ask('Какая линия расположена ниже остальных?', _lines, 0),
          _ask('На какой линии нота выше, чем на всех остальных?', _lines, 4),
          _ask('Какая линия находится между первым и вторым промежутками?',
              _lines, 1),
          _ask('Сколько промежутков между пятью линиями стана?', _steps, 3),
        ],
      'L03-02' => [
          _ask('Какую линию обводит завиток скрипичного ключа?', _lines, 1),
          _ask('$_treble. Какая нота лежит на второй линии?', _anchors, 1),
          _ask(
              '$_treble. Какую линию ты встретишь первой, двигаясь вниз от опорной соль?',
              _lines,
              0),
          _ask(
              '$_treble. Какую линию ты встретишь первой, двигаясь вверх от опорной соль?',
              _lines,
              2),
          _ask('Чем обозначают положение соль первой октавы на стане?',
              const ['скрипичным ключом', 'тактовой чертой', 'размером'], 0),
          _ask('$_treble. Сколько линий стана выше опорной соль?', _steps, 2),
        ],
      'L03-03' => [
          for (final (i, position) in [
            _firstBelow,
            'на второй линии',
            'в третьем промежутке'
          ].indexed) ...[
            _ask('$_treble. Какая опорная нота находится $position?', _anchors,
                i),
            _ask(
                '$_treble. Где находится ${_anchors[i]}?',
                const [_firstBelow, 'на второй линии', 'в третьем промежутке'],
                i),
          ],
        ],
      'L03-04' => [
          ..._readNotes(_treble, const {
            _firstBelow: 0,
            'сразу под первой линией': 1,
            'на первой линии': 2,
            'в первом промежутке': 3,
            'на второй линии': 4,
          }),
          _ask(
              '$_treble. Где пишется ре первой октавы?',
              const [_firstBelow, 'сразу под первой линией', 'на первой линии'],
              1),
        ],
      'L03-05' => _readNotes(_treble, const {
          'на второй добавочной снизу': 5,
          'сразу под первой добавочной снизу': 6,
          'во втором промежутке': 5,
          'на третьей линии': 6,
          'в третьем промежутке': 0,
          'на четвёртой линии': 1,
          'в четвёртом промежутке': 2,
          'на пятой линии': 3,
          'сразу над пятой линией': 4,
        }),
      'L03-06' => [
          for (final (i, line)
              in ['первой', 'второй', 'четвёртой', 'пятой'].indexed)
            _ask(
                'Одна четверть на $line линии стана. Как направить штиль?',
                const ['вверх справа от головки', 'вниз слева от головки'],
                i < 2 ? 0 : 1),
        ],
      'L03-07' => [
          _ask('Какую линию окружают две точки басового ключа?', _lines, 3),
          _ask(
              '$_bass. Какая нота на четвёртой линии?',
              const [
                'фа малой октавы',
                'соль первой октавы',
                'фа первой октавы'
              ],
              0),
          _ask('$_bass. Сколько линий стана выше опорной фа?', _steps, 0),
          _ask('$_bass. Сколько линий стана ниже опорной фа?', _steps, 2),
          _ask('Какой ключ указывает на фа малой октавы?',
              const ['скрипичный', 'басовый'], 1),
          _ask('Какой ключ ставит соль первой октавы на вторую линию?',
              const ['скрипичный', 'басовый'], 0),
        ],
      'L03-08' => _readNotes(_bass, const {
          'во втором промежутке': 0,
          'на третьей линии': 1,
          'в третьем промежутке': 2,
          'на четвёртой линии': 3,
          'в четвёртом промежутке': 4,
          'на пятой линии': 5,
          'сразу над пятой линией': 6,
          _firstAbove: 0,
        }),
      'L03-09' => [
          for (final (i, clef) in [_treble, _bass].indexed)
            _ask('$clef. Где записать среднее до?',
                const [_firstBelow, _firstAbove], i),
          for (final (i, position) in [_firstBelow, _firstAbove].indexed)
            _ask(
                'Среднее до записано $position. Какой ключ стоит на этом стане?',
                const ['скрипичный', 'басовый'],
                i),
          _ask(
              'В скрипичном ключе нота $_firstBelow, в басовом $_firstAbove. Сколько разных клавиш нужно?',
              const ['одна', 'две'],
              0),
          _ask(
              'В скрипичном ключе нота на второй линии, в басовом на четвёртой. Сколько разных клавиш нужно?',
              const ['одна', 'две'],
              1),
        ],
      'L03-10' => [
          for (final (position, name) in [
            ('на первой линии', 'ми'),
            ('на второй линии', 'соль')
          ])
            for (final (i, length) in ['четверть', 'половинная'].indexed)
              _ask(
                  '$_treble, размер 3/4. Звучит $length $position. '
                  'Какую клавишу нажать и сколько долей держать?',
                  const [
                    'ми · 1 доля',
                    'ми · 2 доли',
                    'соль · 1 доля',
                    'соль · 2 доли'
                  ],
                  (name == 'ми' ? 0 : 2) + i),
        ],
      _ => [],
    };
