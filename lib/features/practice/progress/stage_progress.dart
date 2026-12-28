import 'dart:convert';
import 'dart:math';

import '../../curriculum/data/curriculum_catalog.dart';
import '../../curriculum/models/curriculum_config.dart';
import '../../curriculum/models/practice_set.dart';
import '../audio/audio_sequence.dart';
import '../trainers/interval_ear.dart';
import '../trainers/stage_catalog.dart';
import 'attempt.dart';
import 'progress_store.dart';

CompetencyProgressPolicy stageCompetencyPolicy({
  required CurriculumCatalog catalog,
  required PracticeStage stage,
  required String competencyId,
}) {
  if (!stage.competencyIds.contains(competencyId)) {
    throw ArgumentError.value(competencyId, 'competencyId');
  }
  final cold = stage.coldReview;
  return competencyPolicy(catalog, competencyId,
      policyId: cold?['policy_id'] as String?,
      minItems: (cold?['min_items'] as num?)?.toInt() ?? 0,
      minAccuracy: (cold?['min_accuracy'] as num?)?.toDouble() ?? 0);
}

/// Ни урок, ни этап не могут ослабить общие правила и пороги навыка.
CompetencyProgressPolicy competencyPolicy(
    CurriculumCatalog catalog, String competencyId,
    {String? policyId, int minItems = 0, double minAccuracy = 0}) {
  final competency = catalog.competency(competencyId);
  final base = catalog.config.masteryRules;
  final standard = catalog.config.policy(competency.coldReviewPolicyId);
  final selected =
      policyId == null ? standard : catalog.config.policy(policyId);
  return CompetencyProgressPolicy(
    policy: selected.firstDelayRangeHours.$1 < standard.firstDelayRangeHours.$1
        ? standard
        : selected,
    rules: MasteryRules(
      statuses: base.statuses,
      immediateMinAccuracy: max(
          base.immediateMinAccuracy,
          max(competency.initialPassMinAccuracy,
              competency.immediateThreshold)),
      immediateWindow:
          max(base.immediateWindow, competency.initialPassMinItems),
      immediateMaxCriticalErrors:
          competency.noCriticalError ? 0 : base.immediateMaxCriticalErrors,
      delayedMinAccuracy: max(
        max(base.delayedMinAccuracy, competency.delayedThreshold),
        max(competency.coldReviewMinAccuracy, minAccuracy),
      ),
      delayedMinItems: max(
        max(base.delayedMinItems, competency.coldReviewMinItems),
        minItems,
      ),
      transferMinAccuracy:
          max(base.transferMinAccuracy, competency.transferThreshold),
      transferDimensions: base.transferDimensions,
      demotionWindow: competency.demotionWindow ?? base.demotionWindow,
      demotionAccuracyBelow:
          competency.demotionAccuracyBelow ?? base.demotionAccuracyBelow,
    ),
  );
}

bool _canRepeat(PracticeSet set, int stage, ProgressStore store) {
  final passed = store.book.passedStages[set.id]?.toSet() ?? <int>{};
  return passed.contains(stage) &&
      stageOffers(set, passed).any(
          (offer) => offer.stage == stage && offer.access == StageAccess.open);
}

DateTime stageReviewAt(CompetencyProgressPolicy profile, DateTime passedAt) =>
    passedAt.add(Duration(hours: profile.policy.firstDelayRangeHours.$1));

String stageReviewTitle(
    CurriculumCatalog catalog, PracticeStage spec, String id) {
  final material = switch (id) {
    'ear.interval.m3_M3' => 'Малая и большая терции',
    'ear.interval.p4_p5' => 'Чистая кварта и квинта',
    _ => spec.competencyIds.length == 1
        ? spec.title
        : catalog.competency(id).title,
  };
  return 'Отложенная проверка · $material';
}

