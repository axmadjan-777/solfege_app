import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../curriculum/data/curriculum_asset_source.dart';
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
import '../level0/level0_plan.dart';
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
        child: TheoryLevelScreen(
          catalog: catalog,
          isMastered: isMastered,
          needsReview: needsReview,
          onRepair: progress == null
              ? null
              : (lesson) {
                  Navigator.of(context).push(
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
                },
          onOpen: (lesson) {
            final plan = Level0Plan.fromLesson(lesson);
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Level0Player(
                  plan: plan,
                  player: player,
                  onFinished: (result) {
                    if (progress != null) {
                      recordLessonResult(
                        store: progress!,
                        catalog: catalog,
                        lesson: lesson,
                        correct: result.correct,
                        total: result.total,
                      );
                    }
                  },
                  summaryActions: (context) => _nextStep(context, plan),
                ),
              ),
            );
          },
        ),
      ),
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
    final pending = linked
        .where((set) => set.mvpStatus.isMvp || set.id == 'PR-02')
        .firstOrNull;
    final required = (pending?.openedByLessonIds ?? const <String>[])
        .map(catalog.findLesson)
        .whereType<Lesson>()
        .where((lesson) => lesson.mvpStatus.isMvp || pending?.id == 'PR-02')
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
            textAlign: TextAlign.center)
      else if (status != CompetencyStatus.mastered)
        const Text(
            'Для освоения навыка нужно пройти отложенную проверку. '
            'Пока можно повторить урок на карте.',
            textAlign: TextAlign.center),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('К карте уроков'),
      ),
    ]);
  }
}
