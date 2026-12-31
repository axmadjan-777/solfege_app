import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/wave_field.dart';
import '../../coach/coach_layer.dart';
import '../../interaction/templates/level01_templates.dart';
import '../../interaction/templates/tap_template.dart';
import '../../practice/audio/latency_calibration.dart';
import '../../practice/audio/practice_audio_player.dart';
import '../../practice/progress/clock.dart';
import '../../practice/progress/attempt.dart';
import 'lesson_examples.dart';
import 'level0_plan.dart';
import 'listening_task.dart';
import 'tone_noise_examples.dart';

class Level0Result {
  const Level0Result({
    required this.lessonId,
    required this.answers,
    this.trainPracticeSetIds = const [],
  });

  final String lessonId;
  final List<bool> answers;
  int get correct => answers.where((value) => value).length;
  int get total => answers.length;
  final List<String> trainPracticeSetIds;

  CompetencyStatus get status => statusAfterLesson();
}

class Level0Player extends StatefulWidget {
  const Level0Player({
    super.key,
    required this.plan,
    required this.onFinished,
    this.summaryActions,
    this.onGradedAnswer,
    this.player,
    this.pulseClock,
  });

  final Level0Plan plan;
  final PracticeAudioPlayer? player;
  final Clock? pulseClock;
  final ValueChanged<Level0Result> onFinished;
  final WidgetBuilder? summaryActions;
  final ValueChanged<bool>? onGradedAnswer;

  @override
  State<Level0Player> createState() => _Level0PlayerState();
}

class _Level0PlayerState extends State<Level0Player> {
  var _index = 0;
  final _answers = <bool>[];
  int get _correct => _answers.where((value) => value).length;
  int get _answered => _answers.length;
  String? _feedback;
  final _feedbackKey = GlobalKey();
  var _summary = false;
  var _lastCorrect = false;

  AudioProfile? _profile;
  Level0Step? _listeningOnly;
  bool _ungraded = false;

  Level0Step? get _step =>
      _summary ? null : _listeningOnly ?? widget.plan.steps[_index];