String? stageReviewBlockReason({
  required CurriculumCatalog catalog,
  required PracticeSet set,
  required int stage,
  required String competencyId,
  required ProgressStore store,
  required DateTime now,
}) {
  final unavailable = stageUnavailableReason(set.id, stage);
  if (unavailable != null) return unavailable;
  if (!_canRepeat(set, stage, store)) return 'Сначала пройдите этот этап';
  final spec = set.stages.firstWhere((item) => item.stage == stage);
  final profile = stageCompetencyPolicy(
      catalog: catalog, stage: spec, competencyId: competencyId);
  final snapshot = store.snapshot(competencyId);
  if (snapshot.status == CompetencyStatus.mastered) return 'Навык уже освоен';
  final provisionalAt = snapshot.provisionalAt;
  if (snapshot.status != CompetencyStatus.provisionallyPassed ||
      provisionalAt == null) {
    return 'Сначала завершите тренировку этого навыка';
  }
  final readyAt = stageReviewAt(profile, provisionalAt);
  if (now.isBefore(readyAt)) {
    final minutes = (readyAt.difference(now).inMicroseconds / 60000000).ceil();
    final remaining = [
      if (minutes >= 60) '${minutes ~/ 60} ч',
      if (minutes % 60 != 0) '${minutes % 60} мин',
    ].join(' ');
    return 'Доступно через $remaining';
  }
  return null;
}

/// Один ответ остаётся одной попыткой, даже если он совместно проверяет два навыка.
/// Контекстные задания без проверяемой компетенции влияют только на сдачу стадии.
bool recordStageAnswer({
  required ProgressStore store,
  required CurriculumCatalog catalog,
  required PracticeSet set,
  required int stage,
  required StageTask task,
  required bool correct,
  required String sessionId,
  String? reviewCompetencyId,
  required DateTime now,
  int responseMs = 0,
  int replays = 0,
}) {
  final spec = set.stages.firstWhere((item) => item.stage == stage);
  final ids = task.competencyIds.toSet().toList();
  if (!spec.mvpStatus.isMvp || stageUnavailableReason(set.id, stage) != null) {
    throw StateError('Эта стадия пока недоступна');
  }
  if (ids.any((id) => !spec.competencyIds.contains(id))) {
    throw ArgumentError('Задание содержит компетенцию другой стадии');
  }
  if (ids.isEmpty) return false;
  if (reviewCompetencyId != null) {
    if (ids.length != 1 || ids.single != reviewCompetencyId) {
      throw ArgumentError('Холодная проверка оценивает только выбранный навык');
    }
    final blocked = stageReviewBlockReason(
        catalog: catalog,
        set: set,
        stage: stage,
        competencyId: reviewCompetencyId,
        store: store,
        now: now);
    if (blocked != null) throw StateError(blocked);
  }
  final profiles = {
    for (final id in ids)
      id: stageCompetencyPolicy(
          catalog: catalog, stage: spec, competencyId: id),
  };
  store.recordSession(SessionDraft(
    competencyId: ids.first,
    competencyIds: ids,
    competencyPolicies: profiles,
    sessionId: reviewCompetencyId == null
        ? sessionId
        : jsonEncode([set.id, stage, reviewCompetencyId, sessionId]),
    correct: [correct],
    responseMs: [responseMs],
    replays: replays,
    policy: catalog.config.policy(set.reviewRule),
    tonality: task.tonality,
    coldReview: reviewCompetencyId != null,
    errorTag: set.id,
    itemSignature: jsonEncode([
      set.id,
      stage,
      task.answer,
      task.soundedMidi,
      task.visible,
      task.tonality,
      task.gapMs,
      task.beats,
    ]),
  ));
  return true;
}

