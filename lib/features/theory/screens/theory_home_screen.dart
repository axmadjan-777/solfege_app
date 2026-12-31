import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../curriculum/data/curriculum_asset_source.dart';
import '../../coach/coach_layer.dart';
import '../../curriculum/data/curriculum_catalog.dart';
import '../../curriculum/models/lesson.dart';
import '../../practice/audio/practice_audio_player.dart';
import '../../practice/audio/synthetic_practice_audio_player.dart';
import '../../practice/progress/attempt.dart';
import '../../practice/progress/clock.dart';
import '../../practice/progress/progress_rules.dart';
import '../../practice/progress/practice_attempt.dart';
import '../../practice/progress/progress_store.dart';
import '../../practice/screens/error_queue_screen.dart';
import '../../practice/screens/practice_round_screen.dart';
import '../level0/lesson_review.dart';
import '../level0/level0_plan.dart';
import 'lesson_review_action.dart';
import '../level0/level0_player.dart';
import 'theory_level_screen.dart';

class TheoryHomeScreen extends StatelessWidget {
  const TheoryHomeScreen({
    super.key,
    this.catalog,
    this.isMastered,
    this.player,
    this.progress,
    this.clock,
    this.needsReview,
  });

  final CurriculumCatalog? catalog;
  final bool Function(String competencyId)? isMastered;
  final PracticeAudioPlayer? player;
  final ProgressStore? progress;
  final Clock? clock;
  final bool Function(String competencyId)? needsReview;

  bool _mastered(String id) => isMastered?.call(id) ?? false;

  @override
  Widget build(BuildContext context) {
    if (catalog != null) {
      return _Home(
          catalog: catalog!,
          isMastered: _mastered,
          player: player,
          progress: progress,
          clock: clock,
          needsReview: needsReview);
    }
    return FutureBuilder<CurriculumCatalog>(
      future: const CurriculumAssetSource().load(),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return _Home(
              catalog: snapshot.data!,
              isMastered: _mastered,
              player: player,
              progress: progress,
              clock: clock,
              needsReview: needsReview);
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Не удалось загрузить теорию'));
        }
        return const Center(child: CircularProgressIndicator());
      },
    );
  }
}

class _Home extends StatelessWidget {
  const _Home(
      {required this.catalog,
      required this.isMastered,
      required this.player,
      required this.progress,
      required this.clock,
      required this.needsReview});

  final CurriculumCatalog catalog;
  final bool Function(String competencyId) isMastered;
  final PracticeAudioPlayer? player;
  final ProgressStore? progress;
  final Clock? clock;
  final bool Function(String competencyId)? needsReview;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: StatefulBuilder(builder: (context, refresh) {
          Future<void> open(Lesson lesson, Level0Plan plan,
              {bool review = false}) async {
            if (ModalRoute.of(context)?.isCurrent != true) return;
            final coach = CoachScope.maybeOf(context);
            final store = progress;
            final session =
                '${lesson.id}/review/${store?.book.attempts.length}';
            await Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => Level0Player(
                plan: plan,
                player: player,
                onGradedAnswer: review && store != null
                    ? (answer) => recordLessonResult(
                          store: store,
                          catalog: catalog,
                          lesson: lesson,
                          answers: [answer],
                          reviewSession: session,
                        )
                    : null,
                onFinished: (result) {
                  if (!review && store != null) {
                    recordLessonResult(
                        store: store,
                        catalog: catalog,
                        lesson: lesson,
                        answers: result.answers);
                  }
                },
                summaryActions: (context) => _nextStep(context, plan),
              ),
            ));
            if (context.mounted && coach?.inLesson == true) coach?.skip();
            if (context.mounted) refresh(() {});
          }

