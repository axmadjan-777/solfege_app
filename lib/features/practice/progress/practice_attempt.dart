import '../../curriculum/data/curriculum_catalog.dart';
import '../../curriculum/models/lesson.dart';
import '../../curriculum/models/practice_set.dart';
import 'progress_store.dart';
import 'stage_progress.dart';

/// Одна попытка тренажёра пишется в книгу прогресса и не ставит `mastered`.
void recordPracticeAnswer({
  required ProgressStore store,
  required CurriculumCatalog catalog,
  required String setId,
  required bool correct,
  String tonality = 'C',
}) {
  final set = catalog.practiceSets.firstWhere((item) => item.id == setId);
  final competencyId = competencyOf(set);
  final profile = competencyPolicy(catalog, competencyId);
  store.recordSession(
    SessionDraft(
      competencyId: competencyId,
      competencyPolicies: {competencyId: profile},
      sessionId: '$setId-${store.book.attempts.length}',
      correct: [correct],
      policy: catalog.config.policy(set.reviewRule),
      tonality: tonality,
      errorTag: setId,
      itemSignature: setId,
    ),
  );
}

CompetencyProgressPolicy lessonPolicy(
    CurriculumCatalog catalog, Lesson lesson) {
  final cold = lesson.raw['cold_review'] as Map;
  return competencyPolicy(catalog, lesson.primaryCompetency,
      policyId: lesson.coldReviewPolicyId,
      minItems: (cold['check_items'] as int?) ?? 0,
      minAccuracy: (cold['min_accuracy'] as num?)?.toDouble() ?? 0);
}

/// Порядок ответов важен для окна последних попыток.
void recordLessonResult({
  required ProgressStore store,
  required CurriculumCatalog catalog,
  required Lesson lesson,
  required List<bool> answers,
  String? reviewSession,
}) {
  if (answers.isEmpty) return;
  final profile = lessonPolicy(catalog, lesson);
  store.recordSession(SessionDraft(
    competencyId: lesson.primaryCompetency,
    competencyPolicies: {lesson.primaryCompetency: profile},
    sessionId: reviewSession ?? '${lesson.id}-${store.book.attempts.length}',
    correct: answers,
    coldReview: reviewSession != null,
    policy: profile.policy,
    tonality: 'C',
    errorTag: lesson.id,
    itemSignature: lesson.id,
  ));
}

String competencyOf(PracticeSet set) {
  for (final stage in set.stages) {
    if (stage.competencyIds.isNotEmpty) return stage.competencyIds.first;
  }
  return set.competencyIds.first;
}
