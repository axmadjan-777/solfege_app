import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../widgets/practice_visuals.dart';
import '../../curriculum/data/curriculum_catalog.dart';
import '../audio/practice_audio_player.dart';
import '../progress/clock.dart';
import '../progress/error_return.dart';
import '../progress/practice_attempt.dart';
import '../../theory/level0/level0_player.dart';
import '../progress/progress_rules.dart';
import '../progress/progress_store.dart';
import '../trainers/mix_exercises.dart';
import 'stage_run_screen.dart';
import '../../theory/level0/lesson_review.dart';
import '../trainers/note_reading.dart';
import '../trainers/daily_mix.dart';
import '../trainers/harmony_and_melody.dart';
import '../trainers/interval_ear.dart';
import '../trainers/sight_reading.dart';
import '../trainers/v2_analysis.dart';
import 'chord_ear_screen.dart';
import 'daily_mix_screen.dart';
import 'degree_stage_screen.dart';
import 'dictation_stage_screen.dart';
import 'error_queue_screen.dart';
import 'interval_build_screen.dart';
import 'interval_choice_screen.dart';
import 'minor_degree_screen.dart';
import 'note_reading_screen.dart';
import 'rhythm_stage_screen.dart';
import 'scale_ear_screen.dart';
import 'sight_reading_screen.dart';
import 'triad_error_screen.dart';

/// Первый экран тренажёра, куда ведёт «Тренировать» и карта практики.
Widget practiceSetScreen({
  required String setId,
  required PracticeAudioPlayer player,
  required CurriculumCatalog catalog,
  ProgressStore? progress,
  ValueChanged<bool>? onAnswered,
  String tonality = 'C',
  Clock? clock,
}) {
  void record(bool correct) {
    if (progress != null) {
      recordPracticeAnswer(
        store: progress,
        catalog: catalog,
        setId: setId,
        correct: correct,
        tonality: tonality,
      );
    }
    onAnswered?.call(correct);
  }

  final time = clock ?? const SystemClock();
  final seed = time.now().millisecondsSinceEpoch;
  final mix = MixExercises(seed);
  var lessonIndex = 0;
  return switch (setId) {
    'PR-01' => DegreeStageScreen(
        tonicMidi: 60, noteMidi: 60, player: player, onAnswered: record),
    'PR-02' => MinorDegreeScreen(
        tonicMidi: 69, noteMidi: 69, player: player, onAnswered: record),
    'PR-03' => IntervalChoiceScreen(
        bassMidi: 60,
        steps: IntervalEar.semitones['м3']!,
        labels: const ['м3', 'б3'],
        harmonic: false,
        player: player,
        onAnswered: record,
      ),
    'PR-04' => IntervalBuildScreen(onFinished: record),
    'PR-05' => ScaleEarScreen(major: true, player: player, onAnswered: record),
    'PR-06' => ChordEarScreen(
        pitches: const [60, 64, 67], player: player, onAnswered: record),
    'PR-07' =>
      TriadErrorScreen(pitches: const [60, 65, 67], onAnswered: record),
    'PR-08' => NoteReadingScreen(
        midi: 60,
        unlocked: true,
        onAnswer: (name) => record(name == NoteReading.syllable(60)),
      ),
    'PR-09' => RhythmStageScreen(unlocked: true, player: player, onHit: record),
    'PR-10' => DictationStageScreen(onFinished: record),
    'PR-11' => MelodyFollowup(onAnswered: record),
    'PR-12' => CadenceFollowup(onAnswered: record),
    'PR-13' => SightReadingScreen(
        phrase: const SightPhrase([1, 2, 3, 1]),
        player: player,
        onFinished: record,
      ),
    'PR-14' => SingFollowup(onAnswered: record),
    'PR-15' => DailyMixScreen(
        plan: _mixPlan(catalog, progress, clock),
        clock: time,
        sessionLimit: dailyMixLimit(catalog.config.raw),
        dueNow: _dueNow(catalog, progress, clock),
        successDays: errorReturnSuccessDays(catalog.config.raw),
        titleOf: (id) => _mixTitle(catalog, id),
        onSameSessionReturn: progress?.scheduleNextDayReturn,
        onDueAnswer: (tag, correct) {
          final store = progress;
          if (store == null || !correct) return;
          store.scheduleReturnInDays(
            tag,
            errorReturnSuccessDays(catalog.config.raw),
          );
        },
        taskBuilder: (item, onAnswered) {
          final lesson = catalog.findLesson(item.id);
          if (lesson != null) {
            return Level0Player(
              plan: lessonReviewPlan(lesson,
                  count: 1, seed: seed + lessonIndex++, coldReview: false),
              player: player,
              onFinished: (result) {
                final store = progress;
                if (store != null) {
                  recordLessonResult(
                    store: store,
                    catalog: catalog,
                    lesson: lesson,
                    answers: result.answers,
                  );
                }
                onAnswered(result.total > 0 && result.correct == result.total);
              },
            );
          }
          final set = catalog.practiceSet(item.id);
          final exercise = mix.next(set, progress?.book);
          return StageRunScreen(
            set: set,
            stage: exercise.plan.stage,
            catalog: catalog,
            clock: time,
            seed: seed,
            player: player,
            progress: progress,
            mixExercise: exercise,
            onMixAnswer: onAnswered,
          );
        },
      ),
    'PR-16' => ErrorQueueScreen(
        store: progress ??
            MemoryProgressStore(
              clock: FixedClock(DateTime.utc(2026, 10, 5)),
              rules: catalog.config.masteryRules,
            ),
        catalog: catalog,
        player: player,
        onColdReview: (_) {},
      ),
    _ => _UnknownPractice(setId: setId),
  };
}

