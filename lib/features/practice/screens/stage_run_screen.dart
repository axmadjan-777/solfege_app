import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/wave_field.dart';
import '../../curriculum/data/curriculum_catalog.dart';
import '../../scales/utils/solfege_notes.dart';
import '../widgets/practice_controls.dart';
import '../widgets/practice_visuals.dart';
import '../../curriculum/models/practice_set.dart';
import '../audio/audio_sequence.dart';
import '../audio/practice_audio_player.dart';
import '../progress/clock.dart';
import '../progress/attempt.dart';
import '../progress/progress_store.dart';
import '../progress/stage_progress.dart';
import '../trainers/degree_dictation.dart';
import '../trainers/interval_ear.dart';
import '../trainers/mix_exercises.dart';
import '../trainers/stage_catalog.dart';
import '../widgets/sound_replay_button.dart';

/// Сессия одной стадии: число заданий, порог и скрытие нот берутся из каталога.
class StageRunScreen extends StatefulWidget {
  const StageRunScreen({
    super.key,
    required this.set,
    required this.stage,
    required this.player,
    required this.catalog,
    required this.clock,
    required this.seed,
    this.progress,
    this.reviewCompetencyId,
    this.mixExercise,
    this.onMixAnswer,
  })  : assert((mixExercise == null) == (onMixAnswer == null)),
        assert(mixExercise == null || reviewCompetencyId == null);
  final MixExercise? mixExercise;
  final ValueChanged<bool>? onMixAnswer;

  final PracticeSet set;
  final int stage;
  final PracticeAudioPlayer player;
  final CurriculumCatalog catalog;
  final ProgressStore? progress;
  final Clock clock;
  final int seed;
  final String? reviewCompetencyId;

  @override
  State<StageRunScreen> createState() => _StageRunScreenState();
}

class _StageRunScreenState extends State<StageRunScreen> {
  late StageSessionPlan _plan;
  late int _seed;
  late DateTime _started;
  late String _sessionId;
  String? _blockedReason;
  var _index = 0;
  var _correct = 0;
  var _wrongs = 0;
  int get _budget =>
      widget.set.stages
          .firstWhere((s) => s.stage == widget.stage)
          .params['replays'] as int? ??
      SoundReplayButton.freeReplays;
  late int _replays;
  int _playback = 0;
  bool _soundError = false;
  bool _startedPulse = false;
  Timer? _deadline;
  var _finished = false;
  bool? _correctAnswer;
  String? _detail;
  int? _wrongBar;
  final _picks = <String>[];
  final _taps = <int>[];
  final _responseMs = <int>[];
  final _answers = <String>[];
  final _outcomes = <bool>[];

  StageTask get _task => widget.mixExercise?.task ?? _plan.tasks[_index];