          return TheoryLevelScreen(
            started: (id) =>
                progress?.book.competencies.containsKey(id) ?? false,
            reviewAction: (lesson) => _reviewAction(lesson, open),
            catalog: catalog,
            isMastered: isMastered,
            needsReview: needsReview,
            onRepair: progress == null
                ? null
                : (lesson) async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ErrorQueueScreen(
                          store: progress!,
                          catalog: catalog,
                          player: player,
                          clock: clock,
                          skillTrack: lesson.skillTrack,
                          onColdReview: (_) {},
                        ),
                      ),
                    );
                    if (context.mounted) refresh(() {});
                  },
            onOpen: (lesson) => open(lesson, Level0Plan.fromLesson(lesson)),
          );
        }),
      ),
    );
  }

  Widget? _reviewAction(Lesson lesson,
      Future<void> Function(Lesson, Level0Plan, {bool review}) open) {
    final store = progress;
    if (store == null) return null;
    final id = lesson.primaryCompetency;
    final snapshot = store.snapshot(id);
    final status = snapshot.status;
    final checking = status == CompetencyStatus.provisionallyPassed;
    if (!checking &&
        status != CompetencyStatus.practicing &&
        status != CompetencyStatus.needsReview) {
      return null;
    }
    final profile = lessonPolicy(catalog, lesson);
    final time = clock ?? const SystemClock();
    final passed = snapshot.provisionalAt;
    final due = checking && passed != null
        ? passed.add(Duration(hours: profile.policy.firstDelayRangeHours.$1))
        : null;
    final window = profile.rules.immediateWindow;
    final answered =
        store.book.attempts.where((a) => a.competencyIds.contains(id)).length;
    final count = due != null
        ? profile.rules.delayedMinItems
        : answered < window
            ? window - answered
            : window;
    return LessonReviewAction(
      lessonId: lesson.id,
      clock: time,
      due: due,
      count: count,
      onOpen: () {
        final current = store.snapshot(id);
        if (current.status != status ||
            current.provisionalAt != passed ||
            (due != null && time.now().isBefore(due))) {
          return;
        }
        final plan = lessonReviewPlan(lesson,
            count: count,
            seed: store.book.attempts.length,
            coldReview: due != null);
        open(lesson, plan, review: due != null);
      },
    );
  }

  Widget _nextStep(BuildContext context, Level0Plan plan) {
    final linked = plan.trainPracticeSetIds.map(catalog.practiceSet);
    final destination = linked
        .where((set) =>
            canOpenPractice(set: set, catalog: catalog, isMastered: isMastered))
        .firstOrNull;
    final status = progress?.snapshot(plan.primaryCompetency).status;
    final skill = catalog.competency(plan.primaryCompetency);
    final pending = linked.where(inPracticeRelease).firstOrNull;
    final required = (pending?.openedByLessonIds ?? const <String>[])
        .map(catalog.findLesson)
        .whereType<Lesson>()
        .where((lesson) => lesson.mvpStatus.isMvp)
        .where((lesson) => !isMastered(lesson.primaryCompetency))
        .map((lesson) => '«${lesson.title}»')
        .toSet();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (status != null)
        Text('${skill.title} · ${practiceStatusLabel(status)}',
            textAlign: TextAlign.center),
      const SizedBox(height: 12),
      if (destination != null) ...[
        Text(destination.title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () {
            if (ModalRoute.of(context)?.isCurrent != true) return;
            Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => openPractice(
                setId: destination.id,
                player: player ?? SyntheticPracticeAudioPlayer(),
                catalog: catalog,
                progress: progress,
                clock: clock,
              ),
            ));
          },
          child: const Text('Тренировать'),
        ),
      ] else if (pending != null && required.isNotEmpty)
        Text(
            'Чтобы открыть «${pending.title}», освойте ${required.join(', ')}.',
            textAlign: TextAlign.center)
      else if (linked.isNotEmpty)
        const Text('Связанная тренировка пока недоступна.',
            textAlign: TextAlign.center),
      if (status == CompetencyStatus.provisionallyPassed)
        const Text('Срок отложенной проверки указан на карте под уроком.',
            textAlign: TextAlign.center)
      else if (status != null && status != CompetencyStatus.mastered)
        const Text(
            'Продолжите тренировку на карте уроков. Затем откроется отложенная проверка.',
            textAlign: TextAlign.center),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('К карте уроков'),
      ),
    ]);
  }
}