  void _mark(bool correct, String feedback) {
    if (_feedback != null) return;
    CoachScope.maybeOf(context)?.note('answer');
    WavePulse.hit(success: correct);
    setState(() {
      _lastCorrect = correct;
      _feedback = feedback;
      _answers.add(correct);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _feedbackKey.currentContext;
      if (mounted && target != null) {
        Scrollable.ensureVisible(target,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      }
    });
    if (!_ungraded) widget.onGradedAnswer?.call(correct);
  }

  void _advance() {
    if (_summary || (!_step!.isExplanation && _feedback == null)) return;
    final coach = CoachScope.maybeOf(context);
    coach?.note('read-on');
    coach?.note('confirm');
    if (_index + 1 >= widget.plan.steps.length) {
      setState(() => _summary = true);
      widget.onFinished(Level0Result(
        lessonId: widget.plan.lessonId,
        // Choosing a recording does not measure the motor skill.
        answers: !_ungraded ? List.unmodifiable(_answers) : const [],
        trainPracticeSetIds: widget.plan.trainPracticeSetIds,
      ));
      return;
    }
    setState(() {
      _index += 1;
      final pulse = widget.plan.steps[_index].pulse;
      _listeningOnly =
          _ungraded && pulse != null ? pulseListeningExample(pulse) : null;
      _feedback = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final step = _step;
    final count = widget.plan.steps.length;
    final coaching = CoachScope.maybeOf(context)?.inLesson == true;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.plan.title,
            maxLines: 2, overflow: TextOverflow.ellipsis),
        actions: [
          if (step != null)
            Padding(
                padding: const EdgeInsets.only(right: 20),
                child: Text('${_index + 1} / $count')),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          if (step != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
              child: LinearProgressIndicator(
                value: (_index + 1) / count,
                borderRadius: BorderRadius.circular(8),
                minHeight: 5,
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              key: ValueKey(_summary ? count : _index),
              padding: EdgeInsets.symmetric(
                  vertical: coaching || MediaQuery.sizeOf(context).height < 650
                      ? 10
                      : 28),
              child: step == null
                  ? _summaryView(context)
                  : step.isExplanation
                      ? _explanation(context, step)
                      : _stepView(context),
            ),
          ),
          if (step != null && (step.isExplanation || _feedback != null))
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
              child: CoachTarget(
                id: 'lesson-next',
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _advance,
                    iconAlignment: IconAlignment.end,
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('Дальше'),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _explanation(BuildContext context, Level0Step step) {
    final first = widget.plan.lessonId == 'L00-01';
    final theme = Theme.of(context).textTheme;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Text(first ? 'Что можно спеть?' : 'Объяснение',
            textAlign: TextAlign.center, style: theme.headlineSmall),
      ),
      if (first) ...[
        const SizedBox(height: 10),
        const Text('Сравните два звука',
            style: TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        ToneNoiseExamples(player: widget.player),
      ] else
        const WaveField(height: 145),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (first) ...[
            const Row(children: [
              Icon(Icons.auto_awesome_outlined,
                  color: AppColors.primary, size: 20),
              SizedBox(width: 10),
              Expanded(
                  child: Text('Прислушайтесь',
                      style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                          fontSize: 17))),
            ]),
            const SizedBox(height: 12),
          ],
          Text(step.body, style: theme.bodyLarge),
        ]),
      ),
    ]);
  }

  Widget _stepView(BuildContext context) {
    final step = _step!;
    return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (step.staff.isEmpty &&
                (MediaQuery.sizeOf(context).height >= 700 ||
                    (CoachScope.maybeOf(context)?.inLesson != true &&
                        step.options.length < 4 &&
                        step.sequence.isEmpty)))
              WaveField(
                  height: MediaQuery.sizeOf(context).height < 700 ? 75 : 125,
                  success: _feedback != null && _lastCorrect),
            const SizedBox(height: 14),
            if (step.sequence.isNotEmpty ||
                step.staff.isNotEmpty ||
                step.audio != null ||
                step.sounds.isNotEmpty ||
                step.keyMidi.isNotEmpty)
              CoachTarget(
                id: 'lesson-answer',
                child: ListeningTask(
                  step: step,
                  freeReplays: step.replays ?? widget.plan.freeReplays,
                  player: widget.player,
                  answered: _feedback != null,
                  onAnswer: (correct) => _mark(correct,
                      correct ? step.feedbackCorrect : step.feedbackError),
                ),
              )
            else if (step.pulse != null)
              CoachTarget(
                id: 'lesson-answer',
                child: TapPulseTemplate(
                  prompt: step.body,
                  exercise: step.pulse!,
                  player: widget.player,
                  clock: widget.pulseClock,
                  profile: step.calibrate ? _profile : const AudioProfile(),
                  onCalibrated: (profile) => setState(() => _profile = profile),
                  onAlternative: () => setState(() {
                    _ungraded = true;
                    _listeningOnly = pulseListeningExample(step.pulse!);
                  }),
                  onResult: (result) => _mark(result.correct, result.feedback),
                ),
              )
            else if (step.templateId == 'T03')
              CoachTarget(
                id: 'lesson-answer',
                child: MultiChoiceTemplate(
                  prompt: step.body,
                  options: step.options,
                  correctIndexes: step.correctIndexes,
                  onResult: (result) => _mark(
                      result.correct,
                      result.correct
                          ? step.feedbackCorrect
                          : step.feedbackError),
                ),
              )
            else ...[
              Text(step.body,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              CoachTarget(
                id: 'lesson-answer',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < step.options.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: FilledButton(
                          onPressed: _feedback == null
                              ? () => _mark(
                                  i == step.correctIndex,
                                  i == step.correctIndex
                                      ? step.feedbackCorrect
                                      : step.feedbackError)
                              : null,
                          child: Text(step.options[i]),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (_feedback != null) ...[
              const SizedBox(height: 14),
              Semantics(
                key: _feedbackKey,
                liveRegion: true,
                child: Text(_feedback!,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: _lastCorrect
                              ? AppColors.success
                              : AppColors.textPrimary,
                        )),
              ),
            ],
          ],
        ));
  }

  Widget _summaryView(BuildContext context) {
    return Column(
      children: [
        WaveField(
          open: true,
          success: _answered > 0 && _correct == _answered,
          child: const Icon(Icons.graphic_eq_rounded,
              size: 64, color: AppColors.primary),
        ),
        Text('Итог', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        Text('Верно $_correct из $_answered'),
        if (_ungraded)
          const Text(
              'Задание на слух пройдено. Точность касаний не оценивалась.',
              textAlign: TextAlign.center),
        const SizedBox(height: 16),
        if (widget.summaryActions != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: widget.summaryActions!(context),
          ),
      ],
    );
  }
}