List<TrainerRef> _lessonRefs(CurriculumCatalog catalog) {
  return [
    for (final lesson in catalog.lessons)
      if (lesson.mvpStatus.isMvp)
        TrainerRef(
          id: lesson.id,
          competencyId: lesson.primaryCompetency,
          action: lessonMixAction(lesson.skillTrack),
        ),
  ];
}

List<TrainerRef> _trainers(CurriculumCatalog catalog) {
  return [
    for (final set in catalog.practiceSets)
      if (isReleasedTask(catalog, set.id))
        TrainerRef(
          id: set.id,
          competencyId: competencyOf(set),
          action: mixAction(set.interactionTemplate),
        ),
  ];
}

DailyMixPlan _mixPlan(
  CurriculumCatalog catalog,
  ProgressStore? progress,
  Clock? clock,
) {
  if (progress == null) return appDailyMix();
  final now = (clock ?? const SystemClock()).now();
  final pool = poolFromBook(
    trainers: _trainers(catalog),
    competencies: progress.book.competencies,
    waiting: progress.book.returns,
    now: now,
    openTags: repairTopics(catalog, progress.book),
    lessons: _lessonRefs(catalog),
  );
  final base = buildDailyMix(seed: now.month * 31 + now.day, pool: pool);
  return placeDueReturns(base, _dueNow(catalog, progress, clock).toList());
}

String _mixTitle(CurriculumCatalog catalog, String id) {
  final lesson = catalog.findLesson(id);
  if (lesson != null) return lesson.title;
  for (final set in catalog.practiceSets) {
    if (set.id == id) return set.title;
  }
  return id;
}

Set<String> _dueNow(
    CurriculumCatalog catalog, ProgressStore? progress, Clock? clock) {
  if (progress == null) return const {};
  final now = (clock ?? const SystemClock()).now();
  return dueReturnTags(scheduled: progress.book.returns, now: now)
      .where((tag) => isReleasedTask(catalog, tag))
      .toSet();
}

class MelodyFollowup extends StatelessWidget {
  const MelodyFollowup({super.key, this.onAnswered});

  final ValueChanged<bool>? onAnswered;

  @override
  Widget build(BuildContext context) {
    final closed = tonicTriadMelody(const [1, 3, 5, 1]);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Мелодический диктант')),
      body: PracticeSheet(
        children: [
          Text(closed
              ? 'Фраза 1–3–5–1 кончается на тонике'
              : 'Фраза не закрыта'),
          const SizedBox(height: 12),
          OutlinedButton(
              onPressed: () => onAnswered?.call(closed),
              child: const Text('на тонике')),
          OutlinedButton(
              onPressed: () => onAnswered?.call(!closed),
              child: const Text('на II')),
        ],
      ),
    );
  }
}

class CadenceFollowup extends StatelessWidget {
  const CadenceFollowup({super.key, this.onAnswered});

  final ValueChanged<bool>? onAnswered;

  @override
  Widget build(BuildContext context) {
    final authentic = cadenceType(const ['V', 'I']) == 'authentic';
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Каденция')),
      body: PracticeSheet(
        children: [
          Text(authentic ? 'V–I — автентическая' : 'Каденция не узнана'),
          const SizedBox(height: 12),
          OutlinedButton(
              onPressed: () => onAnswered?.call(authentic),
              child: const Text('автентическая')),
          OutlinedButton(
              onPressed: () => onAnswered?.call(!authentic),
              child: const Text('половинная')),
        ],
      ),
    );
  }
}

class SingFollowup extends StatelessWidget {
  const SingFollowup({super.key, this.onAnswered});

  final ValueChanged<bool>? onAnswered;

  @override
  Widget build(BuildContext context) {
    final report = !singAttemptGrantsMastered();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Пение')),
      body: PracticeSheet(
        children: [
          Text(report
              ? '${singPrompt('tonic')}. Это самоотчёт'
              : 'Оценка включена'),
          const SizedBox(height: 12),
          OutlinedButton(
              onPressed: () => onAnswered?.call(true),
              child: const Text('Я спел')),
        ],
      ),
    );
  }
}

class _UnknownPractice extends StatelessWidget {
  const _UnknownPractice({required this.setId});

  final String setId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(setId)),
      body: const Padding(
        padding: EdgeInsets.all(24),
        child: Text('Для этого тренажёра ещё нет экрана'),
      ),
    );
  }
}