/// В распознавании проверяем и целевой стимул, и контрасты: постоянный ответ
/// одним названием не должен сдавать холодную проверку.
StageSessionPlan buildStageReviewSession({
  required CurriculumCatalog catalog,
  required PracticeSet set,
  required int stage,
  required String competencyId,
  required int seed,
}) {
  final spec = set.stages.firstWhere((item) => item.stage == stage);
  final profile = stageCompetencyPolicy(
      catalog: catalog, stage: spec, competencyId: competencyId);
  final count = profile.rules.delayedMinItems;
  if (!spec.mvpStatus.isMvp || stageUnavailableReason(set.id, stage) != null) {
    throw StateError('Эта стадия пока недоступна');
  }
  // «Шире или уже» тренирует сравнение. Для проверки общего навыка
  // обеих стадий нужны сами терции, но прогресс остаётся у исходной стадии.
  final sourceStage = set.id == 'PR-03' && stage == 1 ? 2 : stage;
  final positives = <StageTask>[];
  final contrasts = <StageTask>[];
  final singleTarget =
      set.id == 'PR-01' && competencyId.startsWith('ear.degree.major.') ||
          set.id == 'PR-06' && competencyId.startsWith('ear.triad.');
  final contrastCount = singleTarget ? count ~/ 2 : 0;
  final transfer = competencyId == 'ear.degree.transfer_keys';
  final tasks = <StageTask>[];
  for (var round = 0; round < 80; round++) {
    final source = competencyId == 'ear.interval.p4_p5'
        ? _perfectIntervals(spec, count, seed + round)
        : buildStageSession(set: set, stage: sourceStage, seed: seed + round)
            .tasks;
    for (final task in source) {
      if (task.competencyIds.contains(competencyId)) {
        positives.add(task);
      } else if (singleTarget) {
        contrasts.add(task);
      }
    }
    final selected = _reviewSample(
      positives,
      count - contrastCount,
      minAnswers: singleTarget ? 1 : (transfer ? spec.targetSet.length : 2),
    );
    if (selected == null) continue;
    if (transfer) {
      final keys = selected.map((task) => task.tonality).toSet();
      final requiredKeys = spec.pass['coverage'] as List?;
      if (requiredKeys != null && !keys.containsAll(requiredKeys)) {
        positives.clear();
        continue;
      }
    }
    final others = _reviewSample(
      contrasts,
      contrastCount,
      minAnswers: min(contrastCount, source.first.choices.length - 1),
    );
    if (others == null) continue;
    tasks.addAll(selected);
    tasks.addAll(others);
    break;
  }
  if (tasks.length != count) {
    throw StateError('Для этого навыка пока нет достаточной холодной проверки');
  }
  tasks.shuffle(Random(seed));
  return StageSessionPlan(
    setId: set.id,
    stage: stage,
    title: stageReviewTitle(catalog, spec, competencyId),
    tasks: [
      for (final task in tasks) task.withCompetencies([competencyId])
    ],
    minAccuracy: profile.rules.delayedMinAccuracy,
    minItems: count,
    correctFeedback: 'Ответ учтён в проверке выбранного навыка',
    errorFeedback: 'После проверки можно вернуться к тренировке',
  );
}

/// Берём по одному примеру каждого ответа за проход. Если какому-то
/// ответу не хватает примеров, добираем их из следующего раунда.
List<StageTask>? _reviewSample(
  List<StageTask> pool,
  int count, {
  required int minAnswers,
}) {
  if (count == 0) return const [];
  if (pool.length < count) return null;
  if (pool.first.input != StageInput.choice || minAnswers == 1) {
    return pool.take(count).toList();
  }
  final groups = <String, List<StageTask>>{};
  for (final task in pool) {
    (groups[task.answer] ??= []).add(task);
  }
  if (groups.length < minAnswers) return null;
  final result = <StageTask>[];
  for (var i = 0; i < (count / groups.length).ceil(); i++) {
    for (final group in groups.values) {
      if (i < group.length) result.add(group[i]);
      if (result.length == count) return result;
    }
  }
  return null;
}

/// В тренировке PR-03/3 квинту сравнивают с терциями. Сам навык
/// ear.interval.p4_p5 требует отличать квинту от кварты.
List<StageTask> _perfectIntervals(PracticeStage spec, int count, int seed) {
  const choices = ['ч4', 'ч5'];
  final duration = spec.params['note_duration_ms'] as int;
  final drills = [
    for (final label in choices)
      IntervalDrill(
        seed: seed,
        labels: [label],
        midiLow: spec.params['midi_low'] as int,
        midiHigh: spec.params['midi_high'] as int,
      ),
  ];
  return List.generate(count, (i) {
    final pair = drills[i % drills.length].next();
    return StageTask(
      prompt: 'Какой интервал?',
      answer: pair.label,
      input: StageInput.choice,
      choices: choices,
      audio: AudioSequence([
        NoteEvent(pair.bassMidi, durationMs: duration),
        NoteEvent(pair.upperMidi, durationMs: duration),
      ]),
      soundedMidi: [pair.bassMidi, pair.upperMidi],
      bassMidi: pair.bassMidi,
      competencyIds: const ['ear.interval.p4_p5'],
    );
  });
}
