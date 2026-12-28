import '../../practice/audio/audio_sequence.dart';
import '../../practice/trainers/interval_ear.dart';
import '../../practice/trainers/rhythm_dictation.dart';
import '../../practice/trainers/rhythm_trainer.dart';
import '../../practice/trainers/triad_formulas.dart';
import 'level0_plan.dart';

Level0Step _ask(String prompt, List<String> options, String answer,
    {AudioSequence? audio}) {
  assert(options.contains(answer));
  return Level0Step(
    kind: 'check',
    templateId: 'T02',
    body: prompt,
    options: options,
    correctIndex: options.indexOf(answer),
    audio: audio,
    feedbackCorrect: 'Верно!',
    feedbackError: 'Правильный ответ — $answer.',
  );
}

/// Слуховые вопросы содержат сам стимул. Варианты и порядок выбирает план.
List<Level0Step> harmonyReviewItems(String lessonId) {
  const distance = ['тон', 'полутон'];
  const signs = ['диез', 'бемоль', 'бекар'];
  const degreeNames = ['тоника', 'субдоминанта', 'доминанта'];
  const resolutions = ['I', 'III', 'V'];
  const seconds = ['м2', 'б2'];
  const pure = ['ч4', 'ч5'];
  const thirds = ['м3', 'б3'];
  const tones = ['основной тон', 'терцовый тон', 'квинтовый тон'];
  return switch (lessonId) {
    'L04-01' => [
        _ask('Какое расстояние от ми до соседней фа?', distance, 'полутон'),
        _ask('На сколько выше до находится соседняя ре?', distance, 'тон'),
        _ask('Сколько полутонов от си вверх до до?', ['1', '2', '3'], '1'),
        _ask('Как называется полутон фа — фа-диез?',
            ['диатонический', 'хроматический'], 'хроматический'),
      ],
    'L04-02' => [
        _ask('Какой знак поднимет соль на полутон?', signs, 'диез'),
        _ask('Какой знак понизит ми на полутон?', signs, 'бемоль'),
        _ask(
            'Как вернуть фа-диез к обычной фа в том же такте?', signs, 'бекар'),
        _ask(
            'В До мажоре записаны до-диез и ещё одна до в той же октаве и такте. Как звучит вторая без нового знака?',
            ['до', 'до-диез', 'до-бемоль'],
            'до-диез'),
      ],
    'L04-03' => [
        _ask('Какая клавиша совпадает с фа-диезом?',
            ['ми-бемоль', 'соль-бемоль', 'соль'], 'соль-бемоль'),
        _ask('Как иначе записать звук ре-бемоль?',
            ['до-диез', 'ре-диез', 'ми-бемоль'], 'до-диез'),
        _ask('Какой белой клавише соответствует до-дубль-диез?',
            ['до', 'ре', 'ми'], 'ре'),
        _ask('Какой белой клавише соответствует ля-дубль-бемоль?',
            ['соль', 'ля', 'си'], 'соль'),
      ],
    'L04-04' => [
        _ending(60, [67, 65, 64, 62, 60]),
        _ending(60, [67, 65, 64, 62]),
        _ending(65, [69, 67, 65, 64, 65]),
        _ending(65, [69, 67, 65, 64]),
        _ending(67, [62, 64, 66, 67]),
        _ending(67, [67, 69, 71, 72]),
      ],
    'L04-05' => [
        _ask('Каким шагом начинается мажорная гамма?', distance, 'тон'),
        _ask('Какой шаг между III и IV в мажоре?', distance, 'полутон'),
        _ask('Где второй полутон восходящей мажорной гаммы?',
            ['V–VI', 'VI–VII', 'VII–VIII'], 'VII–VIII'),
        _ask('Сколько целых тонов среди семи шагов мажорной гаммы?',
            ['2', '5', '7'], '5'),
      ],
    'L04-06' => [
        _ask('Какие знаки при ключе в До мажоре?',
            ['нет знаков', 'фа-диез', 'си-бемоль'], 'нет знаков'),
        _ask('Какой нотой заканчивается нижний тетрахорд До мажора?',
            ['ми', 'фа', 'соль'], 'фа'),
        _ask('С какой ноты начинается верхний тетрахорд До мажора?',
            ['фа', 'соль', 'ля'], 'соль'),
        _ask('Каков шаг между двумя тетрахордами До мажора?', distance, 'тон'),
      ],
    'L04-07' => [
        _ask('Как называется I ступень?', degreeNames, 'тоника'),
        _ask('Как называется IV ступень?', degreeNames, 'субдоминанта'),
        _ask('Как называется V ступень?', degreeNames, 'доминанта'),
        _ask('Какой номер у ноты си в Соль мажоре?', ['II', 'III', 'VII'],
            'III'),
      ],
    'L04-08' => [
        _ask('Какие ступени образуют тоническое трезвучие?',
            ['I, II, III', 'I, III, V', 'III, V, VII'], 'I, III, V'),
        _ask('Выбери устойчивую ступень До мажора.', ['ре', 'фа', 'соль'],
            'соль'),
        _ask(
            'Какого звука не хватает в тоническом трезвучии Соль мажора — соль, …, ре?',
            ['ля', 'си', 'до'],
            'си'),
        _ask('Какая из нот неустойчива в Фа мажоре?', ['фа', 'соль', 'ля'],
            'соль'),
      ],
    'L04-09' => [
        _ask(
            'В какую устойчивую ступень разрешится II при движении на шаг вниз?',
            resolutions,
            'I'),
        _ask('К какой устойчивой ступени ведёт шаг вниз от IV?', resolutions,
            'III'),
        _ask('К какой устойчивой ступени ведёт шаг вниз от VI?', resolutions,
            'V'),
        _ask('В какой звук разрешится фа-диез вверх на полутон в Соль мажоре?',
            ['ми', 'фа', 'соль'], 'соль'),
      ],
    'L04-10' => [
        _ask('Какой ключевой знак нужен Соль мажору?',
            ['фа-диез', 'си-бемоль', 'до-диез'], 'фа-диез'),
        _ask('Какой ключевой знак нужен Фа мажору?',
            ['ми-бемоль', 'си-бемоль', 'фа-диез'], 'си-бемоль'),
        _ask('В каком мажоре VII ступень — фа-диез?', ['До', 'Фа', 'Соль'],
            'Соль'),
        _ask('В каком мажоре IV ступень — си-бемоль?', ['До', 'Фа', 'Соль'],
            'Фа'),
      ],
    'L04-11' => [
        for (final (note, chordMs) in const [
          (60, 700),
          (64, 700),
          (67, 700),
          (72, 550),
          (64, 550),
          (67, 550)
        ])
          _ask('Какая ступень прозвучала после каденции?', ['I', 'III', 'V'],
              const {0: 'I', 4: 'III', 7: 'V'}[note % 12]!,
              audio: _cadence(60, [note], chordMs: chordMs)),
      ],
    'L05-01' => [
        for (final (pair, number) in const [
          ('до — ре', '2'),
          ('ре — фа-диез', '3'),
          ('ми — ля', '4'),
          ('фа — до следующей октавы', '5'),
          ('до — ля-бемоль', '6'),
          ('до — си', '7')
        ])
          _ask(
              'Сколько ступеней охватывает восходящий интервал $pair, включая обе ноты?',
              ['2', '3', '4', '5', '6', '7'],
              number),
      ],
    'L05-02' => [
        _interval(60, 65, pure),
        _interval(60, 67, pure),
        _interval(67, 62, pure),
        _interval(67, 60, pure),
      ],
    'L05-03' => [
        _ask('Какую секунду образуют ми и соседняя фа?', seconds, 'м2'),
        _ask('Какая секунда от си до ближайшей до вверх?', seconds, 'м2'),
        _ask('Какая секунда от ре до ми вверх?', seconds, 'б2'),
        _ask('Какая секунда от соль до фа вниз?', seconds, 'б2'),
      ],
    'L05-04' => [
        for (final root in [58, 60, 62])
          for (final steps in [3, 4]) _interval(root, root + steps, thirds),
      ],
    'L08-01' => [
        _ask('Какой тон занимает ре в трезвучии ре — фа — ля?', tones,
            'основной тон'),
        _ask('Какой тон занимает ми в трезвучии до — ми — соль?', tones,
            'терцовый тон'),
        _ask('Какой тон занимает до в трезвучии фа — ля — до?', tones,
            'квинтовый тон'),
        _ask('Какие терции идут снизу вверх в трезвучии ля — до — ми?',
            ['б3 и м3', 'м3 и б3', 'б3 и б3'], 'м3 и б3'),
      ],
    'L08-02' => [
        ..._triadPairs([60, 63], ['major', 'minor']),
        _ask('Добавь терцию в большое трезвучие от ре. Ре — … — ля.',
            ['фа', 'фа-диез', 'соль'], 'фа-диез'),
        _ask('Выбери формулу большого трезвучия в полутонах.',
            ['0–3–7', '0–4–7', '0–4–8'], '0–4–7'),
      ],
    'L08-03' => [
        ..._triadPairs([54, 57], ['major', 'minor']),
        _ask('Добавь терцию в малое трезвучие от до. До — … — соль.',
            ['ми', 'ми-бемоль', 'фа'], 'ми-бемоль'),
        _ask('Выбери формулу малого трезвучия в полутонах.',
            ['0–3–6', '0–4–7', '0–3–7'], '0–3–7'),
      ],
    'L08-04' => _triadPairs([55, 60, 62], ['major', 'minor']),
    'L08-05' => _triadPairs([59, 62], ['dim', 'minor']),
    'L08-06' => _triadPairs([60, 64], ['major', 'aug']),
    'L08-07' => _triadPairs([57, 60], ['major', 'minor', 'dim', 'aug']),
    'L10-05' => [
        ..._rhythms(3, ['qeeq', 'eeqq', 'qh', 'hq']),
        ..._rhythms(4, ['qeepq', 'qpeeq', 'hqq', 'qqh']),
      ],
    _ => const [],
  };
}