  @override
  void initState() {
    super.initState();
    _seed = widget.seed;
    _replays = _budget;
    _started = widget.clock.now();
    _sessionId =
        '${widget.set.id}/${widget.stage}/${_started.microsecondsSinceEpoch}/$_seed';
    _createPlan();
    if (_blockedReason == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _beginQuestion());
    }
  }

  bool get _speed => widget.set.id == 'PR-08' && widget.stage == 3;
  bool _ready = false;

  void _beginQuestion() {
    if (!mounted) return;
    _started = widget.clock.now();
    _ready = true;
    _play();
  }

  void _createPlan() {
    _blockedReason = stageUnavailableReason(widget.set.id, widget.stage);
    if (_blockedReason != null) return;
    if (widget.mixExercise case final exercise?) {
      _plan = exercise.plan;
      return;
    }
    final reviewId = widget.reviewCompetencyId;
    if (reviewId != null) {
      final store = widget.progress;
      if (store == null) {
        _blockedReason = 'Для проверки нужен сохранённый прогресс';
        return;
      }
      _blockedReason = stageReviewBlockReason(
        catalog: widget.catalog,
        set: widget.set,
        stage: widget.stage,
        competencyId: reviewId,
        store: store,
        now: widget.clock.now(),
      );
      if (_blockedReason != null) return;
      _plan = buildStageReviewSession(
        catalog: widget.catalog,
        set: widget.set,
        stage: widget.stage,
        competencyId: reviewId,
        seed: _seed,
      );
    } else {
      _plan =
          buildStageSession(set: widget.set, stage: widget.stage, seed: _seed);
    }
  }

  @override
  void dispose() {
    _playback++;
    _deadline?.cancel();
    unawaited(widget.player.stop());
    super.dispose();
  }

  Future<void> _play({bool replay = false}) async {
    if (!mounted || _blockedReason != null || _finished) return;
    final id = ++_playback;
    _deadline?.cancel();
    final audio = _task.audio;
    if (audio == null) return;
    final pulse = _task.pulse;
    _taps.clear();
    _startedPulse = false;
    try {
      await widget.player.play(audio, onStarted: () {
        if (!mounted || id != _playback || pulse == null) return;
        _started = widget.clock.now();
        _startedPulse = true;
        _deadline = Timer(Duration(milliseconds: pulse.endMs), _finishPulse);
      });
    } catch (_) {
      if (!mounted || id != _playback || _correctAnswer != null) return;
      _deadline?.cancel();
      setState(() {
        _startedPulse = false;
        _soundError = true;
        if (replay) _replays++;
      });
    }
  }

  void _replay() {
    if (_replays <= 0 || _correctAnswer != null) return;
    setState(() => _replays -= 1);
    _play(replay: true);
  }

  void _grade(String value, {String? feedback}) {
    if (!_ready || _correctAnswer != null || _finished || _soundError) return;
    _deadline?.cancel();
    _playback++;
    final elapsed = widget.clock.now().difference(_started).inMilliseconds;
    final responseMs = elapsed < 0 ? 0 : elapsed;
    _responseMs.add(responseMs);
    final ok = value == _task.answer;
    _answers.add(_task.input == StageInput.tap ? feedback ?? value : value);
    _outcomes.add(ok);
    WavePulse.hit(success: ok);
    if (ok) _correct += 1;
    final store = widget.progress;
    if (store != null) {
      recordStageAnswer(
        store: store,
        catalog: widget.catalog,
        set: widget.set,
        stage: widget.stage,
        task: _task,
        correct: ok,
        sessionId: _sessionId,
        reviewCompetencyId: widget.reviewCompetencyId,
        now: widget.clock.now(),
        responseMs: responseMs,
        replays: _budget - _replays,
      );
    }
    if (!ok) {
      _wrongs += 1;
      if (_wrongs >= 2) _compare(_task, value);
    }
    setState(() {
      _correctAnswer = ok;
      _detail = feedback ?? (ok ? null : 'Правильный ответ — ${_task.answer}.');
      _wrongBar =
          ok || !_task.namesBars ? null : wrongBarOf(value, _task.answer);
    });
    widget.onMixAnswer?.call(ok);
  }

  void _compare(StageTask task, String chosen) {
    final correctSteps = IntervalEar.semitones[task.answer];
    final chosenSteps = IntervalEar.semitones[chosen];
    final bass = task.bassMidi;
    if (correctSteps != null && chosenSteps != null && bass != null) {
      widget.player.play(
        intervalComparison(
          bassMidi: bass,
          correctSemitones: correctSteps,
          chosenSemitones: chosenSteps,
        ),
      );
      return;
    }
    final correctDegree = int.tryParse(task.answer);
    final chosenDegree = int.tryParse(chosen);
    if (correctDegree == null ||
        chosenDegree == null ||
        correctDegree < 1 ||
        correctDegree > 7 ||
        chosenDegree < 1 ||
        chosenDegree > 7 ||
        task.soundedMidi.isEmpty ||
        !DegreeDictation.needsComparison(correctDegree, chosenDegree)) {
      return;
    }
    final shift = DegreeDictation.semitones[chosenDegree - 1] -
        DegreeDictation.semitones[correctDegree - 1];
    widget.player.play(
      TonalPrompt.comparative(
        correctMidi: task.soundedMidi.last,
        chosenMidi: task.soundedMidi.last + shift,
      ),
    );
  }

  void _tile(String tile) {
    if (_correctAnswer != null) return;
    WavePulse.hit();
    _picks.add(tile);
    if (_picks.length >= _task.sequenceLength) {
      _grade(_picks.join(' '));
      return;
    }
    setState(() {});
  }

  void _tapBeat() {
    if (!_startedPulse || _correctAnswer != null) return;
    final pulse = _task.pulse!;
    final elapsed = widget.clock.now().difference(_started).inMilliseconds;
    if (elapsed < pulse.beatMs(0) - _task.gapMs ~/ 2) return;
    _taps.add(elapsed);
    WavePulse.hit();
    if (_taps.length == pulse.beats) {
      _finishPulse();
    } else {
      setState(() {});
    }
  }

  void _finishPulse() {
    if (!_startedPulse || !mounted || _correctAnswer != null) return;
    _startedPulse = false;
    final score = _task.pulse!.score(_taps);
    _grade(score.correct ? _task.answer : 'мимо', feedback: score.feedback);
  }

  void _advance() {
    if (_correctAnswer == null || _finished) return;
    if (_index + 1 >= _plan.tasks.length) {
      final passed = _plan.passed(_correct, responseMs: _responseMs);
      if (widget.reviewCompetencyId == null) {
        widget.progress?.finishStage(
            widget.set.id,
            widget.stage,
            StageReport(
              passed: passed,
              answers: _answers,
              correct: _outcomes,
              responseMs: _responseMs,
            ));
      }
      setState(() => _finished = true);
      return;
    }
    setState(() {
      _index += 1;
      _correctAnswer = null;
      _detail = null;
      _wrongBar = null;
      _picks.clear();
      _taps.clear();
      _replays = _budget;
      _started = widget.clock.now();
    });
    _ready = false;
    WidgetsBinding.instance.addPostFrameCallback((_) => _beginQuestion());
  }

  void _retry() {
    setState(() {
      _seed += 1;
      _createPlan();
      _sessionId =
          '${widget.set.id}/${widget.stage}/${widget.clock.now().microsecondsSinceEpoch}/$_seed';
      _index = 0;
      _correct = 0;
      _wrongs = 0;
      _responseMs.clear();
      _answers.clear();
      _outcomes.clear();
      _finished = false;
      _correctAnswer = null;
      _detail = null;
      _wrongBar = null;
      _picks.clear();
      _taps.clear();
      _replays = _budget;
      _started = widget.clock.now();
    });
    _ready = false;
    WidgetsBinding.instance.addPostFrameCallback((_) => _beginQuestion());
  }

  @override
  Widget build(BuildContext context) {
    final blocked = _blockedReason;
    if (blocked != null) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.set.title)),
        body: SafeArea(
            child: ListView(
                padding: const EdgeInsets.all(24), children: [Text(blocked)])),
      );
    }
    final theme = Theme.of(context).textTheme;
    final n = _plan.tasks.length;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_finished ? 'Итог тренировки' : _plan.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.titleMedium),
        actions: [
          if (!_finished && widget.mixExercise == null)
            Padding(
              padding: const EdgeInsets.only(left: 10, right: 18),
              child: Text('${_index + 1} / $n',
                  semanticsLabel: 'Задание ${_index + 1} из $n',
                  style: theme.labelLarge),
            ),
        ],
      ),
      body: SafeArea(
          top: false,
          child: ListView(
            key: ValueKey((_seed, _index, _finished, _correctAnswer)),
            padding: const EdgeInsets.symmetric(vertical: 16),
            children: [
              if (!_finished && widget.mixExercise == null)
                Padding(
                    padding: practiceInset,
                    child: LinearProgressIndicator(
                      value: (_index + 1) / n,
                      borderRadius: BorderRadius.circular(9),
                      minHeight: 5,
                      backgroundColor: AppColors.border,
                    )),
              if (_finished)
                _summary()
              else if (_correctAnswer != null)
                _feedback(_correctAnswer!)
              else
                _taskBody(),
            ],
          )),
    );
  }

  Widget _summary() {
    final passed = _plan.passed(_correct, responseMs: _responseMs);
    final reviewId = widget.reviewCompetencyId;
    final reviewPassed = reviewId != null &&
        widget.progress?.snapshot(reviewId).status == CompetencyStatus.mastered;
    return Column(
      children: [
        PracticeScore(
            correct: _correct,
            total: _plan.tasks.length,
            passed: reviewId == null ? passed : reviewPassed),
        Padding(
          padding: practiceInset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                reviewId == null
                    ? (passed ? 'Этап пройден' : 'Пока не сдано')
                    : (reviewPassed
                        ? 'Навык освоен'
                        : 'Нужно повторить тренировку'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 10),
              Text(_plan.title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: 30),
              if (_plan.passMetric == 'median_response_ms') ...[
                if (_responseMs.any((sample) => sample < 0))
                  const Text(
                      'Системные часы изменились. Повторите скоростной раунд.')
                else
                  Text(
                      'Медиана ответа: ${medianResponseMs(_responseMs)?.round() ?? 0} мс; '
                      'нужно не более ${_plan.responseThresholdMs} мс'),
              ],
              if (reviewId == null)
                Text(
                  'Для сдачи нужно не менее ${(_plan.minAccuracy * _plan.tasks.length).ceil()} верных ответов',
                  textAlign: TextAlign.center,
                ),
              const SizedBox(height: 24),
              if (!passed && reviewId == null) ...[
                OutlinedButton(onPressed: _retry, child: const Text('Ещё раз')),
                const SizedBox(height: 12),
              ],
              FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('К этапам')),
            ],
          ),
        ),
      ],
    );
  }

  void _keySound(int midi) {
    widget.player.play(AudioSequence([NoteEvent(midi, durationMs: 420)]));
  }

  Widget _feedback(bool correct) {
    final task = _task;
    final pitches = task.soundedMidi;
    final interval = widget.set.id == 'PR-03' && pitches.length == 2;
    final steps = interval ? IntervalEar.semitones[task.answer] : null;
    final start = interval ? pitches.first : 60;
    final title = correct ? 'Верно' : 'Пока не то';
    return Column(
      children: [
        PracticeEmblem(
          correct ? Icons.check_rounded : Icons.refresh_rounded,
          success: correct,
          height: 192,
        ),
        Padding(
            padding: practiceInset,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: correct
                              ? AppColors.success
                              : AppColors.textPrimary,
                        )),
                const SizedBox(height: 12),
                if (steps != null) ...[
                  Text(
                      '${pitches.map((m) => SolfegeNotes.fromMidi(m, useFlats: false)).join(' — ')} · ${task.answer} · $steps ${steps == 1 ? 'полутон' : steps < 5 ? 'полутона' : 'полутонов'}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge),
                  const SizedBox(height: 24),
                  PracticePiano(
                    start: SolfegeNotes.naturalPitchClasses.contains(start % 12)
                        ? start
                        : start - 1,
                    highest:
                        SolfegeNotes.naturalPitchClasses.contains(start % 12)
                            ? start + 12
                            : start + 13,
                    selected: pitches,
                    color: correct ? AppColors.success : AppColors.primary,
                    onKey: _keySound,
                  ),
                  const SizedBox(height: 16),
                ],
                if (_picks.isNotEmpty)
                  Text('Выбрано: ${_picks.join(' ')}',
                      textAlign: TextAlign.center),
                if (_detail != null && _detail != title)
                  Text(_detail!, textAlign: TextAlign.center),
                if (_wrongBar != null)
                  Text('Неверный такт $_wrongBar', textAlign: TextAlign.center),
                if (widget.mixExercise == null) ...[
                  const SizedBox(height: 40),
                  FilledButton(
                    onPressed: _advance,
                    child: Text(
                        _index + 1 == _plan.tasks.length ? 'Итог' : 'Дальше'),
                  )
                ],
              ],
            )),
      ],
    );
  }

  Widget _taskBody() {
    if (_soundError) {
      return Padding(
        padding: practiceInset,
        child: Column(children: [
          const Text('Звук не запустился. Повтор не списан.'),
          FilledButton(
              onPressed: () {
                setState(() => _soundError = false);
                _play();
              },
              child: const Text('Запустить звук')),
        ]),
      );
    }
    final task = _task;
    final height = MediaQuery.sizeOf(context).height;
    final compact = height < 700;
    final short = height < 470;
    final tapping = task.input == StageInput.tap;
    final reading = widget.set.id == 'PR-08' &&
        task.showNotation &&
        task.soundedMidi.length == 1;
    final interval = widget.set.id == 'PR-03' && task.soundedMidi.length == 2;
    final hint = switch (widget.set.id) {
      'PR-03' => interval
          ? 'Послушайте две ноты по очереди'
          : 'Сравните две пары звуков',
      'PR-06' => 'Ноты прозвучат одновременно',
      'PR-07' when task.input == StageInput.sequence =>
        'Нажмите три клавиши по очереди',
      'PR-09' when tapping => task.pulse!.silent
          ? 'После четырёх щелчков продолжите в тишине. Нажмите четыре раза в том же темпе'
          : 'Слушайте четыре щелчка. На следующие четыре нажимайте в такт',
      _ => task.showNotation && !reading ? task.visible : null,
    };
    return Column(
      children: [
        SizedBox(
            height: reading && compact
                ? 4
                : compact
                    ? 22
                    : 44),
        if (!reading || !short)
          Padding(
              padding: practiceInset,
              child: Text(
                tapping
                    ? 'Держите пульс'
                    : interval && widget.stage == 2
                        ? 'Какая терция звучит?'
                        : task.prompt,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              )),
        if (hint != null) ...[
          const SizedBox(height: 10),
          Padding(
              padding: practiceInset,
              child: Text(hint, textAlign: TextAlign.center)),
        ],
        SizedBox(
            height: reading && compact
                ? 4
                : compact
                    ? 16
                    : 30),
        if (reading)
          ReadingStaff(
              compact: compact || _speed,
              midi: task.soundedMidi.single,
              bass: task.visible?.startsWith('Басовый') ?? false)
        else if (tapping) ...[
          PulsePad(taps: _taps.length, beats: task.beats, onTap: _tapBeat),
          const SizedBox(height: 20),
          Text('${(60000 / task.gapMs).round()} BPM',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: _replays > 0 ? _replay : null,
            icon: const Icon(Icons.replay_rounded),
            label: Text(
                _replays > 0 ? 'Ещё раз ($_replays)' : 'Повторы кончились'),
          )
        ] else if (task.audio != null)
          SoundReplayButton(remaining: _replays, onPressed: _replay)
        else if (task.input == StageInput.sequence)
          _SequenceSlots(task: task, picks: _picks)
        else
          const WaveField(height: 145),
        SizedBox(
            height: reading && compact
                ? 8
                : compact
                    ? 24
                    : 56),
        if (task.input == StageInput.choice)
          Padding(
              padding: practiceInset,
              child: AnswerGrid(
                  options: task.choices,
                  onPick: _grade,
                  compact: reading && compact)),
        if (task.input == StageInput.sequence)
          Padding(
              padding: practiceInset,
              child: Column(children: [
                if (widget.set.id == 'PR-05' && widget.stage == 1) ...[
                  PracticePiano(
                    highest: 72,
                    selected: [
                      60,
                      for (var i = 1; i <= _picks.length; i++)
                        60 +
                            _picks.take(i).fold<int>(
                                0, (v, move) => v + (move == 'тон' ? 2 : 1))
                    ],
                    onKey: _keySound,
                  ),
                  const SizedBox(height: 12),
                ],
                if ((widget.set.id == 'PR-07' || widget.set.id == 'PR-04') &&
                    task.tiles.length == 12)
                  PracticePiano(
                    selected: [
                      for (final pick in _picks) 60 + task.tiles.indexOf(pick)
                    ],
                    onKey: (midi) {
                      _keySound(midi);
                      _tile(task.tiles[midi - 60]);
                    },
                  )
                else
                  AnswerGrid(options: task.tiles, onPick: _tile),
                if (_picks.isNotEmpty && task.audio != null)
                  Text('Выбрано: ${_picks.join(' ')}'),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed:
                      _picks.isEmpty ? null : () => setState(_picks.clear),
                  icon: const Icon(Icons.backspace_outlined, size: 18),
                  label: const Text('Стереть'),
                ),
              ])),
      ],
    );
  }
}

/// Reserve each position before the first tap, including the widest answer.
class _SequenceSlots extends StatelessWidget {
  const _SequenceSlots({required this.task, required this.picks});
  final StageTask task;
  final List<String> picks;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final long = task.sequenceLength > 3;
      final horizontal = long && box.maxWidth < 360 ? 12.0 : 24.0;
      const gap = 6.0;
      final available = box.maxWidth - horizontal * 2;
      final count = long && available < task.sequenceLength * 86
          ? (task.sequenceLength / 2).ceil()
          : task.sequenceLength;
      final width = ((available - gap * (count - 1)) / count).clamp(1.0, 104.0);
      return WaveField(
          height: long ? 136 : 116,
          child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontal),
              child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: gap,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < task.sequenceLength; i++)
                      Container(
                          key: ValueKey('slot-$i'),
                          width: width,
                          height: 54,
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              color: i < picks.length
                                  ? const Color(0xFF403566)
                                  : AppColors.surface,
                              border: Border.all(
                                  color: i < picks.length
                                      ? AppColors.primary
                                      : AppColors.border)),
                          child: Center(
                              child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(i < picks.length ? picks[i] : '·',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium)))),
                  ])));
    });
  }
}
