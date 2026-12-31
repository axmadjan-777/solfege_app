import '../../curriculum/models/practice_set.dart';
import '../progress/progress_store.dart';
import 'stage_catalog.dart';

/// Draw from a real stage without awarding completion of that stage.
class MixExercise {
  const MixExercise(this.plan, this.task);
  final StageSessionPlan plan;
  final StageTask task;
}

class MixExercises {
  MixExercises(this.seed);
  final int seed;
  final _last = <String, StageTask>{};
  final _used = <String, Set<String>>{};
  int _round = 0;

  MixExercise next(PracticeSet set, ProgressBook? book) {
    final passed = book?.passedStages[set.id]?.toSet() ?? <int>{};
    final open =
        stageOffers(set, passed).where((o) => o.access == StageAccess.open);
    final attempt =
        book?.attempts.reversed.where((a) => a.errorTag == set.id).firstOrNull;
    final stage = open
            .where((offer) =>
                attempt?.sessionId.startsWith('${set.id}/${offer.stage}/') ==
                true)
            .firstOrNull
            ?.stage ??
        open.where((o) => passed.contains(o.stage)).lastOrNull?.stage ??
        open.first.stage;
    final plan =
        buildStageSession(set: set, stage: stage, seed: seed + _round++);
    final last = _last[set.id];
    final used = _used.putIfAbsent(set.id, () => {});
    final candidates =
        plan.tasks.where((task) => task.competencyIds.isNotEmpty).toList();
    final tasks = candidates.isEmpty ? plan.tasks : candidates;
    final fresh =
        tasks.where((task) => !used.contains(_signature(task))).toList();
    if (fresh.isEmpty) used.clear();
    final pool = fresh.isEmpty ? tasks : fresh;
    final task = pool.where((t) => t.answer != last?.answer).firstOrNull ??
        pool
            .where((t) => last == null || _signature(t) != _signature(last))
            .firstOrNull ??
        pool.first;
    _last[set.id] = task;
    used.add(_signature(task));

    // L00-06 unlocks the mix before the standalone rhythm trainer. A pulse
    // repetition must not introduce a second, unstudied rhythm competency.
    if (set.id == 'PR-09' &&
        stage == 1 &&
        book?.competencies['rhy.beat_tempo'] == null) {
      return MixExercise(plan, task.withCompetencies(const ['rhy.pulse_tap']));
    }
    return MixExercise(plan, task);
  }

  String _signature(StageTask task) =>
      '${task.answer}|${task.visible}|${task.soundedMidi}|${task.gapMs}|${task.pulse?.silent}';
}