AudioSequence _cadence(int tonic, List<int> phrase, {int chordMs = 700}) =>
    AudioSequence([
      for (final chord in const [
        TonalPrompt.cadenceI,
        TonalPrompt.cadenceIV,
        TonalPrompt.cadenceV,
        TonalPrompt.cadenceI,
      ])
        ChordEvent([for (final midi in chord) midi + tonic - 60],
            durationMs: chordMs),
      const RestEvent(500),
      for (final (i, note) in phrase.indexed)
        NoteEvent(note, durationMs: i == phrase.length - 1 ? 1200 : 500),
    ]);

Level0Step _ending(int tonic, List<int> phrase) => _ask(
    'Послушай каденцию и фразу. На каком звуке завершилась фраза?',
    ['на тонике', 'на другой ступени'],
    (phrase.last - tonic) % 12 == 0 ? 'на тонике' : 'на другой ступени',
    audio: _cadence(tonic, phrase));

Level0Step _interval(int first, int last, List<String> options) => _ask(
    'Какой интервал прозвучал?',
    options,
    IntervalEar.labelFor((last - first).abs())!,
    audio: AudioSequence(
        [NoteEvent(first), const RestEvent(150), NoteEvent(last)]));

List<Level0Step> _triadPairs(List<int> roots, List<String> types) {
  const labels = {
    'major': 'большое',
    'minor': 'малое',
    'dim': 'уменьшённое',
    'aug': 'увеличенное',
  };
  return [
    for (final root in roots)
      for (final type in types)
        _ask('Какое трезвучие звучит?', [for (final id in types) labels[id]!],
            labels[type]!,
            audio: AudioSequence([
              ChordEvent(
                  [for (final step in TriadFormulas.byName[type]!) root + step],
                  durationMs: 1500),
            ])),
  ];
}

List<Level0Step> _rhythms(int beats, List<String> bars) {
  const bpm = 76;
  const symbols = {
    'q': 'четверть',
    'e': 'восьмая',
    'h': 'половинная',
    'p': 'четвертная пауза'
  };
  final patterns = [
    for (final bar in bars)
      [for (final token in bar.split('')) symbols[token]!],
  ];
  assert(
      patterns.every((bar) => RhythmDictation.barFits(bar, beatsInBar: beats)));
  final labels = [for (final bar in patterns) bar.join(' · ')];
  return [
    for (final (index, bar) in patterns.indexed)
      _ask(
          'После отсчёта прозвучит такт $beats/4. Какая запись ему соответствует?',
          labels,
          labels[index],
          audio: AudioSequence([
            ...metronomeClicks(bpm: bpm, beats: beats).events,
            for (final token in bar)
              if (token == 'четвертная пауза')
                RestEvent((60000 / bpm).round())
              else
                NoteEvent(64,
                    durationMs:
                        (60000 / bpm * RhythmDictation.beats[token]!).round()),
          ])),
  ];
}
